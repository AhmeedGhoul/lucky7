// V42: a term runs 1 February → 31 January. At a new term, VP Finance keeps each balance or starts
// the term from a new value; the card is not shown in the first term (opening balances did that).
import 'package:finbardo/features/auth/domain/user.dart';
import 'package:finbardo/features/transactions/domain/dates.dart';
import 'package:finbardo/features/treasury/presentation/treasury_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../transactions/fixtures.dart' show vp;
import '../../responsive/layout_checks.dart' show settle;
import 'fixtures.dart';
import 'treasury_test.dart' show pump;

void main() {
  test('terms run 1 February to 31 January', () {
    expect(termStartYear(DateTime(2027, 1, 31)), 2026);
    expect(termStartYear(DateTime(2027, 2, 1)), 2027);
    expect(termLabel(2026), '2026.27');
    final now = DateTime(2026, 11, 26);
    expect(
      rangeFor(DatePreset.thisTerm, now),
      DayRange(DateTime(2026, 2, 1), DateTime(2027, 1, 31)),
    );
    expect(
      rangeFor(DatePreset.lastTerm, now),
      DayRange(DateTime(2025, 2, 1), DateTime(2026, 1, 31)),
    );
  });

  testWidgets('new term: VP Finance keeps a balance or sets a new value', (
    t,
  ) async {
    final api = await pump(
      t,
      const TreasuryScreen(),
      user: vp,
      api: FakeTreasuryApi(newTerm: true),
    );
    expect(find.byKey(const Key('term-opening')), findsOneWidget);
    expect(find.text('New term 2027.28'), findsOneWidget);
    await t.tap(find.byKey(const Key('term-keep-BANK_1')));
    await settle(t); // the success message keeps a small animation running
    expect(api.termDecisions, ['BANK_1 KEEP']);
    await t.tap(find.byKey(const Key('term-set-BANK_2')));
    await settle(t);
    await t.enterText(find.byKey(const Key('term-value')), '950');
    await t.tap(find.byKey(const Key('term-save')));
    await settle(t);
    expect(api.termDecisions.last, 'BANK_2 SET 950.000');
  });

  testWidgets('not in the first term, and never for a Finance Manager', (
    t,
  ) async {
    await pump(t, const TreasuryScreen(), user: vp);
    expect(find.byKey(const Key('term-opening')), findsNothing);
  });

  testWidgets('a Finance Manager never sees it', (t) async {
    await pump(t, const TreasuryScreen(), api: FakeTreasuryApi(newTerm: true));
    expect(find.byKey(const Key('term-opening')), findsNothing);
  });

  test('roles', () => expect(vp.role, Role.vpFinance));
}
