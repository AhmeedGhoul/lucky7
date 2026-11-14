import 'package:decimal/decimal.dart';

import '../../national_committee/data/nc_api.dart';

import '../../../core/money/money.dart';
import '../../reports/domain/pnl.dart';
import '../../treasury/domain/treasury.dart';

class AttentionPositions {
  const AttentionPositions(this.count, this.total);
  factory AttentionPositions.fromJson(Map<String, dynamic> j) =>
      AttentionPositions(j['count'] as int, Money.parse(j['total']));
  final int count;
  final Decimal total;
}

class TrendPoint {
  const TrendPoint({
    required this.month,
    required this.label,
    required this.net,
  });
  factory TrendPoint.fromJson(Map<String, dynamic> j) => TrendPoint(
    month: j['month'] as String,
    label: j['label'] as String,
    net: Money.parse(j['net']),
  );

  /// "YYYY-MM".
  final String month;
  final String label;
  final Decimal net;
}

/// GET /dashboard (spec §14.1, actuals). Treasury and member balances are separate fields
/// on purpose: they are never added together.
class Dashboard {
  /// V17: Finance Manager changes waiting for VP Finance.
  final int approvalsPending;

  /// Spec §14.1: National Committee months not fully paid (oldest first).
  final List<NcMonth> nationalCommittee;

  /// Spec §12: the logged-in user's open To-Do items.
  final int todoOpen;
  final int todoOverdue;
  final int todoDueToday;

  /// V25: the current semester's budget at a glance (null: no budget for this semester).
  final DashboardBudget? budget;

  const Dashboard({
    this.approvalsPending = 0,
    this.nationalCommittee = const [],
    this.todoOpen = 0,
    this.todoOverdue = 0,
    this.todoDueToday = 0,
    this.budget,
    required this.locations,
    required this.treasuryTotal,
    required this.memberHeldFunds,
    required this.owedToMembers,
    required this.memberAdvances,
    required this.month,
    required this.monthLabel,
    required this.income,
    required this.expenses,
    required this.net,
    required this.result,
    required this.trend,
    required this.heldPositions,
    required this.owedPositions,
    required this.advancePositions,
    required this.reconciliationsUnderInvestigation,
    required this.staleDrafts,
    required this.stalePending,
    required this.staleDays,
    required this.staleUntil,
    required this.exchange,
  });

  factory Dashboard.fromJson(Map<String, dynamic> j) {
    final t = j['treasury'] as Map<String, dynamic>;
    final locs = t['locations'] as Map<String, dynamic>;
    final m = j['members'] as Map<String, dynamic>;
    final month = j['thisMonth'] as Map<String, dynamic>;
    final a = j['attention'] as Map<String, dynamic>;
    AttentionPositions pos(String k) =>
        AttentionPositions.fromJson(a[k] as Map<String, dynamic>);
    return Dashboard(
      approvalsPending: j['approvalsPending'] as int? ?? 0,
      nationalCommittee: [
        for (final m in j['nationalCommittee'] as List<dynamic>? ?? const [])
          NcMonth.fromJson(m as Map<String, dynamic>),
      ],
      todoOpen: (j['todos'] as Map<String, dynamic>?)?['open'] as int? ?? 0,
      todoOverdue:
          (j['todos'] as Map<String, dynamic>?)?['overdue'] as int? ?? 0,
      todoDueToday:
          (j['todos'] as Map<String, dynamic>?)?['dueToday'] as int? ?? 0,
      budget: j['budget'] == null
          ? null
          : DashboardBudget.fromJson(j['budget'] as Map<String, dynamic>),
      locations: {
        for (final l in Location.values) l: Money.parse(locs[l.apiValue]),
      },
      treasuryTotal: Money.parse(t['total']),
      memberHeldFunds: Money.parse(m['memberHeldFunds']),
      owedToMembers: Money.parse(m['owedToMembers']),
      memberAdvances: Money.parse(m['memberAdvances']),
      month: month['month'] as String,
      monthLabel: (month['range'] as Map<String, dynamic>)['label'] as String,
      income: Money.parse(month['income']),
      expenses: Money.parse(month['expenses']),
      net: Money.parse(month['net']),
      result: PnlResult.fromApi(month['result'] as String),
      trend: [
        for (final p in j['trend'] as List<dynamic>)
          TrendPoint.fromJson(p as Map<String, dynamic>),
      ],
      heldPositions: pos('memberHeldFunds'),
      owedPositions: pos('owedToMembers'),
      advancePositions: pos('memberAdvances'),
      reconciliationsUnderInvestigation:
          a['reconciliationsUnderInvestigation'] as int,
      staleDrafts: a['staleDrafts'] as int,
      stalePending: a['stalePending'] as int,
      staleDays: a['staleDays'] as int,
      staleUntil: DateTime.parse(a['staleUntil'] as String),
      exchange: j['exchange'] == null
          ? null
          : ExchangeSummary.fromJson(j['exchange'] as Map<String, dynamic>),
    );
  }

