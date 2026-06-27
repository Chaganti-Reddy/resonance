import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/providers/ambient_color_provider.dart';
import '../../shared/providers/library_provider.dart';
import '../../shared/providers/player_provider.dart';
import '../../shared/providers/sleep_timer_provider.dart';
import '../../shared/services/audio_playback_service.dart';
import 'widgets/lyrics_panel.dart';
import 'widgets/queue_sheet.dart';
import '../../core/utils/app_layout.dart';
import '../../shared/widgets/glass_widgets.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../shared/widgets/custom_image.dart';

enum _PlayerTab { artwork, lyrics }

class PlayerScreen extends ConsumerStatefulWidget {
  const PlayerScreen({super.key});

  @override
  ConsumerState<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends ConsumerState<PlayerScreen>
    with SingleTickerProviderStateMixin {
  _PlayerTab _tab = _PlayerTab.artwork;
  late AnimationController _scaleCtrl;
  late Animation<double> _scaleAnim;

  @override
  void initState() {
    super.initState();
    _scaleCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
      value: 1.0,
    );
    _scaleAnim = Tween<double>(begin: 0.78, end: 1.0)
        .animate(CurvedAnimation(parent: _scaleCtrl, curve: Curves.easeOutCubic));
  }

  @override
  void dispose() {
    _scaleCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currentSong = ref.watch(currentSongProvider).valueOrNull;

    if (currentSong == null) {
      return Scaffold(
        backgroundColor: AppColors.kBackground,
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.music_note_rounded,
                size: 72, color: AppColors.kTextTertiary),
            const SizedBox(height: 16),
            Text('Nothing playing',
                style: AppTextStyles.titleMedium
                    .copyWith(color: AppColors.kTextSecondary)),
          ]),
        ),
      );
    }

    final playerState = ref.watch(playerStateProvider).valueOrNull;
    final position =
        ref.watch(positionProvider).valueOrNull ?? Duration.zero;
    final duration =
        ref.watch(durationProvider).valueOrNull ?? Duration.zero;
    final isPlaying = playerState?.playing ?? false;
    final isLoading =
        playerState?.processingState == ProcessingState.loading ||
            playerState?.processingState == ProcessingState.buffering;
    final repeatMode = ref.watch(repeatModeProvider);
    final shuffleEnabled = ref.watch(shuffleEnabledProvider);
    final audio = ref.read(audioServiceProvider);

    // Animate art size on play/pause
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (isPlaying) {
        if (!_scaleCtrl.isCompleted) _scaleCtrl.forward();
      } else {
        if (!_scaleCtrl.isDismissed) _scaleCtrl.reverse();
      }
    });

    // Sleep timer expiry → pause
    ref.listen<SleepTimerState>(sleepTimerProvider, (prev, next) {
      if (prev != null && prev.isActive && !next.isActive) {
        audio.pause();
        _showSleepToast(context);
      }
    });

    final progress = duration.inMilliseconds > 0
        ? (position.inMilliseconds / duration.inMilliseconds).clamp(0.0, 1.0)
        : 0.0;

    final thumb = currentSong.thumbnailUrl.isNotEmpty
        ? currentSong.thumbnailUrl
        : null;

    final ambientColor = ref
        .watch(albumAmbientColorProvider(thumb ?? ''))
        .valueOrNull ??
        const Color(0xFF0F0A1A);

    return Scaffold(
      backgroundColor: Colors.black,
      extendBodyBehindAppBar: true,
      body: Stack(
        children: [
          // ── Blurred album art background ──────────────────────
          if (thumb != null)
            Positioned.fill(
              child: ImageFiltered(
                imageFilter: ImageFilter.blur(sigmaX: 60, sigmaY: 60),
                child: CachedNetworkImage(
                  imageUrl: thumb,
                  fit: BoxFit.cover,
                  cacheManager: artworkCacheManager,
                  errorWidget: (_, __, ___) =>
                      Container(color: AppColors.kBackground),
                ),
              ),
            )
          else
            Positioned.fill(
              child: Container(color: const Color(0xFF080810)),
            ),

          // ── Ambient color overlay (extracted from album art) ──
          Positioned.fill(
            child: TweenAnimationBuilder<Color?>(
              tween: ColorTween(end: ambientColor),
              duration: const Duration(milliseconds: 800),
              curve: Curves.easeInOut,
              builder: (_, color, __) {
                final c = color ?? const Color(0xFF0F0A1A);
                return DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        c.withValues(alpha: 0.78),
                        Color.lerp(c, Colors.black, 0.55)!
                            .withValues(alpha: 0.70),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

          // ── Dark gradient overlay (scrim for readability) ─────
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.30),
                    Colors.black.withValues(alpha: 0.55),
                    Colors.black.withValues(alpha: 0.80),
                  ],
                  stops: const [0.0, 0.45, 1.0],
                ),
              ),
            ),
          ),

          // ── Content ───────────────────────────────────────────
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: AppLayout.isDesktop(context) ? 620.0 : double.infinity,
                ),
                child: Column(
              children: [
                // Top bar
                _TopBar(
                  tab: _tab,
                  onTabChanged: (t) => setState(() => _tab = t),
                  onQueue: () => _showQueue(context),
                ),

                // Art / Lyrics
                Expanded(
                  child: _tab == _PlayerTab.artwork
                      ? Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 28, vertical: 4),
                          child: GestureDetector(
                            onHorizontalDragEnd: (d) {
                              final v = d.primaryVelocity ?? 0;
                              if (v < -450) {
                                audio.skipNext();
                              } else if (v > 450) {
                                audio.skipPrevious();
                              }
                            },
                            child: ScaleTransition(
                              scale: _scaleAnim,
                              child: AspectRatio(
                                aspectRatio: 1,
                                child: Container(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(22),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(alpha: 0.75),
                                        blurRadius: 70,
                                        spreadRadius: 12,
                                        offset: const Offset(0, 22),
                                      ),
                                      BoxShadow(
                                        color: ambientColor.withValues(alpha: 0.45),
                                        blurRadius: 50,
                                        spreadRadius: 0,
                                        offset: const Offset(0, 10),
                                      ),
                                    ],
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(22),
                                    child: thumb != null
                                        ? CachedNetworkImage(
                                            imageUrl: thumb,
                                            fit: BoxFit.cover,
                                            cacheManager: artworkCacheManager,
                                            errorWidget: (_, __, ___) =>
                                                _ArtPlaceholder())
                                        : _ArtPlaceholder(),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        )
                      : const LyricsPanel(),
                ),

                // Song info
                Padding(
                  padding:
                      const EdgeInsets.fromLTRB(28, 12, 20, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              currentSong.title,
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                                letterSpacing: -0.3,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 3),
                            Text(
                              currentSong.artist,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w400,
                                color: Colors.white.withValues(alpha: 0.7),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      _LikeButton(song: currentSong),
                    ],
                  ),
                ),

                // Seek bar
                Padding(
                  padding:
                      const EdgeInsets.fromLTRB(20, 8, 20, 0),
                  child: Column(
                    children: [
                      SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          trackHeight: 4,
                          thumbShape: const RoundSliderThumbShape(
                              enabledThumbRadius: 6),
                          activeTrackColor: Colors.white,
                          inactiveTrackColor:
                              Colors.white.withValues(alpha: 0.25),
                          thumbColor: Colors.white,
                          overlayColor: Colors.white.withValues(alpha: 0.15),
                          overlayShape: const RoundSliderOverlayShape(
                              overlayRadius: 16),
                        ),
                        child: Slider(
                          value: progress,
                          onChanged: (v) {
                            audio.seek(Duration(
                                milliseconds:
                                    (v * duration.inMilliseconds).round()));
                          },
                        ),
                      ),
                      Padding(
                        padding:
                            const EdgeInsets.symmetric(horizontal: 8),
                        child: Row(
                          mainAxisAlignment:
                              MainAxisAlignment.spaceBetween,
                          children: [
                            Text(_fmt(position),
                                style: TextStyle(
                                    fontSize: 12,
                                    color:
                                        Colors.white.withValues(alpha: 0.6))),
                            Text(_fmt(duration),
                                style: TextStyle(
                                    fontSize: 12,
                                    color:
                                        Colors.white.withValues(alpha: 0.6))),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // Main controls
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _CtrlBtn(
                        icon: Icons.shuffle_rounded,
                        active: shuffleEnabled,
                        size: 24,
                        onTap: () => audio.toggleShuffle(),
                      ),
                      _CtrlBtn(
                        icon: Icons.skip_previous_rounded,
                        size: 40,
                        onTap: () => audio.skipPrevious(),
                      ),
                      _PlayBtn(
                          isPlaying: isPlaying,
                          isLoading: isLoading,
                          audio: audio),
                      _CtrlBtn(
                        icon: Icons.skip_next_rounded,
                        size: 40,
                        onTap: () => audio.skipNext(),
                      ),
                      _RepeatBtn(repeatMode: repeatMode, audio: audio),
                    ],
                  ),
                ),

                // Secondary controls row — sleep timer, source label
                Padding(
                  padding:
                      const EdgeInsets.fromLTRB(24, 6, 24, 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Source chip
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          currentSong.source.toUpperCase(),
                          style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: Colors.white.withValues(alpha: 0.6),
                              letterSpacing: 0.8),
                        ),
                      ),

                      // Sleep timer button
                      _SleepTimerButton(),

                      // Share/more
                      GestureDetector(
                        onTap: () {},
                        child: Icon(Icons.more_horiz_rounded,
                            color: Colors.white.withValues(alpha: 0.6), size: 24),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 8),
              ],
            ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showQueue(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.65,
        minChildSize: 0.4,
        maxChildSize: 0.92,
        expand: false,
        builder: (_, __) => const QueueSheet(),
      ),
    );
  }

  void _showSleepToast(BuildContext context) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Row(children: [
          Icon(Icons.bedtime_rounded, color: Colors.white, size: 18),
          SizedBox(width: 8),
          Text('Sleep timer ended — paused'),
        ]),
        backgroundColor: const Color(0xFF5E5CE6),
        behavior: SnackBarBehavior.floating,
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  String _fmt(Duration d) {
    final m = d.inMinutes;
    final s = d.inSeconds.remainder(60);
    return '$m:${s.toString().padLeft(2, '0')}';
  }
}

