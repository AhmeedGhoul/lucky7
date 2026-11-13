import 'package:finbardo/core/theme/contrast.dart';
import 'package:finbardo/core/theme/tokens/brand.dart';
import 'package:finbardo/core/theme/tokens/colors.dart';
import 'package:finbardo/core/theme/tokens/hero.dart';
import 'package:flutter/material.dart' show Brightness;
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('formula matches known values', () {
    expect(
      contrastRatio(const Color(0xFF000000), const Color(0xFFFFFFFF)),
      closeTo(21, 0.01),
    );
    expect(contrastRatio(Brand.white, Brand.white), closeTo(1, 0.01));
  });

  test('Lucky7: buttons use the deeper red; the game red is for icons and large text', () {
    expect(
      contrastRatio(Brand.white, Brand.deepRed),
      greaterThanOrEqualTo(4.5),
    );
    expect(contrastRatio(Brand.red, Brand.paper), greaterThanOrEqualTo(3));
    expect(contrastRatio(Brand.ink, Brand.mint), greaterThanOrEqualTo(4.5));
  });

  for (final (name, colors) in [
    ('light', AppColors.light),
    ('dark', AppColors.dark),
  ]) {
    test('every pair used in the $name theme passes WCAG AA', () {
      final failures = [
        for (final (label, fg, bg, min) in colors.usedPairs)
          if (contrastRatio(fg, bg) < min)
            '$label on $bg: ${contrastRatio(fg, bg).toStringAsFixed(2)} < $min',
      ];
      expect(failures, isEmpty);
    });
  }

  for (final (name, colors, b) in [
    ('light', AppColors.light, Brightness.light),
    ('dark', AppColors.dark, Brightness.dark),
  ]) {
    for (final style in HeroStyle.values) {
      test('hero style ${style.name} passes AA in the $name theme', () {
        final p = HeroPalette.of(colors, b, style);
        final failures = [
          for (final (label, fg, bg) in p.pairs)
            if (contrastRatio(fg, bg) < 4.5)
              '$label: ${contrastRatio(fg, bg).toStringAsFixed(2)} < 4.5',
        ];
        expect(failures, isEmpty);
      });
    }
  }
}
