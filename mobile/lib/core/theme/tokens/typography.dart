import 'package:flutter/material.dart';

/// Lato type scale (bundled in assets/fonts, works offline). Lucky7: headings in Lato Black,
/// like the bold printed titles of a board game.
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
      headlineSmall: s(24, 32, k),
      titleLarge: s(22, 28, k, spacing: -0.2),
      titleMedium: s(16, 24, k, spacing: 0.1),
      titleSmall: s(14, 20, b, spacing: 0.1),
      bodyLarge: s(16, 24, r, spacing: 0.15),
      bodyMedium: s(14, 20, r, spacing: 0.25),
      bodySmall: s(12, 16, r, spacing: 0.4, color: secondary),
      labelLarge: s(14, 20, b, spacing: 0.1),
      labelMedium: s(12, 16, b, spacing: 0.5),
      labelSmall: s(11, 16, b, spacing: 0.5),
    );
  }

  /// Money styles: Lato Black/Bold, tabular figures, slightly tight tracking so big
  /// numbers look confident. Read with `context.amounts`.
  static AmountStyles amounts(TextTheme t) => AmountStyles(t);
}

/// The money type scale. Every amount on screen uses one of these four.
class AmountStyles {
  AmountStyles(TextTheme t)
    : hero = _money(t.displaySmall!, 40, 48, FontWeight.w900, -0.5),
      large = _money(t.headlineMedium!, 28, 36, FontWeight.w900, -0.25),
      row = _money(t.titleMedium!, 16, 24, FontWeight.w700, 0),
      small = _money(t.titleSmall!, 14, 20, FontWeight.w700, 0);

  /// The one number a screen is about (treasury total, a transaction's amount).
  final TextStyle hero;

  /// Card figures (a location's balance, the month result).
  final TextStyle large;

  /// Amounts in list rows and label / value lines.
  final TextStyle row;
  final TextStyle small;

  static TextStyle _money(
    TextStyle base,
    double size,
    double height,
    FontWeight w,
    double spacing,
  ) => base.copyWith(
    fontSize: size,
    height: height / size,
    fontWeight: w,
    letterSpacing: spacing,
    fontFeatures: AppTypography.tabular,
  );
}
