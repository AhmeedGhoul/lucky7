import 'package:decimal/decimal.dart';
import 'package:finbardo/core/api/app_exception.dart';
import 'package:finbardo/core/money/money.dart';
import 'package:finbardo/features/budget/domain/budget.dart';
import 'package:finbardo/features/budget/presentation/budget_import_screen.dart';
import 'package:finbardo/features/budget/presentation/budget_screen.dart';
import 'package:finbardo/features/budget/presentation/budget_widgets.dart'
    show semesterOf;
import 'package:finbardo/features/reports/domain/pnl.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';
import '../roles/fixtures.dart' show viewer;
import 'fixtures.dart';

Future<void> tapKey(WidgetTester t, String key) async {
  await t.ensureVisible(find.byKey(Key(key)));
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

String tnd(String v) => Money.format(Decimal.parse(v));

Finder inKey(String key, Finder f) =>
    find.descendant(of: find.byKey(Key(key)), matching: f, matchRoot: true);

void main() {
  group('budget model (pure)', () {
    test('progress and the "so far" tick are shares of the semester plan', () {
      expect(barShare(Decimal.parse('100'), Decimal.parse('200')), 0.5);
      expect(barShare(Decimal.parse('50'), Decimal.parse('200')), 0.25);
      expect(barShare(Decimal.parse('5'), Decimal.zero), isNull);
    });

    test('a preview saves into the existing semester, or creates the one it describes', () {
      final fresh = BudgetPreview.fromJson(previewJson()).toSaveJson();
      expect(fresh['newSemester'], {
        'label': 'Semester 1 2026.27',
        'startDate': '2026-02-01',
        'endDate': '2026-03-31',
      });
      expect(fresh['lines'], [
        {'accountId': igv, 'month': '2026-02', 'amount': '2100.000'},
        {'accountId': igv, 'month': '2026-03', 'amount': '700.000'},
      ]);
      expect(
        BudgetPreview.fromJson(previewJson(existing: true))
            .toSaveJson()['semesterId'],
        s1,
      );
    });

    test('terms run from February to January', () {
      expect(termStartOf(DateTime(2027, 1, 31)), 2026);
      expect(termStartOf(DateTime(2027, 2, 1)), 2027);
      expect(termName(2026), '2026.27');
      expect(termName(2099), '2099.00');
      expect(semesterOf(DateTime(2026, 7, 31)), 1);
      expect(semesterOf(DateTime(2026, 8, 1)), 2);
      expect(semesterOf(DateTime(2027, 1, 15)), 2);
      expect(PnlPeriod.termOf(DateTime(2027, 1, 5)).toQuery(), {
        'period': 'term',
        'year': '2026',
      });
    });
  });

  group('Budget screen (spec §10)', () {
    testWidgets('result so far, revenue and costs meters, advice, accounts', (
      t,
    ) async {
      await pumpBudget(t, const BudgetScreen());
      expect(
        find.text('Semester 1 2026.27 · Term 2026.27'.toUpperCase()),
        findsNothing,
      );
      expect(find.textContaining('Term 2026.27'), findsWidgets);
      expect(
        inKey('budget-net-actual', find.textContaining('499.500')),
        findsOneWidget,
      );
      expect(find.text('43% of the semester done'), findsOneWidget);
      expect(
        inKey('budget-meter-revenue', find.textContaining(tnd('43750'))),
        findsOneWidget,
      );
      expect(
        find.text('Spent with no budget: Overhead Costs: (Office)'),
        findsOneWidget,
      );
      expect(
        find.text('You did not get the revenue you planned'),
        findsOneWidget,
      );
      expect(find.text('Target reached: oGV Program Fee'), findsOneWidget);
      expect(
        inKey('budget-account-$office', find.text('No budget')),
        findsOneWidget,
      );
      expect(inKey('budget-account-$igv', find.text('Behind')), findsOneWidget);
      expect(find.byKey(const Key('budget-chart')), findsOneWidget);
    });

    testWidgets(
      'an account month by month; a planned amount is changed with a reason',
      (t) async {
        final api = await pumpBudget(t, const BudgetScreen());
        await tapKey(t, 'budget-account-$office');
        expect(find.byKey(const Key('budget-account-sheet')), findsOneWidget);
        expect(find.textContaining('New printer'), findsOneWidget); // history
        await t.tap(find.byKey(const Key('budget-edit-2026-03')));
        await t.pumpAndSettle(); // the sheet slides up first
        await t.enterText(find.byKey(const Key('budget-edit-amount')), '500');
        await t.enterText(
          find.byKey(const Key('budget-edit-reason')),
          'New printer',
        );
        await t.pump(const Duration(milliseconds: 300));
        await t.tap(find.byKey(const Key('budget-edit-save')));

        await t.pumpAndSettle();
        expect(api.edits, [(office, '2026-03', '500.000', 'New printer')]);
      },
    );

    testWidgets('a viewer reads the budget but cannot import or edit', (
      t,
    ) async {
      await pumpBudget(t, const BudgetScreen(), user: viewer);
      expect(find.byKey(const Key('budget-import')), findsNothing);
      await tapKey(t, 'budget-account-$office');
      expect(find.byKey(const Key('budget-edit-2026-03')), findsNothing);
    });

    testWidgets('no budget yet: a clear empty state that leads to the import', (
      t,
    ) async {
      await pumpBudget(
        t,
        const BudgetScreen(),
        api: FakeBudgetApi(hasBudget: false),
      );
      expect(find.byKey(const Key('budget-empty')), findsOneWidget);
      expect(
        find.text('No budget for Semester 1, term 2026.27'),
        findsOneWidget,
      );
    });

    testWidgets('any term, one step at a time; Semester 1 and Semester 2', (
      t,
    ) async {
      await pumpBudget(t, const BudgetScreen());
      expect(find.text('Term 2026.27'), findsOneWidget);
      expect(find.byKey(const Key('budget-report')), findsOneWidget);
      // Semester 2 of the same term has no budget yet.
      await t.tap(find.text('Semester 2'));
      await t.pumpAndSettle();
      expect(
        find.text('No budget for Semester 2, term 2026.27'),
        findsOneWidget,
      );
      // Any term: three years back, no limit.
      for (var i = 0; i < 3; i++) {
        await tapKey(t, 'term-prev');
      }
      expect(find.text('Term 2023.24'), findsOneWidget);
      expect(find.text('1 Feb 2023 to 31 Jan 2024'), findsOneWidget);
    });

    testWidgets(
      'month filter: the figures of one month, then the whole semester again',
      (t) async {
        final api = await pumpBudget(t, const BudgetScreen());
        expect(find.text('Whole semester'), findsOneWidget);
        expect(find.byKey(const Key('budget-chart')), findsOneWidget);
        await tapKey(t, 'budget-month-chip-2026-02');
        expect(api.reportMonths.last, '2026-02');
        expect(find.text('Result in Feb 2026'), findsOneWidget);
        // One month: no month-by-month chart.
        expect(find.byKey(const Key('budget-chart')), findsNothing);
        await tapKey(t, 'budget-month-all');
        expect(api.reportMonths.last, isNull);
        expect(find.text('Result so far'), findsOneWidget);
      },
    );

    testWidgets('the budget opens the P&L of the same semester', (t) async {
      await pumpBudget(t, const BudgetScreen());
      await tapKey(t, 'budget-open-pnl');
      expect(find.text('route: /dashboard/pnl'), findsOneWidget);
    });

    testWidgets('an account opens its own records in the P&L', (t) async {
      await pumpBudget(t, const BudgetScreen());
      await tapKey(t, 'budget-account-$office');
      await tapKey(t, 'budget-account-pnl');
      expect(
        find.text('route: /dashboard/pnl/accounts/$office'),
        findsOneWidget,
      );
    });
  });

  group('Import (Excel or PDF)', () {
    testWidgets('choose the term and a file, check what was read, save', (
      t,
    ) async {
      final api = await pumpBudget(t, const BudgetImportScreen());
      // Step 1: today (March 2026) = Semester 1 of 2026.27; the term can be moved freely.
      await tapKey(t, 'term-next');
      await tapKey(t, 'term-prev');
      await tapKey(t, 'budget-pick');
      expect(api.previews, [('Semester 1 budget.xlsx', 2026)]);
      expect(api.chosenSemesters, [1]);
      expect(
        inKey('budget-preview', find.text('Semester 1 2026.27')),
        findsOneWidget,
      );
      expect(find.text('Feb 2026 to Mar 2026'), findsOneWidget);
      expect(find.text('1 row was not recognised'), findsOneWidget);
      expect(find.text('• LC | Something unknown'), findsOneWidget);
      expect(find.byKey(const Key('budget-preview-2026-02')), findsOneWidget);
      await tapKey(t, 'budget-save');
      expect(api.saved.single['newSemester'], isNotNull);
      // Opened on its own (no screen to go back to): it opens the new budget.
      expect(
        find.text('route: /dashboard/budget?semester=$s1'),
        findsOneWidget,
      );
    });

    testWidgets('Semester 2 is sent when chosen', (t) async {
      final api = await pumpBudget(t, const BudgetImportScreen());
      await t.tap(find.text('Semester 2'));
      await t.pumpAndSettle();
      await tapKey(t, 'budget-pick');
      expect(api.chosenSemesters, [2]);
    });

    testWidgets(
      'a refused save is explained on the page, short and readable (no giant pop-up)',
      (t) async {
        await pumpBudget(
          t,
          const BudgetImportScreen(),
          api: FakeBudgetApi(
            saveError: AppException(
              AppErrorKind.validation,
              details: [
                for (var i = 0; i < 300; i++)
                  'lines.$i.amount must be a decimal string',
              ],
            ),
          ),
        );
        await tapKey(t, 'budget-pick');
        await tapKey(t, 'budget-save');
        expect(find.byKey(const Key('budget-import-error')), findsOneWidget);
        expect(find.text('The budget was not saved'), findsOneWidget);
        expect(find.textContaining('…and 297 more problems'), findsOneWidget);
        expect(find.textContaining('lines.5.amount'), findsNothing);
      },
    );

    testWidgets(
      'a file for a semester that has a budget says it will replace it',
      (t) async {
        await pumpBudget(
          t,
          const BudgetImportScreen(),
          api: FakeBudgetApi(existing: true),
        );
        await tapKey(t, 'budget-pick');
        expect(
          find.text('This replaces the budget of Semester 1 2026.27'),
          findsOneWidget,
        );
      },
    );
  });

  test('money stays Decimal in the budget model', () {
    final r = BudgetReport.fromJson(reportJson());
    expect(r.net.actual, Decimal.parse('-499.5'));
    expect(r.accounts.first.variance, Decimal.parse('-4199.5'));
    expect(r.advice.first.tone, AdviceTone.warning);
    expect(wrap, isNotNull); // helpers stay importable
  });
}
