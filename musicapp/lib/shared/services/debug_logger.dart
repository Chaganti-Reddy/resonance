import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// File-based debug logger. Only active in debug builds on desktop.
/// Log file: {AppSupport}/resonance_debug_YYYY-MM-DD.log
/// All writes also go to debugPrint (IDE console).
class AppLogger {
  AppLogger._();

  static IOSink? _sink;
  static String? _logPath;

  static Future<void> init() async {
    if (!kDebugMode || kIsWeb) return;
    if (!Platform.isWindows && !Platform.isMacOS && !Platform.isLinux) return;
    try {
      final dir = await getApplicationSupportDirectory();
      final date = _date();
      final sep = Platform.pathSeparator;
      final file = File('${dir.path}${sep}resonance_debug_$date.log');
      _logPath = file.path;
      _sink = file.openWrite(mode: FileMode.append);
      _line('APP', '══════════════════════════════════════════');
      _line('APP', 'SESSION START');
      _line('APP', 'platform : ${Platform.operatingSystem} ${Platform.operatingSystemVersion}');
      _line('APP', 'log file : $_logPath');
      _line('APP', '══════════════════════════════════════════');
    } catch (e) {
      debugPrint('[AppLogger] init failed: $e');
    }
  }

  // ── Internal ─────────────────────────────────────────────────────────────────

  static String _date() {
    final n = DateTime.now();
    return '${n.year}-${_p(n.month)}-${_p(n.day)}';
  }

  static String _ts() {
    final n = DateTime.now();
    return '${_p(n.hour)}:${_p(n.minute)}:${_p(n.second)}.${n.millisecond.toString().padLeft(3, '0')}';
  }

  static String _p(int v) => v.toString().padLeft(2, '0');

  static void _line(String tag, String msg) {
    final line = '[${_ts()}] [$tag] $msg';
    debugPrint(line);
    _sink?.writeln(line);
  }

  // ── Public API ────────────────────────────────────────────────────────────────

  static void log(String tag, String msg) {
    if (!kDebugMode) return;
    _line(tag, msg);
  }

  static void api(String msg) => log('API  ', msg);

  static void search(String msg) => log('SRCH ', msg);

  static void feed(String msg) => log('FEED ', msg);

  static void onboarding(String msg) => log('ONBD ', msg);

  static void player(String msg) => log('PLAY ', msg);

  static void error(String tag, String msg, [Object? err]) {
    log('ERR:$tag', err != null ? '$msg  →  $err' : msg);
  }

  static String? get logPath => _logPath;

  static Future<void> flush() async => _sink?.flush();

  static Future<void> close() async {
    _line('APP', 'SESSION END');
    await _sink?.flush();
    await _sink?.close();
    _sink = null;
  }
}
