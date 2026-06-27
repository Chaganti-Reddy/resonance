import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Responsive layout constants — single source of truth for breakpoints,
/// paddings, and grid column counts across all screen sizes.
class AppLayout {
  static double _w(BuildContext context) => MediaQuery.sizeOf(context).width;

  /// True when running on a desktop OS (Windows/macOS/Linux) regardless of
  /// window size. Used for pointer-device UX like scroll arrow buttons.
  static bool isDesktopPlatform() =>
      defaultTargetPlatform == TargetPlatform.windows ||
      defaultTargetPlatform == TargetPlatform.macOS ||
      defaultTargetPlatform == TargetPlatform.linux;

  static bool isDesktop(BuildContext ctx) => _w(ctx) >= 1000;
  static bool isTablet(BuildContext ctx) => _w(ctx) >= 600;

  /// Horizontal page padding
  static double hPad(BuildContext ctx) {
    final w = _w(ctx);
    if (w >= 1400) return 56.0;
    if (w >= 1000) return 40.0;
    if (w >= 600)  return 28.0;
    return 20.0;
  }

  /// Top app bar padding (no status bar on desktop)
  static double topPad(BuildContext ctx) => isDesktop(ctx) ? 28.0 : 56.0;

  /// Genre grid columns
  static int genreCols(BuildContext ctx) {
    final w = _w(ctx);
    if (w >= 1400) return 8;
    if (w >= 1000) return 6;
    if (w >= 600)  return 5;
    return 4;
  }

  /// Playlist/album grid columns
  static int playlistCols(BuildContext ctx) {
    final w = _w(ctx);
    if (w >= 1400) return 6;
    if (w >= 1000) return 4;
    if (w >= 600)  return 3;
    return 2;
  }

  /// Browse/search category grid columns
  static int categoryCols(BuildContext ctx) {
    final w = _w(ctx);
    if (w >= 1200) return 4;
    if (w >= 900)  return 3;
    return 2;
  }

  /// Card width for horizontal scroll sections
  static double cardWidth(BuildContext ctx) {
    final w = _w(ctx);
    if (w >= 1400) return 190.0;
    if (w >= 1000) return 170.0;
    return 150.0;
  }

  /// Category card aspect ratio (width:height)
  static double categoryAspect(BuildContext ctx) =>
      isDesktop(ctx) ? 2.2 : 1.8;

  /// Onboarding genre grid columns
  static int onboardingGenreCols(BuildContext ctx) {
    final w = _w(ctx);
    if (w >= 1000) return 5;
    if (w >= 600)  return 4;
    return 3;
  }

  /// Onboarding artist suggestion card width (outer SizedBox + inner circle)
  static double onboardingArtistCardWidth(BuildContext ctx) {
    final w = _w(ctx);
    if (w >= 1000) return 110.0;
    if (w >= 600)  return 100.0;
    return 90.0;
  }

  /// Max content width for centered desktop onboarding
  static double onboardingMaxWidth(BuildContext ctx) =>
      isDesktop(ctx) ? 900.0 : double.infinity;
}
