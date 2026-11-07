import 'package:finbardo/core/config/features.dart';
import 'package:finbardo/core/widgets/app_segmented.dart';
import 'package:finbardo/core/widgets/status_chip.dart';
import 'package:finbardo/features/auth/domain/user.dart';
import 'package:finbardo/features/auth/presentation/session_controller.dart';
import 'package:finbardo/features/transactions/data/transactions_api.dart';
import 'package:finbardo/features/transactions/domain/transaction.dart';
import 'package:finbardo/features/transactions/presentation/transaction_detail_screen.dart';
import 'package:finbardo/features/transactions/presentation/transaction_form_screen.dart';
import 'package:finbardo/features/transactions/presentation/transaction_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';
import 'fixtures.dart';

Future<FakeTransactionsApi> pump(
  WidgetTester tester,
  Widget child, {
  User user = fm,
  Map<String, Transaction> byId = const {},
  Features features = const Features(),
}) async {
  // Tall screen: the whole form is built (ListView is lazy).
  tester.view.physicalSize = const Size(900, 4000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final api = FakeTransactionsApi(byId: byId);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        transactionsApiProvider.overrideWithValue(api),
        currentUserProvider.overrideWithValue(user),
        isVpProvider.overrideWithValue(user.isVp),
        clockProvider.overrideWithValue(() => DateTime(2026, 11, 5, 10)),
        featuresProvider.overrideWithValue(features),
      ],
      child: wrap(child),
    ),
  );
  await tester.pumpAndSettle();
  return api;
}

Future<void> chooseSource(WidgetTester tester, String label) async {
  await tester.tap(find.byKey(const Key('tx-source')));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label).last);
  await tester.pumpAndSettle();
}

