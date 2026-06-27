import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/song.dart';
import '../services/api_service.dart';
import '../services/debug_logger.dart';
import '../widgets/custom_image.dart';
import 'library_provider.dart';
import 'settings_provider.dart';

// ── Shared helpers ────────────────────────────────────────────────────────────

/// Score songs by artist affinity and heard-history, then sort descending.
List<Song> rerankBySignals(
  List<Song> songs, {
  required List<String> likedArtists,
  required Set<String> heardIds,
}) {
  if (likedArtists.isEmpty && heardIds.isEmpty) return songs;
  final artistSet = likedArtists.map((a) => a.toLowerCase()).toSet();
  final scored = songs.map((s) {
    double sc = 1.0;
    final al = s.artist.toLowerCase();
    // Boost songs from artists the user has liked/listened to
    if (artistSet.any((a) => al.contains(a) || a.contains(al))) sc += 2.0;
    // Small penalty for already-heard tracks so fresh picks surface higher
    if (heardIds.contains(s.externalId)) sc -= 0.4;
    return (s, sc);
  }).toList()
    ..sort((a, b) => b.$2.compareTo(a.$2));
  return scored.map((e) => e.$1).toList();
}

/// Fire-and-forget thumbnail prewarming into the shared artwork cache.
void prewarmThumbnails(List<Song> songs) {
  for (final s in songs) {
    if (s.thumbnailUrl.isNotEmpty) {
      artworkCacheManager.getSingleFile(s.thumbnailUrl).ignore();
    }
  }
}

// ── State ─────────────────────────────────────────────────────────────────────

class PaginatedSongs {
  final List<Song> songs;
  final bool isLoading;
  final bool isFetchingMore;
  final bool hasMore;
  final String? error;

  const PaginatedSongs({
    this.songs = const [],
    this.isLoading = false,
    this.isFetchingMore = false,
    this.hasMore = true,
    this.error,
  });

  PaginatedSongs copyWith({
    List<Song>? songs,
    bool? isLoading,
    bool? isFetchingMore,
    bool? hasMore,
    String? error,
  }) =>
      PaginatedSongs(
        songs: songs ?? this.songs,
        isLoading: isLoading ?? this.isLoading,
        isFetchingMore: isFetchingMore ?? this.isFetchingMore,
        hasMore: hasMore ?? this.hasMore,
        error: error,
      );
}

// ── Search Results ────────────────────────────────────────────────────────────

class SearchResultsNotifier extends StateNotifier<PaginatedSongs> {
  final ApiService _api;
  final Ref _ref;
  // Larger initial page keeps results going longer before needing a fetch.
  static const _pageSize = 30;
  String _currentQuery = '';
  List<Song>? _prefetchBuffer;
  bool _isPrefetching = false;

  SearchResultsNotifier(this._api, this._ref) : super(const PaginatedSongs());

  Future<void> search(String query) async {
    final q = query.trim();
    if (q.isEmpty) {
      state = const PaginatedSongs();
      _currentQuery = '';
      _prefetchBuffer = null;
      _isPrefetching = false;
      return;
    }
    if (q == _currentQuery && state.songs.isNotEmpty && !state.isLoading) return;
    _currentQuery = q;
    _prefetchBuffer = null;
    _isPrefetching = false;
    state = const PaginatedSongs(isLoading: true);
    AppLogger.search('query: "$q"  limit=$_pageSize');
    try {
      final localPath = _ref.read(settingsProvider).localMusicPath;
      final songs = await _api.searchSongs(
        q,
        limit: _pageSize,
        offset: 0,
        localPath: localPath.isNotEmpty ? localPath : null,
      );
      final bySource = <String, int>{};
      for (final s in songs) {
        bySource[s.source] = (bySource[s.source] ?? 0) + 1;
      }
      final srcStr = bySource.entries.map((e) => '${e.key}:${e.value}').join(' ');
      AppLogger.search('results: ${songs.length}  [$srcStr]  hasMore=${songs.length >= _pageSize}');
      state = PaginatedSongs(songs: songs, hasMore: songs.length >= _pageSize);
      prewarmThumbnails(songs);
      if (state.hasMore) _schedulePrefetch();
    } catch (e) {
      AppLogger.error('SRCH', 'search failed for "$q"', e);
      state = PaginatedSongs(error: e.toString());
    }
  }

