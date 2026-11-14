import 'package:decimal/decimal.dart';

import '../../../core/money/money.dart';

/// Semester budget (spec §10, V25): planned amounts per account and month, compared with the
/// P&L. A budget never posts. All money is exact (`Decimal`).

/// A semester and whether it has a budget (GET /budgets).
class BudgetSemester {
  const BudgetSemester({
    required this.semesterId,
    required this.label,
    required this.startDate,
    required this.endDate,
    required this.term,
    required this.current,
    required this.hasBudget,
    this.number = 1,
  });
  factory BudgetSemester.fromJson(Map<String, dynamic> j) => BudgetSemester(
    semesterId: j['semesterId'] as String,
    label: j['label'] as String,
    startDate: DateTime.parse(j['startDate'] as String),
    endDate: DateTime.parse(j['endDate'] as String),
    term: j['term'] as String,
    current: j['current'] as bool? ?? false,
    hasBudget: j['hasBudget'] as bool? ?? false,
    number: j['semesterNumber'] as int? ?? 1,
  );
  final String semesterId;
  final String label;
  final DateTime startDate;
  final DateTime endDate;

  /// "2026.27": 1 February to 31 January.
  final String term;
  final bool current;
  final bool hasBudget;

  /// Semester 1 (from February) or 2 (from August/September).
  final int number;

  /// The year the term starts (2026 for "2026.27").
  int get termStart => int.parse(term.substring(0, 4));
}

/// Planned for the semester, planned so far (past months + this month up to today), actual.
class BudgetFigures {
  const BudgetFigures({
    required this.planned,
    required this.plannedToDate,
    required this.actual,
  });
  factory BudgetFigures.fromJson(Map<String, dynamic> j) => BudgetFigures(
    planned: Money.parse(j['planned']),
    plannedToDate: Money.parse(j['plannedToDate']),
    actual: Money.parse(j['actual']),
  );
  final Decimal planned;
  final Decimal plannedToDate;
  final Decimal actual;
}

enum BudgetStatus {
  noPlan('NO_PLAN'),
  onTrack('ON_TRACK'),
  ahead('AHEAD'),
  reached('REACHED'),
  behind('BEHIND'),
  near('NEAR'),
  fast('FAST'),
  over('OVER'),
  unplanned('UNPLANNED');

  const BudgetStatus(this.apiValue);
  final String apiValue;
  static BudgetStatus fromApi(String v) =>
      values.firstWhere((s) => s.apiValue == v, orElse: () => onTrack);

  /// Needs attention (red or orange in the app).
  bool get isBad => this == behind || this == near || this == fast;
  bool get isAlert => this == over || this == unplanned;
  bool get isGood => this == ahead || this == reached;
}

class BudgetMonth {
  const BudgetMonth({
    required this.month,
    required this.planned,
    required this.actual,
  });
  factory BudgetMonth.fromJson(Map<String, dynamic> j) => BudgetMonth(
    month: j['month'] as String,
    planned: Money.parse(j['planned']),
    actual: Money.parse(j['actual']),
  );

  /// "YYYY-MM".
  final String month;
  final Decimal planned;
  final Decimal actual;
}

class BudgetAccount {
  const BudgetAccount({
    required this.id,
    required this.name,
    required this.classification,
    required this.figures,
    required this.variance,
    required this.execution,
    required this.status,
    required this.monthly,
  });
  factory BudgetAccount.fromJson(Map<String, dynamic> j) => BudgetAccount(
    id: j['id'] as String,
    name: j['name'] as String,
    classification: j['classification'] as String,
    figures: BudgetFigures.fromJson(j),
    variance: Money.parse(j['variance']),
    execution: j['execution'] as String?,
    status: BudgetStatus.fromApi(j['status'] as String),
    monthly: [
      for (final m in j['monthly'] as List<dynamic>)
        BudgetMonth.fromJson(m as Map<String, dynamic>),
    ],
  );
  final String id;
  final String name;

  /// REVENUE, CONTRA_REVENUE, DIRECT_COST, EXPENSE, OVERHEAD, AFFILIATION_FEE, LOSS.
  final String classification;
  final BudgetFigures figures;

  /// Revenue: actual − planned so far. Costs: planned so far − actual. Positive = good.
  final Decimal variance;

  /// Actual / planned × 100, "33.3"; null without a plan.
  final String? execution;
  final BudgetStatus status;
  final List<BudgetMonth> monthly;

  bool get isRevenue => classification == 'REVENUE';
  bool get isCost => !isRevenue && classification != 'CONTRA_REVENUE';
}

enum AdviceTone { alert, warning, good }

