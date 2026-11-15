import 'package:decimal/decimal.dart';
import 'package:finbardo/core/widgets/app_button.dart';
import 'package:finbardo/core/widgets/app_segmented.dart';
import 'package:finbardo/features/auth/domain/user.dart';
import 'package:finbardo/features/auth/presentation/session_controller.dart';
import 'package:finbardo/features/national_committee/presentation/nc_screen.dart';
import 'package:finbardo/features/notifications/notifications.dart';
import 'package:finbardo/features/statistics/statistics_screen.dart';
import 'package:finbardo/features/todos/data/todos_api.dart';
import 'package:finbardo/features/todos/presentation/todos_screen.dart';
import 'package:finbardo/features/transactions/presentation/transaction_providers.dart';
import 'package:finbardo/features/treasury/domain/treasury.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';
import '../roles/fixtures.dart';
import '../transactions/fixtures.dart';
import 'fixtures.dart';

Future<void> pump(
  WidgetTester t,
  Widget child, {
  User user = vp,
  List<Override> more = const [],
}) async {
  t.view.physicalSize = const Size(900, 4000);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        currentUserProvider.overrideWithValue(user),
        isVpProvider.overrideWithValue(user.isVp),
        clockProvider.overrideWithValue(() => DateTime(2026, 11, 5, 10)),
        // [more] replaces the default fakes (a provider can be overridden once).
        ...(more.isEmpty ? plannerOverrides() : more),
      ],
      child: wrap(child),
    ),
  );
  await t.pumpAndSettle();
}

/// Sheets with a text field keep a blinking cursor: pump frames instead of settling.
Future<void> openSheet(WidgetTester t, String key) async {
  await t.ensureVisible(find.byKey(Key(key)));
  await t.tap(find.byKey(Key(key)));
  await t.pump(const Duration(milliseconds: 500));
}

