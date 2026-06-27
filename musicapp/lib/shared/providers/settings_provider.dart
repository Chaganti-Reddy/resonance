import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/constants/app_constants.dart';

class AppSettings {
  final String audioQuality; // 'low' | 'medium' | 'high'
  final bool wifiOnlyDownload;
  final bool autoDownloadLiked;
  final int cacheSizeMb;
  final double crossfadeDuration; // seconds 0–12
  final bool showLyricsDefault;
  final String theme; // 'dark' | 'amoled'
  final List<double> equalizerBands; // 5-band gains in dB
  final bool closeToTray; // Windows: minimize to tray on X, vs quit
  final String backendUrl; // FastAPI backend base URL
  final String localMusicPath;

  const AppSettings({
    this.audioQuality = 'high',
    this.wifiOnlyDownload = true,
    this.autoDownloadLiked = false,
    this.cacheSizeMb = AppConstants.defaultCacheSizeMb,
    this.crossfadeDuration = AppConstants.defaultCrossfadeDuration,
    this.showLyricsDefault = false,
    this.theme = 'dark',
    this.equalizerBands = const [0.0, 0.0, 0.0, 0.0, 0.0],
    this.closeToTray = true,
    this.backendUrl = 'http://localhost:8000',
    this.localMusicPath = '',
  });

  AppSettings copyWith({
    String? audioQuality,
    bool? wifiOnlyDownload,
    bool? autoDownloadLiked,
    int? cacheSizeMb,
    double? crossfadeDuration,
    bool? showLyricsDefault,
    String? theme,
    List<double>? equalizerBands,
    bool? closeToTray,
    String? backendUrl,
    String? localMusicPath,
  }) {
    return AppSettings(
      audioQuality: audioQuality ?? this.audioQuality,
      wifiOnlyDownload: wifiOnlyDownload ?? this.wifiOnlyDownload,
      autoDownloadLiked: autoDownloadLiked ?? this.autoDownloadLiked,
      cacheSizeMb: cacheSizeMb ?? this.cacheSizeMb,
      crossfadeDuration: crossfadeDuration ?? this.crossfadeDuration,
      showLyricsDefault: showLyricsDefault ?? this.showLyricsDefault,
      theme: theme ?? this.theme,
      equalizerBands: equalizerBands ?? this.equalizerBands,
      closeToTray: closeToTray ?? this.closeToTray,
      backendUrl: backendUrl ?? this.backendUrl,
      localMusicPath: localMusicPath ?? this.localMusicPath,
    );
  }

  @override
  String toString() => 'AppSettings(quality: $audioQuality, theme: $theme)';
}

class SettingsNotifier extends StateNotifier<AppSettings> {
  SharedPreferences? _prefs;

  SettingsNotifier() : super(const AppSettings()) {
    _load();
  }

  Future<void> _load() async {
    _prefs = await SharedPreferences.getInstance();
    state = AppSettings(
      audioQuality: _prefs!.getString(AppConstants.prefAudioQuality) ?? 'high',
      wifiOnlyDownload: _prefs!.getBool(AppConstants.prefWifiOnlyDownload) ?? true,
      autoDownloadLiked: _prefs!.getBool(AppConstants.prefAutoDownloadLiked) ?? false,
      cacheSizeMb: _prefs!.getInt(AppConstants.prefCacheSizeMb) ?? AppConstants.defaultCacheSizeMb,
      crossfadeDuration: _prefs!.getDouble(AppConstants.prefCrossfadeDuration) ?? 0.0,
      showLyricsDefault: _prefs!.getBool(AppConstants.prefShowLyricsDefault) ?? false,
      theme: _prefs!.getString(AppConstants.prefTheme) ?? 'dark',
      equalizerBands: _prefs!
              .getStringList(AppConstants.prefEqualizerBands)
              ?.map(double.parse)
              .toList() ??
          List.filled(5, 0.0),
      closeToTray: _prefs!.getBool(AppConstants.prefCloseToTray) ?? true,
      backendUrl: _prefs!.getString(AppConstants.prefBackendUrl) ?? 'http://localhost:8000',
      localMusicPath: _prefs!.getString(AppConstants.prefLocalMusicPath) ?? '',
    );
  }

