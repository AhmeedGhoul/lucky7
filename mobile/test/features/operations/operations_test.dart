import 'package:decimal/decimal.dart';
import 'package:finbardo/core/api/app_exception.dart';
import 'package:finbardo/core/config/features.dart';
import 'package:finbardo/core/money/money.dart';
import 'package:finbardo/features/operations/domain/participant.dart';
import 'package:finbardo/features/operations/presentation/operations_screen.dart';
import 'package:finbardo/features/operations/presentation/participant_screen.dart';
import 'package:finbardo/features/people/presentation/person_profile_screen.dart';
import 'package:finbardo/features/transactions/domain/daily_groups.dart';
import 'package:finbardo/features/transactions/domain/dates.dart';
import 'package:finbardo/features/transactions/domain/transaction.dart';
import 'package:finbardo/features/transactions/domain/transaction_filters.dart';
import 'package:finbardo/features/transactions/presentation/transaction_providers.dart';
import 'package:finbardo/features/transactions/presentation/transactions_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';
import '../transactions/fixtures.dart';
import '../roles/fixtures.dart' as roles;
import 'fixtures.dart';

String tnd(String v) => Money.format(Decimal.parse(v));

Finder inKey(String key, Finder f) =>
    find.descendant(of: find.byKey(Key(key)), matching: f, matchRoot: true);

Future<void> tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.tap(f);
  await t.pumpAndSettle();
}

Future<void> tapKey(WidgetTester t, String key) => tap(t, find.byKey(Key(key)));

