import 'package:dio/dio.dart';
import 'package:finbardo/core/api/page.dart';
import 'package:finbardo/features/transactions/domain/account_node.dart';
import 'package:finbardo/features/transactions/domain/daily_groups.dart';
import 'package:finbardo/features/transactions/domain/transaction_filters.dart';
import 'package:finbardo/features/auth/domain/user.dart';
import 'package:finbardo/features/transactions/data/transactions_api.dart';
import 'package:finbardo/features/transactions/domain/transaction.dart';

const vp = User(
  id: 'u-vp',
  email: 'vp@test.org',
  fullName: 'Vera VP',
  role: Role.vpFinance,
);
const fm = User(
  id: 'u-fm',
  email: 'fm@test.org',
  fullName: 'Farid FM',
  role: Role.financeManager,
);

const office = {
  'id': 'acc-office',
  'name': 'LC | Overhead Costs: (Office)',
  'classification': 'OVERHEAD',
};
const igvRefund = {
  'id': 'acc-refund',
  'name': 'LC | Direct Revenue: iGV Refunds & Returns',
  'classification': 'CONTRA_REVENUE',
};
const igtaFee = {
  'id': 'acc-fee',
  'name': 'LC | Direct Revenue: iGTa Partner Fee',
  'classification': 'REVENUE',
};

/// A transaction as the API returns it.
Map<String, dynamic> txJson({
  String id = 't1',
  String type = 'EXPENSE',
  String amount = '50.000',
  String date = '2026-11-05',
  Map<String, dynamic> account = office,
  String status = 'DRAFT',
  String? paymentSource = 'BANK_1',
  String? description = 'Printer paper',
  String counterparty = 'Sami Supplier',
  String? member,
  bool hasProof = false,
  List<Map<String, dynamic>>? audit,
  List<Map<String, dynamic>> journal = const [],
}) => {
  'id': id,
  'type': type,
  'isRefund': account['classification'] == 'CONTRA_REVENUE',
  'amount': amount,
  'date': date,
  'account': account,
  'description': description,
  'paymentSource': paymentSource,
  'status': status,
  'responsibleUser': {
    'id': 'u-fm',
    'fullName': 'Farid FM',
    'role': 'FINANCE_MANAGER',
  },
  'hasProof': hasProof,
  if (type == 'INCOME') ...{
    'payer': {'id': 'p1', 'fullName': counterparty, 'type': 'OTHER'},
    'receivedBy': member == null
        ? null
        : {'id': 'm1', 'fullName': member, 'type': 'LC_MEMBER'},
  } else ...{
    'payee': {'id': 'p1', 'fullName': counterparty, 'type': 'OTHER'},
    'paidBy': member == null
        ? null
        : {'id': 'm1', 'fullName': member, 'type': 'LC_MEMBER'},
  },
  'createdAt': '2026-11-05T09:00:00.000Z',
  'updatedAt': '2026-11-05T09:00:00.000Z',
  'journalEntries': journal,
  'auditHistory':
      audit ??
      [
        {
          'action': 'transaction.created',
          'actor': {'id': 'u-fm', 'fullName': 'Farid FM'},
          'at': '2026-11-05T09:00:00.000Z',
          'before': null,
          'after': null,
        },
      ],
};

/// An audit row as the API returns it.
Map<String, dynamic> auditJson(
  String action, {
  String? from,
  String? to,
  String? reason,
  String at = '2026-11-05T09:00:00.000Z',
  String actor = 'Farid FM',
}) => {
  'action': action,
  'actor': {'id': 'u-x', 'fullName': actor},
  'at': at,
  'before': from == null ? null : {'status': from},
  'after': to == null && reason == null
      ? null
      : {'status': ?to, 'reason': ?reason},
};

Transaction tx({
  String type = 'EXPENSE',
  String status = 'DRAFT',
  Map<String, dynamic> account = office,
  String date = '2026-11-05',
  String id = 't1',
  String amount = '50.000',
}) => Transaction.fromJson(
  txJson(
    type: type,
    status: status,
    account: account,
    date: date,
    id: id,
    amount: amount,
  ),
);

/// Returns canned data; records writes.
class FakeTransactionsApi extends TransactionsApi {
  FakeTransactionsApi({
    this.byId = const {},
    this.listItems = const [],
    this.listTotals = const {},
    this.listPeriodTotals,
  }) : super(Dio());
  final Map<String, Transaction> byId;
  final List<Transaction> listItems;
  final Map<DateTime, DayTotals> listTotals;
  final DayTotals? listPeriodTotals;
  final writes = <Map<String, dynamic>>[];

  /// The last includeExchange the screen asked for.
  bool? lastIncludeExchange;
  DayTotals? listPendingTotals;

  @override
  Future<TransactionPage> list(
    TransactionFilters f, {
    required int page,
    bool includeExchange = false,
  }) async {
    lastIncludeExchange = includeExchange;
    return TransactionPage(
      PageResult(items: listItems, next: null),
      listTotals,
      listPeriodTotals,
      listPendingTotals,
    );
  }

  @override
  Future<List<AccountNode>> accounts(TxType? type) async => [
    AccountNode.fromJson(const {
      'id': 'g-dr',
      'name': 'LC | Direct Revenue',
      'classification': 'REVENUE',
      'isPostable': false,
      'children': [
        {
          'id': 'acc-fee',
          'name': 'LC | Direct Revenue: iGTa Partner Fee',
          'classification': 'REVENUE',
          'isPostable': true,
        },
        {
          'id': 'acc-refund',
          'name': 'LC | Direct Revenue: iGV Refunds & Returns (contra account)',
          'classification': 'CONTRA_REVENUE',
          'isPostable': true,
          'isRefund': true,
        },
      ],
    }),
  ];

  @override
  Future<List<PersonRef>> searchPeople(
    String q, {
    bool membersOnly = false,
  }) async => const [
    PersonRef(id: 'p1', fullName: 'AIESEC in Tunisia (National Committee)'),
    PersonRef(id: 'p2', fullName: 'Amira Ben Salah', isMember: true),
  ];

  @override
  Future<Transaction> get(String id) async => byId[id]!;

  @override
  Future<Transaction> create(Map<String, dynamic> body) async {
    writes.add(body);
    return tx();
  }

  @override
  Future<Transaction> update(String id, Map<String, dynamic> body) async {
    writes.add(body);
    return byId[id] ?? tx(id: id);
  }
}