void main() {
  group('new transaction form', () {
    testWidgets('defaults: Income, today, Draft, responsible = me', (
      tester,
    ) async {
      await pump(tester, const TransactionForm());
      final type = tester.widget<AppSegmented<TxType>>(
        find.byKey(const Key('tx-type')),
      );
      expect(type.selected, TxType.income);
      expect(find.text('Thu 5 Nov 2026'), findsOneWidget);
      final status = tester.widget<AppSegmented<RecordStatus>>(
        find.byKey(const Key('tx-status')),
      );
      expect(status.selected, RecordStatus.draft);
      expect(find.text('Farid FM'), findsOneWidget);
    });

    testWidgets('people fields switch with the type (§4.2)', (tester) async {
      await pump(tester, const TransactionForm());
      expect(find.text('Who paid'), findsOneWidget);
      expect(find.text('Recipient / supplier'), findsNothing);
      expect(find.text('Member who received it'), findsNothing);

      await chooseSource(tester, 'Collected by a member');
      expect(find.text('Member who received it'), findsOneWidget);

      await tester.tap(find.text('Expense'));
      await tester.pumpAndSettle();
      expect(find.text('Recipient / supplier'), findsOneWidget);
      expect(find.text('Who paid'), findsNothing);
      // The source was kept (allowed for Expense too), so the member field follows it.
      expect(find.text('Member who paid'), findsOneWidget);
      expect(find.text('Member who received it'), findsNothing);

      await chooseSource(tester, 'Bank 1');
      expect(find.text('Member who paid'), findsNothing);
    });

    testWidgets('expense offers the member sources of decision D2', (
      tester,
    ) async {
      await pump(tester, const TransactionForm(), features: Features.all);
      await tester.tap(find.text('Expense'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('tx-source')));
      await tester.pumpAndSettle();
      for (final s in [
        'Bank 1',
        'Bank 2',
        'Petty Cash',
        'Paid personally by a member',
        'From money a member holds',
        "From a member's advance",
      ]) {
        expect(find.text(s), findsWidgets, reason: s);
      }
    });

    testWidgets(
      'advances hidden (VP decision V3): no "Member advance" source',
      (tester) async {
        await pump(tester, const TransactionForm());
        await tester.tap(find.text('Expense'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('tx-source')));
        await tester.pumpAndSettle();
        expect(find.text('Paid personally by a member'), findsWidgets);
        expect(find.text("From a member's advance"), findsNothing);
      },
    );

    testWidgets(
      'advances hidden: editing an old "Member advance" record keeps it',
      (tester) async {
        final old = Transaction.fromJson(
          txJson(paymentSource: 'MEMBER_ADVANCE', member: 'Ali Member'),
        );
        await pump(tester, TransactionForm(initial: old));
        expect(find.text("From a member's advance"), findsWidgets);
      },
    );

    testWidgets('responsible user is read-only for a Finance Manager', (
      tester,
    ) async {
      await pump(tester, const TransactionForm());
      expect(find.text('Only VP Finance can change this'), findsOneWidget);
      final field = find.byKey(const Key('tx-responsible'));
      final ink = tester.widget<InkWell>(
        find.descendant(of: field, matching: find.byType(InkWell)).first,
      );
      expect(ink.onTap, isNull);
    });

    testWidgets('VP Finance can change the responsible user', (tester) async {
      await pump(tester, const TransactionForm(), user: vp);
      expect(find.text('Only VP Finance can change this'), findsNothing);
      expect(find.text('Vera VP'), findsOneWidget);
      final field = find.byKey(const Key('tx-responsible'));
      final ink = tester.widget<InkWell>(
        find.descendant(of: field, matching: find.byType(InkWell)).first,
      );
      expect(ink.onTap, isNotNull);
    });

    testWidgets('forbidden fields of §4.3 are absent; proof is "coming soon"', (
      tester,
    ) async {
      await pump(tester, const TransactionForm());
      final forbidden = RegExp(
        r'currency|participant|project|budget|reference|notes',
        caseSensitive: false,
      );
      expect(find.textContaining(forbidden), findsNothing);
      expect(find.text('Account'), findsOneWidget); // no extra account field
      expect(find.text('Uploads are coming soon'), findsOneWidget);
    });

    testWidgets('validation messages show under the fields', (tester) async {
      final api = await pump(tester, const TransactionForm());
      await tester.tap(find.byKey(const Key('tx-save')));
      await tester.pumpAndSettle();
      expect(find.text('Enter an amount'), findsWidgets);
      expect(find.text('Choose an account'), findsOneWidget);
      expect(api.writes, isEmpty);

      await tester.enterText(
        find.byKey(const Key('tx-amount')).hitTestable().first,
        '0',
      );
      await tester.tap(find.text('Done'));
      await tester.tap(find.byKey(const Key('tx-save')));
      await tester.pumpAndSettle();
      expect(find.text('Choose a payment source'), findsOneWidget);
      expect(find.text('Choose a person'), findsOneWidget);
    });
  });

  group('refunds (decision D1)', () {
    testWidgets(
      'contra-revenue account: "Refund / Discount" and "Refunded to"',
      (tester) async {
        await pump(
          tester,
          TransactionForm(
            initial: tx(type: 'INCOME', account: igvRefund),
          ),
        );
        expect(find.text('Refund / Discount'), findsOneWidget);
        expect(find.text('Refunded to'), findsOneWidget);
        expect(find.text('Who paid'), findsNothing);
        expect(find.text('Where the money came from'), findsOneWidget);
      },
    );
  });

  group('Done records', () {
    testWidgets('edit screen refuses a Done record', (tester) async {
      await pump(
        tester,
        const TransactionFormScreen(id: 't1'),
        byId: {'t1': tx(status: 'DONE')},
      );
      expect(find.text("This record can't be edited"), findsOneWidget);
      expect(find.byKey(const Key('tx-save')), findsNothing);
    });

    testWidgets(
      'detail of a Done record: no Edit, no Mark as Done, can Reverse',
      (tester) async {
        await pump(
          tester,
          const TransactionDetailScreen(id: 't1'),
          byId: {'t1': tx(status: 'DONE')},
        );
        expect(find.byKey(const Key('tx-edit')), findsNothing);
        expect(find.byKey(const Key('tx-mark-done')), findsNothing);
        expect(find.byKey(const Key('tx-reverse')), findsOneWidget);
        expect(
          find.text(
            'Effect on balances: Bank 1 −50.000 TND · Office +50.000 TND',
          ),
          findsOneWidget,
        );
        expect(find.text('Created'), findsOneWidget);
        expect(find.textContaining('Farid FM · '), findsOneWidget);
      },
    );

    testWidgets('detail of a Draft: Edit and Mark as Done', (tester) async {
      await pump(
        tester,
        const TransactionDetailScreen(id: 't1'),
        byId: {'t1': tx()},
      );
      expect(find.byKey(const Key('tx-edit')), findsOneWidget);
      expect(find.byKey(const Key('tx-mark-done')), findsOneWidget);
      expect(find.byKey(const Key('tx-reverse')), findsNothing);
    });

    testWidgets('reversed record is clearly marked', (tester) async {
      await pump(
        tester,
        const TransactionDetailScreen(id: 't1'),
        byId: {'t1': tx(status: 'VOIDED')},
      );
      expect(find.byKey(const Key('tx-reversed-banner')), findsOneWidget);
      expect(find.byKey(const Key('tx-reverse')), findsNothing);
      expect(find.byKey(const Key('tx-edit')), findsNothing);
    });
  });
}
