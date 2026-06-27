import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/models/playlist.dart';
import '../../shared/providers/library_provider.dart';
import '../../shared/providers/player_provider.dart';
import '../../core/utils/app_layout.dart';
import '../../shared/widgets/glass_widgets.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../shared/widgets/custom_image.dart';

class LibraryScreen extends ConsumerWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playlists = ref.watch(playlistsProvider);
    final likedSongs = ref.watch(likedSongsProvider);

    return Scaffold(
      backgroundColor: AppColors.kBackground,
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(AppLayout.hPad(context), AppLayout.topPad(context), AppLayout.hPad(context), 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Library',
                      style: AppTextStyles.displayMedium
                          .copyWith(fontSize: 30, letterSpacing: -0.5)),
                  IconButton(
                    onPressed: () => context.push('/playlist/create'),
                    icon: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.kSurface2,
                        border: Border.all(color: AppColors.kDivider),
                      ),
                      child: const Icon(Icons.add_rounded,
                          color: AppColors.kAccent, size: 20),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Quick-access tiles
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(AppLayout.hPad(context), 12, AppLayout.hPad(context), 0),
              child: Column(
                children: [
                  _QuickTile(
                    icon: Icons.favorite_rounded,
                    iconColor: AppColors.kAccent,
                    label: 'Liked Songs',
                    subtitle: likedSongs.when(
                      data: (s) => '${s.length} songs',
                      loading: () => '...',
                      error: (_, __) => '',
                    ),
                    onTap: () => context.push('/library/liked'),
                  ),
                  const SizedBox(height: 2),
                  _QuickTile(
                    icon: Icons.history_rounded,
                    iconColor: const Color(0xFF7B61FF),
                    label: 'Recently Played',
                    subtitle: 'Your listening history',
                    onTap: () => context.push('/library/history'),
                  ),
                  const SizedBox(height: 2),
                  _QuickTile(
                    icon: Icons.podcasts_rounded,
                    iconColor: const Color(0xFFF57C00),
                    label: 'Podcasts',
                    subtitle: 'Your subscriptions',
                    onTap: () => context.push('/podcasts'),
                  ),
                ],
              ),
            ),
          ),
          // Playlists header
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(AppLayout.hPad(context), 28, AppLayout.hPad(context), 4),
              child: Text('Playlists',
                  style: AppTextStyles.titleLarge.copyWith(
                      letterSpacing: -0.3)),
            ),
          ),
          // Playlist list
          playlists.when(
            data: (list) {
              if (list.isEmpty) {
                return SliverToBoxAdapter(
                  child: _EmptyPlaylists(
                      onCreate: () => context.push('/playlist/create')),
                );
              }
              return SliverList.builder(
                itemCount: list.length,
                itemBuilder: (context, i) =>
                    _PlaylistTile(playlist: list[i], ref: ref),
              );
            },
            loading: () => SliverList.builder(
              itemCount: 5,
              itemBuilder: (_, __) => _PlaylistSkeleton(),
            ),
            error: (_, __) => SliverToBoxAdapter(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text('Could not load playlists',
                      style: AppTextStyles.bodyMedium
                          .copyWith(color: AppColors.kTextSecondary)),
                ),
              ),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 120)),
        ],
      ),
    );
  }
}

// ── Quick tile ────────────────────────────────────────────────────────────────

class _QuickTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String subtitle;
  final VoidCallback onTap;
  const _QuickTile(
      {required this.icon,
      required this.iconColor,
      required this.label,
      required this.subtitle,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      borderRadius: BorderRadius.circular(12),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    color: iconColor.withValues(alpha: 0.18),
                  ),
                  child: Icon(icon, color: iconColor, size: 24),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label, style: AppTextStyles.titleSmall),
                      const SizedBox(height: 2),
                      Text(subtitle,
                          style: AppTextStyles.labelSmall
                              .copyWith(color: AppColors.kTextSecondary)),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded,
                    color: AppColors.kTextTertiary, size: 22),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── Playlist tile ─────────────────────────────────────────────────────────────

class _PlaylistTile extends StatelessWidget {
  final Playlist playlist;
  final WidgetRef ref;
  const _PlaylistTile({required this.playlist, required this.ref});

