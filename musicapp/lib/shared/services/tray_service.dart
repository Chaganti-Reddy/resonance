import 'dart:io';
import 'package:tray_manager/tray_manager.dart';
import 'package:window_manager/window_manager.dart';
import 'audio_playback_service.dart';

class TrayService with TrayListener, WindowListener {
  static final TrayService instance = TrayService._();
  TrayService._();

  AudioPlaybackService? _audio;
  bool _initialized = false;
  bool _closeToTray = true;

  Future<void> initialize(
    AudioPlaybackService audio, {
    bool closeToTray = true,
    bool isDark = true,
  }) async {
    if (_initialized) return;
    if (!Platform.isWindows && !Platform.isMacOS && !Platform.isLinux) return;
    _audio = audio;
    _closeToTray = closeToTray;
    _initialized = true;

    await windowManager.ensureInitialized();
    await windowManager.setPreventClose(true);
    windowManager.addListener(this);

    await _setIcon();
    await trayManager.setToolTip('Resonance');
    trayManager.addListener(this);
    await _updateMenu(isPlaying: false);

    audio.playingStream.listen((playing) => _updateMenu(isPlaying: playing));
  }

  void setCloseToTray(bool value) => _closeToTray = value;

  Future<void> updateTheme(bool isDark) async {}

  Future<void> _setIcon() async {
    if (Platform.isWindows) {
      await trayManager.setIcon('assets/app_icon.ico');
    } else {
      await trayManager.setIcon('assets/app_icon.png');
    }
  }

  Future<void> _updateMenu({required bool isPlaying}) async {
    final visible = await windowManager.isVisible();
    await trayManager.setContextMenu(Menu(items: [
      MenuItem(key: 'prev', label: 'Previous'),
      MenuItem(key: 'play_pause', label: isPlaying ? 'Pause' : 'Play'),
      MenuItem(key: 'next', label: 'Next'),
      MenuItem.separator(),
      MenuItem(
          key: 'toggle',
          label: visible ? 'Hide Resonance' : 'Show Resonance'),
      MenuItem.separator(),
      MenuItem(key: 'quit', label: 'Quit Resonance'),
    ]));
  }

  // ── WindowListener ────────────────────────────────────────────────────────

  @override
  void onWindowClose() async {
    if (_closeToTray) {
      await windowManager.hide();
      await _updateMenu(isPlaying: _audio?.isCurrentlyPlaying ?? false);
    } else {
      await windowManager.setPreventClose(false);
      exit(0);
    }
  }

  @override
  void onWindowEvent(String eventName) {}
  @override
  void onWindowFocus() {}
  @override
  void onWindowBlur() {}
  @override
  void onWindowMaximize() {}
  @override
  void onWindowUnmaximize() {}
  @override
  void onWindowMinimize() {}
  @override
  void onWindowRestore() {}
  @override
  void onWindowResize() {}
  @override
  void onWindowMove() {}
  @override
  void onWindowEnterFullScreen() {}
  @override
  void onWindowLeaveFullScreen() {}
  @override
  void onWindowDocked() {}
  @override
  void onWindowUndocked() {}
  @override
  void onWindowMoved() {}
  @override
  void onWindowResized() {}

  // ── TrayListener ──────────────────────────────────────────────────────────

  @override
  void onTrayIconMouseDown() async {
    final visible = await windowManager.isVisible();
    if (visible) {
      await windowManager.hide();
    } else {
      await windowManager.show();
      await windowManager.focus();
    }
    await _updateMenu(isPlaying: _audio?.isCurrentlyPlaying ?? false);
  }

  @override
  void onTrayIconRightMouseDown() {
    trayManager.popUpContextMenu();
  }

  @override
  void onTrayMenuItemClick(MenuItem menuItem) async {
    final a = _audio;
    switch (menuItem.key) {
      case 'prev':
        a?.skipPrevious(apiService: null);
      case 'play_pause':
        if (a?.isCurrentlyPlaying ?? false) {
          a?.pause();
        } else {
          a?.resume();
        }
      case 'next':
        a?.skipNext(apiService: null);
      case 'toggle':
        final visible = await windowManager.isVisible();
        if (visible) {
          await windowManager.hide();
        } else {
          await windowManager.show();
          await windowManager.focus();
        }
        await _updateMenu(isPlaying: a?.isCurrentlyPlaying ?? false);
      case 'quit':
        await windowManager.setPreventClose(false);
        exit(0);
    }
  }
}
