import 'package:finbardo/features/auth/domain/user.dart';
import 'package:finbardo/core/theme/tokens/colors.dart';
import 'package:finbardo/core/widgets/flow_diagram.dart';
import 'package:finbardo/features/attachments/data/attachments_api.dart';
import 'package:finbardo/features/attachments/domain/attachment.dart';
import 'package:finbardo/features/auth/presentation/session_controller.dart';
import 'package:finbardo/features/transactions/data/transactions_api.dart';
import 'package:finbardo/features/transactions/domain/transaction.dart';
import 'package:finbardo/features/transactions/presentation/transaction_detail_screen.dart';
import 'package:finbardo/features/transactions/presentation/transactions_screen.dart';
import 'package:finbardo/features/transactions/presentation/tx_labels.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';
import '../attachments/fixtures.dart';
import 'fixtures.dart';

Future<void> pumpDetail(
  WidgetTester tester,
  Map<String, dynamic> json, {
  User user = fm,
}) async {
  tester.view.physicalSize = const Size(900, 4000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final t = Transaction.fromJson(json);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        transactionsApiProvider.overrideWithValue(
          FakeTransactionsApi(byId: {t.id: t}),
        ),
        currentUserProvider.overrideWithValue(user),
        isVpProvider.overrideWithValue(user.isVp),
        attachmentsApiProvider.overrideWithValue(
          FakeAttachmentsApi(
            files: {
              if (t.hasProof)
                TransactionParent(t.id): [
                  Attachment.fromJson(attachmentJson(canDelete: t.isEditable)),
                ],
            },
          ),
        ),
      ],
      child: wrap(TransactionDetailScreen(id: t.id)),
    ),
  );
  await tester.pumpAndSettle();
}

/// The Text inside a MoneyText found under [key].
Text amountText(WidgetTester tester, Key key) => tester.widget<Text>(
  find.descendant(of: find.byKey(key), matching: find.byType(Text)),
);

/// The name under the avatar (the avatar may hold initials, so take the last Text).
String flowLabel(WidgetTester tester, String key) => tester
    .widgetList<Text>(
      find.descendant(of: find.byKey(Key(key)), matching: find.byType(Text)),
    )
    .last
    .data!;

const reversedAudit = [
  {
    'action': 'transaction.created',
    'actor': {'id': 'u-fm', 'fullName': 'Farid FM'},
    'at': '2026-11-05T09:00:00.000Z',
    'before': null,
    'after': {'status': 'DONE'},
  },
  {
    'action': 'transaction.reversed',
    'actor': {'id': 'u-vp', 'fullName': 'Vera VP'},
    'at': '2026-11-06T10:30:00.000Z',
    'before': {'status': 'DONE'},
    'after': {'status': 'VOIDED', 'reason': 'Entered twice by mistake'},
  },
];

Map<String, dynamic> reversedIncome() => txJson(
  type: 'INCOME',
  amount: '200.000',
  account: igtaFee,
  status: 'VOIDED',
  counterparty: 'Amira Ben Salah',
  audit: reversedAudit,
);

