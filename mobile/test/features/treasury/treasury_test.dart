import 'package:finbardo/core/config/features.dart';
import 'package:decimal/decimal.dart';
import 'package:finbardo/core/api/app_exception.dart';
import 'package:finbardo/core/money/money.dart';
import 'package:finbardo/features/auth/domain/user.dart';
import 'package:finbardo/features/auth/presentation/session_controller.dart';
import 'package:finbardo/features/transactions/presentation/transaction_providers.dart';
import 'package:finbardo/features/treasury/data/treasury_api.dart';
import 'package:finbardo/features/treasury/domain/insufficient_balance.dart';
import 'package:finbardo/features/treasury/domain/operation.dart';
import 'package:finbardo/features/transactions/domain/transaction.dart';
import 'package:finbardo/features/treasury/domain/treasury.dart';
import 'package:finbardo/features/treasury/presentation/location_screen.dart';
import 'package:finbardo/features/treasury/presentation/movement_form_screen.dart';
import 'package:finbardo/features/treasury/presentation/reconciliation_screens.dart';
import 'package:finbardo/features/treasury/presentation/treasury_screen.dart';
import 'package:finbardo/features/treasury/presentation/treasury_activity_screen.dart';
import 'package:finbardo/features/treasury/presentation/reimbursement_form_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';
import '../transactions/fixtures.dart' show vp, fm;
import 'fixtures.dart';

Future<FakeTreasuryApi> pump(
  WidgetTester tester,
  Widget child, {
  User user = fm,
  FakeTreasuryApi? api,
  Features features = const Features(),
}) async {
  // Tall screen: the whole page is built (ListView is lazy).
  tester.view.physicalSize = const Size(900, 4000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final fake = api ?? FakeTreasuryApi();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        treasuryApiProvider.overrideWithValue(fake),
        currentUserProvider.overrideWithValue(user),
        isVpProvider.overrideWithValue(user.isVp),
        clockProvider.overrideWithValue(() => DateTime(2026, 11, 5, 10)),
        featuresProvider.overrideWithValue(features),
      ],
      child: wrap(child),
    ),
  );
  await tester.pumpAndSettle();
  return fake;
}

/// The spec §6.2 forms: deposit / withdrawal natures and Petty Cash in transfers (V14 off).
const specForms = Features(
  cashDepositWithdrawal: false,
  pettyCashTransfers: true,
);

