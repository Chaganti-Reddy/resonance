class AppConstants {
  AppConstants._();

  // Cache
  static const int defaultCacheSizeMb = 500;
  static const int maxCacheSizeMb = 5000;
  static const int minCacheSizeMb = 100;

  // Audio quality options
  static const List<String> audioQualityOptions = ['low', 'medium', 'high'];
  static const Map<String, String> audioQualityLabels = {
    'low': 'Low (96 kbps)',
    'medium': 'Medium (160 kbps)',
    'high': 'High (320 kbps)',
  };

  // Crossfade
  static const double defaultCrossfadeDuration = 0.0;
  static const double maxCrossfadeDuration = 12.0;
  static const double minCrossfadeDuration = 0.0;

  // Sleep timer options (minutes; 0 = off)
  static const List<int> sleepTimerOptions = [0, 5, 10, 15, 20, 30, 45, 60, 90];

  // Equalizer bands (center frequencies in Hz)
  static const List<double> equalizerBandFrequencies = [60, 230, 910, 3000, 14000];
  static const double equalizerGainMin = -12.0;
  static const double equalizerGainMax = 12.0;
  static const List<double> defaultEqualizerBands = [0.0, 0.0, 0.0, 0.0, 0.0];

  // Equalizer presets
  static const Map<String, List<double>> equalizerPresets = {
    'Flat': [0.0, 0.0, 0.0, 0.0, 0.0],
    'Bass Boost': [6.0, 4.0, 0.0, -2.0, -2.0],
    'Treble Boost': [-2.0, 0.0, 2.0, 4.0, 6.0],
    'Pop': [1.0, 3.0, 5.0, 3.0, 1.0],
    'Rock': [5.0, 3.0, -1.0, 3.0, 5.0],
    'Jazz': [3.0, 1.0, 2.0, 3.0, 3.0],
    'Classical': [4.0, 2.0, 0.0, 2.0, 4.0],
    'Hip-Hop': [5.0, 4.0, 1.0, 0.0, 2.0],
    'Electronic': [4.0, 3.0, 0.0, 3.0, 4.0],
  };

  // Pagination
  static const int defaultPageSize = 50;
  static const int searchResultsLimit = 20;
  static const int historyLimit = 100;
  static const int radioSongsLimit = 25;

  // Hive box names
  static const String songCacheBox = 'song_cache';
  static const String settingsBox = 'settings';
  static const String podcastCacheBox = 'podcast_cache';

  // SharedPreferences keys
  static const String prefAudioQuality = 'audio_quality';
  static const String prefWifiOnlyDownload = 'wifi_only_download';
  static const String prefAutoDownloadLiked = 'auto_download_liked';
  static const String prefCacheSizeMb = 'cache_size_mb';
  static const String prefCrossfadeDuration = 'crossfade_duration';
  static const String prefShowLyricsDefault = 'show_lyrics_default';
  static const String prefTheme = 'theme';
  static const String prefEqualizerBands = 'equalizer_bands';
  static const String prefCloseToTray = 'close_to_tray';
  static const String prefBackendUrl = 'backend_url';
  static const String prefLocalMusicPath = 'local_music_path';
  static const String prefHasCompletedOnboarding = 'has_completed_onboarding';

  // Misc
  static const Duration networkTimeout = Duration(seconds: 30);
  static const Duration streamUrlCacheDuration = Duration(hours: 1);
  static const int minPlayDurationForHistory = 30; // seconds
}