void main() {
  group('hero header', () {
    testWidgets(
      'V33: Delete on a Draft for a Finance Manager; on a Done only for VP Finance',
      (tester) async {
        await pumpDetail(tester, txJson(id: 'd1', status: 'DRAFT'));
        expect(find.byKey(const Key('tx-delete')), findsOneWidget);
        await pumpDetail(tester, txJson(id: 'd2', status: 'DONE'));
        expect(find.byKey(const Key('tx-delete')), findsNothing);
        await pumpDetail(
          tester,
          txJson(id: 'd3', status: 'DONE'),
          user: vp,
        );
        expect(find.byKey(const Key('tx-delete')), findsOneWidget);
      },
    );

    testWidgets('title is type + account, account has no "LC |" prefix', (
      tester,
    ) async {
      await pumpDetail(
        tester,
        txJson(type: 'INCOME', account: igtaFee, status: 'DONE'),
      );
      expect(find.text('Income · iGTa Partner Fee'), findsOneWidget);
      expect(find.text('Direct Revenue'), findsOneWidget);
      expect(find.textContaining('LC |'), findsNothing);
    });

    testWidgets('a reversed amount is struck through and never green', (
      tester,
    ) async {
      await pumpDetail(tester, reversedIncome());
      final t = amountText(tester, const Key('tx-hero-amount'));
      expect(t.data, '200.000 TND');
      expect(t.style!.decoration, TextDecoration.lineThrough);
      expect(t.style!.color, isNot(AppColors.light.income));
      expect(t.style!.color, AppColors.light.textSecondary);
      // "Reversed" alone appears once: the status chip.
      expect(find.text('Reversed'), findsOneWidget);
    });

    testWidgets('a Done income shows "+" in green', (tester) async {
      await pumpDetail(
        tester,
        txJson(type: 'INCOME', amount: '200.000', status: 'DONE'),
      );
      final t = amountText(tester, const Key('tx-hero-amount'));
      expect(t.data, '+200.000 TND');
      expect(t.style!.color, AppColors.light.income);
      expect(t.style!.decoration, isNot(TextDecoration.lineThrough));
    });
  });

  group('reversal banner', () {
    testWidgets('shows who, when and the reason', (tester) async {
      await pumpDetail(tester, reversedIncome());
      expect(find.byKey(const Key('tx-reversed-banner')), findsOneWidget);
      expect(find.textContaining('Reversed by Vera VP'), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('tx-reversal-reason'))).data,
        'Entered twice by mistake',
      );
    });

    testWidgets('falls back to the journal reason', (tester) async {
      await pumpDetail(
        tester,
        txJson(
          status: 'VOIDED',
          audit: const [],
          journal: const [
            {
              'id': 'j2',
              'description': 'Reversal',
              'reversesEntryId': 'j1',
              'reversalReason': 'Wrong account',
              'lines': <dynamic>[],
            },
          ],
        ),
      );
      expect(find.text('Wrong account'), findsWidgets);
      expect(find.text('This transaction was reversed'), findsOneWidget);
    });

    testWidgets('is absent when not reversed', (tester) async {
      await pumpDetail(tester, txJson(status: 'DONE'));
      expect(find.byKey(const Key('tx-reversed-banner')), findsNothing);
    });
  });

  group('details', () {
    testWidgets('empty description and proof placeholder are hidden', (
      tester,
    ) async {
      await pumpDetail(tester, txJson(description: null));
      expect(find.byKey(const Key('tx-note')), findsNothing);
      expect(find.byKey(const Key('tx-proof')), findsNothing);
      expect(find.textContaining('(optional)'), findsNothing);
      expect(find.textContaining('coming soon'), findsNothing);
      expect(find.text('—'), findsNothing);
    });

    testWidgets('note and proof show when they have a value', (tester) async {
      await pumpDetail(tester, txJson(hasProof: true));
      expect(find.text('Printer paper'), findsOneWidget);
      expect(find.byKey(const Key('attachment-att-1')), findsOneWidget);
    });

    testWidgets('Draft: proof can be removed; no add-only note', (
      tester,
    ) async {
      await pumpDetail(tester, txJson(status: 'DRAFT', hasProof: true));
      expect(find.byKey(const Key('remove-att-1')), findsOneWidget);
      expect(find.byKey(const Key('attachments-add-only')), findsNothing);
    });

    testWidgets('Done: proof is add-only', (tester) async {
      await pumpDetail(tester, txJson(status: 'DONE', hasProof: true));
      expect(find.byKey(const Key('attachment-att-1')), findsOneWidget);
      expect(find.byKey(const Key('remove-att-1')), findsNothing);
      expect(find.byKey(const Key('attachments-add')), findsOneWidget);
      expect(find.byKey(const Key('attachments-add-only')), findsOneWidget);
    });

    testWidgets('without a source, the people are listed in the details', (
      tester,
    ) async {
      await pumpDetail(tester, txJson(paymentSource: null));
      expect(find.byType(FlowDiagram), findsNothing);
      expect(find.text('Sami Supplier'), findsOneWidget);
    });
  });

  group('history timeline', () {
    testWidgets('readable events with from/to, actor and time', (tester) async {
      await pumpDetail(
        tester,
        txJson(
          status: 'VOIDED',
          audit: [
            auditJson('transaction.created', to: 'DRAFT'),
            auditJson(
              'transaction.status_changed',
              from: 'DRAFT',
              to: 'PENDING',
            ),
            auditJson('transaction.updated', from: 'PENDING', to: 'PENDING'),
            auditJson(
              'transaction.status_changed',
              from: 'PENDING',
              to: 'DONE',
            ),
            auditJson(
              'transaction.reversed',
              from: 'DONE',
              to: 'VOIDED',
              reason: 'Duplicate',
              actor: 'Vera VP',
            ),
          ],
        ),
      );
      expect(find.text('Created as Draft'), findsOneWidget);
      expect(find.text('Draft → Pending'), findsOneWidget);
      expect(find.text('Edited'), findsOneWidget);
      expect(find.text('Pending → Done'), findsOneWidget);
      expect(find.text('Reversed · Duplicate'), findsOneWidget);
      expect(
        find.text(
          'Vera VP · ${formatDateTime(DateTime.parse('2026-11-05T09:00:00.000Z').toLocal())}',
        ),
        findsOneWidget,
      );
      expect(find.text('Status changed'), findsNothing);
    });
  });

  group('money flow', () {
    Future<void> expectFlow(
      WidgetTester tester,
      Map<String, dynamic> json, {
      required String from,
      required String to,
      required String? note,
      required String spoken,
    }) async {
      final handle = tester.ensureSemantics();
      await pumpDetail(tester, json);
      expect(flowLabel(tester, 'flow-from'), from);
      expect(flowLabel(tester, 'flow-to'), to);
      final noteFinder = find.byKey(const Key('flow-note'));
      if (note == null) {
        expect(noteFinder, findsNothing);
      } else {
        expect(tester.widget<Text>(noteFinder).data, note);
      }
      expect(find.bySemanticsLabel(spoken), findsOneWidget);
      handle.dispose();
    }

    testWidgets('income to a location', (tester) async {
      await expectFlow(
        tester,
        txJson(
          type: 'INCOME',
          amount: '200.000',
          account: igtaFee,
          status: 'DONE',
          counterparty: 'Amira Ben Salah',
        ),
        from: 'Amira Ben Salah',
        to: 'Bank 1',
        note: null,
        spoken: 'Amira Ben Salah paid 200.000 TND into Bank 1',
      );
    });

    testWidgets('income collected by a member', (tester) async {
      await expectFlow(
        tester,
        txJson(
          type: 'INCOME',
          amount: '200.000',
          account: igtaFee,
          status: 'DONE',
          paymentSource: 'MEMBER_HELD',
          counterparty: 'Amira Ben Salah',
          member: 'Aziz Hammami',
        ),
        from: 'Amira Ben Salah',
        to: 'Aziz Hammami',
        note: 'Held for the LC until it is handed over',
        spoken:
            'Amira Ben Salah paid 200.000 TND, held by Aziz Hammami for the LC',
      );
    });

    testWidgets('expense from a location', (tester) async {
      await expectFlow(
        tester,
        txJson(status: 'DONE', paymentSource: 'PETTY_CASH'),
        from: 'Petty Cash',
        to: 'Sami Supplier',
        note: null,
        spoken: '50.000 TND paid from Petty Cash to Sami Supplier',
      );
    });

    testWidgets('expense paid personally', (tester) async {
      await expectFlow(
        tester,
        txJson(
          status: 'DONE',
          paymentSource: 'PERSONAL_FUNDS',
          member: 'Aziz Hammami',
        ),
        from: 'Aziz Hammami',
        to: 'Sami Supplier',
        note: 'The LC owes Aziz Hammami',
        spoken: 'Aziz Hammami paid Sami Supplier 50.000 TND personally. The LC owes Aziz Hammami',
      );
    });

    testWidgets('expense from a member advance', (tester) async {
      await expectFlow(
        tester,
        txJson(
          status: 'DONE',
          paymentSource: 'MEMBER_ADVANCE',
          member: 'Aziz Hammami',
        ),
        from: 'Aziz Hammami',
        to: 'Sami Supplier',
        note: "From Aziz Hammami's advance",
        spoken: 'Aziz Hammami paid Sami Supplier 50.000 TND from their advance',
      );
    });

    testWidgets('refund: money going out', (tester) async {
      await expectFlow(
        tester,
        txJson(
          type: 'INCOME',
          amount: '150.000',
          account: igvRefund,
          status: 'DONE',
          counterparty: 'Dar Zitouna Guesthouse',
        ),
        from: 'Bank 1',
        to: 'Dar Zitouna Guesthouse',
        note: 'Money going out of the LC',
        spoken: '150.000 TND refunded from Bank 1 to Dar Zitouna Guesthouse',
      );
    });
  });

  group('accounting details', () {
    testWidgets('journal is collapsed until opened, no Dr/Cr jargon', (
      tester,
    ) async {
      await pumpDetail(
        tester,
        txJson(
          status: 'DONE',
          journal: const [
            {
              'id': 'j1',
              'description': 'Expense: Office',
              'reversesEntryId': null,
              'reversalReason': null,
              'lines': [
                {
                  'account': 'LC | Overhead Costs: (Office)',
                  'person': null,
                  'debit': '50.000',
                  'credit': '0.000',
                },
                {
                  'account': 'LC | Bank Account 1',
                  'person': null,
                  'debit': '0.000',
                  'credit': '50.000',
                },
              ],
            },
          ],
        ),
      );
      expect(find.text('Accounting details'), findsOneWidget);
      expect(find.text('Expense: Office'), findsNothing);
      await tester.tap(find.text('Accounting details'));
      await tester.pumpAndSettle();
      expect(find.text('Expense: Office'), findsOneWidget);
      expect(find.text('Overhead Costs: (Office)'), findsOneWidget);
      expect(find.text('Debit 50.000'), findsOneWidget);
      expect(find.text('Credit 50.000'), findsOneWidget);
      expect(find.textContaining('LC |'), findsNothing);
      expect(find.textContaining('Dr '), findsNothing);
    });
  });

  group('action bar', () {
    testWidgets('no actions once reversed', (tester) async {
      await pumpDetail(tester, reversedIncome());
      expect(find.byKey(const Key('tx-edit')), findsNothing);
      expect(find.byKey(const Key('tx-mark-done')), findsNothing);
      expect(find.byKey(const Key('tx-reverse')), findsNothing);
    });

    testWidgets('buttons are at least 48 dp tall', (tester) async {
      await pumpDetail(tester, txJson());
      for (final k in ['tx-edit', 'tx-mark-done']) {
        expect(
          tester.getSize(find.byKey(Key(k))).height,
          greaterThanOrEqualTo(48),
        );
      }
    });
  });

  group('list row', () {
    testWidgets('reversed amount is grey and struck through', (tester) async {
      await tester.pumpWidget(
        wrap(TransactionRow(Transaction.fromJson(reversedIncome()))),
      );
      final t = tester.widget<Text>(
        find.descendant(
          of: find.byKey(const Key('tx-row-amount')),
          matching: find.byType(Text),
        ),
      );
      expect(t.style!.decoration, TextDecoration.lineThrough);
      expect(t.style!.color, isNot(AppColors.light.income));
      expect(find.textContaining('LC |'), findsNothing);
    });
  });

  test('account names drop the "LC |" prefix and expose the group', () {
    const a = AccountRef(
      id: 'a',
      name: 'LC | Bank Fees',
      classification: 'OVERHEAD',
    );
    expect(a.shortName, 'Bank Fees');
    expect(a.groupName, isNull);
    const b = AccountRef(
      id: 'b',
      name: 'LC | Direct Revenue: iGV Partner Fee',
      classification: 'REVENUE',
    );
    expect(b.shortName, 'iGV Partner Fee');
    expect(b.groupName, 'Direct Revenue');
  });
}
