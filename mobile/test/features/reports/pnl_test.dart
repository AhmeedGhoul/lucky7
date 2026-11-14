import 'package:decimal/decimal.dart';
import 'package:finbardo/core/money/money.dart';
import 'package:finbardo/core/widgets/surfaces.dart';
import 'package:finbardo/features/reports/domain/pnl.dart';
import 'package:finbardo/features/reports/presentation/pnl_account_screen.dart';
import 'package:finbardo/features/reports/presentation/pnl_screen.dart';
import 'package:finbardo/features/reports/presentation/pnl_widgets.dart';
import 'package:finbardo/features/transactions/domain/dates.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';
import 'report_harness.dart';

String tnd(String v) => Money.format(Decimal.parse(v));

void main() {
  group('P&L summary (spec §9.1)', () {
    testWidgets('the summary is a hero card with the result as a chip', (
      t,
    ) async {
      await pumpRouted(t, const PnlScreen());
      expect(t.widget(find.byKey(const Key('pnl-summary'))), isA<HeroCard>());
      expect(
        find.descendant(
          of: find.byKey(const Key('pnl-result')),
          matching: find.byType(HeroChip),
        ),
        findsOneWidget,
      );
    });

    testWidgets('contra-revenue is its own line and is subtracted from gross', (
      t,
    ) async {
      await pumpRouted(t, const PnlScreen());
      expect(inKey('pnl-gross', find.text(tnd('6505'))), findsOneWidget);
      // Shown separately, as a subtraction.
      expect(
        inKey('pnl-contra', find.text('Refunds & discounts')),
        findsOneWidget,
      );
      expect(inKey('pnl-contra', find.text(tnd('-200'))), findsOneWidget);
      expect(inKey('pnl-net-revenue', find.text(tnd('6305'))), findsOneWidget);
      // gross − contra = net revenue
      expect(
        Decimal.parse('6505') - Decimal.parse('200'),
        Decimal.parse('6305'),
      );
      // Its own section too, with the explanation.
      expect(
        find.byKey(const Key('pnl-section-contraRevenue')),
        findsOneWidget,
      );
      expect(
        inKey('pnl-section-contraRevenue', find.textContaining('subtracted')),
        findsOneWidget,
      );
    });

    testWidgets('surplus: label + icon, not color alone', (t) async {
      await pumpRouted(t, const PnlScreen());
      expect(inKey('pnl-result', find.text('Surplus')), findsOneWidget);
      expect(
        inKey('pnl-result', find.byIcon(Icons.trending_up)),
        findsOneWidget,
      );
      expect(inKey('pnl-result', find.text(tnd('3480.25'))), findsOneWidget);
      expect(inKey('pnl-expenses', find.text(tnd('-2824.75'))), findsOneWidget);
    });

    testWidgets('deficit: label + icon', (t) async {
      await pumpRouted(
        t,
        const PnlScreen(),
        api: FakeReportsApi(pnl: pnlJson(deficit: true)),
      );
      expect(inKey('pnl-result', find.text('Deficit')), findsOneWidget);
      expect(
        inKey('pnl-result', find.byIcon(Icons.trending_down)),
        findsOneWidget,
      );
      expect(inKey('pnl-result', find.text(tnd('695'))), findsOneWidget);
      expect(find.text('Surplus'), findsNothing);
    });

    testWidgets('no "LC |" prefixes; groups expand to their accounts', (
      t,
    ) async {
      await pumpRouted(t, const PnlScreen());
      expect(find.textContaining('LC |'), findsNothing);
      expect(find.textContaining('Internal |'), findsNothing);
      expect(
        find.text('Direct Revenue'),
        findsNWidgets(2),
      ); // revenue + contra groups
      expect(find.text('iGV Partner Fee'), findsNothing); // collapsed
      await tapKey(t, 'pnl-group-revenue-g-direct');
      expect(find.text('iGV Partner Fee'), findsOneWidget);
      expect(find.text('iGTa Partner Fee'), findsOneWidget);
      // A top-level account is a plain row.
      expect(find.byKey(const Key('pnl-account-a-bank')), findsOneWidget);
      expect(find.text('Bank Fees'), findsOneWidget);
    });

    testWidgets('empty sections are hidden; treasury accounts never appear', (
      t,
    ) async {
      await pumpRouted(t, const PnlScreen());
      expect(find.byKey(const Key('pnl-section-DIRECT_COST')), findsNothing);
      expect(find.byKey(const Key('pnl-section-LOSS')), findsNothing);
      // Never as P&L lines: the banks only appear in their own card beside the P&L.
      for (final s in ['Bank 1', 'Bank 2', 'Petty Cash']) {
        for (final section in [
          'revenue',
          'contraRevenue',
          'EXPENSE',
          'OVERHEAD',
        ]) {
          expect(inKey('pnl-section-$section', find.text(s)), findsNothing);
        }
        expect(inKey('pnl-cash', find.text(s)), findsOneWidget);
      }
    });

    testWidgets('exclusions explained in plain words', (t) async {
      await pumpRouted(t, const PnlScreen());
      final note = inKey('pnl-excluded', find.textContaining('Drafts'));
      expect(note, findsOneWidget);
      final text = (t.widget<Text>(note)).data!;
      for (final w in ['reminders', 'moves between', 'not paid yet']) {
        expect(text, contains(w));
      }
    });

    testWidgets('empty period shows the empty state and zero totals', (
      t,
    ) async {
      await pumpRouted(
        t,
        const PnlScreen(),
        api: FakeReportsApi(pnl: pnlJson(empty: true)),
      );
      expect(find.byKey(const Key('pnl-empty')), findsOneWidget);
      expect(inKey('pnl-result', find.text('Break-even')), findsOneWidget);
    });
  });

  group('P&L period', () {
    testWidgets('defaults to the current month; arrows step months', (t) async {
      final api = FakeReportsApi();
      await pumpRouted(t, const PnlScreen(), api: api);
      expect(api.pnlCalls.last.toQuery(), {
        'period': 'month',
        'month': '2026-11',
      });
      expect(find.text('Month · November 2026'), findsOneWidget);
      await tapKey(t, 'pnl-prev');
      expect(api.pnlCalls.last.toQuery(), {
        'period': 'month',
        'month': '2026-10',
      });
    });

    testWidgets('a month from the dashboard link', (t) async {
      final api = FakeReportsApi();
      await pumpRouted(
        t,
        PnlScreen(initial: PnlPeriod.tryMonth('2026-09')),
        api: api,
      );
      expect(api.pnlCalls.last.monthKey, '2026-09');
    });

    testWidgets('sheet: semester and term (February to January)', (t) async {
      final api = FakeReportsApi();
      await pumpRouted(t, const PnlScreen(), api: api);
      await tapKey(t, 'pnl-period');
      await t.tap(find.text('Semester'));
      await t.pumpAndSettle();
      await tapKey(t, 'pnl-semester-s-fall');
      await tapKey(t, 'pnl-period-apply');
      expect(api.pnlCalls.last.toQuery(), {
        'period': 'semester',
        'semesterId': 's-fall',
      });
      expect(find.byKey(const Key('pnl-prev')), findsNothing);

      await tapKey(t, 'pnl-period');
      await t.tap(find.text('Term'));
      await t.pumpAndSettle();
      await tapKey(t, 'pnl-period-apply');
      expect(api.pnlCalls.last.toQuery(), {'period': 'term', 'year': '2026'});
    });

    test('custom range query', () {
      final p = PnlPeriod.custom(
        DayRange(DateTime(2026, 9, 1), DateTime(2026, 9, 15)),
      );
      expect(p.toQuery(), {
        'period': 'custom',
        'dateFrom': '2026-09-01',
        'dateTo': '2026-09-15',
      });
      expect(PnlPeriod.tryMonth('2026-13'), isNull);
      expect(
        PnlPeriod.month(DateTime(2026, 1, 9)).step(-1)!.monthKey,
        '2025-12',
      );
    });

    test('labels strip prefixes', () {
      expect(pnlAccountLabel('LC | Overhead Costs: (Office)'), 'Office');
      expect(pnlGroupLabel('LC | Overhead Costs'), 'Overhead Costs');
      expect(pnlAccountLabel('LC | Bank Fees'), 'Bank Fees');
    });
  });

  group('Bank and cash, whole-section drill-down (VP request 2026-11-13)', () {
    testWidgets('the P&L shows each bank and Petty Cash on the last day', (
      t,
    ) async {
      await pumpRouted(t, const PnlScreen());
      expect(find.text('Bank and cash on 30 Nov 2026'), findsOneWidget);
      expect(inKey('pnl-cash-bank1', find.text(tnd('12500'))), findsOneWidget);
      expect(inKey('pnl-cash-bank2', find.text(tnd('830.25'))), findsOneWidget);
      expect(inKey('pnl-cash-petty', find.text(tnd('45.5'))), findsOneWidget);
      expect(
        inKey('pnl-cash-total', find.text(tnd('13375.75'))),
        findsOneWidget,
      );
    });

    for (final (key, api) in [
      ('revenue', 'REVENUE'),
      ('OVERHEAD', 'OVERHEAD'),
    ]) {
      testWidgets('tapping $key lists every account of it for the month', (
        t,
      ) async {
        await pumpRouted(t, const PnlScreen());
        await tapKey(t, 'pnl-section-open-$key');
        expect(
          routeText('/dashboard/pnl/accounts/section-$api'),
          findsOneWidget,
        );
      });
    }

    testWidgets('a section list names the account on each line', (t) async {
      final api = FakeReportsApi();
      await pumpRouted(
        t,
        PnlAccountScreen(
          accountId: 'section-OVERHEAD',
          args: PnlAccountArgs(
            name: 'Overhead',
            total: Decimal.parse('2800'),
            period: PnlPeriod.month(DateTime(2026, 11)),
          ),
        ),
        api: api,
      );
      expect(api.entryCalls.single.$1, 'section-OVERHEAD');
      expect(
        find.textContaining('Overhead Costs: (Office) · 3 Nov 2026'),
        findsOneWidget,
      );
    });
  });

  group('Drill-down', () {
    testWidgets(
      'tapping an account opens its journal lines for the same period',
      (t) async {
        await pumpRouted(t, const PnlScreen());
        await tapKey(t, 'pnl-account-a-bank');
        expect(routeText('/dashboard/pnl/accounts/a-bank'), findsOneWidget);
      },
    );

    final args = PnlAccountArgs(
      name: 'Office',
      total: Decimal.parse('2800'),
      period: PnlPeriod.month(DateTime(2026, 11)),
    );

    testWidgets('lists lines with total; reversal is marked', (t) async {
      final api = FakeReportsApi();
      await pumpRouted(
        t,
        PnlAccountScreen(accountId: 'a-office', args: args),
        api: api,
      );
      expect(api.entryCalls.single.$1, 'a-office');
      expect(api.entryCalls.single.$2.monthKey, '2026-11');
      expect(
        inKey('pnl-account-total', find.text(tnd('2800'))),
        findsOneWidget,
      );
      expect(find.textContaining('Reversal'), findsOneWidget);
      expect(find.textContaining('LC |'), findsNothing);
    });

    for (final (entry, route) in [
      ('e-tx', '/transactions/tx-1'),
      ('e-mv', '/treasury/movements/mv-1'),
      ('e-rec', '/treasury/reconciliations/rec-1'),
      // VP §10: an exchange payment opens its participant in Operations.
      ('e-ex', '/operations/x-1'),
    ]) {
      testWidgets('line $entry opens its source $route', (t) async {
        await pumpRouted(
          t,
          PnlAccountScreen(accountId: 'a-office', args: args),
        );
        await tapKey(t, 'pnl-entry-$entry');
        expect(routeText(route), findsOneWidget);
      });
    }

    testWidgets('an exchange payment line is labelled "Operations"', (t) async {
      await pumpRouted(t, PnlAccountScreen(accountId: 'a-office', args: args));
      expect(
        inKey('pnl-entry-e-ex', find.textContaining('Operations')),
        findsOneWidget,
      );
    });

    testWidgets(
      'opened without a total (from a participant): the total is loaded',
      (t) async {
        final api = FakeReportsApi();
        await pumpRouted(
          t,
          PnlAccountScreen(
            accountId: 'a-igta',
            args: PnlAccountArgs(
              name: 'iGTa Partner Fee',
              period: PnlPeriod.month(DateTime(2026, 11)),
            ),
          ),
          api: api,
        );
        expect(api.totalCalls.single.$1, 'a-igta');
        expect(
          inKey('pnl-account-total', find.text(tnd('3050.500'))),
          findsOneWidget,
        );
      },
    );
  });
}
