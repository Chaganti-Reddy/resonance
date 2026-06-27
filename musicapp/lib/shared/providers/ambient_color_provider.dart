import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:palette_generator/palette_generator.dart';

final _cache = <String, Color>{};

/// Extracts a rich, darkened ambient color from album art.
/// Used as a background tint in the full-screen player.
final albumAmbientColorProvider =
    FutureProvider.autoDispose.family<Color, String>((ref, url) async {
  if (url.isEmpty) return const Color(0xFF0F0A1A);
  if (_cache.containsKey(url)) return _cache[url]!;
  try {
    final gen = await PaletteGenerator.fromImageProvider(
      CachedNetworkImageProvider(url),
      size: const Size(80, 80),
      maximumColorCount: 8,
    );
    final base = gen.darkMutedColor?.color ??
        gen.darkVibrantColor?.color ??
        gen.dominantColor?.color ??
        const Color(0xFF0F0A1A);
    final hsl = HSLColor.fromColor(base);
    final result = hsl
        .withLightness((hsl.lightness * 0.42).clamp(0.04, 0.28))
        .withSaturation((hsl.saturation * 1.4).clamp(0.28, 1.0))
        .toColor();
    _cache[url] = result;
    return result;
  } catch (_) {
    return const Color(0xFF0F0A1A);
  }
});
