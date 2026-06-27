import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app_colors.dart';
import 'app_text_styles.dart';

class AppTheme {
  AppTheme._();

  static ThemeData _base({
    required Color background,
    required Color surface,
    required Color surface2,
    required Color surface3,
    required Color textPrimary,
    required Color textSecondary,
    required Color divider,
    required Brightness brightness,
  }) {
    return ThemeData(
      brightness: brightness,
      scaffoldBackgroundColor: background,
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: AppColors.kAccent,
        onPrimary: Colors.white,
        secondary: AppColors.kAccent,
        onSecondary: Colors.white,
        error: const Color(0xFFFF453A),
        onError: Colors.white,
        surface: surface,
        onSurface: textPrimary,
        tertiary: AppColors.kAccent,
        onTertiary: Colors.white,
      ),
      useMaterial3: true,

      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: textPrimary),
        actionsIconTheme: IconThemeData(color: textPrimary),
        titleTextStyle: AppTextStyles.titleLarge.copyWith(color: textPrimary),
        systemOverlayStyle: brightness == Brightness.dark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
        centerTitle: true,
      ),

      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: surface,
        selectedItemColor: AppColors.kAccent,
        unselectedItemColor: textSecondary,
        selectedLabelStyle:
            const TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
        unselectedLabelStyle:
            const TextStyle(fontSize: 10, fontWeight: FontWeight.w400),
        type: BottomNavigationBarType.fixed,
        elevation: 0,
        showSelectedLabels: true,
        showUnselectedLabels: true,
      ),

      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        margin: EdgeInsets.zero,
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface2,
        hintStyle: AppTextStyles.bodyMedium.copyWith(color: textSecondary),
        labelStyle: AppTextStyles.bodyMedium.copyWith(color: textSecondary),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide:
                const BorderSide(color: AppColors.kAccent, width: 1.5)),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),

      textSelectionTheme: const TextSelectionThemeData(
        cursorColor: AppColors.kAccent,
        selectionColor: AppColors.kAccentSoft,
        selectionHandleColor: AppColors.kAccent,
      ),

      tabBarTheme: TabBarThemeData(
        indicatorColor: AppColors.kAccent,
        indicatorSize: TabBarIndicatorSize.label,
        labelColor: textPrimary,
        unselectedLabelColor: textSecondary,
        labelStyle: AppTextStyles.titleSmall,
        unselectedLabelStyle: AppTextStyles.bodyMedium,
        dividerColor: Colors.transparent,
      ),

      sliderTheme: SliderThemeData(
        activeTrackColor: AppColors.kAccent,
        inactiveTrackColor: surface3,
        thumbColor: AppColors.kAccent,
        overlayColor: AppColors.kAccentGlow,
        trackHeight: 3,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
      ),

      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.kAccent,
          textStyle: AppTextStyles.titleSmall,
        ),
      ),

      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.kAccent,
          foregroundColor: Colors.white,
          elevation: 0,
          textStyle: AppTextStyles.titleSmall,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          padding:
              const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        ),
      ),

      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.kAccent,
          side: const BorderSide(color: AppColors.kAccent),
          textStyle: AppTextStyles.titleSmall,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          padding:
              const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        ),
      ),

      listTileTheme: ListTileThemeData(
        textColor: textPrimary,
        iconColor: textSecondary,
        subtitleTextStyle:
            TextStyle(color: textSecondary, fontSize: 13),
        tileColor: Colors.transparent,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      ),

      dividerTheme: DividerThemeData(
          color: divider, thickness: 0.5, space: 0.5),

      iconTheme: IconThemeData(color: textPrimary),

      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface.withValues(alpha: 0.88),
        modalBackgroundColor: surface.withValues(alpha: 0.88),
        shape: const RoundedRectangleBorder(
            borderRadius:
                BorderRadius.vertical(top: Radius.circular(20))),
        dragHandleColor: surface3,
        showDragHandle: true,
      ),

      dialogTheme: DialogThemeData(
        backgroundColor: surface.withValues(alpha: 0.90),
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        titleTextStyle:
            AppTextStyles.titleLarge.copyWith(color: textPrimary),
        contentTextStyle:
            AppTextStyles.bodyMedium.copyWith(color: textSecondary),
      ),

      chipTheme: ChipThemeData(
        backgroundColor: surface2,
        selectedColor: AppColors.kAccent,
        labelStyle:
            AppTextStyles.labelLarge.copyWith(color: textPrimary),
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        padding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      ),

      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected)
                ? Colors.white
                : textSecondary),
        trackColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected)
                ? AppColors.kAccent
                : surface3),
      ),

      textTheme: TextTheme(
        displayLarge: AppTextStyles.displayLarge.copyWith(color: textPrimary),
        displayMedium: AppTextStyles.displayMedium.copyWith(color: textPrimary),
        titleLarge: AppTextStyles.titleLarge.copyWith(color: textPrimary),
        titleMedium: AppTextStyles.titleMedium.copyWith(color: textPrimary),
        titleSmall: AppTextStyles.titleSmall.copyWith(color: textPrimary),
        bodyLarge: AppTextStyles.bodyLarge.copyWith(color: textPrimary),
        bodyMedium: AppTextStyles.bodyMedium.copyWith(color: textSecondary),
        bodySmall: AppTextStyles.bodySmall.copyWith(color: textSecondary),
        labelLarge: AppTextStyles.labelLarge.copyWith(color: textPrimary),
        labelSmall: AppTextStyles.labelSmall.copyWith(color: textSecondary),
      ),
    );
  }

  static ThemeData get darkTheme => _base(
        background: AppColors.kBackground,
        surface: AppColors.kSurface,
        surface2: AppColors.kSurface2,
        surface3: AppColors.kSurface3,
        textPrimary: AppColors.kTextPrimary,
        textSecondary: AppColors.kTextSecondary,
        divider: AppColors.kDivider,
        brightness: Brightness.dark,
      );

  static ThemeData get amoledTheme => _base(
        background: AppColors.kAmoledBackground,
        surface: AppColors.kAmoledSurface,
        surface2: AppColors.kAmoledSurface2,
        surface3: AppColors.kSurface2,
        textPrimary: AppColors.kTextPrimary,
        textSecondary: AppColors.kTextSecondary,
        divider: AppColors.kDivider,
        brightness: Brightness.dark,
      );

  static ThemeData get lightTheme => _base(
        background: AppColors.kLightBackground,
        surface: AppColors.kLightSurface,
        surface2: AppColors.kLightSurface2,
        surface3: AppColors.kLightSurface3,
        textPrimary: AppColors.kLightTextPrimary,
        textSecondary: AppColors.kTextSecondary,
        divider: AppColors.kLightDivider,
        brightness: Brightness.light,
      );
}
