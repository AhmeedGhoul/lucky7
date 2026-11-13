import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/refresh/refresh_all.dart';

import '../../../core/api/paginated.dart';
import '../data/treasury_api.dart';
import '../domain/treasury.dart';

final treasuryBalancesProvider = FutureProvider.autoDispose<TreasuryBalances>(
  (ref) => ref.watch(treasuryApiProvider).balances(),
);

final memberPositionsProvider = FutureProvider.autoDispose<MemberPositions>(
  (ref) => ref.watch(treasuryApiProvider).memberPositions(),
);

final memberBalancesProvider = FutureProvider.autoDispose
    .family<MemberBalances, String>(
      (ref, id) => ref.watch(treasuryApiProvider).memberBalances(id),
    );

final movementProvider = FutureProvider.autoDispose.family<Movement, String>(
  (ref, id) => ref.watch(treasuryApiProvider).movement(id),
);

final reconciliationProvider = FutureProvider.autoDispose
    .family<Reconciliation, String>(
      (ref, id) => ref.watch(treasuryApiProvider).reconciliation(id),
    );

/// A location's history: this month (default) or since the start.
typedef LedgerKey = ({Location location, bool allTime});

/// The location's balances from the first page of its history (header and expected balance).
final locationSummaryProvider = FutureProvider.autoDispose
    .family<({String opening, String closing}), LedgerKey>((ref, key) async {
      final l = await ref
          .watch(treasuryApiProvider)
          .history(key.location, allTime: key.allTime);
      return (opening: l.openingBalance, closing: l.closingBalance);
    });

final _ledgerProviders =
    <
      LedgerKey,
      NotifierProvider<
        PaginatedController<LedgerLine>,
        PaginatedState<LedgerLine>
      >
    >{};

/// One cached list provider per (location, range).
NotifierProvider<PaginatedController<LedgerLine>, PaginatedState<LedgerLine>>
ledgerProvider(LedgerKey key) => _ledgerProviders.putIfAbsent(
  key,
  () => paginatedProvider<LedgerLine>(
    (ref, next) async =>
        (await ref
                .read(treasuryApiProvider)
                .history(key.location, allTime: key.allTime, cursor: next))
            .page,
  ),
);

/// V14: the treasury activity log.
final treasuryActivityProvider = paginatedProvider<Movement>(
  (ref, next) => ref.read(treasuryApiProvider).activity(cursor: next),
);

final reconciliationListProvider = paginatedProvider<Reconciliation>(
  (ref, next) => ref.read(treasuryApiProvider).reconciliations(cursor: next),
);

/// After any write: every treasury number may have changed.
void refreshTreasury(WidgetRef ref) => refreshAll(ref);

void invalidateTreasury(Invalidate invalidate) {
  invalidate(treasuryBalancesProvider);
  invalidate(memberPositionsProvider);
  invalidate(memberBalancesProvider);
  invalidate(locationSummaryProvider);
  invalidate(movementProvider);
  invalidate(reconciliationProvider);
  invalidate(reconciliationListProvider);
  invalidate(treasuryActivityProvider);
  for (final p in _ledgerProviders.values) {
    invalidate(p);
  }
}
