import 'package:flutter/material.dart';

/// One icon set for the whole app: Material "outlined" style. Features map their
/// domain values (locations, operation kinds, account groups) to these, so the same
/// thing always has the same icon.
abstract final class AppIcons {
  // Treasury locations.
  static const bank = Icons.account_balance_outlined;
  static const pettyCash = Icons.payments_outlined;
  static const withMembers = Icons.groups_outlined;
  static const unknown = Icons.help_outline;

  // Money movements.
  static const income = Icons.south_west;
  static const expense = Icons.north_east;
  static const refund = Icons.replay;
  static const transfer = Icons.swap_horiz;
  static const handover = Icons.move_down;
  static const advance = Icons.outbound_outlined;
  static const reimburse = Icons.assignment_return_outlined;
  static const reconcile = Icons.fact_check_outlined;
  static const reverse = Icons.undo;

  // P&L account groups.
  static const revenue = Icons.trending_up;
  static const costs = Icons.trending_down;
  static const overhead = Icons.domain_outlined;

  /// The icon of a Chart-of-Accounts classification (P&L sections, transaction rows).
  static IconData accountGroup(String classification) =>
      switch (classification) {
        'REVENUE' => revenue,
        'CONTRA_REVENUE' => refund,
        'DIRECT_COST' => Icons.inventory_2_outlined,
        'EXPENSE' => Icons.receipt_long_outlined,
        'OVERHEAD' => overhead,
        'AFFILIATION_FEE' => Icons.public,
        'LOSS' => Icons.report_outlined,
        _ => Icons.category_outlined,
      };

  // Coming-soon modules.
  static const exchange = Icons.flight_takeoff;
  static const nationalCommittee = Icons.account_balance_outlined;
  static const budget = Icons.pie_chart_outline;
  static const scenarios = Icons.event_outlined;
  static const forecast = Icons.show_chart;

  // States.
  static const allClear = Icons.check_circle_outline;
  static const empty = Icons.inbox_outlined;
  static const error = Icons.error_outline;
}
