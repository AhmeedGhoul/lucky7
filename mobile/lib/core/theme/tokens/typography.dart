import 'package:flutter/material.dart';

/// Lato type scale (bundled in assets/fonts, works offline).
abstract final class AppTypography {
  static const family = 'Lato';

  /// Money and other numbers: tabular figures so columns of amounts line up.
  static const List<FontFeature> tabular = [FontFeature.tabularFigures()];

  static TextTheme textTheme(Color primary, Color secondary) {
    TextStyle s(
      double size,
      double height,
      FontWeight w, {
      double spacing = 0,
      Color? color,
    }) => TextStyle(
      fontFamily: family,
      fontSize: size,
      height: height / size,
      fontWeight: w,
      letterSpacing: spacing,
      color: color ?? primary,
    );
    const r = FontWeight.w400, b = FontWeight.w700, k = FontWeight.w900;
    return TextTheme(
      displayLarge: s(57, 64, k, spacing: -0.25),
      displayMedium: s(45, 52, k),
      displaySmall: s(36, 44, b),
      headlineLarge: s(32, 40, b),
      headlineMedium: s(28, 36, b),
      headlineSmall: s(24, 32, b),
      titleLarge: s(22, 28, b),
      titleMedium: s(16, 24, b, spacing: 0.15),
      titleSmall: s(14, 20, b, spacing: 0.1),
      bodyLarge: s(16, 24, r, spacing: 0.15),
      bodyMedium: s(14, 20, r, spacing: 0.25),
      bodySmall: s(12, 16, r, spacing: 0.4, color: secondary),
      labelLarge: s(14, 20, b, spacing: 0.1),
      labelMedium: s(12, 16, b, spacing: 0.5),
      labelSmall: s(11, 16, b, spacing: 0.5),
    );
  }
}
