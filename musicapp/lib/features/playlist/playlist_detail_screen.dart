import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/models/playlist.dart';
import '../../shared/models/song.dart';
import '../../shared/providers/library_provider.dart';
import '../../shared/providers/player_provider.dart';
import '../../core/utils/app_layout.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../shared/widgets/custom_image.dart';

final _playlistDetailProvider =
    FutureProvider.autoDispose.family<Playlist, String>((ref, id) async {
  final api = ref.watch(apiServiceProvider);
  return api.getPlaylist(id);
});

class PlaylistDetailScreen extends ConsumerWidget {
  final String playlistId;
  const PlaylistDetailScreen({super.key, required this.playlistId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playlistAsync = ref.watch(_playlistDetailProvider(playlistId));

    return Scaffold(
      backgroundColor: AppColors.kBackground,
      body: playlistAsync.when(
        loading: () => const Center(
            child: CircularProgressIndicator(color: AppColors.kAccent)),
        error: (e, _) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline_rounded,
                  size: 64, color: AppColors.kTextTertiary),
              const SizedBox(height: 16),
              Text('Could not load playlist',
                  style: AppTextStyles.titleMedium
                      .copyWith(color: AppColors.kTextSecondary)),
              const SizedBox(height: 24),
              TextButton(
                onPressed: () =>
                    ref.invalidate(_playlistDetailProvider(playlistId)),
                child: Text('Retry',
                    style: AppTextStyles.labelLarge
                        .copyWith(color: AppColors.kAccent)),
              ),
            ],
          ),
        ),
        data: (playlist) => CustomScrollView(
          slivers: [
            _PlaylistHeader(playlist: playlist),
            _PlaylistActions(playlist: playlist),
            if (playlist.songs.isEmpty)
              SliverFillRemaining(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.library_add_rounded,
                          size: 64, color: AppColors.kTextTertiary),
                      const SizedBox(height: 16),
                      Text('No songs in this playlist',
                          style: AppTextStyles.titleMedium
                              .copyWith(color: AppColors.kTextSecondary)),
                    ],
                  ),
                ),
              )
            else
              SliverList.builder(
                itemCount: playlist.songs.length,
                itemBuilder: (context, i) => _PlaylistSongTile(
                  song: playlist.songs[i],
                  index: i,
                  allSongs: playlist.songs,
                ),
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 100)),
          ],
        ),
      ),
    );
  }
}

class _PlaylistHeader extends StatelessWidget {
  final Playlist playlist;
  const _PlaylistHeader({required this.playlist});

  @override
  Widget build(BuildContext context) {
    final thumb = playlist.thumbnailUrl?.isNotEmpty == true
        ? playlist.thumbnailUrl
        : null;
    return SliverAppBar(
      expandedHeight: 280,
      pinned: true,
      backgroundColor: AppColors.kBackground,
      surfaceTintColor: Colors.transparent,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
        onPressed: () => Navigator.of(context).pop(),
      ),
      actions: [
        IconButton(
          icon: const Icon(Icons.more_vert_rounded),
          onPressed: () {},
        ),
      ],
      flexibleSpace: FlexibleSpaceBar(
        titlePadding: const EdgeInsets.fromLTRB(20, 0, 20, 54),
        title: Text(playlist.name, style: AppTextStyles.titleLarge),
        background: Stack(
          fit: StackFit.expand,
          children: [
            thumb != null
                ? CachedNetworkImage(
                    imageUrl: thumb,
                    fit: BoxFit.cover,
                    cacheManager: artworkCacheManager,
                    errorWidget: (_, __, ___) => _artworkPlaceholder())
                : _artworkPlaceholder(),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Color(0xCC000000),
                    AppColors.kBackground,
                  ],
                  stops: [0.3, 0.7, 1.0],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _artworkPlaceholder() => Container(
        color: const Color(0xFF1C1C2E),
        child: const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.queue_music_rounded,
                size: 80, color: AppColors.kTextTertiary),
          ],
        ),
      );
}

class _PlaylistActions extends ConsumerWidget {
  final Playlist playlist;
  const _PlaylistActions({required this.playlist});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: EdgeInsets.fromLTRB(AppLayout.hPad(context), 12, AppLayout.hPad(context), 20),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${playlist.songCount} songs',
                      style: AppTextStyles.bodySmall
                          .copyWith(color: AppColors.kTextSecondary)),
                  if (playlist.description?.isNotEmpty == true)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(playlist.description!,
                          style: AppTextStyles.bodySmall
                              .copyWith(color: AppColors.kTextTertiary),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            // Shuffle button
            OutlinedButton.icon(
              onPressed: () {
                if (playlist.songs.isNotEmpty) {
                  final shuffled = List.of(playlist.songs)..shuffle();
                  ref.read(audioServiceProvider).playQueue(
                        shuffled,
                        startIndex: 0,
                        apiService: ref.read(apiServiceProvider),
                      );
                }
              },
              icon: const Icon(Icons.shuffle_rounded, size: 16),
              label: const Text('Shuffle'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.kTextPrimary,
                side: const BorderSide(color: AppColors.kDivider),
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20)),
              ),
            ),
            const SizedBox(width: 10),
            // Play button
            FilledButton.icon(
              onPressed: () {
                if (playlist.songs.isNotEmpty) {
                  ref.read(audioServiceProvider).playQueue(
                        playlist.songs,
                        startIndex: 0,
                        apiService: ref.read(apiServiceProvider),
                      );
                }
              },
              icon: const Icon(Icons.play_arrow_rounded, size: 20),
              label: const Text('Play'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.kAccent,
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlaylistSongTile extends ConsumerWidget {
  final Song song;
  final int index;
  final List<Song> allSongs;
  const _PlaylistSongTile(
      {required this.song, required this.index, required this.allSongs});

  String _fmtDur(int s) {
    final m = s ~/ 60;
    final sec = s % 60;
    return '$m:${sec.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final thumb =
        song.thumbnailUrl.isNotEmpty ? song.thumbnailUrl : null;
    return ListTile(
      contentPadding: EdgeInsets.symmetric(horizontal: AppLayout.hPad(context), vertical: 2),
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
                    Icons.music_note_rounded,
                    color: AppColors.kTextTertiary))
            : const Icon(Icons.music_note_rounded,
                color: AppColors.kTextTertiary, size: 26),
      ),
      title: Text(song.title,
          style: AppTextStyles.titleSmall,
          maxLines: 1,
          overflow: TextOverflow.ellipsis),
      subtitle: Row(
        children: [
          Expanded(
            child: Text(song.artist,
                style: AppTextStyles.labelSmall
                    .copyWith(color: AppColors.kTextSecondary),
                maxLines: 1,
                overflow: TextOverflow.ellipsis),
          ),
          Text(_fmtDur(song.duration),
              style: AppTextStyles.labelSmall
                  .copyWith(color: AppColors.kTextTertiary)),
        ],
      ),
      trailing: const Icon(Icons.more_vert_rounded,
          color: AppColors.kTextTertiary, size: 20),
      onTap: () {
        ref.read(audioServiceProvider).playQueue(
              allSongs,
              startIndex: index,
              apiService: ref.read(apiServiceProvider),
            );
      },
    );
  }
}
