import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/providers/auth_provider.dart';
import '../../shared/providers/library_provider.dart';
import '../../shared/providers/settings_provider.dart';
import '../../shared/providers/sleep_timer_provider.dart';
import '../../shared/services/cache_service.dart';
import '../../shared/widgets/custom_image.dart';
import '../../core/utils/app_layout.dart';
import '../../shared/widgets/glass_widgets.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    final sleepTimer = ref.watch(sleepTimerProvider);
    final country = ref.watch(userCountryProvider);

    return Scaffold(
      backgroundColor: AppColors.kBackground,
      body: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: AppLayout.isDesktop(context) ? 700.0 : double.infinity,
          ),
          child: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            backgroundColor: AppColors.kBackground,
            surfaceTintColor: Colors.transparent,
            title: const Text('Settings', style: AppTextStyles.titleLarge),
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
              onPressed: () => context.pop(),
            ),
          ),
          SliverList(
            delegate: SliverChildListDelegate([
              // ── Recommendations ────────────────────────────────
              const _SectionTitle('Recommendations'),
              _SettingsTile(
                icon: Icons.language_rounded,
                iconColor: const Color(0xFF5E5CE6),
                label: 'Music Region',
                value: country == null || country.isEmpty
                    ? 'Global'
                    : (_kCountries
                            .where((c) => c.$1 == country)
                            .firstOrNull
                            ?.$2 ??
                        country),
                onTap: () => _pickCountry(context, ref, country),
              ),

              // ── Audio ──────────────────────────────────────────
              const _SectionTitle('Audio'),
              _SettingsTile(
                icon: Icons.high_quality_rounded,
                iconColor: const Color(0xFF30D158),
                label: 'Streaming Quality',
                value: _qualityLabel(settings.audioQuality),
                onTap: () => _pickAudioQuality(context, ref, notifier),
              ),
              _ToggleTile(
                icon: Icons.tune_rounded,
                iconColor: const Color(0xFFFF9F0A),
                label: 'Crossfade',
                subtitle:
                    settings.crossfadeDuration > 0
                        ? '${settings.crossfadeDuration.toStringAsFixed(0)}s between tracks'
                        : 'Disabled',
                value: settings.crossfadeDuration > 0,
                onChanged: (v) =>
                    notifier.setCrossfadeDuration(v ? 5.0 : 0.0),
              ),
              if (settings.crossfadeDuration > 0)
                Padding(
                  padding:
                      const EdgeInsets.fromLTRB(20, 0, 20, 8),
                  child: Row(
                    children: [
                      Text('1s',
                          style: AppTextStyles.labelSmall
                              .copyWith(color: AppColors.kTextTertiary)),
                      Expanded(
                        child: Slider(
                          value: settings.crossfadeDuration,
                          min: 1,
                          max: 12,
                          divisions: 11,
                          activeColor: AppColors.kAccent,
                          onChanged: (v) =>
                              notifier.setCrossfadeDuration(v),
                        ),
                      ),
                      Text('12s',
                          style: AppTextStyles.labelSmall
                              .copyWith(color: AppColors.kTextTertiary)),
                    ],
                  ),
                ),
              _SettingsTile(
                icon: Icons.equalizer_rounded,
                iconColor: const Color(0xFF0A84FF),
                label: 'Equalizer',
                onTap: () => context.push('/settings/equalizer'),
              ),
              _ToggleTile(
                icon: Icons.lyrics_rounded,
                iconColor: const Color(0xFFBF5AF2),
                label: 'Show Lyrics by Default',
                value: settings.showLyricsDefault,
                onChanged: (v) => notifier.setShowLyricsDefault(v),
              ),

              // ── Sleep Timer ────────────────────────────────────
              const _SectionTitle('Sleep Timer'),
              _SettingsTile(
                icon: Icons.bedtime_rounded,
                iconColor: const Color(0xFF5E5CE6),
                label: 'Sleep Timer',
                value: sleepTimer.isActive
                    ? 'Active — ${sleepTimer.display}'
                    : 'Off',
                onTap: () => _pickSleepTimer(context, ref),
              ),
              if (sleepTimer.isActive)
                Padding(
                  padding:
                      const EdgeInsets.fromLTRB(20, 4, 20, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      LinearProgressIndicator(
                        value: sleepTimer.progress,
                        color: const Color(0xFF5E5CE6),
                        backgroundColor: AppColors.kSurface3,
                        borderRadius: BorderRadius.circular(2),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment:
                            MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Pausing in ${sleepTimer.display}',
                              style: AppTextStyles.labelSmall.copyWith(
                                  color: AppColors.kTextSecondary)),
                          GestureDetector(
                            onTap: () => ref
                                .read(sleepTimerProvider.notifier)
                                .cancel(),
                            child: Text('Cancel',
                                style: AppTextStyles.labelSmall.copyWith(
                                    color: AppColors.kAccent,
                                    fontWeight: FontWeight.w600)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

              // ── Downloads ──────────────────────────────────────
              const _SectionTitle('Downloads & Cache'),
              _ToggleTile(
                icon: Icons.wifi_rounded,
                iconColor: const Color(0xFF0A84FF),
                label: 'Download on Wi-Fi only',
                value: settings.wifiOnlyDownload,
                onChanged: (v) => notifier.setWifiOnlyDownload(v),
              ),
              _ToggleTile(
                icon: Icons.download_for_offline_rounded,
                iconColor: const Color(0xFF30D158),
                label: 'Auto-download liked songs',
                value: settings.autoDownloadLiked,
                onChanged: (v) => notifier.setAutoDownloadLiked(v),
              ),
              _SettingsTile(
                icon: Icons.storage_rounded,
                iconColor: const Color(0xFFFF9F0A),
                label: 'Max Cache Size',
                value: settings.cacheSizeMb >= 1024
                    ? '${settings.cacheSizeMb ~/ 1024} GB'
                    : '${settings.cacheSizeMb} MB',
                onTap: () => _pickCacheSize(context, ref, notifier),
              ),
              _SettingsTile(
                icon: Icons.cleaning_services_rounded,
                iconColor: const Color(0xFFFF453A),
                label: 'Clear App Cache',
                value: 'Downloaded audio & images',
                onTap: () => _clearCache(context),
              ),

              // ── Desktop (Windows / macOS / Linux only) ────────
              if (!kIsWeb && (Platform.isWindows || Platform.isMacOS || Platform.isLinux)) ...[
                const _SectionTitle('Desktop'),
                _ToggleTile(
                  icon: Icons.minimize_rounded,
                  iconColor: const Color(0xFF636366),
                  label: 'Close to Tray',
                  subtitle: settings.closeToTray
                      ? 'X hides to system tray'
                      : 'X quits the app',
                  value: settings.closeToTray,
                  onChanged: (v) => notifier.setCloseToTray(v),
                ),
              ],

              // ── Advanced ───────────────────────────────────────
              const _SectionTitle('Advanced'),
              _SettingsTile(
                icon: Icons.folder_rounded,
                iconColor: const Color(0xFFFF9F0A),
                label: 'Local Music Folder',
                value: settings.localMusicPath.isEmpty
                    ? 'Not set'
                    : settings.localMusicPath,
                onTap: () => _editLocalMusicPath(context, ref, notifier, settings.localMusicPath),
              ),
              _SettingsTile(
                icon: Icons.dns_rounded,
                iconColor: const Color(0xFF0A84FF),
                label: 'Backend Server URL',
                value: settings.backendUrl,
                onTap: () => _editBackendUrl(context, ref, notifier, settings.backendUrl),
              ),

              // ── Appearance ─────────────────────────────────────
              const _SectionTitle('Appearance'),
              _SettingsTile(
                icon: _themeIcon(settings.theme),
                iconColor: const Color(0xFF636366),
                label: 'Theme',
                value: _themeLabel(settings.theme),
                onTap: () => _pickTheme(context, ref, notifier),
              ),

              // ── About ──────────────────────────────────────────
              const _SectionTitle('About'),
              const _SettingsTile(
                icon: Icons.music_note_rounded,
                iconColor: AppColors.kAccent,
                label: 'Resonance',
                value: '1.0.0',
              ),
              _SettingsTile(
                icon: Icons.privacy_tip_outlined,
                iconColor: const Color(0xFF636366),
                label: 'Privacy Policy',
                onTap: () {},
              ),

              // ── Reset ─────────────────────────────────────────
              const _SectionTitle('Reset'),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                child: Material(
                  color: const Color(0xFFFF9F0A).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => _resetSettings(context, ref, notifier),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 16),
                      child: Row(
                        children: [
                          const Icon(Icons.restore_rounded,
                              color: Color(0xFFFF9F0A), size: 22),
                          const SizedBox(width: 14),
                          Text('Reset All Settings',
                              style: AppTextStyles.titleSmall.copyWith(
                                  color: const Color(0xFFFF9F0A))),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // ── Account ────────────────────────────────────────
              const _SectionTitle('Account'),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                child: Material(
                  color: Colors.red.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () async {
                      final confirmed = await _confirmSignOut(context);
                      if (confirmed && context.mounted) {
                        await ref
                            .read(supabaseServiceProvider)
                            .signOut();
                        if (context.mounted) context.go('/login');
                      }
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 16),
                      child: Row(
                        children: [
                          const Icon(Icons.logout_rounded,
                              color: Colors.redAccent, size: 22),
                          const SizedBox(width: 14),
                          Text('Sign Out',
                              style: AppTextStyles.titleSmall
                                  .copyWith(color: Colors.redAccent)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 120),
            ]),
          ),
        ],
      ),
        ),
      ),
    );
  }

  Future<bool> _confirmSignOut(BuildContext context) async {
    return await showDialog<bool>(
          context: context,
          builder: (_) => AlertDialog(
            backgroundColor: AppColors.kSurface,
            title: const Text('Sign Out', style: AppTextStyles.titleLarge),
            content: Text('Are you sure you want to sign out?',
                style: AppTextStyles.bodyMedium
                    .copyWith(color: AppColors.kTextSecondary)),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text('Cancel',
                    style: AppTextStyles.labelLarge
                        .copyWith(color: AppColors.kTextSecondary)),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text('Sign Out',
                    style: AppTextStyles.labelLarge
                        .copyWith(color: Colors.redAccent)),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _clearCache(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.kSurface,
        title: const Text('Clear App Cache', style: AppTextStyles.titleLarge),
        content: Text(
            'This will delete all downloaded audio files and clear the image cache. Streamed music will still work.',
            style:
                AppTextStyles.bodyMedium.copyWith(color: AppColors.kTextSecondary)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text('Cancel',
                  style: AppTextStyles.labelLarge
                      .copyWith(color: AppColors.kTextSecondary))),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text('Clear',
                  style: AppTextStyles.labelLarge
                      .copyWith(color: const Color(0xFFFF453A)))),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await Future.wait([
      CacheService().clearAll(),
      artworkCacheManager.emptyCache(),
    ]);
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Cache cleared', style: AppTextStyles.bodyMedium),
          backgroundColor: AppColors.kSurface2,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _resetSettings(
      BuildContext context, WidgetRef ref, SettingsNotifier notifier) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.kSurface,
        title: const Text('Reset All Settings', style: AppTextStyles.titleLarge),
        content: Text(
            'All app settings will be restored to defaults. Your backend URL and local music path will be kept.',
            style:
                AppTextStyles.bodyMedium.copyWith(color: AppColors.kTextSecondary)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text('Cancel',
                  style: AppTextStyles.labelLarge
                      .copyWith(color: AppColors.kTextSecondary))),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text('Reset',
                  style: AppTextStyles.labelLarge
                      .copyWith(color: const Color(0xFFFF9F0A)))),
        ],
      ),
    );
    if (confirmed != true) return;
    await notifier.resetToDefaults();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Settings reset to defaults', style: AppTextStyles.bodyMedium),
          backgroundColor: AppColors.kSurface2,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _editLocalMusicPath(BuildContext context, WidgetRef ref,
      SettingsNotifier notifier, String current) {
    final ctrl = TextEditingController(text: current);
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.kSurface,
        title: const Text('Local Music Folder', style: AppTextStyles.titleMedium),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Path to a folder of audio files on this device.\n'
              'The backend will scan it for MP3, FLAC, OGG, M4A, WAV files.\n\n'
              'Example: C:\\Users\\you\\Music',
              style: AppTextStyles.bodySmall
                  .copyWith(color: AppColors.kTextSecondary),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: ctrl,
              autofocus: true,
              style: AppTextStyles.bodyMedium,
              cursorColor: AppColors.kAccent,
              decoration: InputDecoration(
                hintText: 'C:\\Users\\you\\Music',
                hintStyle: AppTextStyles.bodyMedium
                    .copyWith(color: AppColors.kTextTertiary),
                filled: true,
                fillColor: AppColors.kSurface2,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel',
                style: AppTextStyles.labelLarge
                    .copyWith(color: AppColors.kTextSecondary)),
          ),
          TextButton(
            onPressed: () {
              notifier.setLocalMusicPath(ctrl.text.trim());
              Navigator.pop(context);
            },
            child: Text('Save',
                style: AppTextStyles.labelLarge
                    .copyWith(color: AppColors.kAccent)),
          ),
        ],
      ),
    );
  }

  void _editBackendUrl(BuildContext context, WidgetRef ref,
      SettingsNotifier notifier, String current) {
    final ctrl = TextEditingController(text: current);
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.kSurface,
        title: const Text('Backend Server URL', style: AppTextStyles.titleMedium),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'URL of your FastAPI backend.\n'
              '• Desktop / Web / iOS sim: http://localhost:8000\n'
              '• Android emulator: http://10.0.2.2:8000\n'
              '• Real device: http://<your-machine-IP>:8000',
              style: AppTextStyles.bodySmall
                  .copyWith(color: AppColors.kTextSecondary),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: ctrl,
              autofocus: true,
              style: AppTextStyles.bodyMedium,
              cursorColor: AppColors.kAccent,
              decoration: InputDecoration(
                hintText: 'http://localhost:8000',
                hintStyle: AppTextStyles.bodyMedium
                    .copyWith(color: AppColors.kTextTertiary),
                filled: true,
                fillColor: AppColors.kSurface2,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel',
                style:
                    AppTextStyles.labelLarge.copyWith(color: AppColors.kTextSecondary)),
          ),
          TextButton(
            onPressed: () {
              notifier.setBackendUrl(ctrl.text);
              Navigator.pop(context);
            },
            child: Text('Save',
                style: AppTextStyles.labelLarge.copyWith(color: AppColors.kAccent)),
          ),
        ],
      ),
    );
  }

  void _pickAudioQuality(
      BuildContext context, WidgetRef ref, SettingsNotifier notifier) {
    final opts = [
      ('low', 'Low', 'Saves data — ~48 kbps'),
      ('medium', 'Medium', '~128 kbps'),
      ('high', 'High (Recommended)', '~256 kbps'),
      ('lossless', 'Lossless', 'Best quality — uses most data'),
    ];
    _showPicker(context, 'Streaming Quality', opts,
        ref.read(settingsProvider).audioQuality,
        (v) => notifier.setAudioQuality(v));
  }

  void _pickCacheSize(
      BuildContext context, WidgetRef ref, SettingsNotifier notifier) {
    final opts = [
      ('256', '256 MB', 'Light usage'),
      ('512', '512 MB', 'Normal'),
      ('1024', '1 GB', 'Recommended'),
      ('2048', '2 GB', 'Heavy offline use'),
    ];
    _showPicker(
        context,
        'Max Cache Size',
        opts,
        ref.read(settingsProvider).cacheSizeMb.toString(),
        (v) => notifier.setCacheSizeMb(int.parse(v)));
  }

  void _pickTheme(
      BuildContext context, WidgetRef ref, SettingsNotifier notifier) {
    final opts = [
      ('system', 'System', 'Follows your device setting'),
      ('dark', 'Dark', 'Apple Music-style dark mode'),
      ('amoled', 'AMOLED', 'True black — best for OLED screens'),
      ('light', 'Light', 'Clean white theme'),
    ];
    _showPicker(context, 'Theme', opts,
        ref.read(settingsProvider).theme, (v) => notifier.setTheme(v));
  }

  void _pickSleepTimer(BuildContext context, WidgetRef ref) {
    final opts = [
      (0, 'Off'),
      (15, '15 minutes'),
      (30, '30 minutes'),
      (45, '45 minutes'),
      (60, '1 hour'),
      (90, '1.5 hours'),
    ];
    final sleepNotifier = ref.read(sleepTimerProvider.notifier);
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => GlassSheet(child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 16),
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
                color: AppColors.kDivider,
                borderRadius: BorderRadius.circular(2)),
          ),
          const SizedBox(height: 12),
          const Text('Sleep Timer', style: AppTextStyles.titleMedium),
          const SizedBox(height: 8),
          ...opts.map((o) {
            final current = ref.read(sleepTimerProvider);
            final isActive = o.$1 > 0 &&
                current.isActive &&
                current.totalSeconds == o.$1 * 60;
            return ListTile(
              leading: Icon(
                  o.$1 == 0
                      ? Icons.timer_off_rounded
                      : Icons.bedtime_rounded,
                  color: isActive
                      ? const Color(0xFF5E5CE6)
                      : AppColors.kTextSecondary),
              title: Text(o.$2, style: AppTextStyles.titleSmall),
              trailing: isActive
                  ? const Icon(Icons.check_rounded,
                      color: Color(0xFF5E5CE6))
                  : null,
              onTap: () {
                sleepNotifier.setMinutes(o.$1);
                Navigator.pop(context);
              },
            );
          }),
          const SizedBox(height: 16),
        ],
      )),
    );
  }

  void _showPicker(
    BuildContext context,
    String title,
    List<(String, String, String)> opts,
    String current,
    void Function(String) onSelect,
  ) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => GlassSheet(child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 16),
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
                color: AppColors.kDivider,
                borderRadius: BorderRadius.circular(2)),
          ),
          const SizedBox(height: 12),
          Text(title, style: AppTextStyles.titleMedium),
          const SizedBox(height: 8),
          ...opts.map((o) => ListTile(
                title: Text(o.$2, style: AppTextStyles.titleSmall),
                subtitle: o.$3.isNotEmpty
                    ? Text(o.$3,
                        style: AppTextStyles.labelSmall
                            .copyWith(color: AppColors.kTextSecondary))
                    : null,
                trailing: current == o.$1
                    ? const Icon(Icons.check_rounded,
                        color: AppColors.kAccent)
                    : null,
                onTap: () {
                  onSelect(o.$1);
                  Navigator.pop(context);
                },
              )),
          const SizedBox(height: 16),
        ],
      )),
    );
  }

  String _qualityLabel(String q) => switch (q) {
        'low' => 'Low',
        'medium' => 'Medium',
        'high' => 'High',
        'lossless' => 'Lossless',
        _ => q,
      };

  String _themeLabel(String t) => switch (t) {
        'light' => 'Light',
        'amoled' => 'AMOLED',
        'system' => 'System',
        _ => 'Dark',
      };

  IconData _themeIcon(String t) => switch (t) {
        'light' => Icons.light_mode_rounded,
        'system' => Icons.brightness_auto_rounded,
        _ => Icons.dark_mode_rounded,
      };
}

