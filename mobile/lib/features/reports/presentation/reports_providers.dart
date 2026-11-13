import 'package:decimal/decimal.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/paginated.dart';
import '../../../core/refresh/refresh_all.dart';
import '../data/reports_api.dart';
import '../domain/pnl.dart';

final pnlReportProvider = FutureProvider.autoDispose
    .family<PnlReport, PnlPeriod>(
      (ref, period) => ref.watch(reportsApiProvider).pnl(period),
    );

final semestersProvider = FutureProvider.autoDispose<List<Semester>>(
  (ref) => ref.watch(reportsApiProvider).semesters(),
);

/// One drill-down list per (account, period).
typedef PnlEntriesKey = ({String accountId, PnlPeriod period});

/// An account's P&L total, for a drill-down opened without it (e.g. from a participant).
final pnlAccountTotalProvider = FutureProvider.autoDispose
    .family<Decimal, PnlEntriesKey>(
      (ref, key) =>
          ref.watch(reportsApiProvider).accountTotal(key.accountId, key.period),
    );

final _entriesProviders =
    <
      PnlEntriesKey,
      NotifierProvider<PaginatedController<PnlEntry>, PaginatedState<PnlEntry>>
    >{};

NotifierProvider<PaginatedController<PnlEntry>, PaginatedState<PnlEntry>>
pnlEntriesProvider(PnlEntriesKey key) => _entriesProviders.putIfAbsent(
  key,
  () => paginatedProvider<PnlEntry>(
    (ref, next) => ref
        .read(reportsApiProvider)
        .entries(key.accountId, key.period, cursor: next),
  ),
);

void invalidateReports(Invalidate invalidate) {
  invalidate(pnlReportProvider);
  invalidate(pnlAccountTotalProvider);
  for (final p in _entriesProviders.values) {
    invalidate(p);
  }
}