// ── Art placeholder ───────────────────────────────────────────────────────────

class _ArtPlaceholder extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.kSurface2,
      child: const Center(
        child: Icon(Icons.music_note_rounded,
            color: AppColors.kTextTertiary, size: 80),
      ),
    );
  }
}

// ── Top bar ───────────────────────────────────────────────────────────────────

class _TopBar extends StatelessWidget {
  final _PlayerTab tab;
  final ValueChanged<_PlayerTab> onTabChanged;
  final VoidCallback onQueue;
  const _TopBar(
      {required this.tab,
      required this.onTabChanged,
      required this.onQueue});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
      child: Row(
        children: [
          // Drag down handle
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => Navigator.of(context).pop(),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Container(
                  width: 34,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ),
          ),
          // Tab toggles
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _TabChip(
                  label: 'Now Playing',
                  active: tab == _PlayerTab.artwork,
                  onTap: () => onTabChanged(_PlayerTab.artwork),
                ),
                const SizedBox(width: 8),
                _TabChip(
                  label: 'Lyrics',
                  active: tab == _PlayerTab.lyrics,
                  onTap: () => onTabChanged(_PlayerTab.lyrics),
                ),
              ],
            ),
          ),
          // Queue
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: onQueue,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Icon(Icons.queue_music_rounded,
                    color: Colors.white.withValues(alpha: 0.7), size: 24),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TabChip extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;
  const _TabChip(
      {required this.label, required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: active ? Colors.white.withValues(alpha: 0.18) : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
              color: active
                  ? Colors.white.withValues(alpha: 0.3)
                  : Colors.transparent),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: active ? FontWeight.w600 : FontWeight.w400,
            color: active
                ? Colors.white
                : Colors.white.withValues(alpha: 0.5),
          ),
        ),
      ),
    );
  }
}

