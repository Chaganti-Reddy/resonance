import 'dart:async';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import '../models/song.dart';
import 'api_service.dart';
import 'cache_service.dart';

class _DownloadTask {
  final Song song;
  final ApiService api;
  final CacheService cache;
  final Completer<void> completer;

  _DownloadTask({
    required this.song,
    required this.api,
    required this.cache,
    required this.completer,
  });
}

class DownloadService {
  static final DownloadService _instance = DownloadService._internal();
  factory DownloadService() => _instance;
  DownloadService._internal();

  final _progressController = StreamController<double>.broadcast();
  final _completionController = StreamController<Song>.broadcast();
  final _queue = <_DownloadTask>[];
  bool _isProcessing = false;

  /// Emits download progress from 0.0 to 1.0 for the current download
  Stream<double> get downloadProgress => _progressController.stream;

  /// Emits a Song when its download completes
  Stream<Song> get onDownloadComplete => _completionController.stream;

  /// Queue a song for download. Returns a Future that completes when done.
  Future<void> downloadSong(Song song, ApiService api, CacheService cache) {
    // Skip if already cached
    if (cache.isCached(song)) return Future.value();

    final completer = Completer<void>();
    _queue.add(_DownloadTask(
      song: song,
      api: api,
      cache: cache,
      completer: completer,
    ));
    _processQueue();
    return completer.future;
  }

  void _processQueue() {
    if (_isProcessing || _queue.isEmpty) return;
    _isProcessing = true;
    _processNext();
  }

  Future<void> _processNext() async {
    if (_queue.isEmpty) {
      _isProcessing = false;
      return;
    }

    final task = _queue.first;
    try {
      await _executeDownload(task);
      task.completer.complete();
      _completionController.add(task.song);
    } catch (e) {
      task.completer.completeError(e);
    } finally {
      _queue.removeAt(0);
      _processNext();
    }
  }

  Future<void> _executeDownload(_DownloadTask task) async {
    // Get the stream URL from the API
    final streamUrl = await task.api.getStreamUrl(
      task.song.externalId,
      task.song.source,
    );

    // Download the audio bytes
    final dio = Dio();
    _progressController.add(0.0);

    final response = await dio.get<List<int>>(
      streamUrl,
      options: Options(
        responseType: ResponseType.bytes,
        receiveTimeout: const Duration(minutes: 10),
      ),
      onReceiveProgress: (received, total) {
        if (total > 0) {
          _progressController.add(received / total);
        }
      },
    );

    if (response.data == null) {
      throw const ApiException(message: 'Empty response when downloading');
    }

    final bytes = Uint8List.fromList(response.data!);
    await task.cache.cacheSong(task.song, bytes);
    _progressController.add(1.0);
  }

  /// Check if a song is currently queued for download
  bool isQueued(Song song) {
    return _queue.any((t) => t.song == song);
  }

  /// Cancel a queued download (has no effect if already in progress)
  void cancelDownload(Song song) {
    _queue.removeWhere((t) => t.song == song && t != _queue.firstOrNull);
  }

  int get queueLength => _queue.length;

  void dispose() {
    _progressController.close();
    _completionController.close();
  }
}