  Future<void> fetchMore() async {
    if (state.isFetchingMore || !state.hasMore || _currentQuery.isEmpty) return;

    if (_prefetchBuffer != null) {
      final buffered = _prefetchBuffer!;
      _prefetchBuffer = null;
      _isPrefetching = false;
      final existingIds = state.songs.map((s) => s.externalId).toSet();
      final fresh =
          buffered.where((s) => !existingIds.contains(s.externalId)).toList();
      prewarmThumbnails(fresh);
      state = state.copyWith(
        songs: [...state.songs, ...fresh],
        hasMore: buffered.length >= _pageSize,
      );
      if (state.hasMore) _schedulePrefetch();
      return;
    }

    state = state.copyWith(isFetchingMore: true);
    final offset = state.songs.length;
    AppLogger.search('fetchMore offset=$offset  query="$_currentQuery"');
    try {
      final localPath = _ref.read(settingsProvider).localMusicPath;
      final songs = await _api.searchSongs(
        _currentQuery,
        limit: _pageSize,
        offset: offset,
        localPath: localPath.isNotEmpty ? localPath : null,
      );
      final existingIds = state.songs.map((s) => s.externalId).toSet();
      final fresh =
          songs.where((s) => !existingIds.contains(s.externalId)).toList();
      prewarmThumbnails(fresh);
      AppLogger.search('fetchMore +${fresh.length} fresh  total=${offset + fresh.length}  hasMore=${songs.length >= _pageSize}');
      state = state.copyWith(
        songs: [...state.songs, ...fresh],
        isFetchingMore: false,
        hasMore: songs.length >= _pageSize,
      );
      if (state.hasMore) _schedulePrefetch();
    } catch (e) {
      AppLogger.error('SRCH', 'fetchMore failed', e);
      state = state.copyWith(isFetchingMore: false);
    }
  }

  void _schedulePrefetch() {
    if (_isPrefetching || !state.hasMore || _currentQuery.isEmpty) return;
    _isPrefetching = true;
    final q = _currentQuery;
    final offset = state.songs.length;
    final localPath = _ref.read(settingsProvider).localMusicPath;
    _api
        .searchSongs(q,
            limit: _pageSize,
            offset: offset,
            localPath: localPath.isNotEmpty ? localPath : null)
        .then(
          (songs) {
            if (mounted && _currentQuery == q && offset == state.songs.length) {
              _prefetchBuffer = songs;
              prewarmThumbnails(songs);
            }
            _isPrefetching = false;
          },
          onError: (_) => _isPrefetching = false,
        );
  }
}

final searchResultsProvider =
    StateNotifierProvider.autoDispose<SearchResultsNotifier, PaginatedSongs>(
  (ref) => SearchResultsNotifier(ref.watch(apiServiceProvider), ref),
);

// ── Home Feed — 2-phase: 20 songs shown immediately, 100 fetched in background ─

class HomeFeedNotifier extends StateNotifier<PaginatedSongs> {
  final ApiService _api;
  final String? _country;
  final List<String> _artists;
  final Set<String> _heardIds;
  static const _initialBatch = 20;
  static const _bulkBatch = 100;
  bool _bulkStarted = false;

  HomeFeedNotifier(
    this._api, {
    String? country,
    List<String>? artists,
    Set<String>? heardIds,
  })  : _country = country,
        _artists = artists ?? const [],
        _heardIds = heardIds ?? const {},
        super(const PaginatedSongs()) {
    _fetchInitial();
  }

