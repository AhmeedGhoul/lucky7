import 'package:decimal/decimal.dart';
import 'package:dio/dio.dart';
import 'package:finbardo/core/api/page.dart';
import 'package:finbardo/features/dashboard/domain/dashboard.dart';
import 'package:finbardo/features/reports/data/reports_api.dart';
import 'package:finbardo/features/reports/domain/pnl.dart';

Map<String, dynamic> _section(
  List<Map<String, dynamic>> groups,
  String total,
) => {'total': total, 'groups': groups};

Map<String, dynamic> _group(
  String id,
  String name,
  String total,
  List<(String, String, String)> accounts,
) => {
  'id': id,
  'name': name,
  'total': total,
  'accounts': [
    for (final (aid, aname, amount) in accounts)
      {'id': aid, 'name': aname, 'amount': amount},
  ],
};

/// Like the demo semester: net revenue 6305.000, expenses 2824.750, surplus 3480.250.
Map<String, dynamic> pnlJson({
  String label = 'November 2026',
  bool deficit = false,
  bool empty = false,
}) {
  if (empty) {
    final none = _section([], '0.000');
    return {
      'range': {'from': '2026-11-01', 'to': '2026-11-30', 'label': label},
      'revenue': none,
      'contraRevenue': none,
      'netRevenue': '0.000',
      'costs': {
        for (final (k, l) in _costLabels) k: {'label': l, ...none},
      },
      'totalExpenses': '0.000',
      'net': '0.000',
      'result': 'BREAK_EVEN',
    };
  }
  final expenses = deficit ? '7000.000' : '2824.750';
  return {
    'range': {'from': '2026-11-01', 'to': '2026-11-30', 'label': label},
    'cash': {
      'asOf': '2026-11-30',
      'locations': {
        'BANK_1': '12500.000',
        'BANK_2': '830.250',
        'PETTY_CASH': '45.500',
      },
      'total': '13375.750',
    },
    'revenue': _section([
      _group('g-direct', 'LC | Direct Revenue', '6505.000', [
        ('a-igv', 'LC | Direct Revenue: iGV Partner Fee', '4505.000'),
        ('a-igta', 'LC | Direct Revenue: iGTa Partner Fee', '2000.000'),
      ]),
    ], '6505.000'),
    'contraRevenue': _section([
      _group('g-direct', 'LC | Direct Revenue', '200.000', [
        (
          'a-igv-ref',
          'LC | Direct Revenue: iGV Refunds & Returns (contra account)',
          '200.000',
        ),
      ]),
    ], '200.000'),
    'netRevenue': '6305.000',
    'costs': {
      'DIRECT_COST': {'label': 'Direct costs', ..._section([], '0.000')},
      'EXPENSE': {
        'label': 'Expenses',
        ..._section([
          _group('a-bank', 'LC | Bank Fees', '24.750', [
            ('a-bank', 'LC | Bank Fees', '24.750'),
          ]),
        ], '24.750'),
      },
      'OVERHEAD': {
        'label': 'Overhead',
        ..._section([
          _group(
            'g-ovh',
            'LC | Overhead Costs',
            deficit ? '6975.250' : '2800.000',
            [
              (
                'a-office',
                'LC | Overhead Costs: (Office)',
                deficit ? '6975.250' : '2800.000',
              ),
            ],
          ),
        ], deficit ? '6975.250' : '2800.000'),
      },
      'AFFILIATION_FEE': {
        'label': 'Affiliation fees',
        ..._section([], '0.000'),
      },
      'LOSS': {'label': 'Losses', ..._section([], '0.000')},
    },
    'totalExpenses': expenses,
    'net': deficit ? '-695.000' : '3480.250',
    'result': deficit ? 'DEFICIT' : 'SURPLUS',
  };
}

const _costLabels = [
  ('DIRECT_COST', 'Direct costs'),
  ('EXPENSE', 'Expenses'),
  ('OVERHEAD', 'Overhead'),
  ('AFFILIATION_FEE', 'Affiliation fees'),
  ('LOSS', 'Losses'),
];

