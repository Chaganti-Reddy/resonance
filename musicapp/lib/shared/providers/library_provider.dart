import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/song.dart';
import '../models/playlist.dart';
import '../models/user_profile.dart';
import '../models/user_preferences.dart';
import '../services/api_service.dart';
import '../services/debug_logger.dart';
import '../widgets/custom_image.dart';
import '../../core/constants/api_constants.dart';
import 'settings_provider.dart';

final apiServiceProvider = Provider<ApiService>((ref) {
  final backendUrl = ref.watch(settingsProvider.select((s) => s.backendUrl));
  return ApiService(baseUrl: backendUrl.isEmpty ? ApiConstants.baseUrl : backendUrl);
});

// ── User Country ───────────────────────────────────────────────────────────────

class _CountryNotifier extends StateNotifier<String?> {
  static const _key = 'user_country';

  _CountryNotifier() : super(null) {
    _load();
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    if (mounted) state = p.getString(_key);
  }

  Future<void> set(String? country) async {
    state = country;
    final p = await SharedPreferences.getInstance();
    if (country == null) {
      await p.remove(_key);
    } else {
      await p.setString(_key, country);
    }
  }
}

final userCountryProvider =
    StateNotifierProvider<_CountryNotifier, String?>((ref) => _CountryNotifier());

// ── Local thumbnail helper (avoids circular import with paginated_feed.dart) ───

void _prewarmThumbnails(List<Song> songs) {
  for (final s in songs) {
    if (s.thumbnailUrl.isNotEmpty) {
      artworkCacheManager.getSingleFile(s.thumbnailUrl).ignore();
    }
  }
}

// ── Recommendation signal helpers ──────────────────────────────────────────────

/// Extract top artists from a song list, ranked by frequency.
List<String> extractTopArtists(List<Song> songs, {int max = 8}) {
  final counts = <String, int>{};
  for (final s in songs) {
    if (s.artist.trim().isEmpty) continue;
    counts[s.artist] = (counts[s.artist] ?? 0) + 1;
  }
  final sorted = counts.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  return sorted.take(max).map((e) => e.key).toList();
}

// ── Core library providers ─────────────────────────────────────────────────────

final likedSongsProvider = FutureProvider<List<Song>>((ref) async {
  final api = ref.watch(apiServiceProvider);
  return api.getLikedSongs();
});

final playlistsProvider = FutureProvider<List<Playlist>>((ref) async {
  final api = ref.watch(apiServiceProvider);
  return api.getPlaylists();
});

final historyProvider = FutureProvider<List<Song>>((ref) async {
  final api = ref.watch(apiServiceProvider);
  return api.getHistory(limit: 100);
});

final playlistDetailProvider =
    FutureProvider.family<Playlist, String>((ref, id) async {
  final api = ref.watch(apiServiceProvider);
  return api.getPlaylist(id);
});

final recommendationsProvider = FutureProvider<List<Song>>((ref) async {
  final api = ref.watch(apiServiceProvider);
  final country = ref.watch(userCountryProvider);
  final liked = ref.watch(likedSongsProvider).valueOrNull ?? const [];
  final history = ref.watch(historyProvider).valueOrNull ?? const [];
  final artists = extractTopArtists([...liked, ...history]);
  try {
    return await api.getRecommendations(limit: 50, country: country, artists: artists);
  } catch (_) {
    return [];
  }
});

final topPlayedProvider = FutureProvider<List<Song>>((ref) async {
  final api = ref.watch(apiServiceProvider);
  try {
    return await api.getTopPlayed();
  } catch (_) {
    return [];
  }
});

// ── 2-phase trending notifier ──────────────────────────────────────────────────
// Shows 20 songs immediately, fetches 80 more in background, reranks by signals.

class _TrendingNotifier extends StateNotifier<AsyncValue<List<Song>>> {
  final ApiService _api;
  final String? _country;
  final List<String> _artists;
  final Set<String> _heardIds;
  static const _initial = 20;
  static const _bulk = 80;
  bool _bulkStarted = false;

  _TrendingNotifier(this._api, this._country, this._artists, this._heardIds)
      : super(const AsyncValue.loading()) {
    _start();
  }

  Future<void> _start() async {
    _bulkStarted = false;
    state = const AsyncValue.loading();
    AppLogger.feed('trending initial  country=${_country ?? "global"}  artists=${_artists.length}  limit=$_initial');
    try {
      final first = await _api.getTrending(
          limit: _initial, country: _country, artists: _artists);
      if (!mounted) return;
      AppLogger.feed('trending initial done  count=${first.length}');
      state = AsyncValue.data(first);
      _prewarmThumbnails(first);
      _fetchBulk(first);
    } catch (e, st) {
      AppLogger.error('FEED', 'trending initial failed', e);
      if (mounted) state = AsyncValue.error(e, st);
    }
  }

