import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:hive_flutter/hive_flutter.dart';
import 'package:path_provider/path_provider.dart';
import '../models/song.dart';
import '../../core/constants/app_constants.dart';

class CacheService {
  static final CacheService _instance = CacheService._internal();
  factory CacheService() => _instance;
  CacheService._internal();

  late Box<String> _cacheBox;
  late Directory _cacheDir;
  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized) return;
    await Hive.initFlutter();
    _cacheBox = await Hive.openBox<String>(AppConstants.songCacheBox);
    if (!kIsWeb) {
      final appDir = await getApplicationDocumentsDirectory();
      _cacheDir = Directory('${appDir.path}/cached_songs');
      if (!_cacheDir.existsSync()) {
        await _cacheDir.create(recursive: true);
      }
    }
    _initialized = true;
  }

  String _cacheKey(Song song) => '${song.externalId}_${song.source}';

  bool isCached(Song song) {
    if (!_initialized || kIsWeb) return false;
    final key = _cacheKey(song);
    final path = _cacheBox.get(key);
    if (path == null) return false;
    return File(path).existsSync();
  }

  String? getCachedPath(Song song) {
    if (!_initialized || kIsWeb) return null;
    final key = _cacheKey(song);
    final path = _cacheBox.get(key);
    if (path == null) return null;
    final file = File(path);
    return file.existsSync() ? path : null;
  }

  Future<void> cacheSong(Song song, Uint8List bytes) async {
    await _ensureInitialized();
    final key = _cacheKey(song);
    final safeTitle = song.title.replaceAll(RegExp(r'[^\w\s-]'), '_');
    final fileName = '${key}_$safeTitle.mp3';
    final file = File('${_cacheDir.path}/$fileName');
    await file.writeAsBytes(bytes, flush: true);
    await _cacheBox.put(key, file.path);
  }

  Future<void> deleteCached(Song song) async {
    if (!_initialized || kIsWeb) return;
    final key = _cacheKey(song);
    final path = _cacheBox.get(key);
    if (path != null) {
      final file = File(path);
      if (file.existsSync()) await file.delete();
      await _cacheBox.delete(key);
    }
  }

  /// Total cache size in bytes
  Future<int> getCacheSize() async {
    await _ensureInitialized();
    if (!_cacheDir.existsSync()) return 0;
    int total = 0;
    await for (final entity in _cacheDir.list()) {
      if (entity is File) {
        try {
          total += await entity.length();
        } catch (_) {}
      }
    }
    return total;
  }

  /// Evict oldest files (LRU by last modified time) until cache is under maxBytes
  Future<void> clearOldCache({int maxBytes = 500 * 1024 * 1024}) async {
    await _ensureInitialized();
    if (!_cacheDir.existsSync()) return;

    // Collect all cached files with metadata
    final files = <_CacheEntry>[];
    for (final key in _cacheBox.keys) {
      final path = _cacheBox.get(key as String);
      if (path == null) continue;
      final file = File(path);
      if (!file.existsSync()) {
        await _cacheBox.delete(key);
        continue;
      }
      try {
        final stat = file.statSync();
        files.add(_CacheEntry(key: key, file: file, lastModified: stat.modified, size: stat.size));
      } catch (_) {}
    }

    // Sort oldest first
    files.sort((a, b) => a.lastModified.compareTo(b.lastModified));

    int total = files.fold(0, (sum, e) => sum + e.size);
    for (final entry in files) {
      if (total <= maxBytes) break;
      try {
        await entry.file.delete();
        await _cacheBox.delete(entry.key);
        total -= entry.size;
      } catch (_) {}
    }
  }

  Future<void> clearAll() async {
    await _ensureInitialized();
    if (_cacheDir.existsSync()) {
      await _cacheDir.delete(recursive: true);
      await _cacheDir.create(recursive: true);
    }
    await _cacheBox.clear();
  }

  Future<void> _ensureInitialized() async {
    if (!_initialized) await initialize();
  }
}

class _CacheEntry {
  final String key;
  final File file;
  final DateTime lastModified;
  final int size;

  const _CacheEntry({
    required this.key,
    required this.file,
    required this.lastModified,
    required this.size,
  });
}
