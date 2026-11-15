import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

/// V29: the app's own SQLite database on the phone (private to the app).
///
/// Version 1: `http_cache`, the saved answers of the server's read requests (what the screens
/// show offline or while the server wakes up).
/// Version 2: `outbox`, the changes made on the phone and not yet accepted by the server, in the
/// order they were made, and `local_ids`, the server id each record created offline got.
/// Version 3: `meta`, small settings; `outboxOwner` = the signed-in user whose changes the outbox
/// may send in the background (never anyone else's, with someone else's session).
/// Version 4 (V31): on `outbox`, the server's id of a reported conflict and who saved the version
/// the change clashed with (JSON).
class LocalDatabase {
  LocalDatabase._(this.db);

  final Database db;

  static const fileName = 'lucky7_local.db';
  static const version = 4;

  /// Opens (and creates or upgrades) the database. [factory] and [path] are for tests
  /// (sqflite_common_ffi with an in-memory path).
  static Future<LocalDatabase> open({
    DatabaseFactory? factory,
    String? path,
  }) async {
    final f = factory ?? databaseFactory;
    // Application Support, not Documents: never shown to the user in the Files app.
    final location =
        path ?? p.join((await getApplicationSupportDirectory()).path, fileName);
    final db = await f.openDatabase(
      location,
      options: OpenDatabaseOptions(
        version: version,
        onCreate: (db, v) => _migrate(db, 0, v),
        onUpgrade: _migrate,
      ),
    );
    return LocalDatabase._(db);
  }

  static Future<void> _migrate(Database db, int from, int to) async {
    if (from < 1) {
      await db.execute('''
        CREATE TABLE http_cache (
          key TEXT PRIMARY KEY,
          status INTEGER NOT NULL,
          contentType TEXT,
          body TEXT NOT NULL,
          savedAt INTEGER NOT NULL
        )''');
      await db.execute(
        'CREATE INDEX http_cache_savedAt ON http_cache(savedAt)',
      );
    }
    if (from < 2) {
      await db.execute('''
        CREATE TABLE outbox (
          seq INTEGER PRIMARY KEY AUTOINCREMENT,
          id TEXT NOT NULL UNIQUE,
          userId TEXT NOT NULL,
          method TEXT NOT NULL,
          path TEXT NOT NULL,
          body TEXT,
          ifMatch TEXT,
          entity TEXT NOT NULL,
          entityId TEXT,
          preview TEXT,
          label TEXT NOT NULL,
          createdAt INTEGER NOT NULL,
          state TEXT NOT NULL,
          attempts INTEGER NOT NULL DEFAULT 0,
          error TEXT,
          conflictId TEXT,
          conflictWith TEXT
        )''');
      await db.execute('''
        CREATE TABLE local_ids (
          localId TEXT PRIMARY KEY,
          serverId TEXT NOT NULL
        )''');
    }
    if (from < 4 && from >= 2) {
      // Tables made by version 2 or 3 get the new columns; a new database has them already.
      await db.execute('ALTER TABLE outbox ADD COLUMN conflictId TEXT');
      await db.execute('ALTER TABLE outbox ADD COLUMN conflictWith TEXT');
    }
    if (from < 3) {
      await db.execute('''
        CREATE TABLE meta (
          key TEXT PRIMARY KEY,
          value TEXT
        )''');
    }
  }

  Future<void> close() => db.close();
}
