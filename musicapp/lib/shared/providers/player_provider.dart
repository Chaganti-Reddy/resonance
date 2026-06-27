import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import '../models/song.dart';
import '../services/audio_playback_service.dart';

final audioServiceProvider = Provider<AudioPlaybackService>((ref) {
  final service = AudioPlaybackService();
  ref.onDispose(service.dispose);
  return service;
});

final currentSongProvider = StreamProvider<Song?>((ref) {
  return ref.watch(audioServiceProvider).currentSongStream;
});

final playerStateProvider = StreamProvider<PlayerState>((ref) {
  return ref.watch(audioServiceProvider).playerStateStream;
});

final positionProvider = StreamProvider<Duration>((ref) {
  return ref.watch(audioServiceProvider).positionStream;
});

final durationProvider = StreamProvider<Duration?>((ref) {
  return ref.watch(audioServiceProvider).durationStream;
});

final queueProvider = Provider<List<Song>>((ref) {
  return ref.watch(audioServiceProvider).queue;
});

final isPlayingProvider = StreamProvider<bool>((ref) {
  return ref.watch(audioServiceProvider).playingStream;
});

final shuffleEnabledProvider = Provider<bool>((ref) {
  return ref.watch(audioServiceProvider).shuffleEnabled;
});

final repeatModeProvider = Provider<AudioRepeatMode>((ref) {
  return ref.watch(audioServiceProvider).repeatMode;
});
