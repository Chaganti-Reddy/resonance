import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/navigation/app_router.dart';
import 'core/theme/app_theme.dart';
import 'shared/providers/player_provider.dart';
import 'shared/providers/settings_provider.dart';

// Conditional import: web gets the stub (no-op), native gets the real tray service
import 'shared/services/tray_service_stub.dart'
    if (dart.library.io) 'shared/services/tray_service.dart';

class ResonanceApp extends ConsumerStatefulWidget {
  const ResonanceApp({super.key});

  @override
  ConsumerState<ResonanceApp> createState() => _ResonanceAppState();
}

class _ResonanceAppState extends ConsumerState<ResonanceApp> {
  @override
  void initState() {
    super.initState();
    if (!kIsWeb) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final settings = ref.read(settingsProvider);
        final isDark = settings.theme != 'light';
        TrayService.instance.initialize(
          ref.read(audioServiceProvider),
          closeToTray: settings.closeToTray,
          isDark: isDark,
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);
    final themeMode = ref.watch(themeModeProvider);
    final isAmoled = ref.watch(settingsProvider).theme == 'amoled';

    // Keep tray service in sync with settings changes
    if (!kIsWeb) {
      ref.listen(settingsProvider.select((s) => s.closeToTray), (_, next) {
        TrayService.instance.setCloseToTray(next);
      });
      ref.listen(settingsProvider.select((s) => s.theme), (_, next) {
        TrayService.instance.updateTheme(next != 'light');
      });
    }

    return MaterialApp.router(
      title: 'Resonance',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: isAmoled ? AppTheme.amoledTheme : AppTheme.darkTheme,
      themeMode: themeMode,
      routerConfig: router,
    );
  }
}
