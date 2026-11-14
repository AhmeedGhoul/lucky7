import 'package:decimal/decimal.dart';

import '../../../core/money/money.dart';
import '../../transactions/domain/dates.dart';

/// The P&L period kinds of spec §9.1.
/// [term] = the AIESEC year, 1 February to 31 January ([PnlPeriod.year] is its start year).
enum PnlPeriodKind { month, semester, term, year, custom }

/// A configured semester (GET /semesters).
class Semester {
  const Semester({
    required this.id,
    required this.label,
    required this.start,
    required this.end,
  });
  factory Semester.fromJson(Map<String, dynamic> j) => Semester(
    id: j['id'] as String,
    label: j['label'] as String,
    start: DateTime.parse(j['startDate'] as String),
    end: DateTime.parse(j['endDate'] as String),
  );
  final String id;
  final String label;
  final DateTime start;
  final DateTime end;

  bool contains(DateTime day) => !day.isBefore(start) && !day.isAfter(end);
}

String _two(int n) => n.toString().padLeft(2, '0');
String _day(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)}';

/// What the P&L shows: a month (default), a semester, a year or a custom range. Immutable.
class PnlPeriod {
  const PnlPeriod._(
    this.kind, {
    this.month,
    this.year,
    this.semester,
    this.range,
  });

  /// The month containing [day].
  factory PnlPeriod.month(DateTime day) =>
      PnlPeriod._(PnlPeriodKind.month, month: DateTime(day.year, day.month));
  factory PnlPeriod.year(int year) =>
      PnlPeriod._(PnlPeriodKind.year, year: year);

  /// The term that starts on 1 February [startYear] ("2026.27").
  factory PnlPeriod.term(int startYear) =>
      PnlPeriod._(PnlPeriodKind.term, year: startYear);

  /// The term containing [day].
  factory PnlPeriod.termOf(DateTime day) =>
      PnlPeriod.term(day.month >= 2 ? day.year : day.year - 1);
  factory PnlPeriod.semester(Semester s) =>
      PnlPeriod._(PnlPeriodKind.semester, semester: s);
  factory PnlPeriod.custom(DayRange r) =>
      PnlPeriod._(PnlPeriodKind.custom, range: r);

  /// From a "YYYY-MM" string (dashboard links). Null when malformed.
  static PnlPeriod? tryMonth(String? ym) {
    final m = RegExp(r'^(\d{4})-(\d{2})$').firstMatch(ym ?? '');
    if (m == null) return null;
    final month = int.parse(m[2]!);
    if (month < 1 || month > 12) return null;
    return PnlPeriod.month(DateTime(int.parse(m[1]!), month));
  }

  final PnlPeriodKind kind;
  final DateTime? month;
  final int? year;
  final Semester? semester;
  final DayRange? range;

  /// "YYYY-MM" for a month period.
  String? get monthKey =>
      month == null ? null : '${month!.year}-${_two(month!.month)}';

  /// Query parameters of GET /reports/pnl.
  Map<String, String> toQuery() => switch (kind) {
    PnlPeriodKind.month => {'period': 'month', 'month': monthKey!},
    PnlPeriodKind.year => {'period': 'year', 'year': '$year'},
    PnlPeriodKind.term => {'period': 'term', 'year': '$year'},
    PnlPeriodKind.semester => {
      'period': 'semester',
      'semesterId': semester!.id,
    },
    PnlPeriodKind.custom => {
      'period': 'custom',
      'dateFrom': _day(range!.from),
      'dateTo': _day(range!.to),
    },
  };

  /// The previous / next month or year (no stepping for semester / custom).
  PnlPeriod? step(int delta) => switch (kind) {
    PnlPeriodKind.month => PnlPeriod.month(
      DateTime(month!.year, month!.month + delta),
    ),
    PnlPeriodKind.year => PnlPeriod.year(year! + delta),
    PnlPeriodKind.term => PnlPeriod.term(year! + delta),
    _ => null,
  };