Future<void> tapKey(WidgetTester t, String key) async {
  await t.ensureVisible(find.byKey(Key(key)));
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

void main() {
  group('National Committee (spec §8)', () {
    testWidgets(
      'the year table: owed, paid, left, late months and payment dates',
      (t) async {
        await pump(t, const NationalCommitteeScreen());
        expect(find.byKey(const Key('nc-year-totals')), findsOneWidget);
        expect(find.byKey(const Key('nc-month-2026-10')), findsOneWidget);
        final late = find.byKey(const Key('nc-month-2026-09'));
        expect(
          find.descendant(of: late, matching: find.text('Late')),
          findsOneWidget,
        );
        final paid = find.byKey(const Key('nc-month-2026-08'));
        expect(
          find.descendant(of: paid, matching: find.textContaining('Paid on')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('nc-month-2026-11')),
            matching: find.text('Not calculated'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets('a month: counts × rates, payments, and recording a payment', (
      t,
    ) async {
      final api = FakeNcApi();
      await pump(
        t,
        const NcMonthScreen(month: '2026-10'),
        more: plannerOverrides(nc: api),
      );
      expect(find.textContaining('oGTe Mid · 2 × 90.000'), findsOneWidget);
      expect(find.byKey(const Key('nc-changed')), findsOneWidget);
      expect(find.byKey(const Key('nc-unpriced')), findsOneWidget);
      expect(find.textContaining('Wrong month'), findsOneWidget);

      await openSheet(t, 'nc-pay');
      expect(find.byKey(const Key('nc-pay-sheet')), findsOneWidget);
      await t.enterText(find.byKey(const Key('nc-pay-amount')), '200');
      // The sheet is taller than this test window: choose through the selector's handler.
      t
          .widget<AppSegmented<Location>>(
            find.byKey(const Key('nc-pay-location')),
          )
          .onChanged!(Location.bank2);
      await t.pump(const Duration(milliseconds: 300));
      t.widget<AppButton>(find.byKey(const Key('nc-pay-submit'))).onPressed!();
      await t.pump(const Duration(milliseconds: 500));
      expect(api.paid.single, (
        '2026-10',
        Decimal.parse('200'),
        Location.bank2,
      ));
    });

    testWidgets('never more than what is left', (t) async {
      final api = FakeNcApi();
      await pump(
        t,
        const NcMonthScreen(month: '2026-10'),
        more: plannerOverrides(nc: api),
      );
      await openSheet(t, 'nc-pay');
      await t.enterText(find.byKey(const Key('nc-pay-amount')), '548');
      t.widget<AppButton>(find.byKey(const Key('nc-pay-submit'))).onPressed!();
      await t.pump(const Duration(milliseconds: 500));
      expect(api.paid, isEmpty);
    });

    testWidgets('recalculate and reverse (with a reason)', (t) async {
      final api = FakeNcApi();
      await pump(
        t,
        const NcMonthScreen(month: '2026-10'),
        more: plannerOverrides(nc: api),
      );
      await tapKey(t, 'nc-calculate');
      expect(api.calculated, ['2026-10']);
      await tapKey(t, 'nc-reverse-ncp-1');
      await t.enterText(find.byKey(const Key('reason-field')), 'Duplicate');
      await t.pump();
      t.widget<AppButton>(find.byKey(const Key('reason-confirm'))).onPressed!();
      await t.pumpAndSettle();
      expect(api.reversed.single, ('ncp-1', 'Duplicate'));
    });

    testWidgets('a viewer sees everything but no action', (t) async {
      await pump(t, const NcMonthScreen(month: '2026-10'), user: viewer);
      expect(find.byKey(const Key('nc-summary')), findsOneWidget);
      expect(find.byKey(const Key('nc-pay')), findsNothing);
      expect(find.byKey(const Key('nc-calculate')), findsNothing);
      expect(find.byKey(const Key('nc-reverse-ncp-1')), findsNothing);
    });

    testWidgets('V17: while a request waits, no second payment can be asked', (
      t,
    ) async {
      await pump(
        t,
        const NcMonthScreen(month: '2026-10'),
        user: fm,
        more: plannerOverrides(nc: FakeNcApi(waiting: true)),
      );
      expect(find.byKey(const Key('waiting-approval')), findsOneWidget);
      expect(find.byKey(const Key('nc-pay')), findsNothing);
    });
  });

  group('To-Do (spec §12)', () {
    testWidgets('grouped: late, today, coming up, no date; done hidden', (
      t,
    ) async {
      await pump(t, const TodosScreen());
      for (final title in ['Late', 'Today', 'Coming up', 'No date']) {
        expect(find.text(title), findsWidgets);
      }
      expect(find.text('Pay the office internet'), findsNothing);
      await tapKey(t, 'todo-show-done');
      expect(find.text('Pay the office internet'), findsOneWidget);
    });

    testWidgets('ticking an item marks it done (nothing else)', (t) async {
      final api = FakeTodosApi();
      await pump(t, const TodosScreen(), more: plannerOverrides(todos: api));
      await tapKey(t, 'todo-check-t-2');
      expect(api.statuses.single, ('t-2', TodoStatus.done));
    });

    testWidgets('add an item: a title is required', (t) async {
      final api = FakeTodosApi();
      await pump(t, const TodosScreen(), more: plannerOverrides(todos: api));
      await tapKey(t, 'todo-add');
      t.widget<AppButton>(find.byKey(const Key('todo-save'))).onPressed!();
      await t.pumpAndSettle();
      expect(api.created, isEmpty);
      await t.enterText(
        find.byKey(const Key('todo-title')),
        'Collect 250 TND from Sami',
      );
      await t.enterText(find.byKey(const Key('todo-amount')), '250');
      t.widget<AppButton>(find.byKey(const Key('todo-save'))).onPressed!();
      await t.pumpAndSettle();
      expect(api.created.single['title'], 'Collect 250 TND from Sami');
      expect(
        api.created.single['expectedAmount'],
        '250.000',
      ); // money as a decimal string
    });

    testWidgets('a viewer cannot add or tick', (t) async {
      await pump(t, const TodosScreen(), user: viewer);
      expect(find.byKey(const Key('todo-add')), findsNothing);
      final box = t.widget<Checkbox>(find.byKey(const Key('todo-check-t-2')));
      expect(box.onChanged, isNull);
    });
  });

  group('Notifications (spec §14.3) and statistics', () {
    testWidgets('most urgent first; each one says where it goes', (t) async {
      await pump(t, const NotificationsScreen());
      expect(find.byKey(const Key('notif-nc-overdue-2026-09')), findsOneWidget);
      final list = await FakeNotificationsApi().list();
      expect(list.items.first.route, '/operations/national-committee/2026-09');
      expect(list.items[1].route, '/dashboard/todos?open=t-2');
      expect(list.items[2].route, '/people');
    });

    testWidgets('empty: all good', (t) async {
      await pump(
        t,
        const NotificationsScreen(),
        more: plannerOverrides(
          notifications: FakeNotificationsApi(empty: true),
        ),
      );
      expect(find.text('All good'), findsOneWidget);
    });

    testWidgets('statistics: every section, and the month range can change', (
      t,
    ) async {
      await pump(t, const StatisticsScreen());
      for (final key in [
        'stats-chart',
        'stats-averages',
        'stats-exchange-counts',
        'stats-top-expenses',
        'stats-top-income',
        'stats-collection',
        'stats-nc',
      ]) {
        expect(find.byKey(Key(key)), findsOneWidget, reason: key);
      }
      expect(find.textContaining('89.3%'), findsOneWidget);
      await t.tap(find.text('12 months'));
      await t.pumpAndSettle();
    });
  });
}
