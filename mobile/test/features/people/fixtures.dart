import 'package:dio/dio.dart';
import 'package:finbardo/core/api/page.dart';
import 'package:finbardo/features/people/data/people_api.dart';
import 'package:finbardo/features/people/domain/person.dart';

/// Hamza Gharbi (demo): an LC member who holds LC money, has an advance, and is owed money.
const hamzaJson = {
  'id': 'p-hamza',
  'type': 'LC_MEMBER',
  'fullName': 'Hamza Gharbi',
  'email': 'hamza.gharbi@aiesec.net',
  'phone': '+216 22 123 456',
  'isActive': true,
  'openBalances': {
    'memberHeldFunds': '350.000',
    'advancesOutstanding': '120.000',
    'owedByLc': '85.500',
  },
};

/// Dar Zitouna Guesthouse (demo): a supplier, nothing open.
const darZitounaJson = {
  'id': 'p-dar',
  'type': 'OTHER',
  'fullName': 'Dar Zitouna Guesthouse',
  'email': null,
  'phone': '+216 71 000 111',
  'isActive': true,
  'openBalances': {
    'memberHeldFunds': '0.000',
    'advancesOutstanding': '0.000',
    'owedByLc': '0.000',
  },
};

const aminaJson = {
  'id': 'p-amina',
  'type': 'LC_MEMBER',
  'fullName': 'Amina Trabelsi',
  'email': null,
  'phone': null,
  'isActive': true,
  'openBalances': {
    'memberHeldFunds': '0.000',
    'advancesOutstanding': '0.000',
    'owedByLc': '0.000',
  },
};

Map<String, dynamic> historyRow(
  String id, {
  String sourceType = 'FINANCIAL_EVENT',
  String kind = 'PAID_TO_LC',
  String? category = 'LC | Overhead Costs: (Office)',
  String amount = '100.000',
  String settlement = 'SETTLED',
  String date = '2026-10-01',
}) => {
  'date': date,
  'entryId': 'e-$id',
  'sourceType': sourceType,
  'sourceId': id,
  'isReversal': false,
  'description': 'Expense: LC | Overhead Costs: (Office)',
  'kind': kind,
  'role': 'MEMBER',
  'category': category,
  'amount': amount,
  'effect': const {},
  'hasProof': false,
  'settlement': settlement,
};

Map<String, dynamic> statementJson({
  String held = '0.000',
  String advance = '0.000',
  String personal = '0.000',
  String loans = '0.000',
  List<Map<String, dynamic>> history = const [],
}) => {
  'person': {'id': 'x', 'type': 'LC_MEMBER', 'fullName': 'x', 'isActive': true},
  'paidToLc': {
    'total': '600.000',
    'payments': '600.000',
    'loansGiven': '0.000',
  },
  'receivedFromLc': {'total': '240.000'},
  'paidPersonally': '85.500',
  'memberHeldFunds': held,
  'advancesOutstanding': advance,
  'owedToLc': {
    'total': 'IGNORED',
    'memberHeldFunds': held,
    'advancesOutstanding': advance,
  },
  'owedByLc': {
    'total': 'IGNORED',
    'personalExpenses': personal,
    'loans': loans,
  },
  'history': history,
};

/// Hamza: owes the LC (held + advance) AND is owed by the LC, at the same time.
Map<String, dynamic> hamzaStatement() => statementJson(
  held: '350.000',
  advance: '120.000',
  personal: '85.500',
  history: [
    historyRow(
      'tx-collect',
      kind: 'COLLECTED_FOR_LC',
      category: 'LC | Direct Revenue: iGTa Partner Fee',
      amount: '350.000',
      settlement: 'UNSETTLED',
    ),
    historyRow(
      'tx-paper',
      kind: 'PAID_PERSONALLY',
      amount: '85.500',
      settlement: 'UNSETTLED',
      date: '2026-10-03',
    ),
    historyRow(
      'mv-adv',
      sourceType: 'PAYMENT_MOVEMENT',
      kind: 'ADVANCE_RECEIVED',
      category: null,
      amount: '120.000',
      settlement: 'UNSETTLED',
      date: '2026-10-05',
    ),
    historyRow(
      'tx-fee',
      category: 'LC | Direct Revenue: iGV Participant Fee',
      amount: '600.000',
      date: '2026-10-07',
    ),
  ],
);

class FakePeopleApi extends PeopleApi {
  FakePeopleApi({
    List<Map<String, dynamic>>? people,
    Map<String, Map<String, dynamic>>? statements,
  }) : people = people ?? [hamzaJson, darZitounaJson, aminaJson],
       statements =
           statements ??
           {
             'p-hamza': hamzaStatement(),
             'p-dar': statementJson(
               history: [historyRow('tx-dar', kind: 'PAID_BY_LC')],
             ),
             'p-amina': statementJson(),
           },
       super(Dio());

  final List<Map<String, dynamic>> people;
  final Map<String, Map<String, dynamic>> statements;
  final listCalls = <(PersonType, String)>[];
  final created = <Map<String, dynamic>>[];

  @override
  Future<PageResult<Person>> list({
    required PersonType type,
    String q = '',
    Object? page,
  }) async {
    listCalls.add((type, q));
    final rows =
        people
            .map(Person.fromJson)
            .where((p) => p.type == type)
            .where((p) => p.fullName.toLowerCase().contains(q.toLowerCase()))
            .toList()
          ..sort((a, b) => a.fullName.compareTo(b.fullName));
    return PageResult(items: rows, next: null);
  }

  @override
  Future<Person> get(String id) async =>
      Person.fromJson(people.firstWhere((p) => p['id'] == id));

  @override
  Future<PersonStatement> statement(String id) async =>
      PersonStatement.fromJson(statements[id] ?? statementJson());

  @override
  Future<Person> create(PersonInput input) async {
    final j = {'id': 'p-new', ...input.toJson(), 'isActive': true};
    created.add(j);
    people.add(j);
    return Person.fromJson(j);
  }

  @override
  Future<Person> update(String id, PersonInput input) async {
    final j = {'id': id, ...input.toJson(), 'isActive': true};
    return Person.fromJson(j);
  }
}
