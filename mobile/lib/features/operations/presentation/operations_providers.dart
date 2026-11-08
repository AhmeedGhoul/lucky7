import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/paginated.dart';
import '../../dashboard/presentation/dashboard_screen.dart';
import '../../people/presentation/people_providers.dart';
import '../../treasury/presentation/treasury_providers.dart';
import '../data/operations_api.dart';
import '../domain/operations_filters.dart';
import '../domain/participant.dart';

class OperationsFiltersController extends Notifier<OperationsFilters> {
  @override
  OperationsFilters build() => const OperationsFilters();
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

final syncStatusProvider = FutureProvider.autoDispose<SyncStatus>(
  (ref) => ref.watch(operationsApiProvider).syncStatus(),
);

/// Participants linked to a person (People profile).
final personParticipantsProvider = FutureProvider.autoDispose
    .family<List<ParticipantListItem>, String>(
      (ref, personId) => ref.watch(operationsApiProvider).forPerson(personId),
    );

/// After a write (payment, reversal, amount due, sync): every view of the money is fresh.
void refreshOperations(WidgetRef ref, [String? id]) {
  ref.invalidate(participantListProvider);
  ref.invalidate(participantsSummaryProvider);
  ref.invalidate(personParticipantsProvider);
  ref.invalidate(dashboardProvider);
  ref.invalidate(exchangeTxRowsProvider);
  refreshTreasury(ref);
  refreshPeople(ref);
  if (id != null) ref.invalidate(participantProvider(id));
}

/// Exchange payments for the Transactions list range (read-only rows, decision V5).
final exchangeTxRowsProvider = FutureProvider.autoDispose
    .family<List<ExchangeTxRow>, (DateTime, DateTime)>(
      (ref, range) =>
          ref.watch(operationsApiProvider).paymentsBetween(range.$1, range.$2),
    );
