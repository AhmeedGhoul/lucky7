import 'package:flutter/material.dart';

import 'brand.dart';
import 'colors.dart';

/// How the one prominent card of a screen (HeroCard) looks.
enum HeroStyle {
  /// Brand dark blue → blue gradient, white text (Phase B).
  gradient,

  /// Card surface, hairline border, dark text; brand blue only as a thin accent bar.
  neutral,

  /// Near-black navy, white text, a subtle blue glow (premium banking).
  deep,

  /// Very light blue tint, dark blue text, no gradient.
  tint,
}

/// THE switch: every HeroCard without an explicit style uses this. Change one line.
/// Lucky7: the red board banner.
const HeroStyle appHeroStyle = HeroStyle.gradient;

/// Colors of a hero style, resolved for the light or dark theme.
/// Text and icons inside a HeroCard read these via `context.hero`.
@immutable
class HeroPalette {
  const HeroPalette({
    required this.style,
    required this.background,
    required this.fg,
    required this.muted,
    required this.chip,
    this.gradientEnd,
    this.border,
    this.accentBar,
    this.glow,
  });

  final HeroStyle style;
  final Color background;

  /// Set for [HeroStyle.gradient] only.
  final Color? gradientEnd;
  final Color fg;
  final Color muted;

  /// Background of chips inside the hero.
  final Color chip;
  final Color? border;

  /// A thin brand bar on the leading edge ([HeroStyle.neutral]).
  final Color? accentBar;

  /// Soft colored shadow.
  final Color? glow;

  factory HeroPalette.of(AppColors c, Brightness b, HeroStyle style) {
    final light = b == Brightness.light;
    return switch (style) {
      HeroStyle.gradient => HeroPalette(
        style: style,
        background: c.heroStart,
        gradientEnd: c.heroEnd,
        fg: c.onHero,
        muted: c.onHeroMuted,
        chip: c.heroChipOn(c.heroEnd),
        border: c.tileBorder,
      ),
      HeroStyle.neutral => HeroPalette(
        style: style,
        background: c.card,
        fg: c.textPrimary,
        muted: c.textSecondary,
        chip: c.surfaceLow,
        border: c.outlineVariant,
        accentBar: c.brand,
      ),
      HeroStyle.deep => HeroPalette(
        style: style,
        background: light ? Brand.ink : const Color(0xFF0B0907),
        fg: Brand.white,
        muted: const Color(0xFFD9CFC2),
        chip: light ? const Color(0xFF2A241D) : const Color(0xFF1C1712),
        border: light ? null : const Color(0xFF3B3229),
        glow: Brand.red.withValues(alpha: light ? 0.28 : 0.18),
      ),
      HeroStyle.tint => HeroPalette(
        style: style,
        background: light ? const Color(0xFFFDE8E5) : const Color(0xFF3A1214),
        fg: light ? const Color(0xFF7A0F15) : const Color(0xFFFFDAD6),
        muted: light ? const Color(0xFF5E2A2C) : const Color(0xFFE8BDB8),
        chip: light ? const Color(0xFFF9D5D0) : const Color(0xFF4A1A1D),
        border: light ? const Color(0xFFF2C2BC) : const Color(0xFF5E2328),
      ),
    };
  }

  /// Every text / background pair of this style, for the contrast test.
  List<(String, Color, Color)> get pairs => [
    for (final bg in [background, ?gradientEnd, chip]) ...[
      ('${style.name} fg', fg, bg),
      ('${style.name} muted', muted, bg),
    ],
  ];
}