  Future<void> _fetchInitial() async {
    _bulkStarted = false;
    state = const PaginatedSongs(isLoading: true);
    AppLogger.feed('home initial  country=${_country ?? "global"}  artists=${_artists.length}  limit=$_initialBatch');
    try {
      // Phase 1: small batch — user sees content immediately.
      final initial = await _api.getRecommendations(
        limit: _initialBatch,
        country: _country,
        artists: _artists,
      );
      if (!mounted) return;
      AppLogger.feed('home initial done  count=${initial.length}');
      state = PaginatedSongs(songs: initial, hasMore: true);
      prewarmThumbnails(initial);
      // Phase 2: large batch in background — merges silently when ready.
      _fetchBulk(initial);
    } catch (e) {
      AppLogger.error('FEED', 'home initial failed', e);
      if (mounted) state = PaginatedSongs(error: e.toString());
    }
  }

  void _fetchBulk(List<Song> initial) {
    if (_bulkStarted) return;
    _bulkStarted = true;
    AppLogger.feed('home bulk start  offset=${initial.length}  limit=$_bulkBatch');
    _api
        .getRecommendations(
          limit: _bulkBatch,
          country: _country,
          artists: _artists,
          offset: initial.length,
        )
        .then((bulk) {
      if (!mounted) return;
      final existingIds = initial.map((s) => s.externalId).toSet();
      final fresh =
          bulk.where((s) => !existingIds.contains(s.externalId)).toList();
      final merged = rerankBySignals(
        [...initial, ...fresh],
        likedArtists: _artists,
        heardIds: _heardIds,
      );
      AppLogger.feed('home bulk done  fresh=${fresh.length}  total=${merged.length}');
      state = PaginatedSongs(songs: merged, hasMore: true);
      prewarmThumbnails(fresh);
    }, onError: (e) {
      AppLogger.error('FEED', 'home bulk failed', e);
      _bulkStarted = false;
    });
  }

  // Called by scroll listener — triggers bulk first, then paginates infinitely.
  Future<void> fetchMore() async {
    if (state.isLoading || state.isFetchingMore) return;

    if (!_bulkStarted && state.songs.isNotEmpty) {
      _fetchBulk(state.songs);
      return;
    }

    if (!state.hasMore) return;
    state = state.copyWith(isFetchingMore: true);
    final offset = state.songs.length;
    AppLogger.feed('home fetchMore offset=$offset');
    try {
      final more = await _api.getRecommendations(
        limit: 20,
        country: _country,
        artists: _artists,
        offset: offset,
      );
      final existingIds = state.songs.map((s) => s.externalId).toSet();
      final fresh = more.where((s) => !existingIds.contains(s.externalId)).toList();
      prewarmThumbnails(fresh);
      AppLogger.feed('home fetchMore +${fresh.length}  total=${offset + fresh.length}  hasMore=${fresh.isNotEmpty}');
      state = state.copyWith(
        songs: [...state.songs, ...fresh],
        isFetchingMore: false,
        hasMore: fresh.isNotEmpty,
      );
    } catch (e) {
      AppLogger.error('FEED', 'home fetchMore failed', e);
      state = state.copyWith(isFetchingMore: false);
    }
  }

  Future<void> refresh() => _fetchInitial();
}

final homeFeedProvider =
    StateNotifierProvider<HomeFeedNotifier, PaginatedSongs>(
  (ref) {
    // read (not watch) async providers — avoids rebuild storm on AsyncValue loading→data transitions
    final liked = ref.read(likedSongsProvider).valueOrNull ?? const [];
    final history = ref.read(historyProvider).valueOrNull ?? const [];
    final combined = [...liked, ...history];
    return HomeFeedNotifier(
      ref.watch(apiServiceProvider),
      country: ref.watch(userCountryProvider),
      artists: extractTopArtists(combined),
      heardIds: history.map((s) => s.externalId).toSet(),
    );
  },
);
