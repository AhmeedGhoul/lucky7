// V29: the phone's SQLite copy of the server's answers.
import 'package:finbardo/core/offline/local_database.dart';
import 'package:finbardo/core/offline/response_cache.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late SqliteResponseCache cache;
  late Future<LocalDatabase> db;

  setUp(() {
    db = LocalDatabase.open(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    );
    cache = SqliteResponseCache(() => db);
  });

  tearDown(() async => (await db).close());

  CachedResponse answer(String body, DateTime at) => CachedResponse(
    status: 200,
    body: body,
    contentType: 'application/json',
    savedAt: at,
  );

  test('saves, reads back exactly and replaces an older copy', () async {
    final at = DateTime.fromMillisecondsSinceEpoch(1763200000000);
    await cache.write('k', answer('{"amount":"798.180"}', at));
    final read = await cache.read('k');
    expect(read!.body, '{"amount":"798.180"}'); // money stays the exact string
    expect(read.savedAt, at);
    expect(read.contentType, 'application/json');

    await cache.write('k', answer('{"amount":"1.000"}', at));
    expect((await cache.read('k'))!.body, '{"amount":"1.000"}');
    expect(await cache.read('missing'), isNull);
  });

  test('sign-out clears everything', () async {
    await cache.write('a', answer('{}', DateTime.now()));
    await cache.write('b', answer('{}', DateTime.now()));
    await cache.clear();
    expect(await cache.read('a'), isNull);
    expect(await cache.read('b'), isNull);
  });

  test('prune drops old answers and keeps only the newest ones', () async {
    final now = DateTime.now();
    await cache.write(
      'old',
      answer('{}', now.subtract(const Duration(days: 40))),
    );
    for (var i = 0; i < 5; i++) {
      await cache.write(
        'n$i',
        answer('{}', now.subtract(Duration(minutes: i))),
      );
    }
    await cache.prune(maxEntries: 3);
    expect(await cache.read('old'), isNull);
    expect(await cache.read('n0'), isNotNull);
    expect(await cache.read('n2'), isNotNull);
    expect(await cache.read('n3'), isNull);
    expect(await cache.read('n4'), isNull);
  });

  test('the memory copy behaves the same', () async {
    final m = MemoryResponseCache();
    final now = DateTime.now();
    await m.write('old', answer('{}', now.subtract(const Duration(days: 40))));
    await m.write('a', answer('{"x":1}', now));
    await m.prune();
    expect(await m.read('old'), isNull);
    expect((await m.read('a'))!.body, '{"x":1}');
    await m.clear();
    expect(m.entries, isEmpty);
  });
}
