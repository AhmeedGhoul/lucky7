import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/refresh/refresh_all.dart';

import '../../../core/api/paginated.dart';
import '../data/people_api.dart';
import '../domain/person.dart';

/// The search text, shared by both tabs.
class PeopleQueryController extends Notifier<String> {
  @override
  String build() => '';
  void set(String q) => state = q;
}

final peopleQueryProvider = NotifierProvider<PeopleQueryController, String>(
  PeopleQueryController.new,
);

NotifierProvider<PaginatedController<Person>, PaginatedState<Person>> _list(
  PersonType type,
) => paginatedProvider<Person>(
  (ref, next) => ref
      .read(peopleApiProvider)
      .list(type: type, q: ref.read(peopleQueryProvider), page: next),
);

/// One list per tab (spec §5): LC Members, Other Persons.
final peopleListProviders = {for (final t in PersonType.values) t: _list(t)};

final personProvider = FutureProvider.autoDispose.family<Person, String>(
  (ref, id) => ref.watch(peopleApiProvider).get(id),
);

final personStatementProvider = FutureProvider.autoDispose
    .family<PersonStatement, String>(
      (ref, id) => ref.watch(peopleApiProvider).statement(id),
    );

/// After a write that may change people or their balances.
void refreshPeople(WidgetRef ref) => refreshAll(ref);

void invalidatePeople(Invalidate invalidate) {
  for (final p in peopleListProviders.values) {
    invalidate(p);
  }
  invalidate(personProvider);
  invalidate(personStatementProvider);
}
