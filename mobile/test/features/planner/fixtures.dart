import 'package:decimal/decimal.dart';
import 'package:dio/dio.dart';
import 'package:finbardo/core/offline/outbox.dart';
import 'package:finbardo/core/offline/outbox_controller.dart';
import 'package:finbardo/features/national_committee/data/nc_api.dart';
import 'package:finbardo/features/notifications/notifications.dart';
import 'package:finbardo/features/statistics/statistics_screen.dart';
import 'package:finbardo/features/todos/data/todos_api.dart';
import 'package:finbardo/features/treasury/domain/treasury.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

/// Demo data only (never real participants or members).
Map<String, dynamic> ncMonthJson(
  String month, {
  String status = 'UNPAID',
  String total = '1447.180',
  String paid = '0.000',
  bool overdue = false,
  bool calculated = true,
  List<String> paymentDates = const [],
}) => {
  'month': month,
  'calculated': calculated,
  'total': total,
  'paid': paid,
  'outstanding': (Decimal.parse(total) - Decimal.parse(paid)).toStringAsFixed(
    3,
  ),
  'status': status,
  'dueDate': '2026-11-30',
  'overdue': overdue,
  'changedSinceCalculation': false,
  'paymentDates': paymentDates,
  'liveTotal': total,
  'unpriced': 0,
};

Map<String, dynamic> ncDetailJson(String month, {bool waiting = false}) => {
  ...ncMonthJson(month, status: 'PARTIAL', paid: '900.000'),
  'changedSinceCalculation': true,
  'unpriced': 2,
  'id': 'nc-1',
  'calculatedBy': {'id': 'u-vp', 'fullName': 'Vera VP'},
  'lines': [
    {
      'component': 'FIXED',
      'duration': null,
      'count': 1,
      'rate': '798.180',
      'amount': '798.180',
    },
    {
      'component': 'OGV',
      'duration': null,
      'count': 2,
      'rate': '67.000',
      'amount': '134.000',
    },
    {
      'component': 'OGTE',
      'duration': 'MID',
      'count': 2,
      'rate': '90.000',
      'amount': '180.000',
    },
    {
      'component': 'IGV',
      'duration': null,
      'count': 3,
      'rate': '50.000',
      'amount': '150.000',
    },
  ],
  'liveLines': const [],
  'payments': [
    {
      'id': 'ncp-1',
      'amount': '900.000',
      'date': '2026-11-05',
      'location': 'BANK_1',
      'description': 'Virement to the National Committee for October',
      'createdBy': {'id': 'u-vp', 'fullName': 'Vera VP'},
      'reversedAt': null,
      'reversalReason': null,
    },
    {
      'id': 'ncp-2',
      'amount': '100.000',
      'date': '2026-11-02',
      'location': 'PETTY_CASH',
      'description': null,
      'createdBy': {'id': 'u-fm', 'fullName': 'Farid FM'},
      'reversedAt': '2026-11-03T10:00:00Z',
      'reversalReason': 'Wrong month',
    },
  ],
  'pendingApprovals': waiting
      ? [
          {
            'id': 'ap-nc',
            'kind': 'NC_PAYMENT',
            'status': 'PENDING',
            'summary': 'National Committee payment 200.000 TND for 2026-10',
            'amount': '200.000',
            'requestedBy': {'id': 'u-fm', 'fullName': 'Farid FM'},
            'createdAt': '2026-11-06T09:00:00Z',
          },
        ]
      : const [],
};

class FakeNcApi extends NcApi {
  FakeNcApi({this.waiting = false}) : super(Dio());
  final bool waiting;
  final paid = <(String, Decimal, Location)>[];
  final calculated = <String>[];
  final reversed = <(String, String)>[];

  @override
  Future<NcYear> year(int year) async => NcYear.fromJson({
    'year': year,
    'months': [
      ncMonthJson('2026-11', status: 'NOT_CALCULATED', calculated: false),
      ncMonthJson(
        '2026-10',
        status: 'PARTIAL',
        paid: '900.000',
        paymentDates: ['2026-11-05'],
      ),
      ncMonthJson('2026-09', status: 'UNPAID', overdue: true),
      ncMonthJson(
        '2026-08',
        status: 'PAID',
        paid: '1447.180',
        paymentDates: ['2026-09-10', '2026-09-28'],
      ),
    ],
    'totals': {
      'total': '5788.720',
      'paid': '2347.180',
      'outstanding': '3441.540',
    },
  });

