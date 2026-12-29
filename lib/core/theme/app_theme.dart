import 'package:flutter/material.dart';

/// Paleta igre — tamna svemirska pozadina s neon naglascima.
class AppColors {
  const AppColors._();

  static const Color background = Color(0xFF05070F);
  static const Color surface = Color(0xFF0B1020);
  static const Color surfaceHigh = Color(0xFF141A2E);
  static const Color cyan = Color(0xFF22D3EE);
  static const Color violet = Color(0xFFA78BFA);
  static const Color pink = Color(0xFFF472B6);
  static const Color amber = Color(0xFFFBBF24);
  static const Color red = Color(0xFFFB7185);
  static const Color green = Color(0xFF4ADE80);
  static const Color white = Color(0xFFFFFFFF);
  static const Color text = Color(0xFFE6F7FF);
  static const Color muted = Color(0xFF8BA3B8);
}

class AppTheme {
  const AppTheme._();

  static ThemeData get dark {
    final base = ThemeData.dark(useMaterial3: true);
    final scheme =
        ColorScheme.fromSeed(
          seedColor: AppColors.cyan,
          brightness: Brightness.dark,
        ).copyWith(
          primary: AppColors.cyan,
          onPrimary: AppColors.background,
          secondary: AppColors.pink,
          onSecondary: AppColors.background,
          tertiary: AppColors.violet,
          surface: AppColors.surface,
          onSurface: AppColors.text,
          error: AppColors.red,
        );

    return base.copyWith(
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.background,
      canvasColor: AppColors.background,
      textTheme: base.textTheme
          .apply(
            fontFamily: 'Rajdhani',
            bodyColor: AppColors.text,
            displayColor: AppColors.text,
          )
          .copyWith(
            displayLarge: const TextStyle(
              fontFamily: 'Orbitron',
              fontSize: 48,
              fontWeight: FontWeight.w800,
              letterSpacing: 4,
              color: AppColors.text,
            ),
            headlineMedium: const TextStyle(
              fontFamily: 'Orbitron',
              fontSize: 28,
              fontWeight: FontWeight.w700,
              letterSpacing: 2,
              color: AppColors.text,
            ),
            titleLarge: const TextStyle(
              fontFamily: 'Orbitron',
              fontSize: 20,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.6,
              color: AppColors.text,
            ),
            bodyLarge: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w500,
              color: AppColors.text,
            ),
            bodyMedium: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w500,
              color: AppColors.muted,
            ),
            labelLarge: const TextStyle(
              fontFamily: 'Orbitron',
              fontSize: 14,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.4,
              color: AppColors.text,
            ),
          ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        iconTheme: IconThemeData(color: AppColors.text),
        titleTextStyle: TextStyle(
          fontFamily: 'Orbitron',
          fontSize: 19,
          fontWeight: FontWeight.w700,
          letterSpacing: 2.4,
          color: AppColors.text,
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AppColors.background
              : AppColors.muted,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AppColors.cyan
              : AppColors.surfaceHigh,
        ),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: AppColors.surfaceHigh,
        contentTextStyle: TextStyle(color: AppColors.text),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