  @override
  bool operator ==(Object other) =>
      other is PnlPeriod &&
      other.kind == kind &&
      other.month == month &&
      other.year == year &&
      other.semester?.id == semester?.id &&
      other.range == range;

  @override
  int get hashCode => Object.hash(kind, month, year, semester?.id, range);
}

class PnlRange {
  const PnlRange({required this.from, required this.to, required this.label});
  factory PnlRange.fromJson(Map<String, dynamic> j) => PnlRange(
    from: DateTime.parse(j['from'] as String),
    to: DateTime.parse(j['to'] as String),
    label: j['label'] as String,
  );
  final DateTime from;
  final DateTime to;
  final String label;
}

class PnlAccountRow {
  const PnlAccountRow({
    required this.id,
    required this.name,
    required this.amount,
  });
  factory PnlAccountRow.fromJson(Map<String, dynamic> j) => PnlAccountRow(
    id: j['id'] as String,
    name: j['name'] as String,
    amount: Money.parse(j['amount']),
  );
  final String id;
  final String name;
  final Decimal amount;
}

class PnlGroup {
  const PnlGroup({
    required this.id,
    required this.name,
    required this.total,
    required this.accounts,
  });
  factory PnlGroup.fromJson(Map<String, dynamic> j) => PnlGroup(
    id: j['id'] as String,
    name: j['name'] as String,
    total: Money.parse(j['total']),
    accounts: [
      for (final a in j['accounts'] as List<dynamic>)
        PnlAccountRow.fromJson(a as Map<String, dynamic>),
    ],
  );
  final String id;
  final String name;
  final Decimal total;
  final List<PnlAccountRow> accounts;
}

/// One P&L section. [key] is the API key ("revenue", "contraRevenue" or a cost classification).
class PnlSection {
  const PnlSection({
    required this.key,
    required this.total,
    required this.groups,
  });
  factory PnlSection.fromJson(String key, Map<String, dynamic> j) => PnlSection(
    key: key,
    total: Money.parse(j['total']),
    groups: [
      for (final g in j['groups'] as List<dynamic>)
        PnlGroup.fromJson(g as Map<String, dynamic>),
    ],
  );
  final String key;
  final Decimal total;
  final List<PnlGroup> groups;

  bool get isEmpty => groups.isEmpty;
}

enum PnlResult {
  surplus,
  deficit,
  breakEven;

  static PnlResult fromApi(String v) => switch (v) {
    'SURPLUS' => surplus,
    'DEFICIT' => deficit,
    _ => breakEven,
  };
}

/// The cost sections in the order the P&L shows them (matches backend COST_SECTIONS).
const costSectionKeys = [
  'DIRECT_COST',
  'EXPENSE',
  'OVERHEAD',
  'AFFILIATION_FEE',
  'LOSS',
];

/// GET /reports/pnl (spec §9.1). Every amount is computed by the backend from journal lines.
class PnlReport {
  const PnlReport({
    required this.range,
    required this.revenue,
    required this.contraRevenue,
    required this.netRevenue,
    required this.costs,
    required this.totalExpenses,
    required this.net,
    required this.result,
    this.cash,
  });
  factory PnlReport.fromJson(Map<String, dynamic> j) {
    final costs = j['costs'] as Map<String, dynamic>;
    return PnlReport(
      range: PnlRange.fromJson(j['range'] as Map<String, dynamic>),
      revenue: PnlSection.fromJson(
        'revenue',
        j['revenue'] as Map<String, dynamic>,
      ),
      contraRevenue: PnlSection.fromJson(
        'contraRevenue',
        j['contraRevenue'] as Map<String, dynamic>,
      ),
      netRevenue: Money.parse(j['netRevenue']),
      costs: [
        for (final k in costSectionKeys)
          if (costs[k] != null)
            PnlSection.fromJson(k, costs[k] as Map<String, dynamic>),
      ],
      totalExpenses: Money.parse(j['totalExpenses']),
      net: Money.parse(j['net']),
      result: PnlResult.fromApi(j['result'] as String),
      cash: j['cash'] == null
          ? null
          : PnlCash.fromJson(j['cash'] as Map<String, dynamic>),
    );
  }
  final PnlRange range;
  final PnlSection revenue;
  final PnlSection contraRevenue;
  final Decimal netRevenue;
  final List<PnlSection> costs;
  final Decimal totalExpenses;
  final Decimal net;
  final PnlResult result;