  @override
  Widget build(BuildContext context) {
    final thumb = playlist.thumbnailUrl?.isNotEmpty == true
        ? playlist.thumbnailUrl
        : null;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      leading: Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            color: AppColors.kSurface2),
        clipBehavior: Clip.hardEdge,
        child: thumb != null
            ? CachedNetworkImage(
                imageUrl: thumb,
                fit: BoxFit.cover,
                cacheManager: artworkCacheManager,
                errorWidget: (_, __, ___) => const Icon(
                    Icons.queue_music_rounded,
                    color: AppColors.kTextTertiary))
            : const Icon(Icons.queue_music_rounded,
                color: AppColors.kTextTertiary, size: 26),
      ),
      title: Text(playlist.name,
          style: AppTextStyles.titleSmall,
          maxLines: 1,
          overflow: TextOverflow.ellipsis),
      subtitle: Text(
        '${playlist.songCount} songs',
        style: AppTextStyles.labelSmall
            .copyWith(color: AppColors.kTextSecondary),
      ),
      trailing: IconButton(
        icon: const Icon(Icons.more_vert_rounded,
            color: AppColors.kTextTertiary, size: 20),
        onPressed: () => _showPlaylistMenu(context, playlist, ref),
      ),
      onTap: () => context.push('/playlist/${playlist.id}'),
    );
  }

  void _showPlaylistMenu(
      BuildContext context, Playlist playlist, WidgetRef ref) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => GlassSheet(child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.kDivider,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 16),
            ListTile(
              leading:
                  const Icon(Icons.play_arrow_rounded, color: AppColors.kAccent),
              title: const Text('Play', style: AppTextStyles.titleSmall),
              onTap: () {
                Navigator.pop(context);
                if (playlist.songs.isNotEmpty) {
                  ref.read(audioServiceProvider).playQueue(
                        playlist.songs,
                        startIndex: 0,
                        apiService: ref.read(apiServiceProvider),
                      );
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.shuffle_rounded,
                  color: AppColors.kTextSecondary),
              title: const Text('Shuffle', style: AppTextStyles.titleSmall),
              onTap: () {
                Navigator.pop(context);
                if (playlist.songs.isNotEmpty) {
                  final shuffled = List.of(playlist.songs)..shuffle();
                  ref.read(audioServiceProvider).playQueue(
                        shuffled,
                        startIndex: 0,
                        apiService: ref.read(apiServiceProvider),
                      );
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline_rounded,
                  color: Colors.redAccent),
              title: Text('Delete',
                  style:
                      AppTextStyles.titleSmall.copyWith(color: Colors.redAccent)),
              onTap: () {
                Navigator.pop(context);
                ref.read(apiServiceProvider).deletePlaylist(playlist.id);
                ref.invalidate(playlistsProvider);
              },
            ),
          ],
        ),
      )),
    );
  }
}

// ── Empty state ───────────────────────────────────────────────────────────────

class _EmptyPlaylists extends StatelessWidget {
  final VoidCallback onCreate;
  const _EmptyPlaylists({required this.onCreate});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.library_music_rounded,
              size: 72, color: AppColors.kTextTertiary),
          const SizedBox(height: 20),
          Text('No playlists yet',
              style: AppTextStyles.titleMedium
                  .copyWith(color: AppColors.kTextSecondary)),
          const SizedBox(height: 8),
          Text('Create your first playlist to get started',
              textAlign: TextAlign.center,
              style: AppTextStyles.bodySmall
                  .copyWith(color: AppColors.kTextTertiary)),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: onCreate,
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('New Playlist'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.kAccent,
              foregroundColor: Colors.white,
              padding:
                  const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24)),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Skeleton ──────────────────────────────────────────────────────────────────

class _PlaylistSkeleton extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              color: AppColors.kSurface2,
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                  width: 160,
                  height: 13,
                  decoration: BoxDecoration(
                    color: AppColors.kSurface2,
                    borderRadius: BorderRadius.circular(6),
                  )),
              const SizedBox(height: 6),
              Container(
                  width: 90,
                  height: 11,
                  decoration: BoxDecoration(
                    color: AppColors.kSurface2,
                    borderRadius: BorderRadius.circular(6),
                  )),
            ],
          ),
        ],
      ),
    );
  }
}
