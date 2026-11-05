import 'package:decimal/decimal.dart';
import 'package:finbardo/core/theme/tokens/colors.dart';
import 'package:finbardo/features/auth/presentation/session_controller.dart';
import 'package:finbardo/features/transactions/data/transactions_api.dart';
import 'package:finbardo/features/transactions/domain/daily_groups.dart';
import 'package:finbardo/features/transactions/domain/transaction.dart';
import 'package:finbardo/features/transactions/presentation/transaction_providers.dart';
import 'package:finbardo/features/transactions/presentation/transactions_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';
import 'fixtures.dart';

Text rowAmount(WidgetTester tester) => tester.widget<Text>(
  find.descendant(
    of: find.byKey(const Key('tx-row-amount')),
    matching: find.byType(Text),
  ),
);

Future<void> pumpRow(WidgetTester tester, Transaction t) =>
    tester.pumpWidget(wrap(TransactionRow(t)));

DayTotals totals(String income, String expense) {
  final i = Decimal.parse(income), e = Decimal.parse(expense);
  return DayTotals(income: i, expense: e, net: i - e);
}

void main() {
  final light = AppColors.light;

  group('row amounts: only Done is coloured (spec §4.4)', () {
    for (final status in ['DRAFT', 'PENDING']) {
      testWidgets('$status amount is neutral: no sign, secondary color', (
        tester,
      ) async {
        await pumpRow(tester, tx(status: status, amount: '60.000'));
        final t = rowAmount(tester);
        expect(t.data, '60.000 TND');
        expect(t.style!.color, light.textSecondary);
        expect(t.style!.decoration, isNot(TextDecoration.lineThrough));
      });
    }

    testWidgets('Done expense is red with "−"', (tester) async {
      await pumpRow(tester, tx(status: 'DONE', amount: '60.000'));
      final t = rowAmount(tester);
      expect(t.data, '−60.000 TND');
      expect(t.style!.color, light.expense);
    });

    testWidgets('Done income is green with "+"', (tester) async {
      await pumpRow(tester, tx(type: 'INCOME', status: 'DONE'));
      expect(rowAmount(tester).style!.color, light.income);
      expect(rowAmount(tester).data, startsWith('+'));
    });

    testWidgets('reversed stays grey and struck through', (tester) async {
      await pumpRow(tester, tx(status: 'VOIDED'));
      final t = rowAmount(tester);
      expect(t.style!.color, light.textSecondary);
      expect(t.style!.decoration, TextDecoration.lineThrough);
    });
  });

  group('day header totals', () {
    final day = DateTime(2026, 11, 1);

    testWidgets('hidden when the day has no Done record', (tester) async {
      await tester.pumpWidget(wrap(DayHeader(day, null)));
      expect(find.text('Sun 1 Nov 2026'), findsOneWidget);
      expect(find.byKey(const Key('day-totals')), findsNothing);
    });

    testWidgets('only non-zero parts: Out only', (tester) async {
      await tester.pumpWidget(wrap(DayHeader(day, totals('0', '60'))));
      expect(find.text('Out 60.000 TND'), findsOneWidget);
    });

    testWidgets('In and Out both shown with Net', (tester) async {
      await tester.pumpWidget(wrap(DayHeader(day, totals('100', '30.5'))));
      expect(
        find.text('In 100.000 TND · Out 30.500 TND · Net +69.500 TND'),
        findsOneWidget,
      );
    });

    test('a Done −60 day gets Out 60 totals; a Draft-only day gets none', () {
      final done = tx(
        id: 'd',
        status: 'DONE',
        date: '2026-11-01',
        amount: '60.000',
      );
      final draft = tx(
        id: 'x',
        status: 'DRAFT',
        date: '2026-10-31',
        amount: '60.000',
      );
      // The backend only sends totals for days with Done records.
      final e = groupByDay(
        [done, draft],
        {DateTime(2026, 11, 1): totals('0', '60')},
      );
      expect((e[0] as DayHeaderEntry).totals!.expense, Decimal.parse('60'));
      expect((e[2] as DayHeaderEntry).totals, isNull);
    });
  });

  testWidgets('the FAB never covers the last row', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final items = [
      for (var i = 0; i < 20; i++)
        tx(id: 't$i', status: 'DONE', date: '2026-11-05'),
    ];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          transactionsApiProvider.overrideWithValue(
            FakeTransactionsApi(listItems: items),
          ),
          currentUserProvider.overrideWithValue(fm),
          isVpProvider.overrideWithValue(false),
          clockProvider.overrideWithValue(() => DateTime(2026, 11, 5, 10)),
        ],
        child: wrap(const TransactionsScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).last, const Offset(0, -5000));
    await tester.pumpAndSettle();
    final lastRow = tester.getRect(find.byType(TransactionRow).last);
    final fab = tester.getRect(find.byKey(const Key('tx-new')));
    expect(lastRow.bottom, lessThanOrEqualTo(fab.top));
  });

  testWidgets(
    'sort and filter use different icons; sort tooltip names the sort',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            transactionsApiProvider.overrideWithValue(FakeTransactionsApi()),
            currentUserProvider.overrideWithValue(fm),
            isVpProvider.overrideWithValue(false),
            clockProvider.overrideWithValue(() => DateTime(2026, 11, 5, 10)),
          ],
          child: wrap(const TransactionsScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.swap_vert), findsOneWidget);
      expect(find.byIcon(Icons.tune), findsOneWidget);
      expect(find.byTooltip('Sort: Date (newest first)'), findsOneWidget);
    },
  );
}