  Future<void> setAudioQuality(String quality) async {
    state = state.copyWith(audioQuality: quality);
    await _prefs?.setString(AppConstants.prefAudioQuality, quality);
  }

  Future<void> setWifiOnlyDownload(bool value) async {
    state = state.copyWith(wifiOnlyDownload: value);
    await _prefs?.setBool(AppConstants.prefWifiOnlyDownload, value);
  }

  Future<void> setAutoDownloadLiked(bool value) async {
    state = state.copyWith(autoDownloadLiked: value);
    await _prefs?.setBool(AppConstants.prefAutoDownloadLiked, value);
  }

  Future<void> setCacheSizeMb(int mb) async {
    state = state.copyWith(cacheSizeMb: mb);
    await _prefs?.setInt(AppConstants.prefCacheSizeMb, mb);
  }

  Future<void> setCrossfadeDuration(double seconds) async {
    state = state.copyWith(crossfadeDuration: seconds);
    await _prefs?.setDouble(AppConstants.prefCrossfadeDuration, seconds);
  }

  Future<void> setShowLyricsDefault(bool value) async {
    state = state.copyWith(showLyricsDefault: value);
    await _prefs?.setBool(AppConstants.prefShowLyricsDefault, value);
  }

  Future<void> setTheme(String theme) async {
    state = state.copyWith(theme: theme);
    await _prefs?.setString(AppConstants.prefTheme, theme);
  }

  Future<void> setEqualizerBands(List<double> bands) async {
    state = state.copyWith(equalizerBands: bands);
    await _prefs?.setStringList(
      AppConstants.prefEqualizerBands,
      bands.map((b) => b.toString()).toList(),
    );
  }

  Future<void> setEqualizerBand(int index, double value) async {
    final bands = List<double>.from(state.equalizerBands);
    bands[index] = value.clamp(
        AppConstants.equalizerGainMin, AppConstants.equalizerGainMax);
    await setEqualizerBands(bands);
  }

  Future<void> resetEqualizer() async {
    await setEqualizerBands(List.filled(5, 0.0));
  }

  Future<void> setCloseToTray(bool value) async {
    state = state.copyWith(closeToTray: value);
    await _prefs?.setBool(AppConstants.prefCloseToTray, value);
  }

  Future<void> setBackendUrl(String url) async {
    final trimmed = url.trim().replaceAll(RegExp(r'/$'), ''); // strip trailing slash
    state = state.copyWith(backendUrl: trimmed);
    await _prefs?.setString(AppConstants.prefBackendUrl, trimmed);
  }

  Future<void> setLocalMusicPath(String path) async {
    state = state.copyWith(localMusicPath: path);
    await _prefs?.setString(AppConstants.prefLocalMusicPath, path);
  }

  Future<void> resetToDefaults() async {
    final backendUrl = state.backendUrl; // keep backend URL and local path
    final localPath = state.localMusicPath;
    await _prefs?.clear();
    state = AppSettings(backendUrl: backendUrl, localMusicPath: localPath);
    await _prefs?.setString(AppConstants.prefBackendUrl, backendUrl);
    await _prefs?.setString(AppConstants.prefLocalMusicPath, localPath);
  }
}

final settingsProvider =
    StateNotifierProvider<SettingsNotifier, AppSettings>((ref) {
  return SettingsNotifier();
});

final themeModeProvider = Provider<ThemeMode>((ref) {
  final t = ref.watch(settingsProvider).theme;
  return switch (t) {
    'light' => ThemeMode.light,
    'system' => ThemeMode.system,
    _ => ThemeMode.dark, // 'dark' and 'amoled' both use dark
  };
});
