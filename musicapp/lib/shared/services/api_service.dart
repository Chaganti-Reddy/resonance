import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../models/song.dart';
import '../models/playlist.dart';
import '../models/user_profile.dart';
import '../models/user_preferences.dart';
import '../models/podcast.dart';
import '../models/podcast_episode.dart';
import '../models/lyrics_result.dart';
import '../../core/constants/api_constants.dart';
import 'debug_logger.dart';
import 'supabase_service.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;

  const ApiException({required this.message, this.statusCode});

  @override
  String toString() => 'ApiException($statusCode): $message';
}

class ApiService {
  late final Dio _dio;
  final SupabaseService _supabaseService;

  ApiService({
    String baseUrl = ApiConstants.baseUrl,
    SupabaseService? supabaseService,
  }) : _supabaseService = supabaseService ?? SupabaseService() {
    _dio = Dio(BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(seconds: 30),
      headers: {'Content-Type': 'application/json'},
    ));

    _dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) {
        final token = _supabaseService.accessToken;
        if (token != null) {
          options.headers['Authorization'] = 'Bearer $token';
        }
        handler.next(options);
      },
      onError: (error, handler) {
        handler.next(error);
      },
    ));

    if (kDebugMode) {
      _dio.interceptors.add(InterceptorsWrapper(
        onRequest: (options, handler) {
          options.extra['_t'] = DateTime.now().millisecondsSinceEpoch;
          final params = options.queryParameters.isNotEmpty
              ? '?${options.queryParameters.entries.map((e) => '${e.key}=${e.value}').join('&')}'
              : '';
          AppLogger.api('→ ${options.method} ${options.path}$params');
          handler.next(options);
        },
        onResponse: (response, handler) {
          final ms = DateTime.now().millisecondsSinceEpoch -
              (response.requestOptions.extra['_t'] as int? ?? 0);
          final data = response.data;
          final count = data is List ? ' (${data.length} items)' : '';
          AppLogger.api('← ${response.statusCode}$count  ${response.requestOptions.path}  ${ms}ms');
          handler.next(response);
        },
        onError: (error, handler) {
          final ms = DateTime.now().millisecondsSinceEpoch -
              (error.requestOptions.extra['_t'] as int? ?? 0);
          AppLogger.api(
              '✗ ${error.response?.statusCode ?? "err"}  ${error.requestOptions.path}  ${ms}ms  ${error.message ?? ""}');
          handler.next(error);
        },
      ));
    }
  }

  // ─── Helpers ───────────────────────────────────────────────────────────────

  T _unwrap<T>(Response response, T Function(dynamic data) mapper) {
    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return mapper(response.data);
    }
    throw ApiException(
      message: response.statusMessage ?? 'Unknown error',
      statusCode: response.statusCode,
    );
  }

  Future<T> _get<T>(
    String path,
    T Function(dynamic data) mapper, {
    Map<String, dynamic>? queryParams,
  }) async {
    try {
      final response = await _dio.get(path,
          queryParameters: queryParams);
      return _unwrap(response, mapper);
    } on DioException catch (e) {
      throw ApiException(
        message: e.response?.data?['detail'] as String? ??
            e.message ??
            'Network error',
        statusCode: e.response?.statusCode,
      );
    }
  }

  Future<T> _post<T>(
    String path,
    T Function(dynamic data) mapper, {
    dynamic body,
  }) async {
    try {
      final response = await _dio.post(path, data: body);
      return _unwrap(response, mapper);
    } on DioException catch (e) {
      throw ApiException(
        message: e.response?.data?['detail'] as String? ??
            e.message ??
            'Network error',
        statusCode: e.response?.statusCode,
      );
    }
  }

  Future<void> _delete(String path, {dynamic body}) async {
    try {
      await _dio.delete(path, data: body);
    } on DioException catch (e) {
      throw ApiException(
        message: e.response?.data?['detail'] as String? ??
            e.message ??
            'Network error',
        statusCode: e.response?.statusCode,
      );
    }
  }

  Future<void> _patch(String path, {dynamic body}) async {
    try {
      await _dio.patch(path, data: body);
    } on DioException catch (e) {
      throw ApiException(
        message: e.response?.data?['detail'] as String? ??
            e.message ??
            'Network error',
        statusCode: e.response?.statusCode,
      );
    }
  }

  // ─── Helpers ──────────────────────────────────────────────────────────────

  /// Resolve relative thumbnail URLs (local music artwork) to full URLs.
  Song _songFromJson(Map<String, dynamic> json) {
    final song = Song.fromJson(json);
    if (song.thumbnailUrl.startsWith('/')) {
      return song.copyWith(
        thumbnailUrl: '${_dio.options.baseUrl}${song.thumbnailUrl}',
      );
    }
    return song;
  }

  List<Song> _songsFromJson(dynamic data) =>
      (data as List<dynamic>)
          .map((e) => _songFromJson(e as Map<String, dynamic>))
          .toList();

  // ─── Search & Stream ───────────────────────────────────────────────────────

  Future<List<String>> getSearchSuggestions(String query) async {
    if (query.trim().isEmpty) return [];
    return _get(
      '/api/search/suggestions',
      (data) => (data as List<dynamic>).map((e) => e.toString()).toList(),
      queryParams: {'q': query.trim()},
    );
  }

  Future<List<Song>> searchSongs(
    String query, {
    String source = 'all',
    String? localPath,
    int limit = 20,
    int offset = 0,
  }) async {
    return _get(
      ApiConstants.searchEndpoint,
      _songsFromJson,
      queryParams: {
        'q': query,
        'source': source,
        'limit': limit,
        'offset': offset,
        if (localPath != null && localPath.isNotEmpty) 'local_path': localPath,
      },
    );
  }

  Future<String> getStreamUrl(String externalId, String source,
      {String quality = 'high'}) async {
    return _get(
      ApiConstants.streamEndpoint,
      (data) => data['stream_url'] as String,
      queryParams: {
        'external_id': externalId,
        'source': source,
        'quality': quality,
      },
    );
  }

  Future<LyricsResult?> getLyrics(String title, String artist) async {
    try {
      return await _get(
        ApiConstants.lyricsEndpoint,
        (data) => LyricsResult.fromJson(data as Map<String, dynamic>),
        queryParams: {'title': title, 'artist': artist},
      );
    } on ApiException catch (e) {
      if (e.statusCode == 404) return null;
      rethrow;
    }
  }

  Future<List<Song>> getRadio(String externalId, String source) async {
    return _get(
      ApiConstants.radioEndpoint,
      _songsFromJson,
      queryParams: {'external_id': externalId, 'source': source},
    );
  }

  Future<List<Song>> getRecommendations({
    int limit = 20,
    String? country,
    List<String>? artists,
    int offset = 0,
  }) async {
    return _get(ApiConstants.recommendationsEndpoint, _songsFromJson,
        queryParams: {
          'limit': limit,
          if (offset > 0) 'offset': offset,
          if (country != null) 'country': country,
          if (artists != null && artists.isNotEmpty) 'artists': artists.join(','),
        });
  }

  Future<List<Song>> getTrending({
    int limit = 20,
    int offset = 0,
    String? country,
    List<String>? artists,
  }) async {
    return _get(ApiConstants.trendingEndpoint, _songsFromJson,
        queryParams: {
          'limit': limit,
          if (offset > 0) 'offset': offset,
          if (country != null) 'country': country,
          if (artists != null && artists.isNotEmpty) 'artists': artists.join(','),
        });
  }

  Future<List<Song>> getNewReleases({
    int limit = 20,
    int offset = 0,
    String? country,
    List<String>? artists,
  }) async {
    return _get(ApiConstants.newReleasesEndpoint, _songsFromJson,
        queryParams: {
          'limit': limit,
          if (offset > 0) 'offset': offset,
          if (country != null) 'country': country,
          if (artists != null && artists.isNotEmpty) 'artists': artists.join(','),
        });
  }

  Future<List<({String name, String imageUrl})>> getArtistSuggestions({
    required List<String> genres,
    String? countryCode,
    int limit = 50,
    int offset = 0,
  }) async {
    return _get(
      '/api/artists/suggest',
      (data) => (data as List<dynamic>)
          .map((e) {
            final m = e as Map<String, dynamic>;
            return (
              name: (m['name'] as String?) ?? '',
              imageUrl: (m['image_url'] as String?) ?? '',
            );
          })
          .where((a) => a.name.isNotEmpty)
          .toList(),
      queryParams: {
        'genres': genres.join(','),
        if (countryCode != null && countryCode.isNotEmpty) 'country': countryCode,
        'limit': limit,
        if (offset > 0) 'offset': offset,
      },
    );
  }

  Future<List<Song>> getTopPlayed({int limit = 20, int days = 90}) async {
    return _get(ApiConstants.topPlayedEndpoint, _songsFromJson,
        queryParams: {'limit': limit, 'days': days});
  }

  // ─── Library ───────────────────────────────────────────────────────────────

  Future<void> likeSong(Song song) async {
    await _post(ApiConstants.likedSongsEndpoint, (_) {}, body: song.toJson());
  }

  Future<void> unlikeSong(String externalId) async {
    await _delete('${ApiConstants.likedSongsEndpoint}/$externalId');
  }

  Future<List<Song>> getLikedSongs() async {
    return _get(ApiConstants.likedSongsEndpoint, _songsFromJson);
  }

  Future<List<Playlist>> getPlaylists() async {
    return _get(
      ApiConstants.playlistsEndpoint,
      (data) => (data as List<dynamic>)
          .map((e) => Playlist.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  Future<Playlist> createPlaylist(String name,
      {String? description}) async {
    return _post(
      ApiConstants.playlistsEndpoint,
      (data) => Playlist.fromJson(data as Map<String, dynamic>),
      body: {
        'name': name,
        if (description != null) 'description': description,
      },
    );
  }

  Future<Playlist> getPlaylist(String id) async {
    return _get(
      '${ApiConstants.playlistsEndpoint}/$id',
      (data) => Playlist.fromJson(data as Map<String, dynamic>),
    );
  }

  Future<void> updatePlaylist(
    String id, {
    String? name,
    String? description,
    bool? isPublic,
    bool? isCollaborative,
  }) async {
    await _patch(
      '${ApiConstants.playlistsEndpoint}/$id',
      body: {
        if (name != null) 'name': name,
        if (description != null) 'description': description,
        if (isPublic != null) 'is_public': isPublic,
        if (isCollaborative != null) 'is_collaborative': isCollaborative,
      },
    );
  }

  Future<void> deletePlaylist(String id) async {
    await _delete('${ApiConstants.playlistsEndpoint}/$id');
  }

  Future<void> addSongToPlaylist(String playlistId, Song song) async {
    await _post(
      '${ApiConstants.playlistsEndpoint}/$playlistId/songs',
      (_) {},
      body: song.toJson(),
    );
  }

  Future<void> removeSongFromPlaylist(
      String playlistId, String externalId) async {
    await _delete(
        '${ApiConstants.playlistsEndpoint}/$playlistId/songs/$externalId');
  }

  Future<void> recordHistory(Song song, {int durationPlayed = 0}) async {
    await _post(
      ApiConstants.historyEndpoint,
      (_) {},
      body: {
        ...song.toJson(),
        'duration_played': durationPlayed,
      },
    );
  }

  Future<List<Song>> getHistory({int limit = 50}) async {
    return _get(ApiConstants.historyEndpoint, _songsFromJson,
        queryParams: {'limit': limit});
  }

  // ─── Social ────────────────────────────────────────────────────────────────

  Future<List<UserProfile>> searchUsers(String query) async {
    return _get(
      ApiConstants.socialUsersEndpoint,
      (data) => (data as List<dynamic>)
          .map((e) => UserProfile.fromJson(e as Map<String, dynamic>))
          .toList(),
      queryParams: {'q': query},
    );
  }

  Future<void> followUser(String userId) async {
    await _post(ApiConstants.socialFollowEndpoint, (_) {},
        body: {'user_id': userId});
  }

  Future<void> unfollowUser(String userId) async {
    await _delete('${ApiConstants.socialFollowEndpoint}/$userId');
  }

  Future<List<UserProfile>> getFriends() async {
    return _get(
      ApiConstants.socialFriendsEndpoint,
      (data) => (data as List<dynamic>)
          .map((e) => UserProfile.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  Future<List<NowPlayingActivity>> getSocialFeed() async {
    return _get(
      ApiConstants.socialFeedEndpoint,
      (data) => (data as List<dynamic>)
          .map((e) => NowPlayingActivity.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  Future<void> updateNowPlaying(Song? song) async {
    await _post(
      ApiConstants.socialNowPlayingEndpoint,
      (_) {},
      body: song != null ? song.toJson() : {'song': null},
    );
  }

  // ─── Podcasts ──────────────────────────────────────────────────────────────

  Future<List<Podcast>> searchPodcasts(String query) async {
    return _get(
      ApiConstants.podcastSearchEndpoint,
      (data) => (data as List<dynamic>)
          .map((e) => Podcast.fromJson(e as Map<String, dynamic>))
          .toList(),
      queryParams: {'q': query},
    );
  }

  Future<List<PodcastEpisode>> getPodcastEpisodes(String rssUrl) async {
    return _get(
      ApiConstants.podcastEpisodesEndpoint,
      (data) => (data as List<dynamic>)
          .map((e) => PodcastEpisode.fromJson(e as Map<String, dynamic>))
          .toList(),
      queryParams: {'rss_url': rssUrl},
    );
  }

  Future<void> subscribePodcast(Podcast podcast) async {
    await _post(ApiConstants.podcastSubscribeEndpoint, (_) {},
        body: podcast.toJson());
  }

  Future<void> unsubscribePodcast(String rssUrl) async {
    await _delete(
      ApiConstants.podcastSubscribeEndpoint,
      body: {'rss_url': rssUrl},
    );
  }

  Future<List<Podcast>> getPodcastSubscriptions() async {
    return _get(
      ApiConstants.podcastSubscriptionsEndpoint,
      (data) => (data as List<dynamic>)
          .map((e) => Podcast.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  Future<void> updateEpisodeProgress(
    String episodeGuid,
    String rssUrl,
    int position, {
    bool completed = false,
  }) async {
    await _post(
      ApiConstants.podcastProgressEndpoint,
      (_) {},
      body: {
        'episode_guid': episodeGuid,
        'rss_url': rssUrl,
        'position': position,
        'completed': completed,
      },
    );
  }

  Future<UserPreferences> getPreferences() async {
    return _get(
      '/api/preferences',
      (data) => UserPreferences.fromJson(data as Map<String, dynamic>),
    );
  }

  Future<void> savePreferences(UserPreferences prefs) async {
    await _post('/api/preferences', (_) {}, body: prefs.toJson());
  }

  Future<List<UserProfile>> getFriendSuggestions() async {
    return _get(
      '/api/social/suggestions',
      (data) => (data as List<dynamic>)
          .map((e) => UserProfile.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}