Future<void> tapKey(WidgetTester t, String key) async {
  await t.ensureVisible(find.byKey(Key(key)));
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

Finder within(String key, Finder f) =>
    find.descendant(of: find.byKey(Key(key)), matching: f);

void main() {
  group('Treasury home (spec §3.2)', () {
    testWidgets(
      'total = the three locations only; member balances never inside it',
      (t) async {
        await pump(t, const TreasuryScreen());
        // 1250.500 + 3400.000 + 500.000 — member-held 777, owed 120 and advances 300 excluded.
        expect(
          within(
            'treasury-total',
            find.text(Money.format(Decimal.parse('5150.5'))),
          ),
          findsOneWidget,
        );
        for (final member in ['777.000 TND', '120.000 TND', '300.000 TND']) {
          expect(within('treasury-total', find.text(member)), findsNothing);
          expect(within('people-section', find.text(member)), findsOneWidget);
        }
        // The people section is not nested in the treasury total card.
        expect(
          find.descendant(
            of: find.byKey(const Key('treasury-total')),
            matching: find.byKey(const Key('people-section')),
          ),
          findsNothing,
        );
        expect(find.text('Held by people — not in treasury'), findsOneWidget);
      },
    );

    testWidgets('Petty Cash is shown as a cash box, not a bank account', (
      t,
    ) async {
      await pump(t, const TreasuryScreen());
      expect(
        within('loc-PETTY_CASH', find.text('Cash box — not a bank account')),
        findsOneWidget,
      );
      expect(within('loc-BANK_1', find.text('Bank account')), findsOneWidget);
    });

    testWidgets('suspense and loans only when non-zero', (t) async {
      await pump(t, const TreasuryScreen());
      expect(find.byKey(const Key('suspense-card')), findsNothing);
      expect(find.byKey(const Key('loans-card')), findsNothing);
    });

    testWidgets('suspense and loans shown with an explanation when non-zero', (
      t,
    ) async {
      await pump(
        t,
        const TreasuryScreen(),
        api: FakeTreasuryApi(
          balances: balancesJson(suspense: '25.000', loans: '1000.000'),
        ),
      );
      expect(find.byKey(const Key('suspense-card')), findsOneWidget);
      expect(find.byKey(const Key('loans-card')), findsOneWidget);
      expect(find.textContaining('It is not income'), findsOneWidget);
    });

    testWidgets('tapping a member balance lists the people', (t) async {
      await pump(t, const TreasuryScreen());
      await tapKey(t, 'people-held');
      expect(find.byKey(const Key('member-positions-sheet')), findsOneWidget);
      expect(find.text('Aziz Hammami'), findsOneWidget);
      expect(find.text('577.000 TND'), findsOneWidget);
    });
  });

  group('operation forms', () {
    testWidgets('transfer: the destination cannot be the source', (t) async {
      await pump(t, const MovementFormScreen(kind: OperationKind.transfer));
      await tapKey(t, 'op-from');
      await tapKey(t, 'pick-BANK_1');
      await tapKey(t, 'op-to');
      final same = t.widget<ListTile>(find.byKey(const Key('pick-BANK_1')));
      expect(same.enabled, isFalse);
      expect(find.text('Already chosen as the other location'), findsOneWidget);
      // Tapping the disabled one picks nothing.
      await t.tap(find.byKey(const Key('pick-BANK_1')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('pick-BANK_2')), findsOneWidget);
      await tapKey(t, 'pick-BANK_2');
      expect(within('op-to', find.text('Bank Account 2')), findsOneWidget);
    });

    testWidgets('transfer confirmation says there is no P&L effect', (t) async {
      final api = await pump(
        t,
        const MovementFormScreen(kind: OperationKind.transfer),
        features: specForms,
      );
      await tapKey(t, 'op-from');
      await tapKey(t, 'pick-BANK_1');
      await tapKey(t, 'op-to');
      await tapKey(t, 'pick-PETTY_CASH');
      await t.enterText(find.byKey(const Key('op-amount')), '150');
      await tapKey(t, 'op-continue');
      expect(find.byKey(const Key('confirm-no-pnl')), findsOneWidget);
      expect(
        find.text('150.000 TND moves from Bank Account 1 to Petty Cash.'),
        findsOneWidget,
      );
      expect(
        api.submitted,
        isEmpty,
        reason: 'nothing is sent before confirming',
      );
    });

    for (final kind in [OperationKind.deposit, OperationKind.withdrawal]) {
      testWidgets('${kind.name}: never offers income or expense', (t) async {
        await pump(t, MovementFormScreen(kind: kind), features: specForms);
        final natures = find.descendant(
          of: find.byKey(const Key('op-nature')),
          matching: find.byWidgetPredicate(
            (w) =>
                w.key is ValueKey<String> &&
                (w.key! as ValueKey<String>).value.startsWith('nature-'),
          ),
        );
        final keys = natures
            .evaluate()
            .map((e) => (e.widget.key! as ValueKey<String>).value)
            .toList();
        expect(
          keys,
          kind == OperationKind.deposit
              ? ['nature-transfer', 'nature-loan', 'nature-correction']
              : [
                  'nature-transfer',
                  'nature-loanRepayment',
                  'nature-correction',
                ],
        );
        for (final word in ['Income', 'Expense', 'Revenue']) {
          expect(within('op-nature', find.textContaining(word)), findsNothing);
        }
        expect(find.byKey(const Key('income-expense-hint')), findsOneWidget);
        expect(find.byKey(const Key('go-transaction-book')), findsOneWidget);
      });
    }

    testWidgets('a correction needs a reason', (t) async {
      final api = await pump(
        t,
        const MovementFormScreen(kind: OperationKind.deposit),
        features: specForms,
      );
      await tapKey(t, 'op-location');
      await tapKey(t, 'pick-BANK_1');
      await tapKey(t, 'nature-correction');
      await t.enterText(find.byKey(const Key('op-amount')), '10');
      await tapKey(t, 'op-continue');
      expect(find.text('A correction needs a reason'), findsOneWidget);
      expect(find.byKey(const Key('movement-confirm')), findsNothing);
      expect(api.submitted, isEmpty);
    });

    testWidgets('handover: amount limited to the funds the member holds', (
      t,
    ) async {
      final api = await pump(
        t,
        const MovementFormScreen(kind: OperationKind.handover),
      );
      await tapKey(t, 'op-member');
      // Only members holding money are offered, with what they hold.
      expect(find.text('577.000 TND'), findsOneWidget);
      await tapKey(t, 'position-p-amira');
      expect(find.text('Holds 200.000 TND'), findsOneWidget);
      await tapKey(t, 'op-to');
      await tapKey(t, 'pick-BANK_1');
      await t.enterText(find.byKey(const Key('op-amount')), '200.001');
      await tapKey(t, 'op-continue');
      expect(
        find.text('At most 200.000 TND: what the member holds'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('movement-confirm')), findsNothing);
      expect(api.submitted, isEmpty);

      await t.enterText(find.byKey(const Key('op-amount')), '200');
      await tapKey(t, 'op-continue');
      expect(find.byKey(const Key('movement-confirm')), findsOneWidget);
      expect(
        find.text('Money held by Amira Ben Salah goes down by 200.000 TND.'),
        findsOneWidget,
      );
    });

    testWidgets(
      'D3: insufficient balance is shown clearly, form stays filled',
      (t) async {
        const d3 = AppException(
          AppErrorKind.validation,
          statusCode: 400,
          serverMessage: 'Insufficient balance in Petty Cash (book 10.000, requested 25.000)',
        );
        final api = await pump(
          t,
          const MovementFormScreen(kind: OperationKind.transfer),
          features: specForms,
          api: FakeTreasuryApi(submitError: d3),
        );
        await tapKey(t, 'op-from');
        await tapKey(t, 'pick-PETTY_CASH');
        await tapKey(t, 'op-to');
        await tapKey(t, 'pick-BANK_1');
        await t.enterText(find.byKey(const Key('op-amount')), '25');
        await tapKey(t, 'op-continue');
        await tapKey(t, 'op-confirm');
        expect(api.submitted, hasLength(1));
        expect(find.byKey(const Key('insufficient-balance')), findsOneWidget);
        expect(find.text('Not enough money'), findsOneWidget);
        expect(
          find.textContaining('the book shows 10.000 TND'),
          findsOneWidget,
        );
        expect(find.text('25'), findsOneWidget);
      },
    );
  });

  group('VP decisions V2-V4 (feature flags)', () {
    testWidgets(
      'flags off: no Reconcile, no Advance; open advances can be returned',
      (t) async {
        await pump(t, const TreasuryScreen());
        expect(find.byKey(const Key('open-reconciliations')), findsNothing);
        expect(find.byKey(const Key('action-reconcile')), findsNothing);
        expect(find.byKey(const Key('action-advance')), findsNothing);
        // 300 TND of advances is still open, so it can be returned.
        expect(
          within('action-advance-return', find.text('Return advance')),
          findsOneWidget,
        );
        for (final key in ['transfer', 'deposit', 'withdrawal', 'handover']) {
          expect(find.byKey(Key('action-$key')), findsOneWidget, reason: key);
        }
      },
    );

    testWidgets('flags off and no open advance: no Return advance either', (
      t,
    ) async {
      await pump(
        t,
        const TreasuryScreen(),
        api: FakeTreasuryApi(balances: balancesJson(advances: '0.000')),
      );
      expect(find.byKey(const Key('action-advance-return')), findsNothing);
      expect(find.byKey(const Key('action-advance')), findsNothing);
    });

    testWidgets('flags on: Reconcile, Advance and Settle advance are back', (
      t,
    ) async {
      await pump(
        t,
        const TreasuryScreen(),
        api: FakeTreasuryApi(balances: balancesJson(advances: '0.000')),
        features: Features.all,
      );
      expect(find.byKey(const Key('open-reconciliations')), findsOneWidget);
      expect(find.byKey(const Key('action-reconcile')), findsOneWidget);
      expect(find.byKey(const Key('action-advance')), findsOneWidget);
      expect(
        within('action-advance-return', find.text('Settle advance')),
        findsOneWidget,
      );
    });

    testWidgets('location screen: Reconcile button follows the flag', (
      t,
    ) async {
      await pump(t, const LocationScreen(location: Location.bank1));
      expect(find.byKey(const Key('loc-reconcile')), findsNothing);
    });

    testWidgets('location screen: Reconcile button with the flag on', (
      t,
    ) async {
      await pump(
        t,
        const LocationScreen(location: Location.bank1),
        features: Features.all,
      );
      expect(find.byKey(const Key('loc-reconcile')), findsOneWidget);
    });

    testWidgets('return advance: no "record expenses from the advance" hint', (
      t,
    ) async {
      await pump(
        t,
        const MovementFormScreen(kind: OperationKind.advanceReturn),
      );
      expect(find.byKey(const Key('advance-expenses-hint')), findsNothing);
      expect(find.text('Return advance'), findsWidgets);
    });

    for (final kind in [OperationKind.deposit, OperationKind.withdrawal]) {
      testWidgets('${kind.name}: only Bank 1 / Bank 2 (V4)', (t) async {
        await pump(t, MovementFormScreen(kind: kind), features: specForms);
        await tapKey(t, 'op-location');
        expect(find.byKey(const Key('pick-BANK_1')), findsOneWidget);
        expect(find.byKey(const Key('pick-BANK_2')), findsOneWidget);
        expect(find.byKey(const Key('pick-PETTY_CASH')), findsNothing);
        await tapKey(t, 'pick-BANK_1');
        // Nature "transfer": the other location is a bank too.
        await tapKey(t, 'nature-transfer');
        await tapKey(t, 'op-counter');
        expect(find.byKey(const Key('pick-PETTY_CASH')), findsNothing);
        expect(find.byKey(const Key('pick-BANK_2')), findsOneWidget);
      });

      testWidgets('${kind.name}: Petty Cash offered with the flag on', (
        t,
      ) async {
        await pump(t, MovementFormScreen(kind: kind), features: Features.all);
        await tapKey(t, 'op-location');
        expect(find.byKey(const Key('pick-PETTY_CASH')), findsOneWidget);
      });
    }

    testWidgets(
      'with the spec forms, transfers offer Petty Cash (row 16 holds)',
      (t) async {
        await pump(
          t,
          const MovementFormScreen(kind: OperationKind.transfer),
          features: specForms,
        );
        await tapKey(t, 'op-from');
        expect(find.byKey(const Key('pick-PETTY_CASH')), findsOneWidget);
      },
    );
  });

  group('V14: simple treasury operations', () {
    testWidgets('transfer: Bank 1 <-> Bank 2 only', (t) async {
      await pump(t, const MovementFormScreen(kind: OperationKind.transfer));
      await tapKey(t, 'op-from');
      expect(find.byKey(const Key('pick-PETTY_CASH')), findsNothing);
      await tapKey(t, 'pick-BANK_1');
      await tapKey(t, 'op-to');
      expect(find.byKey(const Key('pick-PETTY_CASH')), findsNothing);
      expect(find.byKey(const Key('pick-BANK_2')), findsOneWidget);
    });

    for (final (kind, label) in [
      (OperationKind.deposit, 'from Petty Cash'),
      (OperationKind.withdrawal, 'into Petty Cash'),
    ]) {
      testWidgets(
        '${kind.name}: just bank, amount, date, description; cash $label',
        (t) async {
          final api = await pump(t, MovementFormScreen(kind: kind));
          expect(find.byKey(const Key('op-cash-help')), findsOneWidget);
          expect(find.byKey(const Key('nature-transfer')), findsNothing);
          expect(find.byKey(const Key('nature-loan')), findsNothing);
          await tapKey(t, 'op-location');
          expect(find.byKey(const Key('pick-PETTY_CASH')), findsNothing);
          await tapKey(t, 'pick-BANK_1');
          await t.enterText(find.byKey(const Key('op-amount')), '40');
          await tapKey(t, 'op-continue');
          await tapKey(t, 'op-confirm');
          expect(api.submitted.single.toBody(), {
            'date': '2026-11-05',
            'amount': '40.000',
            'location': 'BANK_1',
            'nature': 'TRANSFER',
            'counterLocation': 'PETTY_CASH',
          });
        },
      );
    }

    testWidgets('deposit: more than Petty Cash holds is refused in the form', (
      t,
    ) async {
      final api = await pump(
        t,
        const MovementFormScreen(kind: OperationKind.deposit),
      );
      await tapKey(t, 'op-location');
      await tapKey(t, 'pick-BANK_2');
      await t.enterText(find.byKey(const Key('op-amount')), '600');
      await tapKey(t, 'op-continue');
      expect(find.textContaining('Petty Cash only has'), findsOneWidget);
      expect(api.submitted, isEmpty);
    });

    testWidgets('reimburse: one amount paid now, split over the expenses', (
      t,
    ) async {
      await pump(
        t,
        const ReimbursementFormScreen(
          member: PersonRef(id: 'p-amira', fullName: 'Amira Ben Salah'),
        ),
      );
      await t.enterText(find.byKey(const Key('reimb-pay')), '50');
      await t.pumpAndSettle();
      expect(
        t
            .widget<TextField>(
              find.descendant(
                of: find.byKey(const Key('reimb-amount-tx-paper')),
                matching: find.byType(TextField),
              ),
            )
            .controller!
            .text,
        '50.000',
      );
      // More than what is owed (120) is refused.
      await t.enterText(find.byKey(const Key('reimb-pay')), '200');
      await tapKey(t, 'op-continue');
      expect(find.textContaining('120.000'), findsWidgets);
    });

    testWidgets(
      'activity: every operation with who did it; opened from Treasury',
      (t) async {
        await pump(t, const TreasuryActivityScreen());
        expect(
          find.text('Deposit · Petty Cash → Bank Account 1'),
          findsOneWidget,
        );
        expect(find.textContaining('by Vera VP'), findsWidgets);
        await pump(t, const TreasuryScreen());
        expect(find.byKey(const Key('open-activity')), findsOneWidget);
      },
    );
  });

  group('opening balance', () {
    final notSet = balancesJson(
      petty: '0.000',
      opening: {'BANK_1': true, 'BANK_2': true, 'PETTY_CASH': false},
    );

    testWidgets('Finance Manager cannot set it and sees why', (t) async {
      await pump(
        t,
        const LocationScreen(location: Location.pettyCash),
        api: FakeTreasuryApi(balances: notSet),
      );
      expect(find.byKey(const Key('set-opening-balance')), findsNothing);
      expect(find.byKey(const Key('opening-fm-note')), findsOneWidget);
      expect(find.textContaining('Only VP Finance'), findsOneWidget);
    });

    testWidgets('VP Finance sees "Set opening balance" once', (t) async {
      await pump(
        t,
        const LocationScreen(location: Location.pettyCash),
        user: vp,
        api: FakeTreasuryApi(balances: notSet),
      );
      expect(find.byKey(const Key('set-opening-balance')), findsOneWidget);
    });

    testWidgets('already set: nobody is offered to set it again', (t) async {
      await pump(t, const LocationScreen(location: Location.bank1), user: vp);
      expect(find.byKey(const Key('set-opening-balance')), findsNothing);
      expect(find.byKey(const Key('opening-set')), findsOneWidget);
    });

    test('VP §10: an exchange payment line opens its participant', () {
      LedgerLine line(String type, {String? participantId}) =>
          LedgerLine.fromJson({
            'date': '2026-11-05',
            'description': 'Exchange payment: Test Participant One (IGTA)',
            'sourceType': type,
            'sourceId': 'pay-1',
            'participantId': participantId,
            'isReversal': false,
            'change': '250.000',
            'balance': '650.000',
          });
      expect(
        ledgerLineRoute(
          line('EXCHANGE_PAYMENT', participantId: 'x-1'),
          reconciliation: false,
        ),
        '/operations/x-1',
      );
      expect(
        ledgerLineRoute(line('EXCHANGE_PAYMENT'), reconciliation: false),
        isNull,
      );
      expect(
        ledgerLineRoute(line('RECONCILIATION'), reconciliation: false),
        isNull,
      );
      expect(
        ledgerLineRoute(line('FINANCIAL_EVENT'), reconciliation: false),
        '/transactions/pay-1',
      );
    });

    testWidgets('history lists movements with signed amounts', (t) async {
      await pump(t, const LocationScreen(location: Location.pettyCash));
      expect(
        find.text('Transfer from Bank Account 1 to Petty Cash'),
        findsOneWidget,
      );
      expect(find.text('+150.000 TND'), findsOneWidget);
      expect(find.text('−50.000 TND'), findsOneWidget);
    });
  });

  group('reconciliation (spec §6.3, §18 row 18)', () {
    testWidgets(
      'difference updates live; Petty Cash shortage explains the loss',
      (t) async {
        final api = FakeTreasuryApi(balances: balancesJson(petty: '500.000'));
        await pump(
          t,
          const ReconciliationFormScreen(location: Location.pettyCash),
          api: api,
        );
        expect(
          within('rec-expected', find.text('500.000 TND')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('rec-difference')), findsNothing);
        await t.enterText(find.byKey(const Key('rec-counted')), '450');
        await t.pumpAndSettle();
        expect(
          within('rec-difference', find.text('−50.000 TND')),
          findsOneWidget,
        );
        expect(find.text('Shortage of 50.000 TND'), findsOneWidget);
        expect(
          find.textContaining(
            'a 50.000 TND Cash Shortage / Theft loss is posted and Petty Cash goes down by 50.000 TND',
          ),
          findsOneWidget,
        );
        await t.enterText(find.byKey(const Key('rec-counted')), '500');
        await t.pumpAndSettle();
        expect(find.text('Matches the book'), findsOneWidget);
      },
    );

    testWidgets('VP confirming a shortage is told it posts the loss', (
      t,
    ) async {
      await pump(t, const ReconciliationDetailScreen(id: 'rec-1'), user: vp);
      await t.tap(find.byKey(const Key('rec-confirm-shortage')));
      // The reason field has focus (blinking cursor): pump instead of settling.
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      expect(
        find.textContaining(
          'This posts a 50.000 TND Cash Shortage / Theft loss and lowers Petty Cash by 50.000 TND',
        ),
        findsOneWidget,
      );
    });

    testWidgets('Finance Manager cannot decide', (t) async {
      await pump(t, const ReconciliationDetailScreen(id: 'rec-1'));
      expect(find.byKey(const Key('rec-confirm-shortage')), findsNothing);
      expect(find.byKey(const Key('rec-fm-note')), findsOneWidget);
    });
  });

  group('domain', () {
    test('D3 message is recognised', () {
      final d3 = InsufficientBalance.from(
        const AppException(
          AppErrorKind.validation,
          serverMessage: 'Insufficient member-held LC funds for Amira (book 0.000, requested 5.000)',
        ),
      );
      expect(d3?.what, 'member-held LC funds for Amira');
      expect(d3?.requested, '5.000');
      expect(
        InsufficientBalance.from(
          const AppException(AppErrorKind.validation, serverMessage: 'Other'),
        ),
        isNull,
      );
    });

    test('loan repayment is sent as a LOAN withdrawal with the lender', () {
      final body = OperationDraft(
        kind: OperationKind.withdrawal,
        amount: Decimal.parse('300'),
        date: DateTime(2026, 11, 5),
        location: Location.bank1,
        nature: OperationNature.loanRepayment,
        person: const PersonRef(id: 'p-bank', fullName: 'Lender'),
      ).toBody();
      expect(body, {
        'date': '2026-11-05',
        'amount': '300.000',
        'location': 'BANK_1',
        'nature': 'LOAN',
        'lenderId': 'p-bank',
      });
    });

    test('difference = counted − expected', () {
      expect(
        reconciliationDifference(Decimal.parse('500'), Decimal.parse('450')),
        Decimal.parse('-50'),
      );
    });
  });
}
