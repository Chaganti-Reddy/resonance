import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class SleepTimerState {
  final int totalSeconds;
  final int remainingSeconds;

  const SleepTimerState({
    this.totalSeconds = 0,
    this.remainingSeconds = 0,
  });

  bool get isActive => remainingSeconds > 0;

  String get display {
    if (!isActive) return 'Off';
    final m = remainingSeconds ~/ 60;
    final s = remainingSeconds % 60;
    if (m == 0) return '${s}s';
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  double get progress =>
      totalSeconds > 0 ? remainingSeconds / totalSeconds : 0.0;
}

class SleepTimerNotifier extends StateNotifier<SleepTimerState> {
  Timer? _ticker;

  SleepTimerNotifier() : super(const SleepTimerState());

  void setMinutes(int minutes) {
    _ticker?.cancel();
    if (minutes == 0) {
      state = const SleepTimerState();
      return;
    }
    final secs = minutes * 60;
    state = SleepTimerState(totalSeconds: secs, remainingSeconds: secs);
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      final rem = state.remainingSeconds - 1;
      if (rem <= 0) {
        _ticker?.cancel();
        state = const SleepTimerState(); // expired — listeners pause audio
      } else {
        state = SleepTimerState(
            totalSeconds: state.totalSeconds, remainingSeconds: rem);
      }
    });
  }

  void cancel() {
    _ticker?.cancel();
    state = const SleepTimerState();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }
}

final sleepTimerProvider =
    StateNotifierProvider<SleepTimerNotifier, SleepTimerState>((ref) {
  return SleepTimerNotifier();
});
