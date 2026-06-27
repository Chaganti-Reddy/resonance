import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/app_layout.dart';
import '../../shared/models/song.dart';
import '../../shared/models/playlist.dart';
import '../../shared/models/user_profile.dart';
import '../../shared/providers/ambient_color_provider.dart';
import '../../shared/providers/auth_provider.dart';
import '../../shared/providers/library_provider.dart';
import '../../shared/providers/paginated_feed.dart';
import '../../shared/providers/player_provider.dart';
import '../../shared/widgets/custom_image.dart';
import '../../shared/widgets/glass_widgets.dart';
import '../../shared/widgets/horiz_arrow_scroll.dart';
import '../../../shared/widgets/scroll_loading_footer.dart';

// ── Genre data ────────────────────────────────────────────────────────────────

class _Genre {
  final String name;
  final String query;
  final Color color;
  final String imageUrl;
  const _Genre(this.name, this.query, this.color, this.imageUrl);
}

const _genres = [
  _Genre('Pop', 'pop music hits', Color(0xFFE91E63),
      'https://images.unsplash.com/photo-1493225457124-a3eb161ffa5f?w=400&h=400&fit=crop&auto=format&q=75'),
  _Genre('Hip-Hop', 'hip hop rap hits', Color(0xFF9C27B0),
      'https://images.unsplash.com/photo-1505740420928-5e560c06d30e?w=400&h=400&fit=crop&auto=format&q=75'),
  _Genre('Rock', 'rock classic hits', Color(0xFFF44336),
      'https://images.unsplash.com/photo-1510915361894-db8b60106cb1?w=400&h=400&fit=crop&auto=format&q=75'),
  _Genre('Electronic', 'electronic edm music', Color(0xFF2196F3),
      'https://images.unsplash.com/photo-1470225620780-dba8ba36b745?w=400&h=400&fit=crop&auto=format&q=75'),
  _Genre('Jazz', 'jazz music smooth', Color(0xFFFF9800),
      'https://images.unsplash.com/photo-1415201364774-f6f0bb35f28f?w=400&h=400&fit=crop&auto=format&q=75'),
  _Genre('R&B', 'rnb soul music', Color(0xFF4CAF50),
      'https://images.unsplash.com/photo-1516280440614-37939bbacd81?w=400&h=400&fit=crop&auto=format&q=75'),
  _Genre('Indie', 'indie alternative music', Color(0xFF00BCD4),
      'https://images.unsplash.com/photo-1614680376573-df3480f0c6ff?w=400&h=400&fit=crop&auto=format&q=75'),
  _Genre('Classical', 'classical orchestra music', Color(0xFF795548),
      'https://images.unsplash.com/photo-1520523839897-bd0b52f945a0?w=400&h=400&fit=crop&auto=format&q=75'),
];

