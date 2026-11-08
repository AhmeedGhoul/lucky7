import 'package:finbardo/core/config/features.dart';
import 'package:decimal/decimal.dart';
import 'package:finbardo/core/money/money.dart';
import 'package:finbardo/core/widgets/status_chip.dart';
import 'package:finbardo/core/widgets/surfaces.dart';
import 'package:finbardo/features/dashboard/presentation/dashboard_screen.dart';
import 'package:finbardo/features/transactions/presentation/transaction_providers.dart';
import 'package:finbardo/features/treasury/presentation/member_positions_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../reports/fixtures.dart';
import '../reports/report_harness.dart';
import '../transactions/fixtures.dart' show vp;

String tnd(String v) => Money.format(Decimal.parse(v));

void main() {
  group('Dashboard (spec §14.1)', () {
    testWidgets('greets the user with name and role', (t) async {
      await pumpRouted(t, const DashboardScreen(), user: vp);
      expect(
        inKey('dash-greeting', find.textContaining(vp.fullName)),
        findsOneWidget,
      );
      expect(inKey('dash-greeting', find.text('VP Finance')), findsOneWidget);
    });

    testWidgets('treasury and member balances are never merged', (t) async {
      await pumpRouted(t, const DashboardScreen());
      // Total = Bank 1 + Bank 2 + Petty Cash only.
      expect(
        inKey('dash-treasury-total', find.text(tnd('5150.5'))),
        findsOneWidget,
      );
      for (final member in ['777', '120', '300']) {
        expect(inKey('dash-treasury', find.text(tnd(member))), findsNothing);
      }
      // Member amounts sit in their own card, outside the treasury card.
      expect(inKey('dash-held-amount', find.text(tnd('777'))), findsOneWidget);
      expect(inKey('dash-owed-amount', find.text(tnd('120'))), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('dash-treasury')),
          matching: find.byKey(const Key('dash-members')),
        ),
        findsNothing,
      );
      // And the total would differ if they were added in.
      expect(find.text(tnd('6047.5')), findsNothing);
    });

    testWidgets('treasury card opens Treasury', (t) async {
      await pumpRouted(t, const DashboardScreen());
      await tapKey(t, 'dash-treasury');
      expect(routeText('/treasury'), findsOneWidget);
    });

    testWidgets(
      'this month: income, expenses, labelled net; opens that month P&L',
      (t) async {
        await pumpRouted(t, const DashboardScreen());
        expect(inKey('dash-income', find.text(tnd('6305'))), findsOneWidget);
        expect(
          inKey('dash-expenses', find.text(tnd('-2824.75'))),
          findsOneWidget,
        );
        expect(inKey('dash-net', find.text('Surplus')), findsOneWidget);
        expect(
          inKey('dash-net', find.byIcon(Icons.trending_up)),
          findsOneWidget,
        );
        expect(find.byType(NetTrendChart), findsOneWidget);
        final sem = t.getSemantics(find.byKey(const Key('dash-trend')));
        expect(sem.label, contains('July 2026 −120.000 TND'));
        await tapKey(t, 'dash-month');
        expect(routeText('/dashboard/pnl?month=2026-11'), findsOneWidget);
      },
    );

    testWidgets('deficit month is labelled Deficit', (t) async {
      await pumpRouted(
        t,
        const DashboardScreen(),
        api: FakeReportsApi(dashboard: dashboardJson(net: '-50.000')),
      );
      expect(inKey('dash-net', find.text('Deficit')), findsOneWidget);
      expect(
        inKey('dash-net', find.byIcon(Icons.trending_down)),
        findsOneWidget,
      );
    });

    group('attention items open the right screen', () {
      for (final key in ['held', 'owed', 'advances']) {
        testWidgets('$key -> member positions sheet', (t) async {
          await pumpRouted(t, const DashboardScreen());
          await tapKey(t, 'attn-$key');
          expect(find.byType(MemberPositionsSheet), findsOneWidget);
        });
      }

      testWidgets('reconciliations -> reconciliation list (flag on)', (
        t,
      ) async {
        await pumpRouted(t, const DashboardScreen(), features: Features.all);
        expect(
          inKey('attn-recs', find.text('1 reconciliation under investigation')),
          findsOneWidget,
        );
        await tapKey(t, 'attn-recs');
        expect(routeText('/treasury/reconciliations'), findsOneWidget);
      });

      testWidgets('stale Draft/Pending -> transactions filtered the same way', (
        t,
      ) async {
        final c = await pumpRouted(t, const DashboardScreen());
        expect(
          inKey(
            'attn-stale',
            find.text('3 Draft or Pending items older than 7 days'),
          ),
          findsOneWidget,
        );
        await tapKey(t, 'attn-stale');
        expect(routeText('/transactions'), findsOneWidget);
        final f = c.read(transactionFiltersProvider);
        expect(f.statuses, {RecordStatus.draft, RecordStatus.pending});
        expect(f.range.to, DateTime(2026, 10, 28));
      });

      testWidgets('nothing to do -> all clear, no items', (t) async {
        await pumpRouted(
          t,
          const DashboardScreen(),
          api: FakeReportsApi(
            dashboard: dashboardJson(
              held: 0,
              owed: 0,
              advances: 0,
              recs: 0,
              drafts: 0,
              pending: 0,
            ),
          ),
        );
        expect(find.byKey(const Key('attn-none')), findsOneWidget);
        expect(find.byKey(const Key('attn-held')), findsNothing);
      });
    });

    for (final (key, route) in [
      ('new', '/transactions/new'),
      ('transfer', '/treasury/new/transfer'),
      ('reconcile', '/treasury/reconciliations/new'),
    ]) {
      testWidgets('quick action $key opens $route', (t) async {
        await pumpRouted(t, const DashboardScreen(), features: Features.all);
        await tapKey(t, 'dash-action-$key');
        expect(routeText(route), findsOneWidget);
      });
    }

    testWidgets(
      'Reconcile hidden (VP decision V2): no quick action, no attention row',
      (t) async {
        await pumpRouted(t, const DashboardScreen());
        expect(find.byKey(const Key('dash-action-reconcile')), findsNothing);
        expect(find.byKey(const Key('attn-recs')), findsNothing);
        expect(find.byKey(const Key('dash-action-new')), findsOneWidget);
        expect(find.byKey(const Key('dash-action-transfer')), findsOneWidget);
        // Open advances still show, so they can be returned (VP decision V3).
        expect(find.byKey(const Key('attn-advances')), findsOneWidget);
      },
    );

    testWidgets('coming-soon modules are marked and show no numbers', (
      t,
    ) async {
      await pumpRouted(t, const DashboardScreen());
      for (final key in ['nc', 'budget', 'scenarios', 'forecast']) {
        final tile = find.byKey(Key('soon-$key'));
        expect(tile, findsOneWidget);
        expect(inKey('soon-$key', find.text('Coming soon')), findsOneWidget);
        final texts = find
            .descendant(of: tile, matching: find.byType(Text))
            .evaluate()
            .map((e) => (e.widget as Text).data ?? '');
        for (final s in texts) {
          expect(s, isNot(matches(RegExp(r'\d'))), reason: '$key: "$s"');
        }
        expect(
          find.descendant(of: tile, matching: find.textContaining('TND')),
          findsNothing,
        );
      }
    });
  });

  group('Home: Operations and profile (R11, analysis §6)', () {
    testWidgets('exchange card replaces "coming soon" and opens Operations', (
      t,
    ) async {
      await pumpRouted(t, const DashboardScreen());
      expect(find.byKey(const Key('soon-exchange')), findsNothing);
      expect(
        inKey('dash-exchange-outstanding', find.text(tnd('1820'))),
        findsOneWidget,
      );
      expect(
        inKey('dash-exchange-unpaid', find.text('6 unpaid')),
        findsOneWidget,
      );
      expect(
        inKey('dash-exchange-review', find.text('2 need review')),
        findsOneWidget,
      );
      // An amount still to collect is never part of the treasury total.
      expect(inKey('dash-treasury', find.text(tnd('1820'))), findsNothing);
      await tapKey(t, 'dash-exchange');
      expect(routeText('/operations'), findsOneWidget);
    });

    testWidgets('no exchange card when the backend sends no exchange block', (
      t,
    ) async {
      await pumpRouted(
        t,
        const DashboardScreen(),
        api: FakeReportsApi(dashboard: dashboardJson(exchange: false)),
      );
      expect(find.byKey(const Key('dash-exchange')), findsNothing);
    });

    testWidgets('the avatar in the app bar opens the profile', (t) async {
      await pumpRouted(t, const DashboardScreen());
      final button = t.widget<IconButton>(
        find.byKey(const Key('open-profile')),
      );
      expect(button.tooltip, 'Profile');
      await tapKey(t, 'open-profile');
      expect(routeText('/profile'), findsOneWidget);
    });
  });

  group('Home visuals (phase B)', () {
    testWidgets('treasury is the hero card, with the 3 locations as chips', (
      t,
    ) async {
      await pumpRouted(t, const DashboardScreen());
      final hero = find.byKey(const Key('dash-treasury'));
      expect(t.widget(hero), isA<HeroCard>());
      for (final l in ['BANK_1', 'BANK_2', 'PETTY_CASH']) {
        expect(
          find.descendant(of: hero, matching: find.byKey(Key('dash-loc-$l'))),
          findsOneWidget,
        );
      }
      // Members are a separate, normal card (spec §3.2).
      expect(
        t.widget(find.byKey(const Key('dash-members'))),
        isNot(isA<HeroCard>()),
      );
    });

    testWidgets('coming-soon modules are a horizontal row without numbers', (
      t,
    ) async {
      await pumpRouted(t, const DashboardScreen());
      final row = find.descendant(
        of: find.byKey(const Key('dash-coming-soon')),
        matching: find.byType(SingleChildScrollView),
      );
      expect(
        t.widget<SingleChildScrollView>(row).scrollDirection,
        Axis.horizontal,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('dash-coming-soon')),
          matching: find.textContaining('TND'),
        ),
        findsNothing,
      );
    });
  });
}