class BudgetAdvice {
  const BudgetAdvice({
    required this.id,
    required this.kind,
    required this.tone,
    required this.title,
    required this.body,
    this.accountId,
  });
  factory BudgetAdvice.fromJson(Map<String, dynamic> j) => BudgetAdvice(
    id: j['id'] as String,
    kind: j['kind'] as String,
    tone: AdviceTone.values.byName(j['tone'] as String),
    title: j['title'] as String,
    body: j['body'] as String,
    accountId: j['accountId'] as String?,
  );
  final String id;
  final String kind;
  final AdviceTone tone;
  final String title;
  final String body;
  final String? accountId;
}

class BudgetMonthTotals {
  const BudgetMonthTotals({
    required this.month,
    required this.plannedRevenue,
    required this.actualRevenue,
    required this.plannedCosts,
    required this.actualCosts,
  });
  factory BudgetMonthTotals.fromJson(Map<String, dynamic> j) =>
      BudgetMonthTotals(
        month: j['month'] as String,
        plannedRevenue: Money.parse(j['plannedRevenue']),
        actualRevenue: Money.parse(j['actualRevenue']),
        plannedCosts: Money.parse(j['plannedCosts']),
        actualCosts: Money.parse(j['actualCosts']),
      );
  final String month;
  final Decimal plannedRevenue;
  final Decimal actualRevenue;
  final Decimal plannedCosts;
  final Decimal actualCosts;
}

/// GET /budgets/:semesterId: the budget against the P&L, with advice.
class BudgetReport {
  const BudgetReport({
    required this.semesterId,
    required this.semesterLabel,
    required this.term,
    required this.months,
    required this.elapsedPercent,
    required this.revenue,
    required this.costs,
    required this.net,
    required this.accounts,
    required this.monthly,
    required this.advice,
    this.sourceFileName,
    this.semesterNumber = 1,
    this.startDate,
    this.endDate,
    this.semesterMonths = const [],
    this.month,
  });
  factory BudgetReport.fromJson(Map<String, dynamic> j) {
    final s = j['semester'] as Map<String, dynamic>;
    final t = j['totals'] as Map<String, dynamic>;
    return BudgetReport(
      semesterId: s['id'] as String,
      semesterLabel: s['label'] as String,
      term: j['term'] as String,
      months: [for (final m in j['months'] as List<dynamic>) m as String],
      elapsedPercent: int.tryParse('${j['elapsedPercent']}') ?? 0,
      revenue: BudgetFigures.fromJson(t['revenue'] as Map<String, dynamic>),
      costs: BudgetFigures.fromJson(t['costs'] as Map<String, dynamic>),
      net: BudgetFigures.fromJson(t['net'] as Map<String, dynamic>),
      accounts: [
        for (final a in j['accounts'] as List<dynamic>)
          BudgetAccount.fromJson(a as Map<String, dynamic>),
      ],
      monthly: [
        for (final m in j['monthly'] as List<dynamic>)
          BudgetMonthTotals.fromJson(m as Map<String, dynamic>),
      ],
      advice: [
        for (final a in j['advice'] as List<dynamic>)
          BudgetAdvice.fromJson(a as Map<String, dynamic>),
      ],
      sourceFileName: j['sourceFileName'] as String?,
      semesterNumber: s['number'] as int? ?? 1,
      startDate: s['startDate'] == null
          ? null
          : DateTime.parse(s['startDate'] as String),
      endDate: s['endDate'] == null
          ? null
          : DateTime.parse(s['endDate'] as String),
      semesterMonths: [
        for (final m in j['semesterMonths'] as List<dynamic>? ?? const [])
          m as String,
      ],
      month: j['month'] as String?,
    );
  }
  final String semesterId;
  final String semesterLabel;
  final String term;
  final List<String> months;

  /// How far into the semester we are, 0–100.
  final int elapsedPercent;
  final BudgetFigures revenue;
  final BudgetFigures costs;
  final BudgetFigures net;
  final List<BudgetAccount> accounts;
  final List<BudgetMonthTotals> monthly;
  final List<BudgetAdvice> advice;
  final String? sourceFileName;
  final int semesterNumber;

  /// The semester's dates, to open the same period in the P&L.
  final DateTime? startDate;
  final DateTime? endDate;

  /// Every month of the semester ("YYYY-MM"), for the month filter.
  final List<String> semesterMonths;

  /// The one month this report covers, or null for the whole semester.
  final String? month;
}

/// A line read from a file, before it is saved.
class PreviewLine {
  const PreviewLine({
    required this.accountId,
    required this.name,
    required this.amounts,
  });
  factory PreviewLine.fromJson(Map<String, dynamic> j) => PreviewLine(
    accountId: j['accountId'] as String,
    name: j['name'] as String,
    amounts: {
      for (final e in (j['amounts'] as Map<String, dynamic>).entries)
        e.key: Money.parse(e.value),
    },
  );
  final String accountId;
  final String name;