  void _fetchBulk(List<Song> initial) {
    if (_bulkStarted) return;
    _bulkStarted = true;
    AppLogger.feed('trending bulk start  offset=${initial.length}  limit=$_bulk');
    _api
        .getTrending(
            limit: _bulk,
            offset: _initial,
            country: _country,
            artists: _artists)
        .then((bulk) {
      if (!mounted) return;
      final ids = initial.map((s) => s.externalId).toSet();
      final fresh = bulk.where((s) => !ids.contains(s.externalId)).toList();
      final merged = _rerank([...initial, ...fresh]);
      AppLogger.feed('trending bulk done  fresh=${fresh.length}  total=${merged.length}');
      state = AsyncValue.data(merged);
      _prewarmThumbnails(fresh);
    }, onError: (e) {
      AppLogger.error('FEED', 'trending bulk failed', e);
      _bulkStarted = false;
    });
  }

  List<Song> _rerank(List<Song> songs) {
    if (_artists.isEmpty && _heardIds.isEmpty) return songs;
    final artistSet = _artists.map((a) => a.toLowerCase()).toSet();
    final scored = songs.map((s) {
      double sc = 1.0;
      final al = s.artist.toLowerCase();
      if (artistSet.any((a) => al.contains(a) || a.contains(al))) sc += 2.0;
      if (_heardIds.contains(s.externalId)) sc -= 0.4;
      return (s, sc);
    }).toList()
      ..sort((a, b) => b.$2.compareTo(a.$2));
    return scored.map((e) => e.$1).toList();
  }

  Future<void> refresh() => _start();
}

final trendingProvider =
    StateNotifierProvider<_TrendingNotifier, AsyncValue<List<Song>>>((ref) {
  final api = ref.watch(apiServiceProvider);
  final country = ref.watch(userCountryProvider);
  // read (not watch) async providers — avoids rebuild storm on loading→data transitions
  final liked = ref.read(likedSongsProvider).valueOrNull ?? const [];
  final history = ref.read(historyProvider).valueOrNull ?? const [];
  final artists = extractTopArtists([...liked, ...history]);
  final heardIds = history.map((s) => s.externalId).toSet();
  return _TrendingNotifier(api, country, artists, heardIds);
});

// ── 2-phase new releases notifier ─────────────────────────────────────────────

class _NewReleasesNotifier extends StateNotifier<AsyncValue<List<Song>>> {
  final ApiService _api;
  final String? _country;
  final List<String> _artists;
  final Set<String> _heardIds;
  static const _initial = 20;
  static const _bulk = 80;
  bool _bulkStarted = false;

  _NewReleasesNotifier(this._api, this._country, this._artists, this._heardIds)
      : super(const AsyncValue.loading()) {
    _start();
  }

  Future<void> _start() async {
    _bulkStarted = false;
    state = const AsyncValue.loading();
    AppLogger.feed('new-releases initial  country=${_country ?? "global"}  artists=${_artists.length}  limit=$_initial');
    try {
      final first = await _api.getNewReleases(
          limit: _initial, country: _country, artists: _artists);
      if (!mounted) return;
      AppLogger.feed('new-releases initial done  count=${first.length}');
      state = AsyncValue.data(first);
      _prewarmThumbnails(first);
      _fetchBulk(first);
    } catch (e, st) {
      AppLogger.error('FEED', 'new-releases initial failed', e);
      if (mounted) state = AsyncValue.error(e, st);
    }
  }

  void _fetchBulk(List<Song> initial) {
    if (_bulkStarted) return;
    _bulkStarted = true;
    AppLogger.feed('new-releases bulk start  offset=${initial.length}  limit=$_bulk');
    _api
        .getNewReleases(
            limit: _bulk,
            offset: _initial,
            country: _country,
            artists: _artists)
        .then((bulk) {
      if (!mounted) return;
      final ids = initial.map((s) => s.externalId).toSet();
      final fresh = bulk.where((s) => !ids.contains(s.externalId)).toList();
      final merged = _rerank([...initial, ...fresh]);
      AppLogger.feed('new-releases bulk done  fresh=${fresh.length}  total=${merged.length}');
      state = AsyncValue.data(merged);
      _prewarmThumbnails(fresh);
    }, onError: (e) {
      AppLogger.error('FEED', 'new-releases bulk failed', e);
      _bulkStarted = false;
    });
  }

  List<Song> _rerank(List<Song> songs) {
    if (_artists.isEmpty && _heardIds.isEmpty) return songs;
    final artistSet = _artists.map((a) => a.toLowerCase()).toSet();
    final scored = songs.map((s) {
      double sc = 1.0;
      final al = s.artist.toLowerCase();
      if (artistSet.any((a) => al.contains(a) || a.contains(al))) sc += 2.0;
      if (_heardIds.contains(s.externalId)) sc -= 0.4;
      return (s, sc);
    }).toList()
      ..sort((a, b) => b.$2.compareTo(a.$2));
    return scored.map((e) => e.$1).toList();
  }

