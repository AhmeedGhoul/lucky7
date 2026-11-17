import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/refresh/refresh_all.dart';

import '../../../core/api/paginated.dart';
import '../../transactions/presentation/transaction_providers.dart';
import '../data/operations_api.dart';
import '../domain/operations_filters.dart';
import '../domain/participant.dart';

class OperationsFiltersController extends Notifier<OperationsFilters> {
  /// Starts on this month (V11: the team works month by month).
  @override
  OperationsFilters build() =>
      OperationsFilters.thisMonth(ref.read(clockProvider)());
  void set(OperationsFilters f) => state = f;
}

final operationsFiltersProvider =
    NotifierProvider<OperationsFiltersController, OperationsFilters>(
      OperationsFiltersController.new,
    );

/// The list for the current filters. The screen invalidates it when the filters change.
final participantListProvider = paginatedProvider<ParticipantListItem>(
  (ref, next) => ref
      .read(operationsApiProvider)
      .list(ref.read(operationsFiltersProvider), page: next),
);

/// Totals and segment counts of the current filters (all pages).
final participantsSummaryProvider =
    FutureProvider.autoDispose<ParticipantsSummary>(
      (ref) => ref
          .watch(operationsApiProvider)
          .summary(ref.watch(operationsFiltersProvider)),
    );

final participantProvider = FutureProvider.autoDispose
    .family<ParticipantDetail, String>(
      (ref, id) => ref.watch(operationsApiProvider).get(id),
    );

/// V13: one month loaded from GIS for the month bar (a past month only).
final gisMonthProvider = FutureProvider.autoDispose.family<void, DateTime>(
  (ref, month) => ref.watch(operationsApiProvider).loadMonth(month),
);

final syncStatusProvider = FutureProvider.autoDispose<SyncStatus>(
  (ref) => ref.watch(operationsApiProvider).syncStatus(),
);

/// V35: the OGX forecast as the server has it (cheap: the Operations card).
final acceptedSummaryProvider = FutureProvider.autoDispose<AcceptedForecast>(
  (ref) => ref.watch(operationsApiProvider).accepted(),
);

/// V35: the Accepted page: GIS is asked first (the list changes all the time); offline or with
/// the sync off, the server's (or this phone's saved) copy is shown instead.
final acceptedForecastProvider = FutureProvider.autoDispose<AcceptedForecast>((
  ref,
) async {
  final api = ref.watch(operationsApiProvider);
  try {
    return await api.refreshAccepted();
  } catch (_) {
    return api.accepted();
  }
});

/// Participants linked to a person (People profile).
final personParticipantsProvider = FutureProvider.autoDispose
    .family<List<ParticipantListItem>, String>(
      (ref, personId) => ref.watch(operationsApiProvider).forPerson(personId),
    );

/// After a write (payment, reversal, amount due, sync): every view of the money is fresh.
void refreshOperations(WidgetRef ref, [String? id]) => refreshAll(ref);

void invalidateOperations(Invalidate invalidate) {
  invalidate(participantListProvider);
  invalidate(participantsSummaryProvider);
  invalidate(personParticipantsProvider);
  invalidate(exchangeTxRowsProvider);
  invalidate(participantProvider);
  invalidate(syncStatusProvider);
}

/// Exchange payments for the Transactions list range (read-only rows, decision V5).
final exchangeTxRowsProvider = FutureProvider.autoDispose
    .family<List<ExchangeTxRow>, (DateTime, DateTime)>(
      (ref, range) =>
          ref.watch(operationsApiProvider).paymentsBetween(range.$1, range.$2),
    );