  @override
  Future<NcMonthDetail> month(String month) async =>
      NcMonthDetail.fromJson(ncDetailJson(month, waiting: waiting));

  @override
  Future<NcMonthDetail> calculate(String month) async {
    calculated.add(month);
    return this.month(month);
  }

  @override
  Future<NcMonthDetail> setDueDate(String month, DateTime dueDate) =>
      this.month(month);

  @override
  Future<NcMonthDetail> pay(
    String month, {
    required Decimal amount,
    required DateTime date,
    required Location location,
    String description = '',
  }) async {
    paid.add((month, amount, location));
    return this.month(month);
  }

  @override
  Future<bool> reverse(String paymentId, String reason) async {
    reversed.add((paymentId, reason));
    return true;
  }
}

Map<String, dynamic> todoJson(
  String id,
  String title, {
  String? due,
  String status = 'TODO',
  String priority = 'MEDIUM',
  bool overdue = false,
  bool dueToday = false,
  String? amount,
}) => {
  'id': id,
  'title': title,
  'description': null,
  'dueDate': due,
  'priority': priority,
  'status': status,
  'responsibleUser': {'id': 'u-vp', 'fullName': 'Vera VP'},
  'expectedAmount': amount,
  'suggestedAccount': null,
  'person': amount == null
      ? null
      : {'id': 'p-1', 'fullName': 'Sami Example With A Long Family Name'},
  'overdue': overdue,
  'dueToday': dueToday,
};

class FakeTodosApi extends TodosApi {
  FakeTodosApi({this.empty = false}) : super(Dio());
  final bool empty;

  /// V29: what reached the "server" through the outbox (bodies as sent).
  final created = <Map<String, dynamic>>[];
  final statuses = <(String, TodoStatus)>[];
  final deleted = <String>[];

  /// The outbox's sender for To-Dos: records what was sent, answers like the API.
  Future<Map<String, dynamic>?> send(OutboxEntry e) async {
    final items = await list();
    if (e.method == 'POST' && e.path == '/todos') {
      created.add(e.body!);
      return {...items.first.toJson(), 'id': 'new-${created.length}'};
    }
    final id = e.path.split('/').last;
    if (e.method == 'PATCH') {
      final status = e.body?['status'];
      if (status != null) statuses.add((id, TodoStatus.fromApi(status)));
      return items.firstWhere((t) => t.id == id).toJson();
    }
    if (e.method == 'DELETE') deleted.add(id);
    return null;
  }

  @override
  Future<List<TodoItem>> list({bool mine = false}) async => empty
      ? const []
      : [
          for (final j in [
            todoJson(
              't-1',
              'Collect the remaining 250 TND from the iGTa participant',
              due: '2026-11-01',
              overdue: true,
              priority: 'HIGH',
              amount: '250.000',
            ),
            todoJson(
              't-2',
              'Buy printer paper',
              due: '2026-11-05',
              dueToday: true,
            ),
            todoJson(
              't-3',
              'Book the room for the general assembly',
              due: '2026-11-20',
            ),
            todoJson('t-4', 'Ask the bank for the statement'),
            todoJson('t-5', 'Pay the office internet', status: 'DONE'),
          ])
            TodoItem.fromJson(j),
        ];

  @override
  Future<TodoItem> create(TodoInput input) async {
    created.add(input.toCreate());
    return (await list()).first;
  }

  @override
  Future<TodoItem> update(String id, Map<String, dynamic> body) async =>
      (await list()).firstWhere((t) => t.id == id);

  @override
  Future<TodoItem> setStatus(String id, TodoStatus status) async {
    statuses.add((id, status));
    return (await list()).first;
  }

  @override
  Future<void> delete(String id) async {}
}

class FakeNotificationsApi extends NotificationsApi {
  FakeNotificationsApi({this.empty = false}) : super(Dio());
  final bool empty;