  final Map<Location, Decimal> locations;
  final Decimal treasuryTotal;
  final Decimal memberHeldFunds;
  final Decimal owedToMembers;
  final Decimal memberAdvances;

  /// This month as "YYYY-MM", and its label ("November 2026").
  final String month;
  final String monthLabel;

  /// Net revenue (gross − refunds/discounts), total expenses and net result.
  final Decimal income;
  final Decimal expenses;
  final Decimal net;
  final PnlResult result;
  final List<TrendPoint> trend;

  final AttentionPositions heldPositions;
  final AttentionPositions owedPositions;
  final AttentionPositions advancePositions;
  final int reconciliationsUnderInvestigation;
  final int staleDrafts;
  final int stalePending;
  final int staleDays;

  /// Latest transaction date that counts as stale (used to filter the list the same way).
  final DateTime staleUntil;

  /// Exchange amounts due (R11). Null from an older backend.
  final ExchangeSummary? exchange;
}

/// What exchange participants still owe. Amounts due never post: only payments do.
class ExchangeSummary {
  const ExchangeSummary({
    required this.outstanding,
    required this.unpaidCount,
    required this.needsReviewCount,
  });
  factory ExchangeSummary.fromJson(Map<String, dynamic> j) => ExchangeSummary(
    outstanding: Money.parse(j['outstanding']),
    unpaidCount: j['unpaidCount'] as int,
    needsReviewCount: j['needsReviewCount'] as int,
  );
  final Decimal outstanding;

  /// Unpaid or partially paid (amount due known).
  final int unpaidCount;
  final int needsReviewCount;
}

/// The current semester's budget on Home (GET /dashboard → budget).
class DashboardBudget {
  const DashboardBudget({
    required this.semesterId,
    required this.semester,
    required this.revenueActual,
    required this.revenuePlanned,
    required this.costsActual,
    required this.costsPlanned,
    required this.alerts,
    required this.warnings,
  });
  factory DashboardBudget.fromJson(Map<String, dynamic> j) {
    final r = j['revenue'] as Map<String, dynamic>;
    final c = j['costs'] as Map<String, dynamic>;
    return DashboardBudget(
      semesterId: j['semesterId'] as String,
      semester: j['semester'] as String,
      revenueActual: Money.parse(r['actual']),
      revenuePlanned: Money.parse(r['planned']),
      costsActual: Money.parse(c['actual']),
      costsPlanned: Money.parse(c['planned']),
      alerts: j['alerts'] as int? ?? 0,
      warnings: j['warnings'] as int? ?? 0,
    );
  }
  final String semesterId;
  final String semester;
  final Decimal revenueActual;
  final Decimal revenuePlanned;
  final Decimal costsActual;
  final Decimal costsPlanned;
  final int alerts;
  final int warnings;
}
