import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/models/lyrics_result.dart';
import '../../../shared/models/song.dart';
import '../../../shared/providers/library_provider.dart';
import '../../../shared/providers/player_provider.dart';

final _lyricsProvider =
    FutureProvider.autoDispose.family<LyricsResult?, String>((ref, key) async {
  // key format: "title:::artist"
  final parts = key.split(':::');
  if (parts.length < 2) return null;
  final api = ref.watch(apiServiceProvider);
  return api.getLyrics(parts[0], parts[1]);
});

class LyricsPanel extends ConsumerWidget {
  const LyricsPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentSong = ref.watch(currentSongProvider).valueOrNull;

    if (currentSong == null) {
      return _NoSong();
    }

    final key = '${currentSong.title}:::${currentSong.artist}';
    final lyricsAsync = ref.watch(_lyricsProvider(key));

    return lyricsAsync.when(
      loading: () => _LoadingPanel(),
      error: (_, __) => _ErrorPanel(),
      data: (lyrics) => lyrics == null
          ? _NoLyrics(song: currentSong)
          : lyrics.synced
              ? _SyncedLyrics(lyrics: lyrics)
              : _PlainLyrics(lyrics: lyrics),
    );
  }
}

// ── Synced lyrics ─────────────────────────────────────────────────────────────

class _SyncedLyrics extends ConsumerStatefulWidget {
  final LyricsResult lyrics;
  const _SyncedLyrics({required this.lyrics});

  @override
  ConsumerState<_SyncedLyrics> createState() => _SyncedLyricsState();
}

class _SyncedLyricsState extends ConsumerState<_SyncedLyrics> {
  final _scrollCtrl = ScrollController();
  int _lastActive = -1;

  @override
  void dispose() {
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _scrollToActive(int activeIndex) {
    if (activeIndex == _lastActive) return;
    _lastActive = activeIndex;
    final offset = (activeIndex * 60.0) - 120;
    _scrollCtrl.animateTo(
      offset.clamp(0.0, _scrollCtrl.position.maxScrollExtent),
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeInOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final position = ref.watch(positionProvider).valueOrNull ?? Duration.zero;
    final posSeconds = position.inMilliseconds / 1000.0;
    final activeIndex =
        widget.lyrics.activeLineIndex(posSeconds);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) _scrollToActive(activeIndex);
    });

    return ListView.builder(
      controller: _scrollCtrl,
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
      itemCount: widget.lyrics.lines.length,
      itemBuilder: (context, i) {
        final line = widget.lyrics.lines[i];
        final isActive = i == activeIndex;
        return AnimatedDefaultTextStyle(
          duration: const Duration(milliseconds: 250),
          style: isActive
              ? AppTextStyles.titleMedium.copyWith(
                  color: AppColors.kTextPrimary,
                  fontWeight: FontWeight.w700,
                  fontSize: 20,
                )
              : AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.kTextTertiary,
                  fontSize: 17,
                ),
          child: GestureDetector(
            onTap: () {
              final dur = Duration(
                  milliseconds: (line.time * 1000).round());
              ref.read(audioServiceProvider).seek(dur);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(line.text, textAlign: TextAlign.center),
            ),
          ),
        );
      },
    );
  }
}

// ── Plain lyrics ──────────────────────────────────────────────────────────────

class _PlainLyrics extends StatelessWidget {
  final LyricsResult lyrics;
  const _PlainLyrics({required this.lyrics});

  @override
  Widget build(BuildContext context) {
    final text = lyrics.plainText ??
        lyrics.lines.map((l) => l.text).join('\n');
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 24),
      child: Text(
        text,
        style: AppTextStyles.bodyMedium.copyWith(
          color: AppColors.kTextSecondary,
          height: 2.0,
          fontSize: 17,
        ),
        textAlign: TextAlign.center,
      ),
    );
  }
}

// ── States ────────────────────────────────────────────────────────────────────

class _NoSong extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Center(
        child: Text('No song playing',
            style: AppTextStyles.bodyMedium
                .copyWith(color: AppColors.kTextTertiary)),
      );
}

class _NoLyrics extends StatelessWidget {
  final Song song;
  const _NoLyrics({required this.song});

  @override
  Widget build(BuildContext context) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.lyrics_outlined,
                size: 60, color: AppColors.kTextTertiary),
            const SizedBox(height: 16),
            Text('No lyrics for "${song.title}"',
                style: AppTextStyles.titleMedium
                    .copyWith(color: AppColors.kTextSecondary)),
          ],
        ),
      );
}

class _LoadingPanel extends StatelessWidget {
  @override
  Widget build(BuildContext context) => const Center(
        child: CircularProgressIndicator(
            color: AppColors.kAccent, strokeWidth: 2),
      );
}

class _ErrorPanel extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Center(
        child: Text('Could not load lyrics',
            style: AppTextStyles.bodyMedium
                .copyWith(color: AppColors.kTextSecondary)),
      );
}
