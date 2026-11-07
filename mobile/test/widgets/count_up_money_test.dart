import 'package:decimal/decimal.dart';
import 'package:finbardo/core/money/money.dart';
import 'package:finbardo/core/widgets/count_up_money.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

void main() {
  final amount = Decimal.parse('5150.500');
  String shown(Decimal v) => Money.format(v);

  group('CountUpMoney (display-only Decimal interpolation)', () {
    test(
      'values are Decimal with 3 decimals and end exactly on the amount',
      () {
        expect(CountUpMoney.valueAt(amount, 0), Decimal.zero);
        expect(CountUpMoney.valueAt(amount, 1), amount);
        expect(CountUpMoney.valueAt(amount, 1.2), amount);
        final mid = CountUpMoney.valueAt(amount, 0.5);
        expect(mid, Decimal.parse('2575.250'));
        expect(mid.scale, lessThanOrEqualTo(3));
        // Odd fractions stay exact Decimals (no float noise).
        expect(
          CountUpMoney.valueAt(Decimal.parse('0.001'), 0.333).scale,
          lessThanOrEqualTo(3),
        );
      },
    );

    testWidgets('counts up once, then shows the exact amount', (t) async {
      await t.pumpWidget(wrap(CountUpMoney(amount)));
      await t.pump(const Duration(milliseconds: 100));
      // Mid-animation the visible number is lower than the final amount.
      expect(
        find.text(shown(amount)),
        findsOneWidget,
      ); // invisible width holder
      await t.pumpAndSettle();
      expect(find.text(shown(amount)), findsOneWidget);
      expect(t.hasRunningAnimations, isFalse);
    });

    testWidgets('a refreshed value appears immediately (no replay)', (t) async {
      await t.pumpWidget(wrap(CountUpMoney(amount)));
      await t.pumpAndSettle();
      final next = Decimal.parse('6000.000');
      await t.pumpWidget(wrap(CountUpMoney(next)));
      await t.pump();
      // Only the final text: no counting layer on top.
      expect(find.byType(Text), findsOneWidget);
      expect(find.text(shown(next)), findsOneWidget);
    });

    testWidgets('no animation with reduce motion', (t) async {
      await t.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: wrap(CountUpMoney(amount)),
        ),
      );
      expect(t.hasRunningAnimations, isFalse);
      expect(find.text(shown(amount)), findsOneWidget);
    });

    testWidgets('screen readers hear the final amount while counting', (
      t,
    ) async {
      final handle = t.ensureSemantics();
      await t.pumpWidget(wrap(CountUpMoney(amount)));
      await t.pump(const Duration(milliseconds: 100));
      expect(
        find.bySemanticsLabel(
          '${Money.format(amount, withCurrency: false)} dinars',
        ),
        findsOneWidget,
      );
      await t.pumpAndSettle();
      handle.dispose();
    });
  });
}