void main() {
  group('Operations list (R11)', () {
    testWidgets(
      'OGX / ICX segments and GV / GT tabs with counts; rows show name, chips, status',
      (t) async {
        await pumpOps(t, const OperationsScreen());
        expect(find.text('OGX · 1'), findsOneWidget);
        expect(find.text('ICX · 2'), findsOneWidget);
        // V11: OGX opens on the GV tab; the one oGTe participant is under oGT.
        expect(find.text('oGV · 0'), findsOneWidget);
        expect(find.text('Test Participant Three'), findsNothing);
        await tap(t, find.text('oGT · 1'));
        expect(find.text('Test Participant Three'), findsOneWidget);
        expect(find.byKey(const Key('ops-sep-OGTE')), findsOneWidget);
        expect(find.text('Mid'), findsOneWidget);
        expect(find.text(tnd('320')), findsWidgets);
        expect(find.byKey(const Key('pay-status-PARTIAL')), findsOneWidget);

        // ICX keeps the GT tab: the iGTa participant.
        await tap(t, find.text('ICX · 2'));
        expect(find.text('iGT · 1'), findsOneWidget);
        expect(find.text('Test Participant One'), findsOneWidget);
        expect(find.byKey(const Key('pay-status-UNPAID')), findsOneWidget);
        await tap(t, find.text('iGV · 1'));
        expect(find.byKey(const Key('pay-status-TO_BE_SET')), findsOneWidget);
        expect(find.byKey(const Key('needs-review')), findsOneWidget);
      },
    );

    testWidgets(
      'summary strip: total due, paid and outstanding of the filter',
      (t) async {
        await pumpOps(t, const OperationsScreen());
        await tap(t, find.text('oGT · 1'));
        expect(inKey('ops-sum-due', find.text(tnd('320'))), findsOneWidget);
        expect(inKey('ops-sum-paid', find.text(tnd('100'))), findsOneWidget);
        expect(
          inKey('ops-sum-outstanding', find.text(tnd('220'))),
          findsOneWidget,
        );
      },
    );

    testWidgets('search by name and filters narrow the list', (t) async {
      const two = 'Test Participant Two With A Very Long Family Name';
      await pumpOps(t, const OperationsScreen());
      await tap(t, find.text('ICX · 2'));
      expect(find.text(two), findsOneWidget); // GV tab: the iGV participant
      await t.enterText(find.byKey(const Key('ops-search')), 'one');
      await t.pump(const Duration(milliseconds: 400));
      await t.pumpAndSettle();
      expect(find.text(two), findsNothing);

      await t.enterText(find.byKey(const Key('ops-search')), '');
      await t.pump(const Duration(milliseconds: 400));
      await t.pumpAndSettle();
      await tap(t, find.text('iGT · 1'));
      await tapKey(t, 'ops-open-filters');
      // Only the categories of the current segment are offered.
      expect(find.text('oGTa'), findsNothing);
      await tap(t, find.byKey(const Key('f-status-PaymentStatus.unpaid')));
      await tapKey(t, 'ops-filters-apply');
      expect(find.text('Test Participant One'), findsOneWidget);
      expect(find.text(two), findsNothing);
    });

    testWidgets('V11: GT tab lists oGTa then oGTe under separators', (t) async {
      await pumpOps(
        t,
        const OperationsScreen(),
        api: FakeOperationsApi(
          participants: [
            participantJson(
              id: 'o-a',
              applicationId: '910001',
              fullName: 'Test Talent',
              direction: 'OGX',
              category: 'OGTA',
            ),
            participantJson(
              id: 'o-e',
              applicationId: '910002',
              fullName: 'Test Teacher',
              direction: 'OGX',
              category: 'OGTE',
            ),
          ],
        ),
      );
      await tap(t, find.text('oGT · 2'));
      final a = t.getTopLeft(find.byKey(const Key('ops-sep-OGTA'))).dy;
      final talent = t.getTopLeft(find.text('Test Talent')).dy;
      final e = t.getTopLeft(find.byKey(const Key('ops-sep-OGTE'))).dy;
      final teacher = t.getTopLeft(find.text('Test Teacher')).dy;
      expect([a < talent, talent < e, e < teacher], [true, true, true]);
    });

    testWidgets('V11: "Other" tab only while GIS sent an unknown programme', (
      t,
    ) async {
      await pumpOps(t, const OperationsScreen());
      expect(find.textContaining('Other'), findsNothing);
      await pumpOps(
        t,
        const OperationsScreen(),
        api: FakeOperationsApi(
          participants: [
            participantJson(direction: 'OGX', category: null, expected: null),
          ],
        ),
      );
      await tap(t, find.text('Other · 1'));
      expect(find.text('Test Participant One'), findsOneWidget);
    });

    testWidgets('V11: starts on this month; arrows step months; All months', (
      t,
    ) async {
      await pumpOps(t, const OperationsScreen());
      await tap(t, find.text('oGT · 1'));
      expect(inKey('ops-month', find.text('November 2026')), findsOneWidget);
      // Never past this month.
      final next = t.widget<IconButton>(
        find.byKey(const Key('ops-month-next')),
      );
      expect(next.onPressed, isNull);

      await tapKey(t, 'ops-month-prev');
      expect(inKey('ops-month', find.text('October 2026')), findsOneWidget);
      expect(
        find.text('Test Participant Three'),
        findsNothing,
      ); // approved in November
      await tapKey(t, 'ops-month-next');
      expect(find.text('Test Participant Three'), findsOneWidget);

      // On this month, the chip switches to all months.
      await tapKey(t, 'ops-month');
      expect(inKey('ops-month', find.text('All months')), findsOneWidget);
      expect(find.text('Test Participant Three'), findsOneWidget);
    });

    testWidgets(
      'V13: an earlier month is loaded from GIS, then listed; this month is not',
      (t) async {
        final api = await pumpOps(t, const OperationsScreen());
        expect(api.loadedMonths, isEmpty); // the hourly sync covers this month
        await tapKey(t, 'ops-month-prev');
        expect(api.loadedMonths, [DateTime(2026, 10)]);
        expect(find.byKey(const Key('ops-month-failed')), findsNothing);
      },
    );

    testWidgets('V13: a failed month load says so and keeps the list', (
      t,
    ) async {
      final api = FakeOperationsApi()
        ..loadMonthError = const AppException(AppErrorKind.network);
      await pumpOps(t, const OperationsScreen(), api: api);
      await tapKey(t, 'ops-month-prev');
      expect(
        find.descendant(
          of: find.byKey(const Key('ops-month-failed')),
          matching: find.textContaining('October 2026 could not be loaded'),
        ),
        findsOneWidget,
      );
    });

    testWidgets(
      'V11: filters sheet offers this month, last month, all months',
      (t) async {
        await pumpOps(t, const OperationsScreen());
        await tapKey(t, 'ops-open-filters');
        await tap(t, find.byKey(const Key('f-month-_MonthChoice.lastMonth')));
        await tapKey(t, 'ops-filters-apply');
        expect(inKey('ops-month', find.text('October 2026')), findsOneWidget);
        await tapKey(t, 'ops-open-filters');
        await tap(t, find.byKey(const Key('f-month-_MonthChoice.all')));
        await tapKey(t, 'ops-filters-apply');
        expect(inKey('ops-month', find.text('All months')), findsOneWidget);
      },
    );

    testWidgets('Finance Manager sees the last sync time but no "Sync now"', (
      t,
    ) async {
      await pumpOps(t, const OperationsScreen());
      expect(find.byKey(const Key('ops-sync-last')), findsOneWidget);
      expect(find.byKey(const Key('ops-sync-now')), findsNothing);
      expect(find.byKey(const Key('ops-sync-result')), findsNothing);
    });

    testWidgets('VP Finance can sync now and sees the result', (t) async {
      final api = await pumpOps(t, const OperationsScreen(), user: vp);
      expect(
        inKey('ops-sync-result', find.text('3 new, 1 updated, 1 to review')),
        findsOneWidget,
      );
      await tapKey(t, 'ops-sync-now');
      expect(api.syncs, 1);
    });

    testWidgets('sync turned off on the server: clear message, no button', (
      t,
    ) async {
      await pumpOps(
        t,
        const OperationsScreen(),
        api: FakeOperationsApi(syncEnabled: false),
        user: vp,
      );
      expect(find.byKey(const Key('ops-sync-disabled')), findsOneWidget);
      expect(find.byKey(const Key('ops-sync-now')), findsNothing);
    });
  });

  group('Participant detail', () {
    testWidgets('GIS data is read-only and labelled "From AIESEC GIS"', (
      t,
    ) async {
      await pumpOps(t, const ParticipantScreen(id: 'x-1'));
      expect(inKey('gis-info', find.text('From AIESEC GIS')), findsOneWidget);
      expect(
        inKey(
          'gis-info',
          find.text('Teaching project in a long-named partner school'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('gis-info')),
          matching: find.byType(TextField),
        ),
        findsNothing,
      );
    });

    testWidgets(
      'VP §5.3/§9: ICX shows slot start, experience end and every GIS id',
      (t) async {
        await pumpOps(t, const ParticipantScreen(id: 'x-1'));
        expect(
          inKey('row-slot-start', find.text('1 Dec 2026')),
          findsOneWidget,
        );
        expect(
          inKey('row-experience-end', find.text('28 Feb 2027')),
          findsOneWidget,
        );
        expect(inKey('row-created', find.text('14 Sep 2026')), findsOneWidget);
        expect(inKey('row-applicant-id', find.text('700001')), findsOneWidget);
        expect(
          inKey('row-opportunity-id', find.text('1650001')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('row-slot')), findsNothing);
      },
    );

    testWidgets(
      'VP §4.3: OGX shows the slot as start → end, no experience end',
      (t) async {
        await pumpOps(t, const ParticipantScreen(id: 'x-3'));
        expect(
          inKey('row-slot', find.text('1 Dec 2026 → 15 Jan 2027')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('row-experience-end')), findsNothing);
      },
    );

    testWidgets(
      'VP §10: "See in the P&L" opens the revenue account drill-down',
      (t) async {
        await pumpOps(t, const ParticipantScreen(id: 'x-1'));
        await tapKey(t, 'open-pnl');
        expect(
          find.text('route: /dashboard/pnl/accounts/acc-igta-fee'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'no P&L link while the category (and so the account) is unknown',
      (t) async {
        final api = FakeOperationsApi(
          participants: [
            participantJson(
              category: null,
              expected: null,
              revenueAccount: null,
            ),
          ],
        );
        await pumpOps(t, const ParticipantScreen(id: 'x-1'), api: api);
        expect(find.byKey(const Key('open-pnl')), findsNothing);
      },
    );

    test('the P&L period covers every payment of the participant', () {
      final today = DateTime(2026, 11, 5);
      final none = participantPnlPeriod(
        ParticipantDetail.fromJson(participantJson()),
        today,
      );
      expect(none.range, DayRange(DateTime(2026), today));
      final paid = participantPnlPeriod(
        ParticipantDetail.fromJson(participantJson(payments: [paymentJson()])),
        today,
      );
      expect(paid.range, DayRange(DateTime(2026, 11, 3), today));
    });

    testWidgets('record payment is disabled while the amount is "To be set"', (
      t,
    ) async {
      await pumpOps(t, const ParticipantScreen(id: 'x-2'));
      final button = find.byKey(const Key('record-payment'));
      await t.ensureVisible(button);
      await t.tap(button);
      await t.pumpAndSettle();
      expect(find.byKey(const Key('record-payment-sheet')), findsNothing);
      expect(
        inKey(
          'record-disabled-reason',
          find.textContaining('VP Finance has to set it'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('each payment shows its proof count; the sheet is add-only', (
      t,
    ) async {
      await pumpOps(t, const ParticipantScreen(id: 'x-3'));
      expect(find.text('Proof (1)'), findsOneWidget);
      await tapKey(t, 'proof-pay-1');
      expect(find.byKey(const Key('payment-proof-sheet')), findsOneWidget);
      expect(find.byKey(const Key('attachment-pp-1')), findsOneWidget);
      expect(find.byKey(const Key('remove-pp-1')), findsNothing);
      expect(find.byKey(const Key('attachments-add')), findsOneWidget);
    });

    testWidgets('"Set amount due" is VP only', (t) async {
      await pumpOps(t, const ParticipantScreen(id: 'x-2'));
      expect(find.byKey(const Key('set-amount-due')), findsNothing);
    });

    testWidgets('VP sets the amount due with a required reason', (t) async {
      final api = await pumpOps(
        t,
        const ParticipantScreen(id: 'x-2'),
        user: vp,
      );
      await tapKey(t, 'set-amount-due');
      await t.enterText(find.byKey(const Key('due-amount')), '400');
      await tapKey(t, 'due-save');
      expect(find.text('Required'), findsOneWidget);
      expect(api.amountsDue, isEmpty);
      await t.enterText(find.byKey(const Key('due-reason')), 'iGV fee agreed');
      await tapKey(t, 'due-save');
      expect(api.amountsDue, [('x-2', '400.000', 'iGV fee agreed')]);
    });

    testWidgets('both roles can set "contract signed"', (t) async {
      final api = await pumpOps(t, const ParticipantScreen(id: 'x-1'));
      await tap(
        t,
        find.descendant(
          of: find.byKey(const Key('contract-signed')),
          matching: find.text('Yes'),
        ),
      );
      expect(api.contracts, [('x-1', true)]);
    });

    testWidgets('Cash shows the "Collected by" field, banks hide it', (
      t,
    ) async {
      await pumpOps(t, const ParticipantScreen(id: 'x-1'));
      await tapKey(t, 'record-payment');
      expect(find.byKey(const Key('record-payment-sheet')), findsOneWidget);
      expect(find.byKey(const Key('pay-collector')), findsNothing);
      await tap(t, find.text('Bank 2'));
      expect(find.byKey(const Key('pay-collector')), findsNothing);
      await tap(t, find.text('Cash'));
      expect(find.byKey(const Key('pay-collector')), findsOneWidget);
      await tap(t, find.text('Bank 1'));
      expect(find.byKey(const Key('pay-collector')), findsNothing);
    });

    testWidgets('confirmation says where the money goes, then it is sent', (
      t,
    ) async {
      final api = await pumpOps(t, const ParticipantScreen(id: 'x-1'));
      await tapKey(t, 'record-payment');
      // Prefilled with the outstanding amount; date defaults to today.
      await t.enterText(find.byKey(const Key('pay-amount')), '100');
      await tap(t, find.text('Bank 2'));
      await tapKey(t, 'pay-submit');
      expect(
        inKey(
          'pay-confirm-sentence',
          find.text(
            '${tnd('100')} paid by Test Participant One goes into Bank Account 2.',
          ),
        ),
        findsOneWidget,
      );
      await tapKey(t, 'pay-confirm');
      expect(api.payments.single.$2, {
        'amount': '100.000',
        'date': '2026-11-05',
        'method': 'BANK_2',
      });
    });

    testWidgets(
      'V9: optional description is sent; the method says bank = transfer',
      (t) async {
        final api = await pumpOps(t, const ParticipantScreen(id: 'x-1'));
        await tapKey(t, 'record-payment');
        expect(
          inKey('pay-method-help', find.textContaining('virement')),
          findsOneWidget,
        );
        await t.enterText(find.byKey(const Key('pay-amount')), '100');
        await t.enterText(
          find.byKey(const Key('pay-description')),
          'First instalment',
        );
        await tapKey(t, 'pay-submit');
        await tapKey(t, 'pay-confirm');
        expect(api.payments.single.$2, {
          'amount': '100.000',
          'date': '2026-11-05',
          'method': 'BANK_1',
          'description': 'First instalment',
        });
      },
    );

    testWidgets('V9: a payment shows its description', (t) async {
      await pumpOps(
        t,
        const ParticipantScreen(id: 'x-1'),
        api: FakeOperationsApi(
          participants: [
            participantJson(
              paid: '100.000',
              payments: [
                {...paymentJson(), 'description': 'Paid at the info session'},
              ],
            ),
          ],
        ),
      );
      expect(
        inKey(
          'payment-description-pay-1',
          find.text('Paid at the info session'),
        ),
        findsOneWidget,
      );
    });

    testWidgets(
      'V10: "Yes" asks who keeps the contract; the person can be removed',
      (t) async {
        final api = await pumpOps(t, const ParticipantScreen(id: 'x-1'));
        expect(find.byKey(const Key('contract-holder')), findsNothing);
        await tap(
          t,
          find.descendant(
            of: find.byKey(const Key('contract-signed')),
            matching: find.text('Yes'),
          ),
        );
        expect(api.contracts, [('x-1', true)]);
        expect(find.text('Who keeps the contract?'), findsOneWidget);
        await tap(t, find.text('Amira Ben Salah').last);
        expect(api.holders, [('x-1', 'p2')]);

        final signed = FakeOperationsApi(
          participants: [
            participantJson(
              contractSigned: true,
              contractHolder: const {
                'id': 'p-hamza',
                'fullName': 'Hamza Gharbi',
              },
            ),
          ],
        );
        await pumpOps(t, const ParticipantScreen(id: 'x-1'), api: signed);
        expect(
          inKey('contract-holder', find.text('Hamza Gharbi')),
          findsOneWidget,
        );
        await tapKey(t, 'contract-holder-clear');
        expect(signed.holders, [('x-1', null)]);
      },
    );

    testWidgets('more than what is still to pay is refused in the form', (
      t,
    ) async {
      final api = await pumpOps(t, const ParticipantScreen(id: 'x-1'));
      await tapKey(t, 'record-payment');
      await t.enterText(find.byKey(const Key('pay-amount')), '300');
      await tapKey(t, 'pay-submit');
      expect(find.byKey(const Key('payment-confirm')), findsNothing);
      expect(api.payments, isEmpty);
    });

    testWidgets('reversing a payment needs a reason', (t) async {
      final api = await pumpOps(t, const ParticipantScreen(id: 'x-3'));
      await tapKey(t, 'reverse-pay-1');
      await tapKey(t, 'reason-confirm');
      expect(find.text('Required'), findsOneWidget);
      expect(api.reversals, isEmpty);
      await t.enterText(find.byKey(const Key('reason-field')), 'Entered twice');
      await tapKey(t, 'reason-confirm');
      expect(api.reversals, [('pay-1', 'Entered twice')]);
    });

    testWidgets('"already handed over" refusal is explained clearly', (
      t,
    ) async {
      await pumpOps(
        t,
        const ParticipantScreen(id: 'x-3'),
        api: FakeOperationsApi(
          reverseError: const AppException(
            AppErrorKind.conflict,
            statusCode: 409,
            serverMessage: 'Insufficient member-held LC funds for Test Member (book 0.000, requested 100.000)',
          ),
        ),
      );
      await tapKey(t, 'reverse-pay-1');
      await t.enterText(find.byKey(const Key('reason-field')), 'Wrong');
      await tapKey(t, 'reason-confirm');
      expect(find.byKey(const Key('reverse-refused')), findsOneWidget);
      expect(find.text('This payment cannot be reversed'), findsOneWidget);
    });

    testWidgets('reversed payments are marked and cannot be reversed again', (
      t,
    ) async {
      await pumpOps(
        t,
        const ParticipantScreen(id: 'x-9'),
        api: FakeOperationsApi(
          participants: [
            participantJson(
              id: 'x-9',
              payments: [paymentJson(reversedAt: '2026-11-04T10:00:00.000Z')],
            ),
          ],
        ),
      );
      expect(find.byKey(const Key('payment-reversed')), findsOneWidget);
      expect(find.byKey(const Key('reverse-pay-1')), findsNothing);
    });
  });

  group('Transactions list: read-only Operations rows (V5, Q6)', () {
    final row = {
      'id': 'xp-1',
      'amount': '250.000',
      'date': '2026-11-05',
      'method': 'BANK_1',
      'reversedAt': null,
      'participant': {
        'id': 'x-1',
        'fullName': 'Test Participant One',
        'direction': 'ICX',
        'category': 'IGTA',
      },
    };
    final dayTotals = DayTotals(
      income: Decimal.parse('100'),
      expense: Decimal.zero,
      net: Decimal.parse('100'),
    );

    Future<void> pumpList(
      WidgetTester t, {
      Features features = const Features(),
      TransactionFilters? filters,
    }) async {
      t.view.physicalSize = const Size(900, 4000);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final api = FakeOperationsApi(exchangeRows: [row]);
      await t.pumpWidget(
        ProviderScope(
          overrides: [
            ...operationsOverrides(
              api,
              transactions: FakeTransactionsApi(
                listItems: [
                  tx(
                    id: 'a',
                    type: 'INCOME',
                    status: 'DONE',
                    amount: '100.000',
                  ),
                ],
                listTotals: {DateTime(2026, 11, 5): dayTotals},
                listPeriodTotals: dayTotals,
              ),
            ),
            featuresProvider.overrideWithValue(features),
            if (filters != null)
              transactionFiltersProvider.overrideWith(
                () => _FixedFilters(filters),
              ),
          ],
          child: wrap(const TransactionsScreen()),
        ),
      );
      await t.pumpAndSettle();
    }

    testWidgets('shown with an "Operations" badge; totals are unchanged', (
      t,
    ) async {
      await pumpList(t);
      expect(find.byType(ExchangeTxRowTile), findsOneWidget);
      expect(find.byKey(const Key('ops-badge')), findsOneWidget);
      expect(
        find.text('Exchange payment: Test Participant One'),
        findsOneWidget,
      );
      // Day header and period summary still show only the 100.000 TND transaction.
      expect(
        inKey('period-summary', find.text(tnd('100'))),
        findsOneWidget, // In (Net is signed: +100.000)
      );
      expect(inKey('period-summary', find.text(tnd('350'))), findsNothing);
      expect(find.text('+${tnd('350')}'), findsNothing);
    });

    testWidgets('hidden when the feature flag is off', (t) async {
      await pumpList(
        t,
        features: const Features(exchangeInTransactions: false),
      );
      expect(find.byType(ExchangeTxRowTile), findsNothing);
      expect(find.byType(TransactionRow), findsOneWidget);
    });

    testWidgets('hidden when a filter excludes exchange payments (Expense)', (
      t,
    ) async {
      await pumpList(
        t,
        filters: TransactionFilters.initial(DateTime(2026, 11, 5))
            .withSheet(type: TxType.expense),
      );
      expect(find.byType(ExchangeTxRowTile), findsNothing);
    });
  });

  group('exchange rows merge into day groups', () {
    test('rows join their day; totals come only from the backend', () {
      final t1 = tx(id: 'a', date: '2026-11-05', status: 'DONE');
      final t2 = tx(id: 'b', date: '2026-11-03', status: 'DONE');
      final ex = [
        for (final (id, d) in [('e1', '2026-11-04'), ('e2', '2026-11-05')])
          FakeOperationsApi.row(id, d),
      ];
      final totals = {
        DateTime(2026, 11, 5): DayTotals(
          income: Decimal.zero,
          expense: Decimal.parse('50'),
          net: Decimal.parse('-50'),
        ),
      };
      final out = groupByDay([t1, t2], totals, exchange: ex);
      String label(TxListEntry e) => switch (e) {
        DayHeaderEntry(:final day) => 'H${day.day}',
        TxEntry(:final tx) => tx.id,
        ExchangeEntry(:final row) => row.id,
      };
      expect(out.map(label), ['H5', 'a', 'e2', 'H4', 'e1', 'H3', 'b']);
      // The exchange-only day has no totals; the 5th keeps the transaction's totals.
      expect((out[3] as DayHeaderEntry).totals, isNull);
      expect((out[0] as DayHeaderEntry).totals!.net, Decimal.parse('-50'));
    });

    test('only days covered by the loaded pages, all of them at the end', () {
      final loaded = [tx(id: 'a', date: '2026-11-05')];
      final ex = [
        FakeOperationsApi.row('e1', '2026-11-05'),
        FakeOperationsApi.row('e2', '2026-11-01'),
      ];
      expect(
        visibleExchangeRows(
          ex,
          loaded,
          hasMore: true,
          newestFirst: true,
        ).map((r) => r.id),
        ['e1'],
      );
      expect(
        visibleExchangeRows(
          ex,
          loaded,
          hasMore: false,
          newestFirst: true,
        ).length,
        2,
      );
    });
  });

  group('People → Operations', () {
    testWidgets('a person profile lists their exchange applications', (
      t,
    ) async {
      await pumpOps(t, const PersonProfileScreen(id: 'p-dar'));
      expect(find.byKey(const Key('person-exchange')), findsOneWidget);
      expect(
        inKey('person-exchange', find.text('Test Participant One')),
        findsOneWidget,
      );
      await tap(t, find.byKey(const Key('participant-x-1')));
      expect(find.text('route: /operations/x-1'), findsOneWidget);
    });

    testWidgets('no section for a person without applications', (t) async {
      await pumpOps(t, const PersonProfileScreen(id: 'p-hamza'));
      expect(find.byKey(const Key('person-exchange')), findsNothing);
    });
  });

  group('Re-approved exchange participant (V22)', () {
    final unpaidOgx = participantJson(
      id: 'o-1',
      applicationId: '900011',
      fullName: 'Test Outgoing Unpaid',
      direction: 'OGX',
      category: 'OGV',
      duration: null,
      expected: '200.000',
    );
    final reapd = participantJson(
      id: 'o-2',
      applicationId: '900012',
      fullName: 'Test Outgoing Reapproved',
      direction: 'OGX',
      category: 'OGV',
      duration: null,
      expected: '200.000',
      reapproved: true,
    );

    testWidgets(
      'OGX with nothing paid: the button marks it re-approved after a confirm',
      (t) async {
        final api = await pumpOps(
          t,
          const ParticipantScreen(id: 'o-1'),
          api: FakeOperationsApi(participants: [unpaidOgx]),
        );
        await tapKey(t, 'mark-reapproved');
        expect(find.textContaining('owe nothing'), findsOneWidget);
        expect(api.reapprovals, isEmpty); // nothing until confirmed
        await tap(t, find.text('Re-approved exchange participant').last);
        expect(api.reapprovals, [('o-1', true, null)]);
      },
    );

    testWidgets(
      'no button for ICX, for a participant who paid, or for a viewer',
      (t) async {
        await pumpOps(t, const ParticipantScreen(id: 'x-1')); // ICX
        expect(find.byKey(const Key('mark-reapproved')), findsNothing);
        await pumpOps(t, const ParticipantScreen(id: 'x-3')); // OGX, paid 100
        expect(find.byKey(const Key('mark-reapproved')), findsNothing);
        await pumpOps(
          t,
          const ParticipantScreen(id: 'o-1'),
          api: FakeOperationsApi(participants: [unpaidOgx]),
          user: roles.viewer,
        );
        expect(find.byKey(const Key('mark-reapproved')), findsNothing);
      },
    );

    testWidgets(
      're-approved, not reported: owes 0, warning, no payment, answer "Yes"',
      (t) async {
        final api = await pumpOps(
          t,
          const ParticipantScreen(id: 'o-2'),
          api: FakeOperationsApi(participants: [reapd]),
        );
        expect(find.byKey(const Key('reapproved-card')), findsOneWidget);
        expect(find.byKey(const Key('not-reported-banner')), findsOneWidget);
        expect(
          find.text('Re-approved'),
          findsWidgets,
        ); // status chip + card title
        expect(inKey('row-due', find.text(tnd('0'))), findsOneWidget);
        expect(find.byKey(const Key('contract-signed')), findsNothing);
        expect(find.byKey(const Key('mark-reapproved')), findsNothing);
        expect(find.text('Re-approved: nothing to collect.'), findsOneWidget);
        await tap(
          t,
          find.descendant(
            of: find.byKey(const Key('reported-to-nc')),
            matching: find.text('Yes'),
          ),
        );
        expect(api.reapprovals, [('o-2', null, true)]);
      },
    );

    testWidgets('reported: no warning; undo asks first', (t) async {
      final api = await pumpOps(
        t,
        const ParticipantScreen(id: 'o-3'),
        api: FakeOperationsApi(
          participants: [
            participantJson(
              id: 'o-3',
              applicationId: '900013',
              fullName: 'Test Outgoing Reported',
              direction: 'OGX',
              category: 'OGV',
              duration: null,
              expected: '200.000',
              reapproved: true,
              reportedToNc: true,
            ),
          ],
        ),
      );
      expect(find.byKey(const Key('not-reported-banner')), findsNothing);
      await tapKey(t, 'undo-reapproved');
      expect(api.reapprovals, isEmpty);
      await tap(t, find.text('Undo re-approved').last);
      expect(api.reapprovals, [('o-3', false, null)]);
    });
  });
}

class _FixedFilters extends TransactionFiltersController {
  _FixedFilters(this.f);
  final TransactionFilters f;
  @override
  TransactionFilters build() => f;
}
