import 'package:decimal/decimal.dart';
import 'package:dio/dio.dart';
import 'package:finbardo/core/money/money.dart';
import 'package:finbardo/features/treasury/presentation/term_opening_card.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:finbardo/core/offline/outbox.dart';
import 'package:finbardo/core/offline/outbox_controller.dart';
import 'package:finbardo/core/api/page.dart';
import 'package:finbardo/features/treasury/data/treasury_api.dart';
import 'package:finbardo/features/treasury/domain/operation.dart';
import 'package:finbardo/features/treasury/domain/treasury.dart';

/// Demo-like numbers. Member balances are large on purpose: they must never reach the total.
Map<String, dynamic> balancesJson({
  String bank1 = '1250.500',
  String bank2 = '3400.000',
  String petty = '500.000',
  String held = '777.000',
  String owed = '120.000',
  String advances = '300.000',
  String loans = '0.000',
  String suspense = '0.000',
  Map<String, bool>? opening,
}) {
  String total(List<String> v) =>
      v.map(Decimal.parse).reduce((a, b) => a + b).toStringAsFixed(3);
  return {
    'locations': {'BANK_1': bank1, 'BANK_2': bank2, 'PETTY_CASH': petty},
    'treasuryTotal': total([bank1, bank2, petty]),
    'memberHeldFunds': held,
    'owedToMembers': owed,
    'memberAdvances': advances,
    'loansPayable': loans,
    'correctionsSuspense': suspense,
    'openingBalanceSet':
        opening ?? {'BANK_1': true, 'BANK_2': true, 'PETTY_CASH': true},
  };
}

const amira = {
  'id': 'p-amira',
  'fullName': 'Amira Ben Salah',
  'type': 'LC_MEMBER',
};
const aziz = {'id': 'p-aziz', 'fullName': 'Aziz Hammami', 'type': 'LC_MEMBER'};
const lender = {
  'id': 'p-bank',
  'fullName': 'Association des Anciens AIESEC',
  'type': 'OTHER',
};

Map<String, dynamic> positionsJson() => {
  'memberHeldFunds': [
    {'person': aziz, 'amount': '577.000'},
    {'person': amira, 'amount': '200.000'},
  ],
  'owedToMembers': [
    {'person': amira, 'amount': '120.000'},
  ],
  'memberAdvances': [
    {'person': aziz, 'amount': '300.000'},
  ],
};

Map<String, dynamic> memberBalancesJson() => {
  'person': amira,
  'memberHeldFunds': '200.000',
  'owedByLc': '120.000',
  'openAdvance': '0.000',
  'loanOwedByLc': '0.000',
  'unreimbursedExpenses': [
    {
      'transactionId': 'tx-paper',
      'date': '2026-11-02',
      'account': 'LC | Overhead Costs: (Office)',
      'description': 'Printer paper and toner for the LC office',
      'amount': '120.000',
      'reimbursed': '0.000',
      'remaining': '120.000',
    },
  ],
};

List<Map<String, dynamic>> ledgerJson() => [
  {
    'date': '2026-11-01',
    'description': 'Opening balance Petty Cash',
    'sourceType': 'PAYMENT_MOVEMENT',
    'sourceId': 'mv-open',
    'isReversal': false,
    'debit': '400.000',
    'credit': '0.000',
    'change': '400.000',
    'balance': '400.000',
  },
  {
    'date': '2026-11-03',
    'description': 'Transfer from UIB to Petty Cash',
    'sourceType': 'PAYMENT_MOVEMENT',
    'sourceId': 'mv-transfer',
    'isReversal': false,
    'debit': '150.000',
    'credit': '0.000',
    'change': '150.000',
    'balance': '550.000',
  },
  {
    'date': '2026-11-04',
    'description': 'Expense: LC | Overhead Costs: (Office) — printer paper',
    'sourceType': 'FINANCIAL_EVENT',
    'sourceId': 'tx-1',
    'isReversal': false,
    'debit': '0.000',
    'credit': '50.000',
    'change': '-50.000',
    'balance': '500.000',
  },
];

Map<String, dynamic> movementJson({
  String id = 'mv-transfer',
  String type = 'TRANSFER',
  bool reversed = false,
}) => {
  'id': id,
  'type': type,
  'nature': null,
  'amount': '150.000',
  'date': '2026-11-03',
  'fromLocation': 'BANK_1',
  'toLocation': 'PETTY_CASH',
  'person': null,
  'description': 'Cash for the welcome week coffee break',
  'reversed': reversed,
  'reversedAt': reversed ? '2026-11-04T09:00:00.000Z' : null,
  'allocations': <dynamic>[],
  'createdBy': {'id': 'u-vp', 'fullName': 'Vera VP'},
  'createdAt': '2026-11-03T10:00:00.000Z',
  'auditHistory': [
    {
      'action': 'movement.created',
      'actor': {'fullName': 'Vera VP'},
      'at': '2026-11-03T10:00:00.000Z',
      'after': null,
    },
    if (reversed)
      {
        'action': 'movement.reversed',
        'actor': {'fullName': 'Vera VP'},
        'at': '2026-11-04T09:00:00.000Z',
        'after': null,
      },
  ],
};

