import 'package:flutter/material.dart';

import 'tokens/colors.dart';
import 'tokens/hero.dart';
import 'tokens/typography.dart';

extension ThemeContext on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
  TextTheme get text => Theme.of(this).textTheme;

  /// The money type scale (see [AmountStyles]).
  AmountStyles get amounts => AppTypography.amounts(text);

  /// Small, letter-spaced, secondary label above a figure or a group ("TREASURY").
  TextStyle get overline => text.labelMedium!.copyWith(
    color: colors.textSecondary,
    letterSpacing: 0.8,
  );

  /// Colors for content inside the nearest HeroCard (or the app's default hero style).
  HeroPalette get hero =>
      HeroScope.maybeOf(this) ??
      HeroPalette.of(colors, Theme.of(this).brightness, appHeroStyle);

  /// True when the user turned on "remove animations" / reduce motion.
  bool get reduceMotion => MediaQuery.disableAnimationsOf(this);

  /// [d], or zero when the user asked to reduce motion. Every animation goes through this.
  Duration motion(Duration d) => reduceMotion ? Duration.zero : d;
}

/// Gives the content of a HeroCard its palette.
class HeroScope extends InheritedWidget {
  const HeroScope({super.key, required this.palette, required super.child});
  final HeroPalette palette;

  static HeroPalette? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<HeroScope>()?.palette;

  @override
  bool updateShouldNotify(HeroScope old) => old.palette != palette;
}
