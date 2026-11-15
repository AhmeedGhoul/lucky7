import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/app_exception.dart';
import '../../../core/offline/outbox.dart';
import '../../../core/offline/outbox_controller.dart';
import '../data/transaction_actions.dart';

import '../../../core/refresh/refresh_all.dart';

import '../../../core/config/features.dart';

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

/// V12: Pending totals of the same filter, shown apart from the Done totals.
final pendingTotalsProvider =
    NotifierProvider<PeriodTotalsController, DayTotals?>(
      PeriodTotalsController.new,
    );

/// The list for the current filters. The screen invalidates it when the filters change.
final transactionListProvider = paginatedProvider<Transaction>((
  ref,
  next,
) async {
  final page = (next as int?) ?? 1;
  final f = ref.read(transactionFiltersProvider);
  final result = await ref
      .read(transactionsApiProvider)
      .list(
        f,
        page: page,
        includeExchange: showsExchangeRows(ref.read(featuresProvider), f),
      );
  // Totals cover the whole range, so the first page is enough.
  if (page == 1) {
    ref.read(dailyTotalsProvider.notifier).set(result.dailyTotals);
    ref.read(periodTotalsProvider.notifier).set(result.totals);
    ref.read(pendingTotalsProvider.notifier).set(result.pending);
  }
  return PageResult(items: result.page.items, next: result.page.next);
});

/// One record. V29: a record created on this phone (local id) is shown from the phone until the
/// server has it; a record with waiting changes shows them on top of the server's version; offline
/// with no saved copy, the phone's own version is shown when there is one.
final transactionDetailProvider = FutureProvider.autoDispose
    .family<Transaction, String>((ref, id) async {
      final outbox = ref.watch(outboxProvider);
      final serverId = isLocalId(id) ? outbox.serverIds[id] : id;
      final mine = outbox
          .of(transactionEntity)
          .where((e) => e.entityId == id || e.entityId == serverId)
          .toList();
      Transaction? fromPhone() {
        for (final e in mine.reversed) {
          final p = e.preview;
          if (p != null) return Transaction.fromJson(p).withSync(e.state);
        }
        return null;
      }

      if (serverId == null) {
        return fromPhone() ?? (throw const AppException(AppErrorKind.notFound));
      }
      Transaction base;
      try {
        base = await ref.read(transactionsApiProvider).get(serverId);
      } on AppException catch (e) {
        final local = fromPhone();
        if (local == null ||
            !(e.kind == AppErrorKind.network ||
                e.kind == AppErrorKind.timeout)) {
          rethrow;
        }
        return local;
      }
      if (mine.isEmpty) return base;
      return withOutbox([base], outbox).firstOrNull ?? base;
    });

/// Call after any write so the list and the detail show fresh data.
void refreshTransactions(WidgetRef ref, [String? id]) => refreshAll(ref);

void invalidateTransactions(Invalidate invalidate) {
  invalidate(transactionListProvider);
  invalidate(transactionDetailProvider);
}
