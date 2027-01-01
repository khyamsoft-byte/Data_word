import 'package:flutter/material.dart';

/// Amir's chosen palette 3: emerald & cream (2027-01-01).
/// All brand colours live only here. Document page stays white in both
/// themes for export fidelity. Liquid glass is used only on fixed
/// surfaces (toolbar, mic button), never on scrolling lists.
abstract final class AppColors {
  static const emerald = Color(0xFF064E3B);
  static const cream = Color(0xFFF7F1E3);
  static const goldLight = Color(0xFFC9A227);
  static const goldDark = Color(0xFFD9B84A);
  static const darkBackground = Color(0xFF0C1F1A);
  static const darkSurface = Color(0xFF12352B);
  static const onEmerald = Color(0xFFFFF8E7);
  static const page = Color(0xFFFFFFFF);
  static const pageText = Color(0xFF1A1A1A);
  static const danger = Color(0xFFD64545);

  // Background gradients from Amir's palette kit (2027-01-01).
  static const lightBgGradient = [Color(0xFFFCF8EF), cream, Color(0xFFEEE0C8)];
  static const darkBgGradient = [
    Color(0xFF122E25),
    darkBackground,
    Color(0xFF07120E),
  ];

  static Color gold(bool isDark) => isDark ? goldDark : goldLight;
}

ThemeData buildAppTheme(Brightness brightness) {
  final isDark = brightness == Brightness.dark;
  final gold = isDark ? AppColors.goldDark : AppColors.goldLight;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: AppColors.emerald,
        brightness: brightness,
      ).copyWith(
        primary: AppColors.emerald,
        onPrimary: AppColors.onEmerald,
        secondary: gold,
        surface: isDark ? AppColors.darkSurface : AppColors.cream,
      );
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    fontFamily: 'Lalezar',
    // AppBackground (cream/gold grid) paints behind every screen.
    scaffoldBackgroundColor: Colors.transparent,
    cardTheme: CardThemeData(
      color: isDark ? AppColors.darkSurface : Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: gold.withValues(alpha: .35)),
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      foregroundColor: scheme.onSurface,
      titleTextStyle: TextStyle(
        fontFamily: 'Lalezar',
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: scheme.onSurface,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.emerald,
        foregroundColor: AppColors.onEmerald,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(
          fontFamily: 'Lalezar',
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: AppColors.emerald,
      foregroundColor: AppColors.onEmerald,
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      filled: true,
    ),
    dividerTheme: DividerThemeData(
      color: gold.withValues(alpha: .35),
      thickness: 1,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: isDark ? AppColors.darkSurface : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      textStyle: TextStyle(fontFamily: 'Lalezar', color: scheme.onSurface),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.emerald,
      contentTextStyle: const TextStyle(
        fontFamily: 'Lalezar',
        color: AppColors.onEmerald,
      ),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: isDark ? AppColors.darkSurface : AppColors.cream,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
    ),
  );
}
