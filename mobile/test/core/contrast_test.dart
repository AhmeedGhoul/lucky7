import 'package:finbardo/core/theme/contrast.dart';
import 'package:finbardo/core/theme/tokens/brand.dart';
import 'package:finbardo/core/theme/tokens/colors.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('formula matches known values', () {
    expect(
      contrastRatio(const Color(0xFF000000), const Color(0xFFFFFFFF)),
      closeTo(21, 0.01),
    );
    expect(contrastRatio(Brand.white, Brand.blue), closeTo(3.98, 0.01));
    expect(contrastRatio(Brand.white, Brand.darkBlue), closeTo(8.65, 0.01));
  });

  test('white text on brand blue is NOT allowed for small text (why buttons use dark blue)', () {
    expect(contrastRatio(Brand.white, Brand.blue), lessThan(4.5));
    expect(contrastRatio(Brand.white, Brand.blue), greaterThanOrEqualTo(3));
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
}