List<Map<String, dynamic>> entriesJson() => [
  {
    'date': '2026-11-03',
    'entryId': 'e-tx',
    'description': 'Expense: LC | Overhead Costs: (Office) — printer paper',
    'sourceType': 'FINANCIAL_EVENT',
    'sourceId': 'tx-1',
    'isReversal': false,
    'account': {'id': 'a-office', 'name': 'LC | Overhead Costs: (Office)'},
    'debit': '2800.000',
    'credit': '0.000',
    'amount': '2800.000',
  },
  {
    'date': '2026-11-04',
    'entryId': 'e-mv',
    'description': 'Opening balance adjustment',
    'sourceType': 'PAYMENT_MOVEMENT',
    'sourceId': 'mv-1',
    'isReversal': true,
    'debit': '0.000',
    'credit': '10.000',
    'amount': '-10.000',
  },
  {
    'date': '2026-11-05',
    'entryId': 'e-rec',
    'description': 'Confirmed cash shortage',
    'sourceType': 'RECONCILIATION',
    'sourceId': 'rec-1',
    'isReversal': false,
    'debit': '10.000',
    'credit': '0.000',
    'amount': '10.000',
  },
  {
    'date': '2026-11-05',
    'entryId': 'e-ex',
    'description': 'Exchange payment: Test Participant One (IGTA)',
    'sourceType': 'EXCHANGE_PAYMENT',
    'sourceId': 'pay-1',
    'participantId': 'x-1',
    'isReversal': false,
    'debit': '0.000',
    'credit': '250.000',
    'amount': '250.000',
  },
];

Map<String, dynamic> dashboardJson({
  int held = 2,
  int owed = 1,
  int advances = 1,
  int recs = 1,
  int drafts = 2,
  int pending = 1,
  String net = '3480.250',
  bool exchange = true,
}) => {
  'treasury': {
    'locations': {
      'BANK_1': '1250.500',
      'BANK_2': '3400.000',
      'PETTY_CASH': '500.000',
    },
    'total': '5150.500',
  },
  // Large on purpose: they must never reach the treasury total.
  'members': {
    'memberHeldFunds': '777.000',
    'owedToMembers': '120.000',
    'memberAdvances': '300.000',
  },
  'thisMonth': {
    'month': '2026-11',
    'range': {
      'from': '2026-11-01',
      'to': '2026-11-30',
      'label': 'November 2026',
    },
    'income': '6305.000',
    'expenses': '2824.750',
    'net': net,
    'result': net.startsWith('-') ? 'DEFICIT' : 'SURPLUS',
  },
  'trend': [
    for (final (m, l, n) in [
      ('2026-06', 'June 2026', '0.000'),
      ('2026-07', 'July 2026', '-120.000'),
      ('2026-08', 'August 2026', '50.000'),
      ('2026-09', 'September 2026', '900.500'),
      ('2026-10', 'October 2026', '-40.000'),
      ('2026-11', 'November 2026', net),
    ])
      {'month': m, 'label': l, 'net': n, 'result': 'SURPLUS'},
  ],
  'attention': {
    'memberHeldFunds': {
      'count': held,
      'total': held == 0 ? '0.000' : '777.000',
    },
    'owedToMembers': {'count': owed, 'total': owed == 0 ? '0.000' : '120.000'},
    'memberAdvances': {
      'count': advances,
      'total': advances == 0 ? '0.000' : '300.000',
    },
    'reconciliationsUnderInvestigation': recs,
    'staleDrafts': drafts,
    'stalePending': pending,
    'staleDays': 7,
    'staleUntil': '2026-10-28',
  },
  if (exchange)
    'exchange': {
      'outstanding': '1820.000',
      'unpaidCount': 6,
      'needsReviewCount': 2,
    },
};

const demoSemesters = [
  {
    'id': 's-fall',
    'label': 'Fall 2026',
    'startDate': '2026-09-01',
    'endDate': '2027-01-31',
    'createdAt': '2026-08-01T00:00:00.000Z',
  },
];

/// Answers from memory and records the periods asked for.
class FakeReportsApi extends ReportsApi {
  FakeReportsApi({Map<String, dynamic>? pnl, Map<String, dynamic>? dashboard})
    : _pnl = pnl ?? pnlJson(),
      _dashboard = dashboard ?? dashboardJson(),
      super(Dio());

  final Map<String, dynamic> _pnl;
  final Map<String, dynamic> _dashboard;
  final pnlCalls = <PnlPeriod>[];
  final entryCalls = <(String, PnlPeriod)>[];

  @override
  Future<PnlReport> pnl(PnlPeriod period) async {
    pnlCalls.add(period);
    return PnlReport.fromJson(_pnl);
  }

  @override
  Future<PageResult<PnlEntry>> entries(
    String accountId,
    PnlPeriod period, {
    Object? cursor,
  }) async {
    entryCalls.add((accountId, period));
    return PageResult(
      items: entriesJson().map(PnlEntry.fromJson).toList(),
      next: null,
    );
  }

  final totalCalls = <(String, PnlPeriod)>[];

  @override
  Future<Decimal> accountTotal(String accountId, PnlPeriod period) async {
    totalCalls.add((accountId, period));
    return Decimal.parse('3050.500');
  }

  @override
  Future<List<Semester>> semesters() async =>
      demoSemesters.map(Semester.fromJson).toList();

  @override
  Future<Dashboard> dashboard() async => Dashboard.fromJson(_dashboard);
}