  /// "YYYY-MM" → planned amount.
  final Map<String, Decimal> amounts;

  Decimal get total => amounts.values.fold(Decimal.zero, (s, v) => s + v);
}

class PreviewSemester {
  const PreviewSemester({
    required this.label,
    required this.startDate,
    required this.endDate,
    this.id,
    this.hasBudget = false,
  });
  factory PreviewSemester.fromJson(Map<String, dynamic> j) => PreviewSemester(
    id: j['id'] as String?,
    label: j['label'] as String,
    startDate: j['startDate'] as String,
    endDate: j['endDate'] as String,
    hasBudget: j['hasBudget'] as bool? ?? false,
  );
  final String? id;
  final String label;
  final String startDate;
  final String endDate;
  final bool hasBudget;
}

/// POST /budgets/preview: what a file contains. Nothing is saved yet.
class BudgetPreview {
  const BudgetPreview({
    required this.fileName,
    required this.term,
    required this.months,
    required this.lines,
    required this.unmatched,
    required this.totals,
    required this.suggested,
    this.existing,
    this.warnings = const [],
  });
  factory BudgetPreview.fromJson(Map<String, dynamic> j) => BudgetPreview(
    fileName: j['fileName'] as String? ?? '',
    term: j['term'] as String,
    months: [for (final m in j['months'] as List<dynamic>) m as String],
    lines: [
      for (final l in j['lines'] as List<dynamic>)
        PreviewLine.fromJson(l as Map<String, dynamic>),
    ],
    unmatched: [
      for (final u in j['unmatched'] as List<dynamic>)
        (u as Map<String, dynamic>)['name'] as String,
    ],
    totals: [
      for (final t in j['totals'] as List<dynamic>)
        (
          month: (t as Map<String, dynamic>)['month'] as String,
          revenue: Money.parse(t['revenue']),
          costs: Money.parse(t['costs']),
          net: Money.parse(t['net']),
        ),
    ],
    suggested: PreviewSemester.fromJson(
      j['suggestedSemester'] as Map<String, dynamic>,
    ),
    warnings: [
      for (final w in j['warnings'] as List<dynamic>? ?? const []) w as String,
    ],
    existing: j['existingSemester'] == null
        ? null
        : PreviewSemester.fromJson(
            j['existingSemester'] as Map<String, dynamic>,
          ),
  );
  final String fileName;
  final String term;
  final List<String> months;
  final List<PreviewLine> lines;
  final List<String> unmatched;
  final List<({String month, Decimal revenue, Decimal costs, Decimal net})>
  totals;
  final PreviewSemester suggested;

  /// A semester already covering these months (its budget would be replaced).
  final PreviewSemester? existing;

  /// Plain-words checks from the server (never blocking).
  final List<String> warnings;

  /// The body of POST /budgets.
  Map<String, dynamic> toSaveJson() => {
    if (existing?.id != null)
      'semesterId': existing!.id
    else
      'newSemester': {
        'label': suggested.label,
        'startDate': suggested.startDate,
        'endDate': suggested.endDate,
      },
    'sourceFileName': fileName,
    'lines': [
      // Zero = nothing planned: not sent (the server treats a missing month as 0).
      for (final l in lines)
        for (final e in l.amounts.entries)
          if (e.value != Decimal.zero)
            {
              'accountId': l.accountId,
              'month': e.key,
              'amount': e.value.toStringAsFixed(3),
            },
    ],
  };
}

/// One change of a planned amount (history).
class BudgetChange {
  const BudgetChange({
    required this.accountName,
    required this.month,
    required this.oldAmount,
    required this.newAmount,
    required this.reason,
    required this.imported,
    required this.changedBy,
    required this.changedAt,
  });
  factory BudgetChange.fromJson(Map<String, dynamic> j) => BudgetChange(
    accountName: (j['account'] as Map<String, dynamic>)['name'] as String,
    month: j['month'] as String,
    oldAmount: j['oldAmount'] == null ? null : Money.parse(j['oldAmount']),
    newAmount: Money.parse(j['newAmount']),
    reason: j['reason'] as String?,
    imported: j['source'] == 'IMPORT',
    changedBy: j['changedBy'] as String,
    changedAt: DateTime.parse(j['changedAt'] as String).toLocal(),
  );
  final String accountName;
  final String month;
  final Decimal? oldAmount;
  final Decimal newAmount;
  final String? reason;
  final bool imported;
  final String changedBy;
  final DateTime changedAt;
}