// ── Like button ───────────────────────────────────────────────────────────────

class _LikeButton extends ConsumerWidget {
  final dynamic song;
  const _LikeButton({required this.song});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return IconButton(
      icon: Icon(
        song.isLiked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
        color: song.isLiked ? AppColors.kAccent : Colors.white.withValues(alpha: 0.7),
        size: 28,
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
    );
  }
}

// ── Controls ──────────────────────────────────────────────────────────────────

class _CtrlBtn extends StatelessWidget {
  final IconData icon;
  final bool active;
  final double size;
  final VoidCallback onTap;
  const _CtrlBtn(
      {required this.icon,
      required this.size,
      required this.onTap,
      this.active = false});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Icon(icon,
            color: active
                ? AppColors.kAccent
                : Colors.white,
            size: size),
      ),
    );
  }
}

class _PlayBtn extends StatelessWidget {
  final bool isPlaying;
  final bool isLoading;
  final AudioPlaybackService audio;
  const _PlayBtn(
      {required this.isPlaying,
      required this.isLoading,
      required this.audio});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        if (isPlaying) {
          audio.pause();
        } else {
          audio.resume();
        }
      },
      child: Container(
        width: 76,
        height: 76,
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.white.withValues(alpha: 0.2),
              blurRadius: 30,
              spreadRadius: 4,
            ),
          ],
        ),
        child: isLoading
            ? const Center(
                child: SizedBox(
                  width: 28,
                  height: 28,
                  child: CircularProgressIndicator(
                      color: AppColors.kBackground, strokeWidth: 2.5),
                ),
              )
            : Icon(
                isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                color: AppColors.kBackground,
                size: 38,
              ),
      ),
    );
  }
}

