import 'package:finbardo/core/theme/tokens/colors.dart';
import 'package:finbardo/features/auth/presentation/session_controller.dart';
import 'package:finbardo/features/transactions/data/transactions_api.dart';
import 'package:finbardo/features/transactions/domain/done_rules.dart';
import 'package:finbardo/features/transactions/domain/transaction.dart';
import 'package:finbardo/features/transactions/presentation/transaction_detail_screen.dart';
import 'package:finbardo/features/transactions/presentation/tx_labels.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';
import 'fixtures.dart';

Future<void> pumpDetail(WidgetTester tester, Map<String, dynamic> json) async {
  tester.view.physicalSize = const Size(400, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final t = Transaction.fromJson(json);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        transactionsApiProvider.overrideWithValue(
          FakeTransactionsApi(byId: {t.id: t}),
        ),
        currentUserProvider.overrideWithValue(fm),
        isVpProvider.overrideWithValue(false),
      ],
      child: wrap(TransactionDetailScreen(id: t.id)),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('formatRange (compact date range header)', () {
    test('single day', () {
      expect(
        formatRange(DateTime(2026, 11, 5), DateTime(2026, 11, 5)),
        '5 Nov 2026',
      );
    });
    test('same month', () {
      expect(
        formatRange(DateTime(2026, 11, 1), DateTime(2026, 11, 30)),
        '1–30 Nov 2026',
      );
    });
    test('same year', () {
      expect(
        formatRange(DateTime(2026, 10, 28), DateTime(2026, 11, 3)),
        '28 Oct – 3 Nov 2026',
      );
    });
    test('across years', () {
      expect(
        formatRange(DateTime(2026, 12, 28), DateTime(2027, 1, 3)),
        '28 Dec 2026 – 3 Jan 2027',
      );
    });
  });

  group('missingForDone mirrors the backend rules', () {
    test('complete expense from a bank: nothing missing', () {
      expect(
        missingForDone(
          source: PaymentSource.bank1,
          hasCounterparty: true,
          hasMember: false,
        ),
        isEmpty,
      );
    });
    test('no source, no payee', () {
      expect(
        missingForDone(source: null, hasCounterparty: false, hasMember: false),
        [DoneField.source, DoneField.counterparty],
      );
    });
    test('member sources need the member', () {
      for (final s in [
        PaymentSource.memberHeld,
        PaymentSource.personalFunds,
        PaymentSource.memberAdvance,
      ]) {
        expect(
          missingForDone(source: s, hasCounterparty: true, hasMember: false),
          [DoneField.member],
        );
      }
    });
  });

  test('displayAccountName drops "LC |" and "Internal |" anywhere', () {
    expect(
      displayAccountName('LC | Direct Revenue: iGV Partner Fee'),
      'Direct Revenue: iGV Partner Fee',
    );
    expect(
      displayAccountName('Internal | Member-held LC funds'),
      'Member-held LC funds',
    );
    expect(
      displayAccountName('Income: LC | Direct Revenue: iGV Partner Fee'),
      'Income: Direct Revenue: iGV Partner Fee',
    );
  });

  group('Draft / Pending detail (spec §4.4: no financial effect)', () {
    testWidgets('neutral hero and "If marked as Done:"', (tester) async {
      await pumpDetail(tester, txJson(status: 'DRAFT'));
      final hero = tester.widget<Container>(find.byKey(const Key('tx-hero')));
      final color = (hero.decoration! as BoxDecoration).color;
      expect(color, AppColors.light.surfaceContainer);
      expect(find.textContaining('If marked as Done: '), findsOneWidget);
      expect(find.textContaining('Effect on balances'), findsNothing);
    });

    testWidgets('Done keeps "Effect on balances" and the type tint', (
      tester,
    ) async {
      await pumpDetail(tester, txJson(status: 'DONE'));
      final hero = tester.widget<Container>(find.byKey(const Key('tx-hero')));
      expect(
        (hero.decoration! as BoxDecoration).color,
        AppColors.light.tintOf(AppColors.light.expense),
      );
      expect(find.textContaining('Effect on balances'), findsOneWidget);
    });

    testWidgets('Mark as Done disabled with a hint when the payee is missing', (
      tester,
    ) async {
      await pumpDetail(tester, txJson(status: 'DRAFT')..['payee'] = null);
      final button = tester.widget<FilledButton>(
        find.descendant(
          of: find.byKey(const Key('tx-mark-done')),
          matching: find.byType(FilledButton),
        ),
      );
      expect(button.onPressed, isNull);
      expect(
        find.text('Add recipient / supplier to mark it as Done'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('tx-complete')), findsOneWidget);
    });

    testWidgets('Mark as Done enabled when complete; short action labels', (
      tester,
    ) async {
      await pumpDetail(tester, txJson(status: 'PENDING'));
      expect(find.byKey(const Key('tx-done-hint')), findsNothing);
      expect(find.text('Edit'), findsOneWidget);
      expect(find.text('Mark as Done'), findsOneWidget);
    });
  });
}
