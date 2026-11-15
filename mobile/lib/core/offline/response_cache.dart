import 'dart:async';

import 'local_database.dart';

/// One saved server answer (a GET that returned 200 with JSON).
class CachedResponse {
  const CachedResponse({
    required this.status,
    required this.body,
    required this.savedAt,
    this.contentType,
  });

  final int status;

  /// The JSON exactly as the server sent it.
  final String body;
  final String? contentType;
  final DateTime savedAt;
}

/// V29: where the phone keeps the server's answers. Keys come from [cacheKeyFor].
abstract class ResponseCache {
  Future<CachedResponse?> read(String key);
  Future<void> write(String key, CachedResponse value);

  /// Sign-out: nothing of the previous user stays on the phone.
  Future<void> clear();

  /// Drops answers older than [maxAge] and keeps at most [maxEntries] (newest first).
  Future<void> prune({
    Duration maxAge = const Duration(days: 30),
    int maxEntries = 3000,
  });
}

/// A key for a request: the full address with its query parameters in a fixed order, so
/// `?a=1&b=2` and `?b=2&a=1` share one saved answer. Tokens are headers, never part of it.
String cacheKeyFor(Uri uri) {
  final params = uri.queryParametersAll.entries.toList()
    ..sort((a, b) => a.key.compareTo(b.key));
  final query = [
    for (final e in params)
      for (final v in [...e.value]..sort())
        '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent(v)}',
  ].join('&');
  final base = '${uri.scheme}://${uri.authority}${uri.path}';
  return query.isEmpty ? base : '$base?$query';
}

/// Tests, and the fallback when the phone's database can't be opened.
class MemoryResponseCache implements ResponseCache {
  final Map<String, CachedResponse> entries = {};

  @override
  Future<CachedResponse?> read(String key) async => entries[key];

  @override
  Future<void> write(String key, CachedResponse value) async =>
      entries[key] = value;

  @override
  Future<void> clear() async => entries.clear();

  @override
  Future<void> prune({
    Duration maxAge = const Duration(days: 30),
    int maxEntries = 3000,
  }) async {
    final cutoff = DateTime.now().subtract(maxAge);
    entries.removeWhere((_, v) => v.savedAt.isBefore(cutoff));
    if (entries.length > maxEntries) {
      final oldest = entries.entries.toList()
        ..sort((a, b) => a.value.savedAt.compareTo(b.value.savedAt));
      for (final e in oldest.take(entries.length - maxEntries)) {
        entries.remove(e.key);
      }
    }
  }
}

/// The phone's copy, in the app's SQLite database. Opened lazily on first use.
class SqliteResponseCache implements ResponseCache {
  SqliteResponseCache(this._open);

  final Future<LocalDatabase> Function() _open;
  Future<LocalDatabase>? _db;

  Future<LocalDatabase> get _database => _db ??= _open();

  @override
  Future<CachedResponse?> read(String key) async {
    final rows = await (await _database).db.query(
      'http_cache',
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final r = rows.first;
    return CachedResponse(
      status: r['status']! as int,
      body: r['body']! as String,
      contentType: r['contentType'] as String?,
      savedAt: DateTime.fromMillisecondsSinceEpoch(r['savedAt']! as int),
    );
  }

  @override
  Future<void> write(String key, CachedResponse value) async {
    await (await _database).db.rawInsert(
      'INSERT OR REPLACE INTO http_cache (key, status, contentType, body, savedAt) '
      'VALUES (?, ?, ?, ?, ?)',
      [
        key,
        value.status,
        value.contentType,
        value.body,
        value.savedAt.millisecondsSinceEpoch,
      ],
    );
  }

  @override
  Future<void> clear() async => (await _database).db.delete('http_cache');

  @override
  Future<void> prune({
    Duration maxAge = const Duration(days: 30),
    int maxEntries = 3000,
  }) async {
    final db = (await _database).db;
    final cutoff = DateTime.now().subtract(maxAge).millisecondsSinceEpoch;
    await db.delete('http_cache', where: 'savedAt < ?', whereArgs: [cutoff]);
    await db.rawDelete(
      'DELETE FROM http_cache WHERE key NOT IN '
      '(SELECT key FROM http_cache ORDER BY savedAt DESC LIMIT ?)',
      [maxEntries],
    );
  }
}
