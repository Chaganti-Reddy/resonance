import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/models/song.dart';
import '../../shared/providers/library_provider.dart';
import '../../shared/providers/player_provider.dart';
import '../../core/utils/app_layout.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../shared/widgets/custom_image.dart';

final _albumSongsProvider =
    FutureProvider.autoDispose.family<List<Song>, String>((ref, albumName) async {
  final api = ref.watch(apiServiceProvider);
  return api.searchSongs(albumName, source: 'all');
});

class AlbumScreen extends ConsumerWidget {
  final String albumName;
  final String? artistName;
  const AlbumScreen({super.key, required this.albumName, this.artistName});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final songsAsync = ref.watch(_albumSongsProvider(albumName));

    return Scaffold(
      backgroundColor: AppColors.kBackground,
      body: songsAsync.when(
        loading: () => const Center(
            child: CircularProgressIndicator(color: AppColors.kAccent)),
        error: (_, __) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.album_rounded,
                  size: 64, color: AppColors.kTextTertiary),
              const SizedBox(height: 16),
              Text('Could not load album',
                  style: AppTextStyles.titleMedium
                      .copyWith(color: AppColors.kTextSecondary)),
            ],
          ),
        ),
        data: (songs) => CustomScrollView(
          slivers: [
            _AlbumHeader(
                albumName: albumName,
                artistName: artistName,
                songs: songs),
            _AlbumActions(songs: songs),
            SliverList.builder(
              itemCount: songs.length,
              itemBuilder: (context, i) =>
                  _AlbumTrackTile(song: songs[i], index: i, allSongs: songs),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 100)),
          ],
        ),
      ),
    );
  }
}

class _AlbumHeader extends StatelessWidget {
  final String albumName;
  final String? artistName;
  final List<Song> songs;
  const _AlbumHeader(
      {required this.albumName,
      required this.artistName,
      required this.songs});

  @override
  Widget build(BuildContext context) {
    // Use first song thumbnail as album art
    final thumb = songs.isNotEmpty && songs.first.thumbnailUrl.isNotEmpty
        ? songs.first.thumbnailUrl
        : null;

    return SliverAppBar(
      expandedHeight: 320,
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
        background: Stack(
          fit: StackFit.expand,
          children: [
            // Blurred background
            thumb != null
                ? CachedNetworkImage(
                    imageUrl: thumb,
                    fit: BoxFit.cover,
                    cacheManager: artworkCacheManager,
                    errorWidget: (_, __, ___) => _colorBg())
                : _colorBg(),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Color(0xAA000000),
                    AppColors.kBackground,
                  ],
                  stops: [0.2, 0.65, 1.0],
                ),
              ),
            ),
            // Album art + info centered
            Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                // Square art
                Container(
                  width: 140,
                  height: 140,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    color: AppColors.kSurface2,
                    boxShadow: [
                      BoxShadow(
                          color: Colors.black.withValues(alpha: 0.4),
                          blurRadius: 24,
                          offset: const Offset(0, 8)),
                    ],
                  ),
                  clipBehavior: Clip.hardEdge,
                  child: thumb != null
                      ? CachedNetworkImage(
                          imageUrl: thumb,
                          fit: BoxFit.cover,
                          cacheManager: artworkCacheManager,
                          errorWidget: (_, __, ___) => const Icon(
                              Icons.album_rounded,
                              color: AppColors.kTextTertiary, size: 56))
                      : const Icon(Icons.album_rounded,
                          color: AppColors.kTextTertiary, size: 56),
                ),
                const SizedBox(height: 14),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Text(albumName,
                      style: AppTextStyles.titleLarge.copyWith(fontSize: 22),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis),
                ),
                if (artistName != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(artistName!,
                        style: AppTextStyles.bodyMedium
                            .copyWith(color: AppColors.kAccent)),
                  ),
                const SizedBox(height: 60),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _colorBg() => Container(color: const Color(0xFF1A1A2E));
}

class _AlbumActions extends ConsumerWidget {
  final List<Song> songs;
  const _AlbumActions({required this.songs});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: EdgeInsets.fromLTRB(AppLayout.hPad(context), 0, AppLayout.hPad(context), 16),
        child: Row(
          children: [
            Expanded(
              child: Text('${songs.length} tracks',
                  style: AppTextStyles.bodySmall
                      .copyWith(color: AppColors.kTextSecondary)),
            ),
            OutlinedButton.icon(
              onPressed: songs.isEmpty
                  ? null
                  : () {
                      final shuffled = List.of(songs)..shuffle();
                      ref.read(audioServiceProvider).playQueue(
                            shuffled,
                            startIndex: 0,
                            apiService: ref.read(apiServiceProvider),
                          );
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
            FilledButton.icon(
              onPressed: songs.isEmpty
                  ? null
                  : () {
                      ref.read(audioServiceProvider).playQueue(
                            songs,
                            startIndex: 0,
                            apiService: ref.read(apiServiceProvider),
                          );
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

class _AlbumTrackTile extends ConsumerWidget {
  final Song song;
  final int index;
  final List<Song> allSongs;
  const _AlbumTrackTile(
      {required this.song, required this.index, required this.allSongs});

  String _fmtDur(int s) {
    final m = s ~/ 60;
    final sec = s % 60;
    return '$m:${sec.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListTile(
      contentPadding: EdgeInsets.symmetric(horizontal: AppLayout.hPad(context), vertical: 2),
      leading: SizedBox(
        width: 32,
        child: Center(
          child: Text('${index + 1}',
              style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.kTextTertiary,
                  fontWeight: FontWeight.w500)),
        ),
      ),
      title: Text(song.title,
          style: AppTextStyles.titleSmall,
          maxLines: 1,
          overflow: TextOverflow.ellipsis),
      subtitle: Text(song.artist,
          style: AppTextStyles.labelSmall
              .copyWith(color: AppColors.kTextSecondary),
          maxLines: 1,
          overflow: TextOverflow.ellipsis),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(_fmtDur(song.duration),
              style: AppTextStyles.labelSmall
                  .copyWith(color: AppColors.kTextTertiary)),
          const SizedBox(width: 4),
          const Icon(Icons.more_vert_rounded,
              color: AppColors.kTextTertiary, size: 20),
        ],
      ),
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
