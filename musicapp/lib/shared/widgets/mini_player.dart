import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../providers/ambient_color_provider.dart';
import '../providers/library_provider.dart';
import '../providers/player_provider.dart';
import 'custom_image.dart';

class MiniPlayer extends ConsumerWidget {
  final VoidCallback? onTap;

  const MiniPlayer({super.key, this.onTap});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentSong = ref.watch(currentSongProvider).valueOrNull;
    if (currentSong == null) return const SizedBox.shrink();

    final playerState = ref.watch(playerStateProvider).valueOrNull;
    final position = ref.watch(positionProvider).valueOrNull ?? Duration.zero;
    final duration = ref.watch(durationProvider).valueOrNull;
    final isPlaying = playerState?.playing ?? false;
    final player = ref.read(audioServiceProvider);

    final progress = duration != null && duration.inMilliseconds > 0
        ? (position.inMilliseconds / duration.inMilliseconds).clamp(0.0, 1.0)
        : 0.0;

    final ambientColor = ref
        .watch(albumAmbientColorProvider(currentSong.thumbnailUrl))
        .valueOrNull;

    return GestureDetector(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
            child: Container(
              height: 68,
              decoration: BoxDecoration(
                color: ambientColor != null
                    ? Color.lerp(ambientColor, AppColors.kSurface, 0.35)!
                        .withValues(alpha: 0.88)
                    : AppColors.kSurface.withValues(alpha: 0.88),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.10),
                  width: 0.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: (ambientColor ?? Colors.black).withValues(alpha: 0.45),
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                children: [
                  // Progress bar at very top (thin)
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(18)),
                    child: SizedBox(
                      height: 2.5,
                      child: LinearProgressIndicator(
                        value: progress.clamp(0.0, 1.0),
                        backgroundColor:
                            Colors.white.withValues(alpha: 0.10),
                        valueColor: AlwaysStoppedAnimation<Color>(
                          ambientColor != null
                              ? Color.lerp(
                                      ambientColor, Colors.white, 0.5)!
                              : AppColors.kAccent,
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 10),
                      child: Row(
                        children: [
                          // Thumbnail
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: CustomImage(
                              url: currentSong.thumbnailUrl,
                              width: 44,
                              height: 44,
                            ),
                          ),
                          const SizedBox(width: 10),
                          // Title + Artist
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  currentSong.title,
                                  style: AppTextStyles.titleSmall
                                      .copyWith(fontSize: 13),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  currentSong.artist,
                                  style: AppTextStyles.bodySmall.copyWith(
                                    color: AppColors.kTextSecondary,
                                    fontSize: 11,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          // Heart
                          _HeartButton(song: currentSong),
                          // Play/Pause
                          _buildPlayPause(isPlaying, player, playerState),
                          // Skip Next
                          _buildSkip(player),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPlayPause(
      bool isPlaying, dynamic player, PlayerState? state) {
    final isLoading = state?.processingState == ProcessingState.loading ||
        state?.processingState == ProcessingState.buffering;

    if (isLoading) {
      return const SizedBox(
        width: 36,
        height: 36,
        child: Center(
          child: SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              color: AppColors.kAccent,
              strokeWidth: 2,
            ),
          ),
        ),
      );
    }
    return IconButton(
      icon: Icon(
        isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
        color: AppColors.kTextPrimary,
        size: 26,
      ),
      onPressed: () => isPlaying ? player.pause() : player.resume(),
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
    );
  }

  Widget _buildSkip(dynamic player) {
    return IconButton(
      icon: const Icon(Icons.skip_next_rounded,
          color: AppColors.kTextPrimary, size: 24),
      onPressed: () => player.skipNext(apiService: null),
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
    );
  }
}

class _HeartButton extends ConsumerWidget {
  final dynamic song;
  const _HeartButton({required this.song});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return IconButton(
      icon: Icon(
        song.isLiked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
        color: song.isLiked ? AppColors.kAccent : AppColors.kTextSecondary,
        size: 20,
      ),
      onPressed: () async {
        final api = ref.read(apiServiceProvider);
        if (song.isLiked) {
          await api.unlikeSong(song.externalId);
        } else {
          await api.likeSong(song);
        }
        ref.invalidate(likedSongsProvider);
      },
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
    );
  }
}