  @override
  Future<NotificationList> list() async => empty
      ? const NotificationList([], 0)
      : NotificationList([
          AppNotification.fromJson(const {
            'id': 'nc-overdue-2026-09',
            'kind': 'NC_OVERDUE',
            'severity': 'alert',
            'title': 'National Committee: September 2026 is late',
            'body': '1447.180 TND still to pay. It was due by 2026-10-31.',
            'target': {'screen': 'nationalCommittee', 'month': '2026-09'},
          }),
          AppNotification.fromJson(const {
            'id': 'todo-today-t-2',
            'kind': 'TODO_TODAY',
            'severity': 'warning',
            'title': 'To-Do today: Buy printer paper',
            'body': 'Due today.',
            'target': {'screen': 'todo', 'id': 't-2'},
          }),
          AppNotification.fromJson(const {
            'id': 'members-held',
            'kind': 'MEMBER_HELD_FUNDS',
            'severity': 'info',
            'title': '2 members still hold LC money',
            'body': '350.000 TND to hand over to the treasury.',
            'target': {'screen': 'people'},
          }),
        ], 2);
}

Map<String, dynamic> statisticsJson() => {
  'range': {'from': '2026-06-01', 'to': '2026-11-13', 'months': 6},
  'monthly': [
    for (final (m, i, e) in [
      ('2026-06', '1200.000', '800.000'),
      ('2026-07', '0.000', '0.000'),
      ('2026-08', '3450.500', '2100.250'),
      ('2026-09', '980.000', '1450.000'),
      ('2026-10', '12480.250', '9875.125'),
      ('2026-11', '640.000', '210.000'),
    ])
      {
        'month': m,
        'label': m,
        'income': i,
        'expenses': e,
        'net': (Decimal.parse(i) - Decimal.parse(e)).toStringAsFixed(3),
        'apds': 4,
        'realizations': 11,
      },
  ],
  'averages': {'income': '3125.125', 'expenses': '2405.896', 'net': '719.229'},
  'best': '2026-10',
  'worst': '2026-09',
  'totals': {'income': '18750.750', 'expenses': '14435.375', 'net': '4315.375'},
  'topIncome': [
    {
      'name': 'LC | Direct Revenue: iGTa Partner Fee',
      'amount': '9250.000',
      'share': '49.3',
    },
  ],
  'topExpenses': [
    {
      'name': 'LC | Entity Affiliation Fee Costs: Fixed Payment',
      'amount': '4789.080',
      'share': '33.2',
    },
    {
      'name': 'LC | Overhead Costs: (National Conf. Travelling)',
      'amount': '3100.000',
      'share': '21.5',
    },
  ],
  'exchange': [
    {
      'category': 'IGTA',
      'participants': 37,
      'expected': '10360.000',
      'collected': '9250.000',
      'outstanding': '1110.000',
      'collectionRate': '89.3',
    },
    {
      'category': 'IGV',
      'participants': 3,
      'expected': '0.000',
      'collected': '0.000',
      'outstanding': '0.000',
      'collectionRate': null,
    },
  ],
  'nationalCommittee': {
    'year': 2026,
    'total': '15000.000',
    'paid': '11558.460',
    'outstanding': '3441.540',
  },
};

class FakeStatisticsApi extends StatisticsApi {
  FakeStatisticsApi() : super(Dio());
  final asked = <int>[];

  @override
  Future<Statistics> get(int months) async {
    asked.add(months);
    return Statistics.fromJson(statisticsJson());
  }
}

/// The planner fakes, for every test that shows Home or the new screens.
List<Override> plannerOverrides({
  FakeNcApi? nc,
  FakeTodosApi? todos,
  FakeNotificationsApi? notifications,
  OutboxStore? outbox,
}) => [
  ncApiProvider.overrideWithValue(nc ?? FakeNcApi()),
  ...todoOverrides(todos ?? FakeTodosApi(), store: outbox),
  notificationsApiProvider.overrideWithValue(
    notifications ?? FakeNotificationsApi(),
  ),
  statisticsApiProvider.overrideWithValue(FakeStatisticsApi()),
];

/// V29: To-Do reads from [api]; changes go through a phone outbox kept in memory and sent to
/// [api] at once (the server answers).
List<Override> todoOverrides(FakeTodosApi api, {OutboxStore? store}) => [
  todosApiProvider.overrideWithValue(api),
  outboxStoreProvider.overrideWithValue(store ?? MemoryOutboxStore()),
  outboxTransportProvider.overrideWithValue(api.send),
];
