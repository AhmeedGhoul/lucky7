import 'package:flutter/material.dart';

import 'brand.dart';

/// Semantic color tokens, light and dark. Read with `context.colors` (see theme_context.dart).
///
/// Accessibility (WCAG AA, checked by test/core/contrast_test.dart):
/// - White on brand blue #037EF3 is 3.98:1: fine for large text, icons and UI parts (≥3:1),
///   NOT for small text. So filled buttons and small text on blue use dark blue #004B93 (8.65:1).
/// - White on accent green #00C16E is 2.37:1: the accent is never behind white text;
///   it uses [onAccent] ink (7.04:1). Income text uses a darker green (#006B3D, ≥5.4:1 on every light surface).
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.brand,
    required this.primary,
    required this.onPrimary,
    required this.primaryContainer,
    required this.onPrimaryContainer,
    required this.accent,
    required this.onAccent,
    required this.success,
    required this.warning,
    required this.error,
    required this.onError,
    required this.info,
    required this.income,
    required this.expense,
    required this.surface,
    required this.surfaceLow,
    required this.surfaceContainer,
    required this.surfaceHigh,
    required this.outline,
    required this.outlineVariant,
    required this.textPrimary,
    required this.textSecondary,
    required this.textDisabled,
    required this.skeleton,
  });

  /// The brand blue: large text, icons, focus rings, selected indicators.
  final Color brand;

  /// Filled controls with small text on them (buttons): passes 4.5:1 with [onPrimary].
  final Color primary;
  final Color onPrimary;
  final Color primaryContainer;
  final Color onPrimaryContainer;
  final Color accent;
  final Color onAccent;
  final Color success;
  final Color warning;
  final Color error;
  final Color onError;
  final Color info;

  /// Positive amounts (always with a "+" sign too: never color alone).
  final Color income;

  /// Negative amounts (always with a "−" sign too).
  final Color expense;

  /// Surface levels, lowest to highest.
  final Color surface;
  final Color surfaceLow;
  final Color surfaceContainer;
  final Color surfaceHigh;
  final Color outline;
  final Color outlineVariant;
  final Color textPrimary;
  final Color textSecondary;

  /// Disabled text (WCAG exempts disabled controls from contrast rules).
  final Color textDisabled;
  final Color skeleton;

  static const light = AppColors(
    brand: Brand.blue,
    primary: Brand.darkBlue,
    onPrimary: Brand.white,
    primaryContainer: Color(0xFFD6E8FD),
    onPrimaryContainer: Brand.ink,
    accent: Brand.green,
    onAccent: Brand.ink,
    success: Color(0xFF006B3D),
    warning: Color(0xFF8A5100),
    error: Color(0xFFB3261E),
    onError: Brand.white,
    info: Color(0xFF0A5FB4),
    income: Color(0xFF006B3D),
    expense: Color(0xFFB3261E),
    surface: Color(0xFFFFFFFF),
    surfaceLow: Color(0xFFF5F7FA),
    surfaceContainer: Color(0xFFEEF2F7),
    surfaceHigh: Color(0xFFE4E9F0),
    outline: Color(0xFF767F8F),
    outlineVariant: Color(0xFFD5DBE4),
    textPrimary: Color(0xFF1A1F2B),
    textSecondary: Color(0xFF4A5568),
    textDisabled: Color(0xFF8A94A6),
    skeleton: Color(0xFFE4E9F0),
  );

  static const dark = AppColors(
    brand: Color(0xFF5AA9F7),
    primary: Color(0xFF5AA9F7),
    onPrimary: Brand.ink,
    primaryContainer: Color(0xFF00386E),
    onPrimaryContainer: Color(0xFFD6E8FD),
    accent: Brand.green,
    onAccent: Brand.ink,
    success: Color(0xFF4ADE9A),
    warning: Color(0xFFFFB74D),
    error: Color(0xFFFF8A80),
    onError: Brand.ink,
    info: Color(0xFF8EC5FF),
    income: Color(0xFF4ADE9A),
    expense: Color(0xFFFF8A80),
    surface: Color(0xFF0F141B),
    surfaceLow: Color(0xFF161C25),
    surfaceContainer: Color(0xFF1D2430),
    surfaceHigh: Color(0xFF252D3A),
    outline: Color(0xFF7C8698),
    outlineVariant: Color(0xFF343D4C),
    textPrimary: Color(0xFFE9EDF3),
    textSecondary: Color(0xFFB4BDCB),
    textDisabled: Color(0xFF6B7586),
    skeleton: Color(0xFF252D3A),
  );

  /// A subtle background tint of [c] over [surface] (hero headers, banners).
  Color tintOf(Color c) => Color.alphaBlend(c.withValues(alpha: 0.12), surface);

  /// Every (foreground, background, minimum ratio) pair the UI uses. Tested for contrast.
  List<(String, Color, Color, double)> get usedPairs => [
    ('onPrimary/primary (button text)', onPrimary, primary, 4.5),
    (
      'onPrimaryContainer/primaryContainer',
      onPrimaryContainer,
      primaryContainer,
      4.5,
    ),
    ('onAccent/accent', onAccent, accent, 4.5),
    ('onError/error (destructive button)', onError, error, 4.5),
    for (final bg in [surface, surfaceLow, surfaceContainer, surfaceHigh]) ...[
      ('textPrimary', textPrimary, bg, 4.5),
      ('textSecondary', textSecondary, bg, 4.5),
      ('income', income, bg, 4.5),
      ('expense', expense, bg, 4.5),
      ('error', error, bg, 4.5),
      ('success', success, bg, 4.5),
      ('warning', warning, bg, 4.5),
      ('info', info, bg, 4.5),
      ('brand (large text / icons)', brand, bg, 3),
      ('outline (field borders)', outline, bg, 3),
    ],
    // Tinted hero headers (income / expense / refund) and the reversal banner.
    for (final (name, accent) in [
      ('income', income),
      ('expense', expense),
      ('warning', warning),
      ('error', error),
    ]) ...[
      ('textPrimary on $name tint', textPrimary, tintOf(accent), 4.5),
      ('textSecondary on $name tint', textSecondary, tintOf(accent), 4.5),
      ('$name on $name tint', accent, tintOf(accent), 4.5),
    ],
  ];

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(covariant AppColors? other, double t) {
    if (other == null) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppColors(
      brand: l(brand, other.brand),
      primary: l(primary, other.primary),
      onPrimary: l(onPrimary, other.onPrimary),
      primaryContainer: l(primaryContainer, other.primaryContainer),
      onPrimaryContainer: l(onPrimaryContainer, other.onPrimaryContainer),
      accent: l(accent, other.accent),
      onAccent: l(onAccent, other.onAccent),
      success: l(success, other.success),
      warning: l(warning, other.warning),
      error: l(error, other.error),
      onError: l(onError, other.onError),
      info: l(info, other.info),
      income: l(income, other.income),
      expense: l(expense, other.expense),
      surface: l(surface, other.surface),
      surfaceLow: l(surfaceLow, other.surfaceLow),
      surfaceContainer: l(surfaceContainer, other.surfaceContainer),
      surfaceHigh: l(surfaceHigh, other.surfaceHigh),
      outline: l(outline, other.outline),
      outlineVariant: l(outlineVariant, other.outlineVariant),
      textPrimary: l(textPrimary, other.textPrimary),
      textSecondary: l(textSecondary, other.textSecondary),
      textDisabled: l(textDisabled, other.textDisabled),
      skeleton: l(skeleton, other.skeleton),
    );
  }
}