  /// Bank 1, Bank 2 and Petty Cash at the end of the period (beside the P&L, never in it).
  final PnlCash? cash;

  bool get isEmpty =>
      revenue.isEmpty && contraRevenue.isEmpty && costs.every((s) => s.isEmpty);
}

/// Money in each treasury place at the end of the P&L period.
class PnlCash {
  const PnlCash({
    required this.asOf,
    required this.bank1,
    required this.bank2,
    required this.pettyCash,
    required this.total,
  });
  factory PnlCash.fromJson(Map<String, dynamic> j) {
    final l = j['locations'] as Map<String, dynamic>;
    return PnlCash(
      asOf: DateTime.parse(j['asOf'] as String),
      bank1: Money.parse(l['BANK_1']),
      bank2: Money.parse(l['BANK_2']),
      pettyCash: Money.parse(l['PETTY_CASH']),
      total: Money.parse(j['total']),
    );
  }
  final DateTime asOf;
  final Decimal bank1;
  final Decimal bank2;
  final Decimal pettyCash;
  final Decimal total;
}

/// The API name of a P&L section (`revenue` → `REVENUE`), for the section drill-down.
String pnlSectionApi(String key) => switch (key) {
  'revenue' => 'REVENUE',
  'contraRevenue' => 'CONTRA_REVENUE',
  _ => key,
};

/// Drill-down ids: an account id, or "section-REVENUE" for a whole section.
const pnlSectionPrefix = 'section-';

/// Where a journal line came from, so the drill-down can open it.
enum PnlSource {
  transaction,
  movement,
  reconciliation,

  /// An exchange participant's payment (Operations tab).
  exchange,
  other;

  static PnlSource fromApi(String v) => switch (v) {
    'FINANCIAL_EVENT' => transaction,
    'PAYMENT_MOVEMENT' || 'OPENING_BALANCE' => movement,
    'RECONCILIATION' => reconciliation,
    'EXCHANGE_PAYMENT' => exchange,
    _ => other,
  };
}

/// One journal line behind a P&L account (drill-down).
class PnlEntry {
  const PnlEntry({
    required this.entryId,
    required this.date,
    required this.description,
    required this.source,
    required this.sourceId,
    required this.isReversal,
    required this.amount,
    this.participantId,
    this.accountName,
  });
  factory PnlEntry.fromJson(Map<String, dynamic> j) => PnlEntry(
    entryId: j['entryId'] as String,
    date: DateTime.parse(j['date'] as String),
    description: j['description'] as String? ?? '',
    source: PnlSource.fromApi(j['sourceType'] as String),
    sourceId: j['sourceId'] as String,
    isReversal: j['isReversal'] as bool? ?? false,
    amount: Money.parse(j['amount']),
    participantId: j['participantId'] as String?,
    accountName: (j['account'] as Map<String, dynamic>?)?['name'] as String?,
  );

  /// The line's account, in a whole-section drill-down (null for one account).
  final String? accountName;
  final String entryId;
  final DateTime date;
  final String description;
  final PnlSource source;
  final String sourceId;
  final bool isReversal;

  /// For an exchange payment: the participant to open (VP §10).
  final String? participantId;

  /// In the account's natural sign (a reversal is negative).
  final Decimal amount;
}
