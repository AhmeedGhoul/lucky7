import 'package:finbardo/core/widgets/one_line_label.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_checks.dart';

/// The checker itself must catch what it claims to catch.
void main() {
  setUpAll(loadAppFonts);
  const v = Variant(360, 1.0, false);

  /// [child] in a box of [width], inside a Scaffold (so the theme's text style applies).
  Future<void> pumpBox(WidgetTester tester, double width, Widget child) =>
      pumpVariant(
        tester,
        v,
        Scaffold(
          body: Center(
            child: SizedBox(width: width, child: child),
          ),
        ),
      );

  testWidgets('detects a word broken across lines', (tester) async {
    await pumpBox(tester, 40, const Text('Transactions'));
    expect(midWordBreaks(tester), isNotEmpty);
  });

  testWidgets('a break at a space is fine', (tester) async {
    await pumpBox(tester, 90, const Text('Mark as Done'));
    expect(midWordBreaks(tester), isEmpty);
  });

  testWidgets('OneLineLabel never breaks a word, even when far too narrow', (
    tester,
  ) async {
    await pumpBox(tester, 40, const OneLineLabel('Transactions'));
    expect(midWordBreaks(tester), isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('OneLineLabel shrinks to fit before it ellipsizes', (
    tester,
  ) async {
    await pumpBox(tester, 80, const OneLineLabel('Transactions'));
    final box = tester.renderObject<RenderBox>(find.byType(ShrinkToFit));
    expect(box.size.width, lessThanOrEqualTo(80));
    expect(tester.takeException(), isNull);
  });
}
