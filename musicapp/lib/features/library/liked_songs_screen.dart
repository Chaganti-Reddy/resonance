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

class LikedSongsScreen extends ConsumerWidget {
  const LikedSongsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final liked = ref.watch(likedSongsProvider);

    return Scaffold(
      backgroundColor: AppColors.kBackground,
      body: liked.when(
        loading: () => const Center(
            child: CircularProgressIndicator(color: AppColors.kAccent)),
        error: (e, _) => Center(
          child: Text('Could not load liked songs',
              style: AppTextStyles.bodyMedium
                  .copyWith(color: AppColors.kTextSecondary)),
        ),
        data: (songs) => CustomScrollView(
          slivers: [
            _LikedHeader(songs: songs),
            if (songs.isEmpty)
              SliverFillRemaining(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.favorite_border_rounded,
                          size: 72, color: AppColors.kTextTertiary),
                      const SizedBox(height: 16),
                      Text('No liked songs yet',
                          style: AppTextStyles.titleMedium
                              .copyWith(color: AppColors.kTextSecondary)),
                      const SizedBox(height: 8),
                      Text('Heart songs to see them here',
                          style: AppTextStyles.bodySmall
                              .copyWith(color: AppColors.kTextTertiary)),
                    ],
                  ),
                ),
              )
            else
              SliverList.builder(
                itemCount: songs.length,
                itemBuilder: (context, i) =>
                    _LikedSongTile(song: songs[i], index: i, allSongs: songs),
              ),
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                child: Row(
                  children: [
                    Expanded(child: Divider(color: Color(0xFF3A3A3C), thickness: 0.5)),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        'All caught up',
                        style: TextStyle(fontSize: 12, color: Color(0xFF8E8E93)),
                      ),
                    ),
                    Expanded(child: Divider(color: Color(0xFF3A3A3C), thickness: 0.5)),
                  ],
                ),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 100)),
          ],
        ),
      ),
    );
  }
}

class _LikedHeader extends StatelessWidget {
  final List<Song> songs;
  const _LikedHeader({required this.songs});

  @override
  Widget build(BuildContext context) {
    return SliverAppBar(
      expandedHeight: 220,
      pinned: true,
      backgroundColor: AppColors.kBackground,
      surfaceTintColor: Colors.transparent,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
        onPressed: () => Navigator.of(context).pop(),
      ),
      flexibleSpace: FlexibleSpaceBar(
        titlePadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        title: const Text('Liked Songs', style: AppTextStyles.titleLarge),
        background: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF4A1A2A), AppColors.kBackground],
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(height: 40),
              Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  color: AppColors.kAccent.withValues(alpha: 0.2),
                ),
                child: const Icon(Icons.favorite_rounded,
                    size: 52, color: AppColors.kAccent),
              ),
              const SizedBox(height: 12),
              Text('${songs.length} songs',
                  style: AppTextStyles.bodySmall
                      .copyWith(color: AppColors.kTextSecondary)),
            ],
          ),
        ),
      ),
    );
  }
}

class _LikedSongTile extends ConsumerWidget {
  final Song song;
  final int index;
  final List<Song> allSongs;
  const _LikedSongTile(
      {required this.song,
      required this.index,
      required this.allSongs});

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
      trailing: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.favorite_rounded,
              color: AppColors.kAccent, size: 18),
          SizedBox(width: 4),
          Icon(Icons.more_vert_rounded,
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