Map<String, dynamic> reconciliationJson({
  String id = 'rec-1',
  String status = 'UNDER_INVESTIGATION',
  String location = 'PETTY_CASH',
}) => {
  'id': id,
  'location': location,
  'date': '2026-11-05',
  'expectedBalance': '500.000',
  'countedBalance': '450.000',
  'difference': '-50.000',
  'explanation':
      'Counted twice with the treasurer; 50 TND missing from the cash box',
  'status': status,
  'resolution': status == 'UNDER_INVESTIGATION'
      ? null
      : 'Confirmed after a second count',
  'reviewer': status == 'UNDER_INVESTIGATION'
      ? null
      : {'id': 'u-vp', 'fullName': 'Vera VP'},
  'resolvedAt': status == 'UNDER_INVESTIGATION'
      ? null
      : '2026-11-05T12:00:00.000Z',
  'createdBy': {'id': 'u-fm', 'fullName': 'Farid FM'},
  'createdAt': '2026-11-05T10:00:00.000Z',
};

/// Answers from memory; records every submitted operation. [submitError] makes submit fail.
class FakeTreasuryApi extends TreasuryApi {
  FakeTreasuryApi({
    Map<String, dynamic>? balances,
    this.submitError,
    this.newTerm = false,
  }) : _balances = balances ?? balancesJson(),
       super(Dio());

  /// V42: a term after the first one, nothing decided yet (else: the first term, no card).
  final bool newTerm;
  final termDecisions = <String>[];

  @override
  Future<TermStatus> term() async => TermStatus.fromJson({
    'startYear': 2027,
    'label': '2027.28',
    'from': '2027-02-01',
    'to': '2028-01-31',
    'firstTerm': !newTerm,
    'previous': {'startYear': 2026, 'label': '2026.27'},
    'openings': {
      for (final l in ['BANK_1', 'BANK_2', 'PETTY_CASH'])
        l: {
          'decided': termDecisions.any((d) => d.startsWith(l)),
          'mode': null,
          'bookAmount': '1200.000',
          'startAmount': null,
        },
    },
  });

  @override
  Future<void> decideTermOpening(
    Location location,
    String mode,
    Decimal? amount,
  ) async => termDecisions.add(
    '${location.apiValue} $mode${amount == null ? '' : ' ${Money.toApi(amount)}'}',
  );

  final Map<String, dynamic> _balances;
  final Object? submitError;

  /// V29: the bodies that reached the "server" through the outbox.
  final submitted = <Map<String, dynamic>>[];
  final reversed = <String, String>{};

  /// The outbox's sender for treasury operations: records, fails with [submitError], answers
  /// like the API.
  Future<Map<String, dynamic>?> send(OutboxEntry e) async {
    if (e.path.endsWith('/reverse')) {
      reversed[e.path.split('/')[3]] = e.body!['reason'] as String;
      return {'approval': null};
    }
    submitted.add(e.body!);
    if (submitError != null) throw submitError!;
    return movementJson();
  }

  @override
  Future<TreasuryBalances> balances() async =>
      TreasuryBalances.fromJson(_balances);

  @override
  Future<MemberPositions> memberPositions() async =>
      MemberPositions.fromJson(positionsJson());

  @override
  Future<MemberBalances> memberBalances(String personId) async =>
      MemberBalances.fromJson(memberBalancesJson());

  @override
  Future<LocationLedger> history(
    Location location, {
    required bool allTime,
    Object? cursor,
  }) async => LocationLedger(
    page: PageResult(
      items: ledgerJson().map(LedgerLine.fromJson).toList(),
      next: null,
    ),
    openingBalance: '0.000',
    closingBalance: '500.000',
  );

  @override
  Future<PageResult<Movement>> activity({Object? cursor}) async => PageResult(
    items: [
      Movement.fromJson({
        ...movementJson(id: 'mv-dep'),
        'type': 'TRANSFER',
        'activity': 'CASH_DEPOSIT',
        'fromLocation': 'PETTY_CASH',
        'toLocation': 'BANK_1',
      }),
    ],
    next: null,
  );

  @override
  Future<Movement> movement(String id) async =>
      Movement.fromJson(movementJson(id: id, reversed: id == 'mv-reversed'));

  @override
  Future<Movement> submit(OperationDraft d) async {
    submitted.add(d.toBody());
    if (submitError != null) throw submitError!;
    return Movement.fromJson(movementJson());
  }

  @override
  Future<PageResult<Reconciliation>> reconciliations({Object? cursor}) async =>
      PageResult(
        items: [
          Reconciliation.fromJson(reconciliationJson()),
          Reconciliation.fromJson(
            reconciliationJson(id: 'rec-2', status: 'CONFIRMED_SHORTAGE'),
          ),
        ],
        next: null,
      );

  @override
  Future<Reconciliation> reconciliation(String id) async =>
      Reconciliation.fromJson(
        reconciliationJson(
          id: id,
          status: id == 'rec-2' ? 'CONFIRMED_SHORTAGE' : 'UNDER_INVESTIGATION',
        ),
      );
}

/// V29: treasury reads from [api]; operations go through a phone outbox in memory and reach
/// [api] at once (the server answers).
List<Override> treasuryOverrides(FakeTreasuryApi api) => [
  treasuryApiProvider.overrideWithValue(api),
  outboxStoreProvider.overrideWithValue(MemoryOutboxStore()),
  outboxTransportProvider.overrideWithValue(api.send),
];
