import 'package:finbardo/core/widgets/app_button.dart';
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
import 'package:finbardo/features/treasury/domain/treasury.dart';
import 'package:finbardo/features/treasury/presentation/treasury_providers.dart';
import 'package:decimal/decimal.dart';
import 'package:finbardo/features/attachments/data/attachments_api.dart';
import 'package:finbardo/features/attachments/data/receipt_picker.dart';
import 'package:finbardo/features/attachments/domain/attachment.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';
import '../attachments/fixtures.dart';
import 'fixtures.dart';

Future<FakeTransactionsApi> pump(
  WidgetTester tester,
  Widget child, {
  User user = fm,
  Map<String, Transaction> byId = const {},
  Features features = const Features(),
  FakeAttachmentsApi? attachments,
  FakeReceiptPicker? picker,
  MemberPositions? positions,
}) async {
  // Tall screen: the whole form is built (ListView is lazy).
  tester.view.physicalSize = const Size(900, 4000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final api = FakeTransactionsApi(byId: byId);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...transactionOverrides(api),
        currentUserProvider.overrideWithValue(user),
        isVpProvider.overrideWithValue(user.isVp),
        clockProvider.overrideWithValue(() => DateTime(2026, 11, 5, 10)),
        featuresProvider.overrideWithValue(features),
        attachmentsApiProvider.overrideWithValue(
          attachments ?? FakeAttachmentsApi(),
        ),
        receiptPickerProvider.overrideWithValue(picker ?? FakeReceiptPicker()),
        memberPositionsProvider.overrideWith(
          (_) async => positions ?? const MemberPositions({}),
        ),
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

    testWidgets(
      'people fields switch with the type (§4.2); member shown by default',
      (tester) async {
        await pump(tester, const TransactionForm());
        expect(find.text('Who paid'), findsOneWidget);
        expect(find.text('Recipient / supplier'), findsNothing);
        // No method chosen yet: the member field shows, optional (VP decision V1).
        expect(find.text('Collected by member'), findsOneWidget);
        expect(find.text('Optional'), findsOneWidget);

        await tester.tap(find.text('Expense'));
        await tester.pumpAndSettle();
        expect(find.text('Recipient / supplier'), findsOneWidget);
        expect(find.text('Who paid'), findsNothing);
        expect(find.text('Paid by member'), findsOneWidget);
        expect(find.text('Collected by member'), findsNothing);

        await chooseSource(tester, 'Cash');
        expect(find.text('Paid by member'), findsOneWidget);
        await chooseSource(tester, 'UIB');
        expect(find.text('Paid by member'), findsNothing);
        await chooseSource(tester, 'Attijari');
        expect(find.byKey(const Key('tx-member')), findsNothing);
      },
    );

    testWidgets('the payment method offers only UIB / Attijari / Cash', (
      tester,
    ) async {
      // Even with every hidden feature on, the old member sources are gone from the form.
      await pump(tester, const TransactionForm(), features: Features.all);
      for (final type in ['Income', 'Expense']) {
        await tester.tap(find.text(type));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('tx-source')));
        await tester.pumpAndSettle();
        for (final s in ['UIB', 'Attijari', 'Cash']) {
          expect(find.text(s), findsWidgets, reason: '$type: $s');
        }
        for (final s in [
          'Petty Cash',
          'Paid personally by a member',
          'From money a member holds',
          "From a member's advance",
          'Collected by a member',
        ]) {
          expect(find.text(s), findsNothing, reason: '$type: $s');
        }
        await tester.tap(find.text('Cash').last);
        await tester.pumpAndSettle();
      }
    });

    testWidgets('description comes right after Amount and Account (R2)', (
      tester,
    ) async {
      await pump(tester, const TransactionForm());
      double y(String key) => tester.getTopLeft(find.byKey(Key(key))).dy;
      expect(y('tx-description'), greaterThan(y('tx-account')));
      expect(y('tx-account'), greaterThan(y('tx-amount')));
      expect(y('tx-description'), lessThan(y('tx-source')));
      expect(y('tx-description'), lessThan(y('tx-counterparty')));
    });

    testWidgets('a Cash prefill fills the member; choosing a bank clears it', (
      tester,
    ) async {
      const amira = PersonRef(
        id: 'p2',
        fullName: 'Amira Ben Salah',
        isMember: true,
      );
      await pump(tester, const TransactionForm(person: amira));
      await tester.tap(find.text('Expense'));
      await tester.pumpAndSettle();
      await chooseSource(tester, 'Cash');
      // Payee and member are both prefilled with the LC member.
      expect(find.text('Amira Ben Salah'), findsNWidgets(2));
      await chooseSource(tester, 'UIB');
      expect(find.text('Amira Ben Salah'), findsOneWidget);
      await chooseSource(tester, 'Cash');
      expect(find.text('Amira Ben Salah'), findsNWidgets(2));
    });
  });

  group('payment method payload (VP decision V1)', () {
    Future<Map<String, dynamic>> save(
      WidgetTester tester,
      FakeTransactionsApi api,
    ) async {
      await tester.tap(find.byKey(const Key('tx-save')));
      await tester.pumpAndSettle();
      return api.writes.last;
    }

    testWidgets(
      'Cash with a member sends paymentMethod + member, no paymentSource',
      (tester) async {
        final t = Transaction.fromJson(txJson(paymentSource: 'PETTY_CASH'));
        final api = await pump(tester, TransactionForm(initial: t));
        expect(find.text('Cash'), findsOneWidget);
        expect(find.text('Paid by member'), findsOneWidget);
        final body = await save(tester, api);
        expect(body['paymentMethod'], 'CASH');
        expect(body.containsKey('paymentSource'), isFalse);
        expect(body['paidByMemberId'], isNull); // optional: none chosen
      },
    );

    testWidgets('choosing a bank on a Cash + member draft clears the member', (
      tester,
    ) async {
      final t = Transaction.fromJson(
        txJson(paymentSource: 'PERSONAL_FUNDS', member: 'Ali Member'),
      );
      final api = await pump(tester, TransactionForm(initial: t));
      expect(find.text('Ali Member'), findsOneWidget);
      await chooseSource(tester, 'Attijari');
      expect(find.text('Ali Member'), findsNothing);
      final body = await save(tester, api);
      expect(body['paymentMethod'], 'BANK_2');
      expect(body['paidByMemberId'], isNull);
    });

    testWidgets('a member with no method yet is kept on a Draft', (
      tester,
    ) async {
      final t = Transaction.fromJson(
        txJson(paymentSource: null, member: 'Ali Member'),
      );
      final api = await pump(tester, TransactionForm(initial: t));
      final body = await save(tester, api);
      expect(body['paymentMethod'], isNull);
      expect(body['paidByMemberId'], 'm1');
    });

    // V39: Ali Member holds 200 TND the LC gave them.
    final given = MemberPositions({
      MemberBalanceKind.advances: [
        MemberPosition(
          const PersonRef(id: 'm1', fullName: 'Ali Member'),
          _d200,
        ),
      ],
    });

    testWidgets('V39: an expense paid in cash by a member who holds LC money asks whose money, '
        'LC money first', (tester) async {
      final t = Transaction.fromJson(
        txJson(paymentSource: 'PERSONAL_FUNDS', member: 'Ali Member'),
      );
      final api = await pump(
        tester,
        TransactionForm(initial: t),
        positions: given,
      );
      expect(find.byKey(const Key('tx-whose-money')), findsOneWidget);
      // An existing own-money record keeps "Their own money".
      expect(find.textContaining('paid personally'), findsOneWidget);
      await tester.tap(find.text('LC money given to them'));
      await tester.pumpAndSettle();
      expect(find.textContaining('200.000 TND'), findsOneWidget);
      final body = await save(tester, api);
      expect(body['paymentSource'], 'MEMBER_ADVANCE');
      expect(body['paidByMemberId'], 'm1');
      expect(body.containsKey('paymentMethod'), isFalse);
    });

    testWidgets(
      'V39: an expense paid from LC money can be switched to their own',
      (tester) async {
        final t = Transaction.fromJson(
          txJson(paymentSource: 'MEMBER_ADVANCE', member: 'Ali Member'),
        );
        final api = await pump(tester, TransactionForm(initial: t));
        expect(find.text('Cash'), findsOneWidget);
        // Shown even with nothing left: the record was paid that way.
        expect(find.byKey(const Key('tx-whose-money')), findsOneWidget);
        await tester.tap(find.text('Their own money'));
        await tester.pumpAndSettle();
        final body = await save(tester, api);
        expect(body['paymentMethod'], 'CASH');
        expect(body['paidByMemberId'], 'm1'); // -> PERSONAL_FUNDS (A14)
      },
    );

    testWidgets('V39: no question for a member who holds no LC money', (
      tester,
    ) async {
      final t = Transaction.fromJson(
        txJson(paymentSource: 'PERSONAL_FUNDS', member: 'Ali Member'),
      );
      await pump(tester, TransactionForm(initial: t));
      expect(find.byKey(const Key('tx-whose-money')), findsNothing);
    });

    for (final legacy in ['MEMBER_HELD']) {
      testWidgets('an old $legacy expense saved untouched keeps its source', (
        tester,
      ) async {
        final t = Transaction.fromJson(
          txJson(paymentSource: legacy, member: 'Ali Member'),
        );
        final api = await pump(tester, TransactionForm(initial: t));
        expect(find.text('Cash'), findsOneWidget);
        expect(find.text('Ali Member'), findsOneWidget);
        final body = await save(tester, api);
        expect(body.containsKey('paymentMethod'), isFalse);
        expect(body.containsKey('paymentSource'), isFalse);
        expect(body.containsKey('paidByMemberId'), isFalse);
      });

      testWidgets(
        'an old $legacy expense switched to Cash follows the new mapping',
        (tester) async {
          final t = Transaction.fromJson(
            txJson(paymentSource: legacy, member: 'Ali Member'),
          );
          final api = await pump(tester, TransactionForm(initial: t));
          await chooseSource(tester, 'Cash');
          final body = await save(tester, api);
          expect(body['paymentMethod'], 'CASH');
          expect(body['paidByMemberId'], 'm1'); // -> PERSONAL_FUNDS (A14)
        },
      );
    }
  });

  group('new transaction form (rules)', () {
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

    testWidgets('forbidden fields of §4.3 are absent; proof can be added', (
      tester,
    ) async {
      await pump(tester, const TransactionForm());
      final forbidden = RegExp(
        r'currency|participant|project|budget|reference|notes',
        caseSensitive: false,
      );
      expect(find.textContaining(forbidden), findsNothing);
      expect(find.text('Account'), findsOneWidget); // no extra account field
      expect(find.text('Uploads are coming soon'), findsNothing);
      expect(find.byKey(const Key('attachments-add')), findsOneWidget);
    });

    testWidgets(
      'a receipt picked on a new form is uploaded right after the save',
      (tester) async {
        final attachments = FakeAttachmentsApi();
        final picker = FakeReceiptPicker(
          result: PickedReceipt(name: 'ticket.jpg', bytes: jpgBytes),
        );
        final api = await pump(
          tester,
          const TransactionForm(),
          attachments: attachments,
          picker: picker,
        );
        await tester.enterText(
          find.byKey(const Key('tx-amount')).hitTestable().first,
          '12',
        );
        await tester.tap(find.byKey(const Key('tx-account')));
        await tester.pumpAndSettle();
        await tester.tap(find.textContaining('iGTa Partner Fee').last);
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('attachments-add')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('pick-camera')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('queued-0')), findsOneWidget);
        expect(find.text('Uploaded when you save'), findsOneWidget);
        expect(
          attachments.uploads,
          0,
        ); // nothing is sent before the record exists

        await tester.tap(find.byKey(const Key('tx-save')));
        await tester.pumpAndSettle();
        expect(api.writes, hasLength(1));
        expect(attachments.uploads, 1);
        expect(attachments.files.keys.single, isA<TransactionParent>());
      },
    );

    testWidgets('a queued receipt can be removed before saving', (
      tester,
    ) async {
      final picker = FakeReceiptPicker(
        result: PickedReceipt(name: 'ticket.pdf', bytes: pdfBytes),
      );
      await pump(tester, const TransactionForm(), picker: picker);
      await tester.tap(find.byKey(const Key('attachments-add')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('pick-pdf')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('queued-remove-0')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('queued-0')), findsNothing);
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
          find.text('Effect on balances: UIB −50.000 TND · Office +50.000 TND'),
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

  testWidgets(
    'V33: VP Finance corrects a Done one: no status choice, asks why, sends the full record',
    (tester) async {
      final done = tx(id: 'done-1', status: 'DONE');
      final api = await pump(
        tester,
        TransactionForm(initial: done, correction: true),
        user: vp,
        byId: {done.id: done},
      );
      expect(find.text('Correct transaction'), findsOneWidget);
      expect(find.byKey(const Key('tx-status')), findsNothing);
      await tester.enterText(find.byKey(const Key('tx-amount')), '55');
      await tester.ensureVisible(find.byKey(const Key('tx-save')));
      await tester.tap(find.byKey(const Key('tx-save')));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.enterText(
        find.byKey(const Key('reason-field')),
        'The receipt says 55',
      );
      await tester.pump();
      tester
          .widget<AppButton>(find.byKey(const Key('reason-confirm')).first)
          .onPressed!();
      await tester.pump(const Duration(milliseconds: 500));
      final sent = api.corrections['done-1']!;
      expect(sent['reason'], 'The receipt says 55');
      expect(sent['amount'], '55.000');
      expect(sent['type'], 'EXPENSE');
      expect(sent.containsKey('status'), isFalse);
    },
  );
}

final _d200 = Decimal.fromInt(200);
