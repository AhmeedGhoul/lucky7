import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/page.dart';
import '../../../core/api/paginated.dart';
import '../data/transactions_api.dart';
import '../domain/daily_groups.dart';
import '../domain/transaction.dart';
import '../domain/transaction_filters.dart';

/// "Now", replaceable in tests.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

class TransactionFiltersController extends Notifier<TransactionFilters> {
  @override
  TransactionFilters build() =>
      TransactionFilters.initial(ref.read(clockProvider)());

  void set(TransactionFilters f) => state = f;
}

final transactionFiltersProvider =
    NotifierProvider<TransactionFiltersController, TransactionFilters>(
      TransactionFiltersController.new,
    );

/// Daily totals that came with the latest first page of the list.
class DailyTotalsController extends Notifier<Map<DateTime, DayTotals>> {
  @override
  Map<DateTime, DayTotals> build() => const {};
  void set(Map<DateTime, DayTotals> v) => state = v;
}

final dailyTotalsProvider =
    NotifierProvider<DailyTotalsController, Map<DateTime, DayTotals>>(
      DailyTotalsController.new,
    );

/// Done-only totals of the whole filtered range, from the latest first page (null = not sent).
class PeriodTotalsController extends Notifier<DayTotals?> {
  @override
  DayTotals? build() => null;
  void set(DayTotals? v) => state = v;
}

final periodTotalsProvider =
    NotifierProvider<PeriodTotalsController, DayTotals?>(
      PeriodTotalsController.new,
    );

/// The list for the current filters. The screen invalidates it when the filters change.
final transactionListProvider = paginatedProvider<Transaction>((
  ref,
  next,
) async {
  final page = (next as int?) ?? 1;
  final result = await ref
      .read(transactionsApiProvider)
      .list(ref.read(transactionFiltersProvider), page: page);
  // Totals cover the whole range, so the first page is enough.
  if (page == 1) {
    ref.read(dailyTotalsProvider.notifier).set(result.dailyTotals);
    ref.read(periodTotalsProvider.notifier).set(result.totals);
  }
  return PageResult(items: result.page.items, next: result.page.next);
});

final transactionDetailProvider = FutureProvider.autoDispose
    .family<Transaction, String>(
      (ref, id) => ref.read(transactionsApiProvider).get(id),
    );

/// Call after any write so the list and the detail show fresh data.
void refreshTransactions(WidgetRef ref, [String? id]) {
  ref.invalidate(transactionListProvider);
  if (id != null) ref.invalidate(transactionDetailProvider(id));
}
