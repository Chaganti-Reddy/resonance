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

final _artistSongsProvider =
    FutureProvider.autoDispose.family<List<Song>, String>((ref, artistName) async {
  final api = ref.watch(apiServiceProvider);
  return api.searchSongs(artistName, source: 'all');
});

class ArtistScreen extends ConsumerWidget {
  final String artistName;
  const ArtistScreen({super.key, required this.artistName});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final songsAsync = ref.watch(_artistSongsProvider(artistName));

    return Scaffold(
      backgroundColor: AppColors.kBackground,
      body: CustomScrollView(
        slivers: [
          _ArtistHeader(artistName: artistName),
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(AppLayout.hPad(context), 20, AppLayout.hPad(context), 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Songs',
                      style: AppTextStyles.titleLarge.copyWith(
                          letterSpacing: -0.3)),
                  songsAsync.when(
                    data: (songs) => songs.isNotEmpty
                        ? TextButton.icon(
                            onPressed: () {
                              final shuffled = List.of(songs)..shuffle();
                              ref.read(audioServiceProvider).playQueue(
                                    shuffled,
                                    startIndex: 0,
                                    apiService: ref.read(apiServiceProvider),
                                  );
                            },
                            icon: const Icon(Icons.shuffle_rounded, size: 16),
                            label: const Text('Shuffle'),
                            style: TextButton.styleFrom(
                                foregroundColor: AppColors.kAccent),
                          )
                        : const SizedBox.shrink(),
                    loading: () => const SizedBox.shrink(),
                    error: (_, __) => const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ),
          songsAsync.when(
            loading: () => SliverList.builder(
              itemCount: 8,
              itemBuilder: (_, __) => _SongSkeleton(),
            ),
            error: (_, __) => SliverToBoxAdapter(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.music_off_rounded,
                          size: 56, color: AppColors.kTextTertiary),
                      const SizedBox(height: 12),
                      Text('Could not load songs',
                          style: AppTextStyles.titleMedium
                              .copyWith(color: AppColors.kTextSecondary)),
                    ],
                  ),
                ),
              ),
            ),
            data: (songs) {
              if (songs.isEmpty) {
                return SliverToBoxAdapter(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.music_off_rounded,
                              size: 56, color: AppColors.kTextTertiary),
                          const SizedBox(height: 12),
                          Text('No songs found for $artistName',
                              style: AppTextStyles.titleMedium
                                  .copyWith(color: AppColors.kTextSecondary)),
                        ],
                      ),
                    ),
                  ),
                );
              }
              return SliverList.builder(
                itemCount: songs.length,
                itemBuilder: (context, i) =>
                    _ArtistSongTile(song: songs[i], index: i, allSongs: songs),
              );
            },
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 100)),
        ],
      ),
    );
  }
}

class _ArtistHeader extends StatelessWidget {
  final String artistName;
  const _ArtistHeader({required this.artistName});

  @override
  Widget build(BuildContext context) {
    return SliverAppBar(
      expandedHeight: 240,
      pinned: true,
      backgroundColor: AppColors.kBackground,
      surfaceTintColor: Colors.transparent,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
        onPressed: () => Navigator.of(context).pop(),
      ),
      flexibleSpace: FlexibleSpaceBar(
        titlePadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        title: Text(artistName,
            style: AppTextStyles.titleLarge,
            maxLines: 1,
            overflow: TextOverflow.ellipsis),
        background: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF1A1030), AppColors.kBackground],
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
                  shape: BoxShape.circle,
                  color: AppColors.kSurface2,
                  border: Border.all(color: AppColors.kDivider, width: 2),
                ),
                child: const Icon(Icons.person_rounded,
                    size: 54, color: AppColors.kTextTertiary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ArtistSongTile extends ConsumerWidget {
  final Song song;
  final int index;
  final List<Song> allSongs;
  const _ArtistSongTile(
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
          if (song.album != null)
            Expanded(
              child: Text(song.album!,
                  style: AppTextStyles.labelSmall
                      .copyWith(color: AppColors.kTextSecondary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis),
            )
          else
            const Spacer(),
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

class _SongSkeleton extends StatelessWidget {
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
                color: AppColors.kSurface2),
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
                      borderRadius: BorderRadius.circular(6))),
              const SizedBox(height: 6),
              Container(
                  width: 100,
                  height: 11,
                  decoration: BoxDecoration(
                      color: AppColors.kSurface2,
                      borderRadius: BorderRadius.circular(6))),
            ],
          ),
        ],
      ),
    );
  }
}
