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

class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(historyProvider);

    return Scaffold(
      backgroundColor: AppColors.kBackground,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            backgroundColor: AppColors.kBackground,
            surfaceTintColor: Colors.transparent,
            title: const Text('Recently Played', style: AppTextStyles.titleLarge),
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
              onPressed: () => Navigator.of(context).pop(),
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.refresh_rounded,
                    color: AppColors.kTextSecondary),
                onPressed: () => ref.invalidate(historyProvider),
              ),
            ],
          ),
          history.when(
            loading: () => SliverList.builder(
              itemCount: 8,
              itemBuilder: (_, __) => _HistorySkeleton(),
            ),
            error: (_, __) => SliverToBoxAdapter(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.history_toggle_off_rounded,
                          size: 64, color: AppColors.kTextTertiary),
                      const SizedBox(height: 16),
                      Text('Could not load history',
                          style: AppTextStyles.titleMedium
                              .copyWith(color: AppColors.kTextSecondary)),
                    ],
                  ),
                ),
              ),
            ),
            data: (songs) {
              if (songs.isEmpty) {
                return SliverFillRemaining(
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.history_rounded,
                            size: 72, color: AppColors.kTextTertiary),
                        const SizedBox(height: 16),
                        Text('Nothing played yet',
                            style: AppTextStyles.titleMedium
                                .copyWith(color: AppColors.kTextSecondary)),
                        const SizedBox(height: 8),
                        Text('Start listening to build your history',
                            style: AppTextStyles.bodySmall
                                .copyWith(color: AppColors.kTextTertiary)),
                      ],
                    ),
                  ),
                );
              }
              return SliverList.builder(
                itemCount: songs.length,
                itemBuilder: (context, i) =>
                    _HistoryTile(song: songs[i], index: i, allSongs: songs),
              );
            },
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
    );
  }
}

class _HistoryTile extends ConsumerWidget {
  final Song song;
  final int index;
  final List<Song> allSongs;
  const _HistoryTile(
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

class _HistorySkeleton extends StatelessWidget {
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
