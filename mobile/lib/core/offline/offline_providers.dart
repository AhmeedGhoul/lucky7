import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'local_database.dart';
import 'response_cache.dart';

/// V29: the phone's database, opened once on first use.
final localDatabaseProvider = Provider<Future<LocalDatabase>>((ref) {
  final db = LocalDatabase.open();
  // A database that couldn't be opened is reported by each use (and caught there), not here.
  ref.onDispose(() => db.then((d) => d.close(), onError: (Object _) {}));
  return db;
});

/// The saved copy of the server's answers (tests use [MemoryResponseCache]).
final responseCacheProvider = Provider<ResponseCache>(
  (ref) => SqliteResponseCache(() => ref.read(localDatabaseProvider)),
);
