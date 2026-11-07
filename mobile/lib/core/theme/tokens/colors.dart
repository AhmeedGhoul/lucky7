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
    required this.background,
    required this.card,
    required this.heroStart,
    required this.heroEnd,
    required this.onHero,
    required this.onHeroMuted,
    required this.skeletonHighlight,
    required this.shadow,
    required this.avatarHues,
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

  /// Screen background (behind cards). Light: soft grey; dark: the deepest surface.
  final Color background;

  /// Cards, sheets and inputs: one step above [background] in both themes.
  final Color card;

  /// Hero card gradient (brand dark blue → blue). White text on both ends passes 4.5:1.
  final Color heroStart;
  final Color heroEnd;
  final Color onHero;

  /// Labels on the hero card (quieter than [onHero], still ≥ 4.5:1).
  final Color onHeroMuted;

  /// The moving highlight of the skeleton shimmer.
  final Color skeletonHighlight;

  /// Card shadow color (transparent in dark mode: surfaces separate by lightness).
  final Color shadow;

  /// Initials avatar colors (text on its own tint, ≥ 4.5:1). Picked per person, stable.
  final List<Color> avatarHues;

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
    background: Color(0xFFF5F7FA),
    card: Color(0xFFFFFFFF),
    heroStart: Brand.darkBlue,
    heroEnd: Color(0xFF0565C4),
    onHero: Brand.white,
    onHeroMuted: Color(0xFFE3EFFD),
    skeletonHighlight: Color(0xFFF4F6F9),
    shadow: Color(0x140B1F33),
    avatarHues: [
      Color(0xFF0A5FB4),
      Color(0xFF006B3D),
      Color(0xFF8A5100),
      Color(0xFF6B3FA0),
      Color(0xFF00727A),
      Color(0xFF9C2F66),
    ],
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
    background: Color(0xFF0F141B),
    card: Color(0xFF1A212C),
    heroStart: Color(0xFF0A3768),
    heroEnd: Color(0xFF0B4F96),
    onHero: Brand.white,
    onHeroMuted: Color(0xFFE3EFFD),
    skeletonHighlight: Color(0xFF323C4B),
    shadow: Color(0x00000000),
    avatarHues: [
      Color(0xFF8EC5FF),
      Color(0xFF4ADE9A),
      Color(0xFFFFB74D),
      Color(0xFFC9A7F5),
      Color(0xFF5FD4DC),
      Color(0xFFF59AC4),
    ],
  );

  /// A subtle background tint of [c] over [surface] (hero headers, banners).
  Color tintOf(Color c) => Color.alphaBlend(c.withValues(alpha: 0.12), surface);

  /// The inset pill behind chips on the hero card: a slightly darker shade of the gradient.
  Color heroChipOn(Color heroBg) =>
      Color.alphaBlend(const Color(0x29000000), heroBg);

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
    for (final bg in [
      surface,
      surfaceLow,
      surfaceContainer,
      surfaceHigh,
      background,
      card,
    ]) ...[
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
    // Tonal chips and icon badges: colored text/icon on its own tint.
    for (final (name, color) in [
      ('success', success),
      ('info', info),
      ('textSecondary', textSecondary),
    ])
      ('$name on $name tint (chip text)', color, tintOf(color), 4.5),
    ('brand on brand tint (icon badge)', brand, tintOf(brand), 3),
    for (final (i, h) in avatarHues.indexed)
      ('avatar hue $i on its tint', h, tintOf(h), 4.5),
    // Hero card: white and muted labels on both ends of the gradient.
    for (final bg in [heroStart, heroEnd]) ...[
      ('onHero on hero', onHero, bg, 4.5),
      ('onHeroMuted on hero', onHeroMuted, bg, 4.5),
      ('onHero on hero chip', onHero, heroChipOn(bg), 4.5),
      ('onHeroMuted on hero chip', onHeroMuted, heroChipOn(bg), 4.5),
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
      background: l(background, other.background),
      card: l(card, other.card),
      heroStart: l(heroStart, other.heroStart),
      heroEnd: l(heroEnd, other.heroEnd),
      onHero: l(onHero, other.onHero),
      onHeroMuted: l(onHeroMuted, other.onHeroMuted),
      skeletonHighlight: l(skeletonHighlight, other.skeletonHighlight),
      shadow: l(shadow, other.shadow),
      avatarHues: t < 0.5 ? avatarHues : other.avatarHues,
    );
  }
}
