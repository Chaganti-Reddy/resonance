import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/providers/settings_provider.dart';
import '../../core/utils/app_layout.dart';

class EqualizerScreen extends ConsumerWidget {
  const EqualizerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    final bands = settings.equalizerBands;
    const freqs = AppConstants.equalizerBandFrequencies;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Equalizer', style: AppTextStyles.titleLarge),
        actions: [
          TextButton(
            onPressed: () => notifier.resetEqualizer(),
            child: const Text('Reset'),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: AppLayout.isDesktop(context) ? 700.0 : double.infinity,
          ),
          child: Column(
        children: [
          // Preset chips
          Padding(
            padding: EdgeInsets.symmetric(horizontal: AppLayout.hPad(context), vertical: 16),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: AppConstants.equalizerPresets.entries.map((e) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ActionChip(
                      label: Text(e.key),
                      onPressed: () => notifier.setEqualizerBands(e.value),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          // Sliders
          Expanded(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: AppLayout.hPad(context)),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: List.generate(bands.length, (i) {
                  final freq = freqs[i];
                  final label = freq >= 1000
                      ? '${(freq / 1000).toStringAsFixed(0)}kHz'
                      : '${freq.toInt()}Hz';
                  return Expanded(
                    child: Column(
                      children: [
                        Text(
                          '${bands[i] >= 0 ? '+' : ''}${bands[i].toStringAsFixed(1)}',
                          style: AppTextStyles.labelSmall.copyWith(
                            color: AppColors.kAccent,
                          ),
                        ),
                        Expanded(
                          child: RotatedBox(
                            quarterTurns: 3,
                            child: Slider(
                              value: bands[i],
                              min: AppConstants.equalizerGainMin,
                              max: AppConstants.equalizerGainMax,
                              divisions: 24,
                              onChanged: (v) => notifier.setEqualizerBand(i, v),
                            ),
                          ),
                        ),
                        Text(
                          label,
                          style: AppTextStyles.labelSmall.copyWith(
                            color: AppColors.kTextSecondary,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ),
            ),
          ),
          const SizedBox(height: 32),
        ],
      ),
        ),
      ),
    );
  }
}
