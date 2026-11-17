import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;

import '../../features/approvals/data/approvals_api.dart';
import '../../features/budget/data/budget_api.dart';
import '../../features/dashboard/presentation/dashboard_screen.dart';
import '../../features/national_committee/data/nc_api.dart';
import '../../features/notifications/notifications.dart';
import '../../features/statistics/statistics_screen.dart';
import '../../features/todos/data/todos_api.dart';
import '../../features/operations/presentation/operations_providers.dart';
import '../../features/people/presentation/people_providers.dart';
import '../../features/reports/presentation/reports_providers.dart';
import '../../features/transactions/presentation/transaction_providers.dart';
import '../../features/treasury/presentation/treasury_providers.dart';

typedef Invalidate = void Function(ProviderOrFamily provider);

/// After any change (and on tab switch / app resume): every screen shows fresh numbers.
/// Money moves between areas (a payment changes Operations, Treasury, Transactions totals, the
/// P&L, Home and a person's statement), so everything is reloaded, never one area alone.
/// Screens that are not shown reload only when they are opened again.
void refreshAllWith(Invalidate invalidate) {
  invalidateTransactions(invalidate);
  invalidateTreasury(invalidate);
  invalidatePeople(invalidate);
  invalidateOperations(invalidate);
  invalidate(acceptedSummaryProvider);
  invalidate(acceptedForecastProvider);
  invalidateReports(invalidate);
  invalidate(dashboardProvider);
  invalidate(approvalsProvider);
  invalidate(ncYearProvider);
  invalidate(ncMonthProvider);
  invalidate(todosServerProvider);
  invalidate(todosProvider);
  invalidate(notificationsProvider);
  invalidate(statisticsProvider);
  invalidateBudget(invalidate);
}

void refreshAll(WidgetRef ref) => refreshAllWith(ref.invalidate);