  Future<void> refresh() => _start();
}

final newReleasesProvider =
    StateNotifierProvider<_NewReleasesNotifier, AsyncValue<List<Song>>>((ref) {
  final api = ref.watch(apiServiceProvider);
  final country = ref.watch(userCountryProvider);
  // read (not watch) async providers — avoids rebuild storm on loading→data transitions
  final liked = ref.read(likedSongsProvider).valueOrNull ?? const [];
  final history = ref.read(historyProvider).valueOrNull ?? const [];
  final artists = extractTopArtists([...liked, ...history]);
  final heardIds = history.map((s) => s.externalId).toSet();
  return _NewReleasesNotifier(api, country, artists, heardIds);
});

// ── Personalized genre thumbnail ──────────────────────────────────────────────

final genreThumbnailProvider =
    FutureProvider.family<String, String>((ref, query) async {
  final keywords =
      query.toLowerCase().split(' ').where((k) => k.length > 3).toList();

  if (keywords.isNotEmpty) {
    final liked = ref.read(likedSongsProvider).valueOrNull ?? [];
    for (final song in liked) {
      final hit = keywords.any((k) =>
          song.title.toLowerCase().contains(k) ||
          song.artist.toLowerCase().contains(k) ||
          (song.album?.toLowerCase().contains(k) ?? false));
      if (hit && song.thumbnailUrl.isNotEmpty) return song.thumbnailUrl;
    }
  }

  return '';
});

// ── Misc providers ─────────────────────────────────────────────────────────────

final preferencesProvider = FutureProvider<UserPreferences>((ref) async {
  final api = ref.watch(apiServiceProvider);
  try {
    return await api.getPreferences();
  } catch (_) {
    return const UserPreferences();
  }
});

final friendSuggestionsProvider = FutureProvider<List<UserProfile>>((ref) async {
  final api = ref.watch(apiServiceProvider);
  try {
    return await api.getFriendSuggestions();
  } catch (_) {
    return [];
  }
});

final socialFeedProvider = FutureProvider<List<NowPlayingActivity>>((ref) async {
  final api = ref.watch(apiServiceProvider);
  try {
    return await api.getSocialFeed();
  } catch (_) {
    return [];
  }
});

/// Combined "For You" feed — synchronous computed provider.
/// Rebuilds automatically when any signal source updates (recs, trending, etc.).
/// Scoring: recs(3.0) + friends(2.0) + topPlayed(1.5) + trending(1.0)
///          with −0.5 recency penalty for already-heard songs.
final forYouFeedProvider = Provider<List<Song>>((ref) {
  final recs = ref.watch(recommendationsProvider).valueOrNull ?? const [];
  final trend = ref.watch(trendingProvider).valueOrNull ?? const [];
  final friends = ref
          .watch(socialFeedProvider)
          .valueOrNull
          ?.where((a) => a.song != null)
          .map((a) => a.song!)
          .toList() ??
      const [];
  final topPlayed = ref.watch(topPlayedProvider).valueOrNull ?? const [];
  final heardIds = topPlayed.map((s) => s.externalId).toSet();

  final scored = <String, (Song, double)>{};

  void score(Song s, double pts) {
    final e = scored[s.externalId];
    scored[s.externalId] = (s, (e?.$2 ?? 0.0) + pts);
  }

  for (final s in recs)      { score(s, 3.0); }
  for (final s in friends)   { score(s, 2.0); }
  for (final s in topPlayed) { score(s, 1.5); }
  for (final s in trend)     { score(s, 1.0); }

  for (final id in heardIds) {
    final e = scored[id];
    if (e != null) scored[id] = (e.$1, e.$2 - 0.5);
  }

  return (scored.values.toList()..sort((a, b) => b.$2.compareTo(a.$2)))
      .map((e) => e.$1)
      .take(30)
      .toList();
});

/// Radio queue seeded from a specific track.
final radioProvider =
    FutureProvider.family<List<Song>, (String, String)>((ref, key) async {
  final api = ref.watch(apiServiceProvider);
  final (externalId, source) = key;
  try {
    return await api.getRadio(externalId, source);
  } catch (_) {
    return [];
  }
});

extension LibraryProviderRef on Ref {
  void invalidateLikedSongs() => invalidate(likedSongsProvider);
  void invalidatePlaylists() => invalidate(playlistsProvider);
  void invalidateHistory() => invalidate(historyProvider);
  void invalidatePlaylistDetail(String id) =>
      invalidate(playlistDetailProvider(id));
}
