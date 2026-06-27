import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:just_audio/just_audio.dart';
import 'package:rxdart/rxdart.dart';
import '../models/song.dart';
import 'api_service.dart';
import 'cache_service.dart';

enum AudioRepeatMode { none, one, all }

class AudioPlaybackService {
  final AudioPlayer _player = AudioPlayer();
  final CacheService _cacheService = CacheService();

  List<Song> _queue = [];
  List<Song> _originalQueue = [];
  int _currentIndex = 0;
  bool _shuffleEnabled = false;
  AudioRepeatMode _repeatMode = AudioRepeatMode.none;

  final _currentSongSubject = BehaviorSubject<Song?>.seeded(null);
  final _queueSubject = BehaviorSubject<List<Song>>.seeded([]);

  // ─── Public state ──────────────────────────────────────────────────────────

  Song? get currentSong => _currentSongSubject.valueOrNull;
  List<Song> get queue => List.unmodifiable(_queue);
  int get currentIndex => _currentIndex;
  bool get shuffleEnabled => _shuffleEnabled;
  AudioRepeatMode get repeatMode => _repeatMode;

  // ─── Streams ───────────────────────────────────────────────────────────────

  Stream<Song?> get currentSongStream => _currentSongSubject.stream;
  Stream<PlayerState> get playerStateStream => _player.playerStateStream;
  Stream<Duration> get positionStream => _player.positionStream;
  Stream<Duration?> get durationStream => _player.durationStream;
  Stream<bool> get playingStream => _player.playingStream;
  bool get isCurrentlyPlaying => _player.playing;
  Stream<List<Song>> get queueStream => _queueSubject.stream;

  Stream<int?> get currentIndexStream =>
      _player.currentIndexStream.map((_) => _currentIndex);

  // ─── Playback ──────────────────────────────────────────────────────────────

  Future<void> playSong(Song song, {ApiService? apiService}) async {
    _queue = [song];
    _originalQueue = [song];
    _currentIndex = 0;
    _queueSubject.add(List.unmodifiable(_queue));
    await _loadAndPlay(song, apiService: apiService);
  }

  Future<void> playQueue(
    List<Song> songs, {
    int startIndex = 0,
    ApiService? apiService,
  }) async {
    if (songs.isEmpty) return;
    _originalQueue = List.from(songs);
    _queue = List.from(songs);
    _currentIndex = startIndex.clamp(0, songs.length - 1);

    if (_shuffleEnabled) {
      _shuffleQueue(keepCurrentAtIndex: _currentIndex);
    }

    _queueSubject.add(List.unmodifiable(_queue));
    await _loadAndPlay(_queue[_currentIndex], apiService: apiService);
  }

  Future<void> _loadAndPlay(Song song, {ApiService? apiService}) async {
    _currentSongSubject.add(song);

    try {
      AudioSource source;

      // Try cached file first
      final cachedPath = _cacheService.getCachedPath(song);
      if (cachedPath != null) {
        source = AudioSource.uri(Uri.file(cachedPath),
            tag: _mediaItemFromSong(song));
      } else if (song.source == 'local') {
        // Local file: externalId is the on-device file path
        final uri = kIsWeb
            ? Uri.parse(song.externalId)
            : Uri.file(song.externalId);
        source = AudioSource.uri(uri, tag: _mediaItemFromSong(song));
      } else if (song.streamUrl != null && song.streamUrl!.isNotEmpty) {
        source = AudioSource.uri(Uri.parse(song.streamUrl!),
            tag: _mediaItemFromSong(song));
      } else if (apiService != null) {
        final url =
            await apiService.getStreamUrl(song.externalId, song.source);
        source = AudioSource.uri(Uri.parse(url),
            tag: _mediaItemFromSong(song));
      } else {
        throw Exception(
            'No stream URL available and no ApiService provided for ${song.title}');
      }

      await _player.setAudioSource(source);
      await _player.play();

      // Auto-advance when track ends
      _player.playerStateStream.listen((state) {
        if (state.processingState == ProcessingState.completed) {
          _handleTrackEnd();
        }
      });
    } catch (e) {
      // Propagate but allow UI to handle
      rethrow;
    }
  }

  void _handleTrackEnd() {
    switch (_repeatMode) {
      case AudioRepeatMode.one:
        _player.seek(Duration.zero);
        _player.play();
      case AudioRepeatMode.all:
        if (_currentIndex < _queue.length - 1) {
          skipNext();
        } else {
          _currentIndex = 0;
          _loadAndPlay(_queue[0]);
        }
      case AudioRepeatMode.none:
        if (_currentIndex < _queue.length - 1) {
          skipNext();
        }
        // else stop naturally
    }
  }

