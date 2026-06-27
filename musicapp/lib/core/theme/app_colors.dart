import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // ── Dark (default) — Apple Music near-black ──────────────────────────────
  static const Color kBackground  = Color(0xFF0A0A0F);
  static const Color kSurface     = Color(0xFF1C1C1E);
  static const Color kSurface2    = Color(0xFF2C2C2E);
  static const Color kSurface3    = Color(0xFF3A3A3C);

  // ── AMOLED (true black) ──────────────────────────────────────────────────
  static const Color kAmoledBackground = Color(0xFF000000);
  static const Color kAmoledSurface    = Color(0xFF111113);
  static const Color kAmoledSurface2   = Color(0xFF1C1C1E);

  // ── Light (iOS-style) ────────────────────────────────────────────────────
  static const Color kLightBackground  = Color(0xFFF2F2F7);
  static const Color kLightSurface     = Color(0xFFFFFFFF);
  static const Color kLightSurface2    = Color(0xFFEFEFF4);
  static const Color kLightSurface3    = Color(0xFFE5E5EA);
  static const Color kLightTextPrimary = Color(0xFF000000);
  static const Color kLightDivider     = Color(0xFFC6C6C8);

  // ── Accent ───────────────────────────────────────────────────────────────
  static const Color kAccent     = Color(0xFFFF2D55);
  static const Color kAccentGlow = Color(0x55FF2D55);
  static const Color kAccentSoft = Color(0x22FF2D55);

  // ── Text ─────────────────────────────────────────────────────────────────
  static const Color kTextPrimary   = Color(0xFFFFFFFF);
  static const Color kTextSecondary = Color(0xFF8E8E93);
  static const Color kTextTertiary  = Color(0xFF48484A);

  // ── Misc ─────────────────────────────────────────────────────────────────
  static const Color kDivider = Color(0xFF38383A);
  static const Color kSuccess = Color(0xFF30D158);
  static const Color kWarning = Color(0xFFFF9F0A);
}