class _RepeatBtn extends StatelessWidget {
  final AudioRepeatMode repeatMode;
  final AudioPlaybackService audio;
  const _RepeatBtn(
      {required this.repeatMode, required this.audio});

  @override
  Widget build(BuildContext context) {
    final icon = repeatMode == AudioRepeatMode.one
        ? Icons.repeat_one_rounded
        : Icons.repeat_rounded;
    final active = repeatMode != AudioRepeatMode.none;
    return GestureDetector(
      onTap: () => audio.cycleAudioRepeatMode(),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Icon(icon,
            color: active ? AppColors.kAccent : Colors.white, size: 24),
      ),
    );
  }
}

// ── Sleep timer button ────────────────────────────────────────────────────────

class _SleepTimerButton extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final timer = ref.watch(sleepTimerProvider);

    return GestureDetector(
      onTap: () => _showPicker(context, ref),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: timer.isActive
              ? const Color(0x335E5CE6)
              : Colors.white.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
              color: timer.isActive
                  ? const Color(0x885E5CE6)
                  : Colors.white.withValues(alpha: 0.15)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.bedtime_rounded,
                size: 14,
                color: timer.isActive
                    ? const Color(0xFF5E5CE6)
                    : Colors.white.withValues(alpha: 0.5)),
            const SizedBox(width: 5),
            Text(
              timer.isActive ? timer.display : 'Sleep',
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: timer.isActive
                      ? const Color(0xFF5E5CE6)
                      : Colors.white.withValues(alpha: 0.5)),
            ),
          ],
        ),
      ),
    );
  }

  void _showPicker(BuildContext context, WidgetRef ref) {
    final opts = [
      (0, 'Off'),
      (15, '15 minutes'),
      (30, '30 minutes'),
      (45, '45 minutes'),
      (60, '1 hour'),
      (90, '1.5 hours'),
    ];
    final notifier = ref.read(sleepTimerProvider.notifier);

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => GlassSheet(
        child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 12),
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
                color: AppColors.kSurface3,
                borderRadius: BorderRadius.circular(2)),
          ),
          const SizedBox(height: 12),
          const Text('Sleep Timer',
              style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: Colors.white)),
          const SizedBox(height: 8),
          ...opts.map((o) {
            final current = ref.read(sleepTimerProvider);
            final isSelected = o.$1 == 0
                ? !current.isActive
                : current.isActive &&
                    current.totalSeconds == o.$1 * 60;
            return ListTile(
              leading: Icon(
                o.$1 == 0
                    ? Icons.timer_off_rounded
                    : Icons.bedtime_rounded,
                color: isSelected
                    ? const Color(0xFF5E5CE6)
                    : AppColors.kTextSecondary,
              ),
              title: Text(o.$2,
                  style: TextStyle(
                      color: isSelected
                          ? const Color(0xFF5E5CE6)
                          : Colors.white,
                      fontWeight: isSelected
                          ? FontWeight.w600
                          : FontWeight.w400)),
              trailing: isSelected
                  ? const Icon(Icons.check_rounded,
                      color: Color(0xFF5E5CE6))
                  : null,
              onTap: () {
                notifier.setMinutes(o.$1);
                Navigator.pop(context);
              },
            );
          }),
          const SizedBox(height: 20),
        ],
        ),
      ),
    );
  }
}