  Future<void> pause() async {
    await _player.pause();
  }

  Future<void> resume() async {
    await _player.play();
  }

  Future<void> seek(Duration position) async {
    await _player.seek(position);
  }

  Future<void> skipNext({ApiService? apiService}) async {
    if (_queue.isEmpty) return;
    if (_currentIndex < _queue.length - 1) {
      _currentIndex++;
    } else if (_repeatMode == AudioRepeatMode.all) {
      _currentIndex = 0;
    } else {
      return;
    }
    await _loadAndPlay(_queue[_currentIndex], apiService: apiService);
  }

  Future<void> skipPrevious({ApiService? apiService}) async {
    if (_queue.isEmpty) return;
    // If more than 3 seconds in, restart current song
    if (_player.position.inSeconds > 3) {
      await _player.seek(Duration.zero);
      return;
    }
    if (_currentIndex > 0) {
      _currentIndex--;
    } else if (_repeatMode == AudioRepeatMode.all) {
      _currentIndex = _queue.length - 1;
    } else {
      await _player.seek(Duration.zero);
      return;
    }
    await _loadAndPlay(_queue[_currentIndex], apiService: apiService);
  }

  Future<void> addToQueue(Song song) async {
    _queue.add(song);
    _originalQueue.add(song);
    _queueSubject.add(List.unmodifiable(_queue));
  }

  Future<void> removeFromQueue(int index) async {
    if (index < 0 || index >= _queue.length) return;
    if (index == _currentIndex) {
      // Skip to next before removing
      if (_queue.length > 1) {
        await skipNext();
      }
    }
    _queue.removeAt(index);
    _originalQueue.removeWhere((s) => s == _queue.elementAtOrNull(index));
    if (index < _currentIndex) _currentIndex--;
    _queueSubject.add(List.unmodifiable(_queue));
  }

  Future<void> moveQueueItem(int from, int to) async {
    if (from < 0 || from >= _queue.length) return;
    if (to < 0 || to >= _queue.length) return;
    final song = _queue.removeAt(from);
    _queue.insert(to, song);

    // Update currentIndex
    if (from == _currentIndex) {
      _currentIndex = to;
    } else if (from < _currentIndex && to >= _currentIndex) {
      _currentIndex--;
    } else if (from > _currentIndex && to <= _currentIndex) {
      _currentIndex++;
    }

    _queueSubject.add(List.unmodifiable(_queue));
  }

  void toggleShuffle() {
    _shuffleEnabled = !_shuffleEnabled;
    if (_shuffleEnabled) {
      _shuffleQueue(keepCurrentAtIndex: _currentIndex);
    } else {
      // Restore original order, keep current song at correct position
      final currentSong = _queue.elementAtOrNull(_currentIndex);
      _queue = List.from(_originalQueue);
      if (currentSong != null) {
        _currentIndex = _queue.indexOf(currentSong);
        if (_currentIndex < 0) _currentIndex = 0;
      }
    }
    _queueSubject.add(List.unmodifiable(_queue));
  }

  void _shuffleQueue({int keepCurrentAtIndex = 0}) {
    if (_queue.isEmpty) return;
    final current = _queue[keepCurrentAtIndex];
    final rest = List<Song>.from(_queue)..removeAt(keepCurrentAtIndex);
    rest.shuffle();
    _queue = [current, ...rest];
    _currentIndex = 0;
  }

  void cycleAudioRepeatMode() {
    switch (_repeatMode) {
      case AudioRepeatMode.none:
        _repeatMode = AudioRepeatMode.all;
      case AudioRepeatMode.all:
        _repeatMode = AudioRepeatMode.one;
      case AudioRepeatMode.one:
        _repeatMode = AudioRepeatMode.none;
    }
  }

  Future<void> setVolume(double volume) async {
    await _player.setVolume(volume.clamp(0.0, 1.0));
  }

  double get volume => _player.volume;

  Future<void> dispose() async {
    await _currentSongSubject.close();
    await _queueSubject.close();
    await _player.dispose();
  }

  // ─── Media item helper ─────────────────────────────────────────────────────

  Map<String, dynamic> _mediaItemFromSong(Song song) {
    return {
      'id': song.externalId,
      'title': song.title,
      'artist': song.artist,
      'album': song.album ?? '',
      'artUri': song.thumbnailUrl,
      'duration': Duration(seconds: song.duration),
    };
  }
}
