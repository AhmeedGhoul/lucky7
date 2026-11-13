import 'package:flutter/material.dart';

import 'brand.dart';

/// Semantic color tokens, light and dark. Read with `context.colors` (see theme_context.dart).
///
/// Lucky7 board-game theme. Accessibility (WCAG AA, checked by test/core/contrast_test.dart):
/// - Game red #E31B23 is for icons and large text only; filled buttons with small white text
///   use the deeper red #C8102E.
/// - Money mint is never behind white text: it uses [onAccent] ink.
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
    required this.tileBorder,
  });

  /// The ink outline of "board tile" cards (light: near-black; dark: a soft warm line).
  final Color tileBorder;

  /// The brand red: large text, icons, focus rings, selected indicators.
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
    brand: Brand.red,
    primary: Brand.deepRed,
    onPrimary: Brand.white,
    primaryContainer: Color(0xFFFBDAD6),
    onPrimaryContainer: Color(0xFF3A0A0C),
    accent: Brand.mint,
    onAccent: Color(0xFF10241A),
    success: Color(0xFF1D6B3A),
    warning: Color(0xFF8A4B00),
    error: Color(0xFFB3121B),
    onError: Brand.white,
    info: Color(0xFF1F4E8C),
    income: Color(0xFF1D6B3A),
    expense: Color(0xFFB3121B),
    surface: Brand.ivory,
    surfaceLow: Brand.paper,
    surfaceContainer: Color(0xFFEFE8DA),
    surfaceHigh: Color(0xFFE6DDCB),
    outline: Color(0xFF7D7365),
    outlineVariant: Color(0xFFDCD2BF),
    textPrimary: Brand.ink,
    textSecondary: Color(0xFF574E43),
    textDisabled: Color(0xFF9A9082),
    skeleton: Color(0xFFEAE2D2),
    background: Brand.paper,
    card: Brand.ivory,
    heroStart: Color(0xFFA5121A),
    heroEnd: Color(0xFFC81E26),
    onHero: Brand.white,
    onHeroMuted: Color(0xFFFFE6E2),
    skeletonHighlight: Color(0xFFF6F1E6),
    shadow: Brand.ink,
    tileBorder: Brand.ink,
    // The colour groups of a property board, dark enough for text on their tint.
    avatarHues: [
      Color(0xFFB3121B),
      Color(0xFF1F4E8C),
      Color(0xFF1D6B3A),
      Color(0xFF7A4A12),
      Color(0xFF8E2A6B),
      Color(0xFF0E6577),
      Color(0xFF6E5300),
    ],
  );

  static const dark = AppColors(
    brand: Color(0xFFFF6B61),
    primary: Color(0xFFFF7A70),
    onPrimary: Color(0xFF1A0606),
    primaryContainer: Color(0xFF5A1418),
    onPrimaryContainer: Color(0xFFFFDAD6),
    accent: Color(0xFF7FD3A6),
    onAccent: Color(0xFF0B2116),
    success: Color(0xFF6FD99B),
    warning: Color(0xFFFFB74D),
    error: Color(0xFFFF8A80),
    onError: Color(0xFF1A0606),
    info: Color(0xFF9CC3FF),
    income: Color(0xFF6FD99B),
    expense: Color(0xFFFF8A80),
    surface: Color(0xFF15110D),
    surfaceLow: Color(0xFF1C1712),
    surfaceContainer: Color(0xFF241E18),
    surfaceHigh: Color(0xFF2E261F),
    outline: Color(0xFF8F8577),
    outlineVariant: Color(0xFF3B3229),
    textPrimary: Color(0xFFF4EDE1),
    textSecondary: Color(0xFFC9BEAE),
    textDisabled: Color(0xFF7A7064),
    skeleton: Color(0xFF2E261F),
    background: Color(0xFF15110D),
    card: Color(0xFF201A15),
    heroStart: Color(0xFF7A0F15),
    heroEnd: Color(0xFF9E1B22),
    onHero: Brand.white,
    onHeroMuted: Color(0xFFFFDAD6),
    skeletonHighlight: Color(0xFF3D342A),
    shadow: Color(0xFF000000),
    tileBorder: Color(0xFF4A3F34),
    avatarHues: [
      Color(0xFFFF8A80),
      Color(0xFF9CC3FF),
      Color(0xFF6FD99B),
      Color(0xFFE8B36A),
      Color(0xFFF59AC4),
      Color(0xFF5FD4DC),
      Color(0xFFF2D46B),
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
      tileBorder: l(tileBorder, other.tileBorder),
      avatarHues: t < 0.5 ? avatarHues : other.avatarHues,
    );
  }
}