// ── Section title ─────────────────────────────────────────────────────────────

class _SectionTitle extends StatelessWidget {
  final String title;
  const _SectionTitle(this.title);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 6),
      child: Text(title.toUpperCase(),
          style: AppTextStyles.labelSmall.copyWith(
              color: AppColors.kTextTertiary,
              letterSpacing: 1.1,
              fontWeight: FontWeight.w600)),
    );
  }
}

// ── Tiles ─────────────────────────────────────────────────────────────────────

class _SettingsTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String? value;
  final VoidCallback? onTap;
  const _SettingsTile({
    required this.icon,
    required this.iconColor,
    required this.label,
    this.value,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
      leading: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          color: iconColor.withValues(alpha: 0.15),
        ),
        child: Icon(icon, color: iconColor, size: 18),
      ),
      title: Text(label, style: AppTextStyles.titleSmall),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (value != null)
            Text(value!,
                style: AppTextStyles.bodySmall
                    .copyWith(color: AppColors.kTextSecondary)),
          if (onTap != null) ...[
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right_rounded,
                color: AppColors.kTextTertiary, size: 20),
          ],
        ],
      ),
      onTap: onTap,
    );
  }
}

class _ToggleTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  const _ToggleTile({
    required this.icon,
    required this.iconColor,
    required this.label,
    this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
      leading: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          color: iconColor.withValues(alpha: 0.15),
        ),
        child: Icon(icon, color: iconColor, size: 18),
      ),
      title: Text(label, style: AppTextStyles.titleSmall),
      subtitle: subtitle != null
          ? Text(subtitle!,
              style: AppTextStyles.labelSmall
                  .copyWith(color: AppColors.kTextSecondary))
          : null,
      trailing: Switch(
        value: value,
        onChanged: onChanged,
        activeThumbColor: AppColors.kAccent,
      ),
    );
  }
}