// ── Screen ────────────────────────────────────────────────────────────────────

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  late final ScrollController _discoverScrollCtrl;

  @override
  void initState() {
    super.initState();
    _discoverScrollCtrl = ScrollController()..addListener(_onDiscoverScroll);
  }

  @override
  void dispose() {
    _discoverScrollCtrl.removeListener(_onDiscoverScroll);
    _discoverScrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _onRefresh() async {
    // Invalidate data providers so they re-fetch with fresh signals
    ref.invalidate(likedSongsProvider);
    ref.invalidate(historyProvider);
    ref.invalidate(topPlayedProvider);
    ref.invalidate(socialFeedProvider);
    ref.invalidate(trendingProvider);
    ref.invalidate(newReleasesProvider);
    ref.invalidate(recommendationsProvider);
    ref.invalidate(forYouFeedProvider);
    ref.invalidate(playlistsProvider);
    // HomeFeedNotifier re-creates via provider (watches liked/history/country),
    // so calling refresh() on the old notifier is enough to reset the feed.
    ref.read(homeFeedProvider.notifier).refresh();
    await Future.delayed(const Duration(milliseconds: 600));
  }

  void _onDiscoverScroll() {
    final max = _discoverScrollCtrl.position.maxScrollExtent;
    if (max <= 0) return;
    if (_discoverScrollCtrl.position.pixels >= max * 0.65) {
      ref.read(homeFeedProvider.notifier).fetchMore();
    }
  }

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final displayName = user?.userMetadata?['display_name'] as String? ??
        user?.email?.split('@').first ??
        'Listener';
    final homeFeed = ref.watch(homeFeedProvider);
    final likedSongs = ref.watch(likedSongsProvider);
    final playlists = ref.watch(playlistsProvider);
    final history = ref.watch(historyProvider);
    final topPlayed = ref.watch(topPlayedProvider);
    final trending = ref.watch(trendingProvider);
    final newReleases = ref.watch(newReleasesProvider);
    final socialFeed = ref.watch(socialFeedProvider);

    // Determine if user has any content yet
    final hasHistory = history.valueOrNull?.isNotEmpty == true;
    final hasLiked = likedSongs.valueOrNull?.isNotEmpty == true;
    final hasTopPlayed = topPlayed.valueOrNull?.isNotEmpty == true;
    final hasFriendActivity = socialFeed.valueOrNull
            ?.any((a) => a.song != null) ==
        true;

    return Scaffold(
      backgroundColor: AppColors.kBackground,
      body: RefreshIndicator(
        color: AppColors.kAccent,
        backgroundColor: AppColors.kSurface,
        onRefresh: _onRefresh,
        child: CustomScrollView(
          slivers: [
            _buildAppBar(displayName),

            // Now Playing ambient hero — only when a song is playing
            SliverToBoxAdapter(child: _NowPlayingHero(onTap: () => context.push('/player'))),

            // "Discover for You" — always shown, cold-start handled by backend
            SliverToBoxAdapter(child: _buildDiscover(homeFeed)),
            const SliverToBoxAdapter(child: SizedBox(height: 36)),

            // Friends are listening — only when social feed has active songs
            if (hasFriendActivity) ...[
              SliverToBoxAdapter(child: _buildFriendsListening(socialFeed)),
              const SliverToBoxAdapter(child: SizedBox(height: 36)),
            ],

            // Genre browsing — always visible
            SliverToBoxAdapter(child: _buildGenreStations()),
            const SliverToBoxAdapter(child: SizedBox(height: 36)),

            // Recently played — only when non-empty
            if (hasHistory) ...[
              SliverToBoxAdapter(child: _buildRecentlyPlayed(history)),
              const SliverToBoxAdapter(child: SizedBox(height: 36)),
            ],

            // Top Hits — personal chart, only when user has play history
            if (hasTopPlayed) ...[
              SliverToBoxAdapter(child: _buildTopHits(topPlayed)),
              const SliverToBoxAdapter(child: SizedBox(height: 36)),
            ],

            // Made for you (liked songs) — only when non-empty
            if (hasLiked) ...[
              SliverToBoxAdapter(child: _buildMadeForYou(likedSongs)),
              const SliverToBoxAdapter(child: SizedBox(height: 36)),
            ],

            // Trending Now — always visible
            SliverToBoxAdapter(child: _buildTrending(trending)),
            const SliverToBoxAdapter(child: SizedBox(height: 36)),

            // New Releases — always visible
            SliverToBoxAdapter(child: _buildNewReleases(newReleases)),
            const SliverToBoxAdapter(child: SizedBox(height: 36)),

            // Playlists — always shown with CTA for new users
            SliverToBoxAdapter(child: _buildPlaylists(playlists)),

            const SliverToBoxAdapter(child: SizedBox(height: 120)),
          ],
        ),
      ),
    );
  }

  // ── App Bar ─────────────────────────────────────────────────────────────────

  Widget _buildAppBar(String name) {
    final hp = AppLayout.hPad(context);
    final tp = AppLayout.topPad(context);
    return SliverToBoxAdapter(
      child: Padding(
        padding: EdgeInsets.fromLTRB(hp, tp, hp, 24),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _greeting(),
                  style: AppTextStyles.bodySmall.copyWith(
                      color: AppColors.kTextSecondary),
                ),
                const SizedBox(height: 2),
                Text(
                  name,
                  style: AppTextStyles.displayMedium.copyWith(
                    fontSize: 26,
                    letterSpacing: -0.5,
                  ),
                ),
              ],
            ),
            Row(
              children: [
                if (AppLayout.isDesktop(context))
                  GestureDetector(
                    onTap: _onRefresh,
                    child: Container(
                      width: 40,
                      height: 40,
                      margin: const EdgeInsets.only(right: 10),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.kSurface2,
                        border: Border.all(color: AppColors.kDivider, width: 1),
                      ),
                      child: const Icon(Icons.refresh_rounded,
                          color: AppColors.kTextSecondary, size: 22),
                    ),
                  ),
                GestureDetector(
                  onTap: () => context.push('/settings'),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.kSurface2,
                      border: Border.all(color: AppColors.kDivider, width: 1),
                    ),
                    child: const Icon(Icons.person_rounded,
                        color: AppColors.kTextSecondary, size: 22),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ── Discover ─────────────────────────────────────────────────────────────────

  Widget _buildDiscover(PaginatedSongs feed) {
    final hp = AppLayout.hPad(context);
    final cw = AppLayout.cardWidth(context);
    final songs = feed.songs;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(
          title: 'Discover for you',
          onSeeAll: () => context.go('/search'),
          hPad: hp,
        ),
        const SizedBox(height: 14),
        HorizArrowScroll(
          height: cw + 50,
          controller: _discoverScrollCtrl,
          builder: (ctrl) {
            if (feed.isLoading && songs.isEmpty) {
              return _HorizontalSkeleton(height: cw, count: 6);
            }
            if (songs.isEmpty) {
              return _buildDiscoverFallback(hp, cw);
            }
            return ListView.builder(
              controller: ctrl,
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.symmetric(horizontal: hp),
              itemCount: songs.length + (feed.isFetchingMore ? 1 : 0),
              itemBuilder: (context, i) {
                if (i == songs.length) {
                  return ScrollLoadingFooter(
                    isFetchingMore: feed.isFetchingMore,
                    hasMore: feed.hasMore,
                  );
                }
                final song = songs[i];
                return Padding(
                  padding: EdgeInsets.only(right: i < songs.length - 1 ? 14 : 0),
                  child: _LargeSongCard(
                    song: song,
                    width: cw,
                    onTap: () {
                      ref.read(audioServiceProvider).playQueue(
                            songs,
                            startIndex: i,
                            apiService: ref.read(apiServiceProvider),
                          );
                    },
                  ),
                );
              },
            );
          },
        ),
      ],
    );
  }

  Widget _buildDiscoverFallback(double hp, double cw) {
    return ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: EdgeInsets.symmetric(horizontal: hp),
      itemCount: _genres.length,
      separatorBuilder: (_, __) => const SizedBox(width: 14),
      itemBuilder: (context, i) =>
          _DiscoverGenreCard(genre: _genres[i], size: cw),
    );
  }

  // ── Genre Stations ───────────────────────────────────────────────────────────

  Widget _buildGenreStations() {
    final hp = AppLayout.hPad(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(hp, 0, 16, 0),
          child: const Text('Browse by genre',
              style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                  letterSpacing: -0.3)),
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 78,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: hp),
            itemCount: _genres.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (context, i) =>
                _GenrePill(genre: _genres[i]),
          ),
        ),
      ],
    );
  }

  // ── Recently Played ──────────────────────────────────────────────────────────

  Widget _buildRecentlyPlayed(AsyncValue<List<Song>> history) {
    final hp = AppLayout.hPad(context);
    final cw = AppLayout.cardWidth(context) - 20;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(
          title: 'Recently played',
          onSeeAll: () => context.go('/library/history'),
          hPad: hp,
        ),
        const SizedBox(height: 14),
        HorizArrowScroll(
          height: cw + 30,
          builder: (ctrl) => history.when(
            data: (songs) {
              if (songs.isEmpty) return const SizedBox.shrink();
              return ListView.separated(
                controller: ctrl,
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.symmetric(horizontal: hp),
                itemCount: songs.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (context, i) {
                  final song = songs[i];
                  return GestureDetector(
                    onTap: () {
                      ref.read(audioServiceProvider).playQueue(
                            songs,
                            startIndex: i,
                            apiService: ref.read(apiServiceProvider),
                          );
                    },
                    child: _AlbumCard(song: song, size: cw),
                  );
                },
              );
            },
            loading: () => _HorizontalSkeleton(height: cw, count: 6),
            error: (_, __) => const SizedBox.shrink(),
          ),
        ),
      ],
    );
  }

  // ── Made for You ─────────────────────────────────────────────────────────────

  Widget _buildMadeForYou(AsyncValue<List<Song>> liked) {
    final hp = AppLayout.hPad(context);
    final cw = AppLayout.cardWidth(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(
          title: 'Made for you',
          onSeeAll: () => context.go('/library/liked'),
          hPad: hp,
        ),
        const SizedBox(height: 14),
        HorizArrowScroll(
          height: cw + 50,
          builder: (ctrl) => liked.when(
            data: (songs) {
              if (songs.isEmpty) return const SizedBox.shrink();
              final shuffled = List<Song>.from(songs)..shuffle();
              return ListView.separated(
                controller: ctrl,
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.symmetric(horizontal: hp),
                itemCount: shuffled.length,
                separatorBuilder: (_, __) => const SizedBox(width: 14),
                itemBuilder: (context, i) {
                  final song = shuffled[i];
                  return _LargeSongCard(
                    song: song,
                    width: cw,
                    onTap: () {
                      ref.read(audioServiceProvider).playQueue(
                            shuffled,
                            startIndex: i,
                            apiService: ref.read(apiServiceProvider),
                          );
                    },
                  );
                },
              );
            },
            loading: () => _HorizontalSkeleton(height: cw, count: 6),
            error: (_, __) => const SizedBox.shrink(),
          ),
        ),
      ],
    );
  }

  // ── Top Hits ─────────────────────────────────────────────────────────────────

  Widget _buildTopHits(AsyncValue<List<Song>> topPlayed) {
    final hp = AppLayout.hPad(context);
    final cw = AppLayout.cardWidth(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(
          title: 'Your Top Hits',
          onSeeAll: () => context.go('/library/history'),
          hPad: hp,
        ),
        const SizedBox(height: 14),
        HorizArrowScroll(
          height: cw + 50,
          builder: (ctrl) => topPlayed.when(
            data: (songs) => ListView.builder(
              controller: ctrl,
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.symmetric(horizontal: hp),
              itemCount: songs.length,
              itemBuilder: (context, i) {
                final song = songs[i];
                return Padding(
                  padding: EdgeInsets.only(right: i < songs.length - 1 ? 14 : 0),
                  child: _RankedSongCard(
                    rank: i + 1,
                    song: song,
                    width: cw,
                    onTap: () {
                      ref.read(audioServiceProvider).playQueue(
                            songs,
                            startIndex: i,
                            apiService: ref.read(apiServiceProvider),
                          );
                    },
                  ),
                );
              },
            ),
            loading: () => _HorizontalSkeleton(height: cw, count: 6),
            error: (_, __) => const SizedBox.shrink(),
          ),
        ),
      ],
    );
  }

  // ── Trending Now ─────────────────────────────────────────────────────────────

  Widget _buildTrending(AsyncValue<List<Song>> trending) {
    final hp = AppLayout.hPad(context);
    final cw = AppLayout.cardWidth(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(
          title: 'Trending Now',
          onSeeAll: () => context.go('/search?q=trending'),
          hPad: hp,
        ),
        const SizedBox(height: 14),
        HorizArrowScroll(
          height: cw + 50,
          builder: (ctrl) => trending.when(
            data: (songs) {
              if (songs.isEmpty) return const SizedBox.shrink();
              return ListView.separated(
                controller: ctrl,
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.symmetric(horizontal: hp),
                itemCount: songs.length,
                separatorBuilder: (_, __) => const SizedBox(width: 14),
                itemBuilder: (context, i) {
                  final song = songs[i];
                  return _LargeSongCard(
                    song: song,
                    width: cw,
                    onTap: () {
                      ref.read(audioServiceProvider).playQueue(
                            songs,
                            startIndex: i,
                            apiService: ref.read(apiServiceProvider),
                          );
                    },
                  );
                },
              );
            },
            loading: () => _HorizontalSkeleton(height: cw, count: 6),
            error: (_, __) => const SizedBox.shrink(),
          ),
        ),
      ],
    );
  }

  // ── New Releases ─────────────────────────────────────────────────────────────

  Widget _buildNewReleases(AsyncValue<List<Song>> releases) {
    final hp = AppLayout.hPad(context);
    final cw = AppLayout.cardWidth(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(
          title: 'New Releases',
          onSeeAll: () => context.go('/search?q=new+releases'),
          hPad: hp,
        ),
        const SizedBox(height: 14),
        HorizArrowScroll(
          height: cw + 50,
          builder: (ctrl) => releases.when(
            data: (songs) {
              if (songs.isEmpty) return const SizedBox.shrink();
              return ListView.separated(
                controller: ctrl,
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.symmetric(horizontal: hp),
                itemCount: songs.length,
                separatorBuilder: (_, __) => const SizedBox(width: 14),
                itemBuilder: (context, i) {
                  final song = songs[i];
                  return _LargeSongCard(
                    song: song,
                    width: cw,
                    onTap: () {
                      ref.read(audioServiceProvider).playQueue(
                            songs,
                            startIndex: i,
                            apiService: ref.read(apiServiceProvider),
                          );
                    },
                  );
                },
              );
            },
            loading: () => _HorizontalSkeleton(height: cw, count: 6),
            error: (_, __) => const SizedBox.shrink(),
          ),
        ),
      ],
    );
  }

  // ── Your Playlists ───────────────────────────────────────────────────────────

  Widget _buildPlaylists(AsyncValue<List<Playlist>> playlists) {
    final hp = AppLayout.hPad(context);
    final cols = AppLayout.playlistCols(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(hp, 0, 16, 0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Your playlists',
                  style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      letterSpacing: -0.3)),
              Row(
                children: [
                  GestureDetector(
                    onTap: () => context.push('/library'),
                    child: Text('See all',
                        style: AppTextStyles.bodySmall.copyWith(
                            color: AppColors.kAccent,
                            fontWeight: FontWeight.w500)),
                  ),
                  const SizedBox(width: 14),
                  GestureDetector(
                    onTap: () => _showCreatePlaylistDialog(context),
                    child: const Icon(Icons.add_circle_outline_rounded,
                        color: AppColors.kAccent, size: 22),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        playlists.when(
          data: (list) {
            if (list.isEmpty) {
              return Padding(
                padding: EdgeInsets.fromLTRB(hp, 8, hp, 0),
                child: GestureDetector(
                  onTap: () => _showCreatePlaylistDialog(context),
                  child: GlassCard(
                    borderRadius: BorderRadius.circular(14),
                    borderColor: AppColors.kAccent.withValues(alpha: 0.3),
                    child: Container(
                    height: 72,
                    decoration: const BoxDecoration(
                      borderRadius: BorderRadius.all(Radius.circular(14)),
                      color: Colors.transparent,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.add_circle_rounded,
                            color: AppColors.kAccent, size: 24),
                        const SizedBox(width: 10),
                        Text('Create your first playlist',
                            style: AppTextStyles.bodyMedium.copyWith(
                                color: AppColors.kAccent,
                                fontWeight: FontWeight.w600)),
                      ],
                    ),
                    ),
                  ),
                ),
              );
            }
            final showCount = (cols * 2).clamp(4, 12);
            return Padding(
              padding: EdgeInsets.symmetric(horizontal: hp),
              child: GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: cols,
                  childAspectRatio: 1.0,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                ),
                itemCount: list.take(showCount).length,
                itemBuilder: (context, i) {
                  final p = list[i];
                  return GestureDetector(
                    onTap: () => context.push('/playlist/${p.id}'),
                    child: _PlaylistGridCard(playlist: p),
                  );
                },
              ),
            );
          },
          loading: () => _GridSkeleton(hp: hp, cols: cols),
          error: (_, __) => const SizedBox.shrink(),
        ),
      ],
    );
  }

  // ── Friends are listening ────────────────────────────────────────────────────

  Widget _buildFriendsListening(AsyncValue<List<NowPlayingActivity>> feed) {
    final hp = AppLayout.hPad(context);
    final cw = AppLayout.cardWidth(context) - 10;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(title: 'Friends are listening', hPad: hp),
        const SizedBox(height: 14),
        HorizArrowScroll(
          height: cw + 62,
          builder: (ctrl) => feed.when(
            data: (activities) {
              final active =
                  activities.where((a) => a.song != null).toList();
              if (active.isEmpty) return const SizedBox.shrink();
              return ListView.separated(
                controller: ctrl,
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.symmetric(horizontal: hp),
                itemCount: active.length,
                separatorBuilder: (_, __) => const SizedBox(width: 14),
                itemBuilder: (context, i) {
                  final activity = active[i];
                  final song = activity.song!;
                  return GestureDetector(
                    onTap: () {
                      final songs =
                          active.map((a) => a.song!).toList();
                      ref.read(audioServiceProvider).playQueue(
                            songs,
                            startIndex: i,
                            apiService: ref.read(apiServiceProvider),
                          );
                    },
                    child: _FriendSongCard(
                        activity: activity, song: song, size: cw),
                  );
                },
              );
            },
            loading: () => _HorizontalSkeleton(height: cw, count: 4),
            error: (_, __) => const SizedBox.shrink(),
          ),
        ),
      ],
    );
  }

  void _showCreatePlaylistDialog(BuildContext context) {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.kSurface,
        title: const Text('New playlist',
            style: AppTextStyles.titleMedium),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          style: AppTextStyles.bodyMedium,
          decoration: InputDecoration(
            hintText: 'Playlist name',
            hintStyle: AppTextStyles.bodyMedium
                .copyWith(color: AppColors.kTextTertiary),
            filled: true,
            fillColor: AppColors.kSurface2,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel',
                style: TextStyle(color: AppColors.kTextSecondary)),
          ),
          TextButton(
            onPressed: () async {
              final name = ctrl.text.trim();
              if (name.isEmpty) return;
              Navigator.pop(ctx);
              try {
                await ref.read(apiServiceProvider).createPlaylist(name);
                ref.invalidate(playlistsProvider);
              } catch (_) {}
            },
            child: const Text('Create',
                style: TextStyle(color: AppColors.kAccent,
                    fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}

// ── Now Playing Hero ─────────────────────────────────────────────────────────

class _NowPlayingHero extends ConsumerWidget {
  final VoidCallback onTap;
  const _NowPlayingHero({required this.onTap});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final song = ref.watch(currentSongProvider).valueOrNull;
    if (song == null) return const SizedBox.shrink();

    final hp = AppLayout.hPad(context);
    final ambientColor = ref
        .watch(albumAmbientColorProvider(song.thumbnailUrl))
        .valueOrNull ??
        const Color(0xFF1A0A2E);

    return Padding(
      padding: EdgeInsets.fromLTRB(hp, 0, hp, 24),
      child: GestureDetector(
        onTap: onTap,
        child: TweenAnimationBuilder<Color?>(
          tween: ColorTween(end: ambientColor),
          duration: const Duration(milliseconds: 700),
          builder: (_, color, __) {
            final c = color ?? const Color(0xFF1A0A2E);
            return Container(
              height: 72,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [
                    c.withValues(alpha: 0.9),
                    Color.lerp(c, Colors.black, 0.4)!
                        .withValues(alpha: 0.85),
                  ],
                ),
                boxShadow: [
                  BoxShadow(
                    color: c.withValues(alpha: 0.5),
                    blurRadius: 20,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                children: [
                  const SizedBox(width: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: CachedNetworkImage(
                      imageUrl: song.thumbnailUrl,
                      width: 48,
                      height: 48,
                      fit: BoxFit.cover,
                      cacheManager: artworkCacheManager,
                      errorWidget: (_, __, ___) => Container(
                        width: 48,
                        height: 48,
                        color: AppColors.kSurface3,
                        child: const Icon(Icons.music_note_rounded,
                            color: AppColors.kTextTertiary, size: 22),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          song.title,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          song.artist,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.white.withValues(alpha: 0.7),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  _AnimatedBars(),
                  const SizedBox(width: 14),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _AnimatedBars extends StatefulWidget {
  @override
  State<_AnimatedBars> createState() => _AnimatedBarsState();
}

class _AnimatedBarsState extends State<_AnimatedBars>
    with TickerProviderStateMixin {
  late final List<AnimationController> _ctrls;
  late final List<Animation<double>> _anims;

  @override
  void initState() {
    super.initState();
    final delays = [0, 150, 80, 220];
    _ctrls = List.generate(
      4,
      (i) => AnimationController(
        vsync: this,
        duration: Duration(milliseconds: 380 + i * 60),
      )..repeat(reverse: true, period: Duration(milliseconds: 500 + delays[i])),
    );
    _anims = _ctrls
        .map((c) => Tween<double>(begin: 4.0, end: 22.0)
            .animate(CurvedAnimation(parent: c, curve: Curves.easeInOut)))
        .toList();
  }

  @override
  void dispose() {
    for (final c in _ctrls) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 22,
      height: 24,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: List.generate(
          4,
          (i) => AnimatedBuilder(
            animation: _anims[i],
            builder: (_, __) => Container(
              width: 3,
              height: _anims[i].value,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Genre Pill (horizontal scroll) ───────────────────────────────────────────

class _GenrePill extends ConsumerWidget {
  final _Genre genre;
  const _GenrePill({required this.genre});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dynamicThumb = ref.watch(genreThumbnailProvider(genre.query));
    final imageUrl = dynamicThumb
            .whenData((u) => u.isNotEmpty ? u : genre.imageUrl)
            .valueOrNull ??
        genre.imageUrl;

    return GestureDetector(
      onTap: () =>
          context.push('/search?q=${Uri.encodeComponent(genre.query)}'),
      child: Container(
        width: 140,
        height: 78,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: genre.color.withValues(alpha: 0.38),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Stack(
            fit: StackFit.expand,
            children: [
              CachedNetworkImage(
                imageUrl: imageUrl,
                fit: BoxFit.cover,
                cacheManager: artworkCacheManager,
                errorWidget: (_, __, ___) => Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [genre.color, genre.color.withValues(alpha: 0.5)],
                    ),
                  ),
                ),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [
                      genre.color.withValues(alpha: 0.70),
                      Colors.black.withValues(alpha: 0.35),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    genre.name,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DiscoverGenreCard extends ConsumerWidget {
  final _Genre genre;
  final double size;
  const _DiscoverGenreCard({required this.genre, this.size = 150});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dynamicThumb = ref.watch(genreThumbnailProvider(genre.query));
    final imageUrl = dynamicThumb.whenData((u) => u.isNotEmpty ? u : genre.imageUrl).valueOrNull ?? genre.imageUrl;

    return GestureDetector(
      onTap: () => context.push('/search?q=${Uri.encodeComponent(genre.query)}'),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: genre.color.withValues(alpha: 0.5),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Stack(
            fit: StackFit.expand,
            children: [
              CachedNetworkImage(
                imageUrl: imageUrl,
                fit: BoxFit.cover,
                cacheManager: artworkCacheManager,
                errorWidget: (_, __, ___) => Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [genre.color, genre.color.withValues(alpha: 0.5)],
                    ),
                  ),
                ),
              ),
              // Gradient overlay
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.08),
                      Colors.black.withValues(alpha: 0.65),
                    ],
                  ),
                ),
              ),
              // Genre color tint strip + glass name
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: ClipRect(
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                    child: Container(
                      decoration: BoxDecoration(
                        color: genre.color.withValues(alpha: 0.22),
                        border: Border(
                          top: BorderSide(
                              color: Colors.white.withValues(alpha: 0.15),
                              width: 0.5),
                        ),
                      ),
                      padding: const EdgeInsets.symmetric(
                          vertical: 10, horizontal: 10),
                      child: Text(
                        genre.name,
                        style: AppTextStyles.titleMedium.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Section Header ─────────────────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  final String title;
  final VoidCallback? onSeeAll;
  final double hPad;
  const _SectionHeader({required this.title, this.onSeeAll, this.hPad = 20});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(hPad, 0, 16, 0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(title,
              style: AppTextStyles.titleLarge.copyWith(letterSpacing: -0.3)),
          if (onSeeAll != null)
            GestureDetector(
              onTap: onSeeAll,
              child: Text('See all',
                  style: AppTextStyles.bodySmall.copyWith(
                      color: AppColors.kAccent,
                      fontWeight: FontWeight.w500)),
            ),
        ],
      ),
    );
  }
}

// ── Card Widgets ──────────────────────────────────────────────────────────────

class _AlbumCard extends StatelessWidget {
  final Song song;
  final double size;
  const _AlbumCard({required this.song, this.size = 130});

  @override
  Widget build(BuildContext context) {
    final thumb =
        song.thumbnailUrl.isNotEmpty ? song.thumbnailUrl : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: AppColors.kSurface2,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.3),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          clipBehavior: Clip.hardEdge,
          child: thumb != null
              ? CachedNetworkImage(
                  imageUrl: thumb,
                  fit: BoxFit.cover,
                  cacheManager: artworkCacheManager,
                  errorWidget: (_, __, ___) => const Icon(
                      Icons.music_note_rounded,
                      color: AppColors.kTextTertiary,
                      size: 40))
              : const Icon(Icons.music_note_rounded,
                  color: AppColors.kTextTertiary, size: 40),
        ),
        const SizedBox(height: 6),
        SizedBox(
          width: size,
          child: Text(song.title,
              style: AppTextStyles.bodySmall.copyWith(
                  fontWeight: FontWeight.w500),
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
        ),
        SizedBox(
          width: size,
          child: Text(song.artist,
              style: AppTextStyles.labelSmall.copyWith(
                  color: AppColors.kTextSecondary),
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
        ),
      ],
    );
  }
}

class _LargeSongCard extends StatelessWidget {
  final Song song;
  final VoidCallback onTap;
  final double width;
  const _LargeSongCard({required this.song, required this.onTap, this.width = 150});

  @override
  Widget build(BuildContext context) {
    final thumb =
        song.thumbnailUrl.isNotEmpty ? song.thumbnailUrl : null;
    return GestureDetector(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: width,
            height: width,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              color: AppColors.kSurface2,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.35),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            clipBehavior: Clip.hardEdge,
            child: thumb != null
                ? CachedNetworkImage(
                    imageUrl: thumb,
                    fit: BoxFit.cover,
                    cacheManager: artworkCacheManager,
                    errorWidget: (_, __, ___) => const Icon(
                        Icons.music_note_rounded,
                        color: AppColors.kTextTertiary))
                : const Icon(Icons.music_note_rounded,
                    color: AppColors.kTextTertiary, size: 48),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: width,
            child: Text(song.title,
                style: AppTextStyles.bodySmall.copyWith(
                    fontWeight: FontWeight.w600),
                maxLines: 1,
                overflow: TextOverflow.ellipsis),
          ),
          SizedBox(
            width: width,
            child: Text(song.artist,
                style: AppTextStyles.labelSmall.copyWith(
                    color: AppColors.kTextSecondary),
                maxLines: 1,
                overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
    );
  }
}

class _RankedSongCard extends StatelessWidget {
  final int rank;
  final Song song;
  final VoidCallback onTap;
  final double width;
  const _RankedSongCard({
    required this.rank,
    required this.song,
    required this.onTap,
    this.width = 150,
  });

  @override
  Widget build(BuildContext context) {
    final thumb = song.thumbnailUrl.isNotEmpty ? song.thumbnailUrl : null;
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: width,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                Container(
                  width: width,
                  height: width,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    color: AppColors.kSurface2,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.35),
                        blurRadius: 14,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  clipBehavior: Clip.hardEdge,
                  child: thumb != null
                      ? CachedNetworkImage(
                          imageUrl: thumb,
                          fit: BoxFit.cover,
                          cacheManager: artworkCacheManager,
                          errorWidget: (_, __, ___) => const Icon(
                              Icons.music_note_rounded,
                              color: AppColors.kTextTertiary))
                      : const Icon(Icons.music_note_rounded,
                          color: AppColors.kTextTertiary, size: 48),
                ),
                // Rank badge
                Positioned(
                  top: 8,
                  left: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(6),
                      color: Colors.black.withValues(alpha: 0.65),
                    ),
                    child: Text(
                      '#$rank',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: width,
              child: Text(song.title,
                  style: AppTextStyles.bodySmall
                      .copyWith(fontWeight: FontWeight.w600),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis),
            ),
            SizedBox(
              width: width,
              child: Text(song.artist,
                  style: AppTextStyles.labelSmall
                      .copyWith(color: AppColors.kTextSecondary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlaylistGridCard extends StatelessWidget {
  final Playlist playlist;
  const _PlaylistGridCard({required this.playlist});

  @override
  Widget build(BuildContext context) {
    final thumb =
        playlist.thumbnailUrl?.isNotEmpty == true
            ? playlist.thumbnailUrl
            : null;
    return GlassCard(
      borderRadius: BorderRadius.circular(14),
      child: Container(
      decoration: const BoxDecoration(
        borderRadius: BorderRadius.all(Radius.circular(14)),
        color: Colors.transparent,
      ),
      clipBehavior: Clip.hardEdge,
      child: Stack(
        fit: StackFit.expand,
        children: [
          thumb != null
              ? CachedNetworkImage(
                  imageUrl: thumb,
                  fit: BoxFit.cover,
                  cacheManager: artworkCacheManager,
                  errorWidget: (_, __, ___) => _placeholder())
              : _placeholder(),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.transparent,
                  Colors.black.withValues(alpha: 0.7),
                ],
                stops: const [0.5, 1.0],
              ),
            ),
          ),
          Positioned(
            left: 10,
            right: 10,
            bottom: 10,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(playlist.name,
                    style: AppTextStyles.bodySmall.copyWith(
                        fontWeight: FontWeight.w600),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis),
                Text('${playlist.songCount} songs',
                    style: AppTextStyles.labelSmall.copyWith(
                        color: const Color(0xCCFFFFFF))),
              ],
            ),
          ),
        ],
      ),
      ),
    );
  }

  Widget _placeholder() => Container(
        color: AppColors.kSurface2,
        child: const Center(
            child: Icon(Icons.queue_music_rounded,
                color: AppColors.kTextTertiary, size: 36)),
      );
}

// ── Friend Song Card ──────────────────────────────────────────────────────────

class _FriendSongCard extends StatelessWidget {
  final NowPlayingActivity activity;
  final Song song;
  final double size;
  const _FriendSongCard(
      {required this.activity, required this.song, this.size = 130});

  @override
  Widget build(BuildContext context) {
    final friendName = activity.user.effectiveName;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Stack(
          children: [
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                color: AppColors.kSurface2,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.32),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              clipBehavior: Clip.hardEdge,
              child: CustomImage(
                  url: song.thumbnailUrl.isNotEmpty
                      ? song.thumbnailUrl
                      : null,
                  width: size,
                  height: size),
            ),
            // Playing indicator pulse ring + friend avatar
            Positioned(
              bottom: 8,
              right: 8,
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                      color: AppColors.kBackground, width: 2.5),
                ),
                child: CircleAvatar(
                  radius: 13,
                  backgroundColor: AppColors.kAccent,
                  backgroundImage: activity.user.avatarUrl != null
                      ? NetworkImage(activity.user.avatarUrl!)
                      : null,
                  child: activity.user.avatarUrl == null
                      ? Text(
                          friendName.isNotEmpty
                              ? friendName[0].toUpperCase()
                              : '?',
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700),
                        )
                      : null,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: size,
          child: Text(song.title,
              style:
                  AppTextStyles.bodySmall.copyWith(fontWeight: FontWeight.w500),
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
        ),
        SizedBox(
          width: size,
          child: Text(friendName,
              style: AppTextStyles.labelSmall
                  .copyWith(color: AppColors.kAccent),
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
        ),
      ],
    );
  }
}

// ── Skeleton Loaders ──────────────────────────────────────────────────────────

class _SkeletonBox extends StatefulWidget {
  final double width;
  final double height;
  final double radius;
  const _SkeletonBox(
      {required this.width, required this.height, this.radius = 8});

  @override
  State<_SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<_SkeletonBox>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1200))
      ..repeat(reverse: true);
    _anim = Tween<double>(begin: 0.4, end: 0.85)
        .animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      builder: (_, __) => Opacity(
        opacity: _anim.value,
        child: Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: AppColors.kSurface2,
            borderRadius: BorderRadius.circular(widget.radius),
          ),
        ),
      ),
    );
  }
}

class _HorizontalSkeleton extends StatelessWidget {
  final double height;
  final int count;
  const _HorizontalSkeleton({required this.height, this.count = 5});

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      itemCount: count,
      separatorBuilder: (_, __) => const SizedBox(width: 12),
      itemBuilder: (_, __) =>
          _SkeletonBox(width: height, height: height, radius: 12),
    );
  }
}

class _GridSkeleton extends StatelessWidget {
  final double hp;
  final int cols;
  const _GridSkeleton({this.hp = 20, this.cols = 2});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: hp),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: cols,
          childAspectRatio: 1.0,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
        ),
        itemCount: cols * 2,
        itemBuilder: (_, __) => const _SkeletonBox(
            width: double.infinity, height: double.infinity, radius: 14),
      ),
    );
  }
}
