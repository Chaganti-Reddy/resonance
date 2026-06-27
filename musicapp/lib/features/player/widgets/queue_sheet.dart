import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/models/song.dart';
import '../../../shared/providers/player_provider.dart';
import '../../../shared/providers/library_provider.dart';
import '../../../shared/widgets/glass_widgets.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../../shared/widgets/custom_image.dart';

class QueueSheet extends ConsumerWidget {
  const QueueSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final queue = ref.watch(queueProvider);
    final currentSong = ref.watch(currentSongProvider).valueOrNull;

    return GlassSheet(
      child: Container(
      decoration: const BoxDecoration(
        color: Colors.transparent,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 12),
          // Handle
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.kDivider,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Up Next',
                    style: AppTextStyles.titleLarge
                        .copyWith(letterSpacing: -0.3)),
                Text('${queue.length} songs',
                    style: AppTextStyles.bodySmall
                        .copyWith(color: AppColors.kTextSecondary)),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: queue.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.queue_music_rounded,
                            size: 56, color: AppColors.kTextTertiary),
                        const SizedBox(height: 12),
                        Text('Queue is empty',
                            style: AppTextStyles.titleMedium
                                .copyWith(color: AppColors.kTextSecondary)),
                      ],
                    ),
                  )
                : ReorderableListView.builder(
                    padding: const EdgeInsets.only(bottom: 40),
                    itemCount: queue.length,
                    onReorder: (oldIndex, newIndex) {
                      if (newIndex > oldIndex) newIndex--;
                      ref
                          .read(audioServiceProvider)
                          .moveQueueItem(oldIndex, newIndex);
                    },
                    itemBuilder: (context, i) {
                      final song = queue[i];
                      final isCurrent =
                          currentSong?.id == song.id;
                      return _QueueTile(
                        key: ValueKey(song.id + i.toString()),
                        song: song,
                        index: i,
                        isCurrent: isCurrent,
                      );
                    },
                  ),
          ),
        ],
      ),
      ),
    );
  }
}

class _QueueTile extends ConsumerWidget {
  final Song song;
  final int index;
  final bool isCurrent;
  const _QueueTile(
      {super.key,
      required this.song,
      required this.index,
      required this.isCurrent});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final thumb =
        song.thumbnailUrl.isNotEmpty ? song.thumbnailUrl : null;
    return Material(
      color: isCurrent
          ? AppColors.kAccent.withValues(alpha: 0.08)
          : Colors.transparent,
      child: ListTile(
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
        leading: Stack(
          children: [
            Container(
              width: 50,
              height: 50,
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
                      color: AppColors.kTextTertiary, size: 24),
            ),
            if (isCurrent)
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    color: Colors.black.withValues(alpha: 0.45),
                  ),
                  child: const Icon(Icons.volume_up_rounded,
                      color: AppColors.kAccent, size: 22),
                ),
              ),
          ],
        ),
        title: Text(song.title,
            style: AppTextStyles.titleSmall.copyWith(
                color: isCurrent
                    ? AppColors.kAccent
                    : AppColors.kTextPrimary),
            maxLines: 1,
            overflow: TextOverflow.ellipsis),
        subtitle: Text(song.artist,
            style: AppTextStyles.labelSmall
                .copyWith(color: AppColors.kTextSecondary),
            maxLines: 1,
            overflow: TextOverflow.ellipsis),
        trailing: const Icon(Icons.drag_handle_rounded,
            color: AppColors.kTextTertiary, size: 22),
        onTap: () {
          // Play this item in queue
          ref.read(audioServiceProvider).playQueue(
                ref.read(queueProvider),
                startIndex: index,
                apiService: ref.read(apiServiceProvider),
              );
        },
      ),
    );
  }
}