// ── Country data ──────────────────────────────────────────────────────────────

const _kCountries = [
  ('', 'Global (no preference)'),
  ('US', 'United States'),
  ('GB', 'United Kingdom'),
  ('IN', 'India'),
  ('BR', 'Brazil'),
  ('CA', 'Canada'),
  ('AU', 'Australia'),
  ('DE', 'Germany'),
  ('FR', 'France'),
  ('JP', 'Japan'),
  ('KR', 'South Korea'),
  ('MX', 'Mexico'),
  ('ES', 'Spain'),
  ('IT', 'Italy'),
  ('NG', 'Nigeria'),
  ('ZA', 'South Africa'),
  ('AR', 'Argentina'),
  ('CO', 'Colombia'),
  ('ID', 'Indonesia'),
  ('TR', 'Turkey'),
  ('PL', 'Poland'),
  ('PK', 'Pakistan'),
  ('EG', 'Egypt'),
  ('SA', 'Saudi Arabia'),
  ('SE', 'Sweden'),
  ('NL', 'Netherlands'),
  ('PT', 'Portugal'),
];

// ── Country picker ────────────────────────────────────────────────────────────

void _pickCountry(BuildContext context, WidgetRef ref, String? current) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => DraggableScrollableSheet(
      initialChildSize: 0.6,
      minChildSize: 0.4,
      maxChildSize: 0.85,
      expand: false,
      builder: (_, scrollCtrl) => Container(
        decoration: const BoxDecoration(
          color: AppColors.kSurface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 12),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.kDivider,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 16),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20),
              child: Text('Music Region',
                  style: AppTextStyles.titleLarge),
            ),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                  'Tunes trending & new release charts. Your genre and artist preferences always take priority.',
                  style: AppTextStyles.bodySmall
                      .copyWith(color: AppColors.kTextSecondary),
                  textAlign: TextAlign.center),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: ListView.builder(
                controller: scrollCtrl,
                itemCount: _kCountries.length,
                itemBuilder: (_, i) {
                  final (code, name) = _kCountries[i];
                  final selected = code == (current ?? '');
                  return ListTile(
                    title: Text(name, style: AppTextStyles.bodyMedium),
                    trailing: selected
                        ? const Icon(Icons.check_rounded,
                            color: AppColors.kAccent, size: 20)
                        : null,
                    onTap: () {
                      ref.read(userCountryProvider.notifier).set(
                          code.isEmpty ? null : code);
                      Navigator.of(ctx).pop();
                    },
                  );
                },
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    ),
  );
}
