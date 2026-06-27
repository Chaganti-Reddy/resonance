// Web stub — no tray on web
import 'audio_playback_service.dart';

class TrayService {
  static final TrayService instance = TrayService._();
  TrayService._();
  Future<void> initialize(AudioPlaybackService audio,
      {bool closeToTray = true, bool isDark = true}) async {}
  void setCloseToTray(bool value) {}
  Future<void> updateTheme(bool isDark) async {}
}
