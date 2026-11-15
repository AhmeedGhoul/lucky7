import 'dart:convert';

import 'package:uuid/uuid.dart';

import 'local_database.dart';

/// V29: where a change made on the phone stands.
enum OutboxState {
  /// Saved on the phone, waiting to be sent ("Waiting to sync").
  pending,

  /// The server said no (role, missing field, budget rule): it needs the user's decision.
  refused,

  /// The record changed on the server since it was opened (409 STALE_VERSION): the server's
  /// version is kept until the user decides.
  conflict;

  static OutboxState fromName(String n) =>
      values.firstWhere((s) => s.name == n, orElse: () => pending);
}

/// Records created on the phone get this id until the server gives them their own.
const localIdPrefix = 'local-';

/// In [OutboxEntry.body]: a file kept on the phone to upload (multipart), as
/// `{path, name, mime}` (V29 receipts).
const outboxFileKey = '_file';

bool isLocalId(String? id) => id != null && id.startsWith(localIdPrefix);

String newLocalId() => '$localIdPrefix${const Uuid().v4()}';

/// One change waiting for the server, in the order it was made.
///
/// [id] is also the `Idempotency-Key`: sent again after a lost answer, the server answers from
/// what it stored and never saves it twice. [path] and [body] may name records created offline
/// by their local id ([isLocalId]); they are replaced by the server id before sending.
class OutboxEntry {
  const OutboxEntry({
    required this.id,
    required this.userId,
    required this.method,
    required this.path,
    required this.entity,
    required this.label,
    required this.createdAt,
    this.body,
    this.ifMatch,
    this.entityId,
    this.preview,
    this.state = OutboxState.pending,
    this.attempts = 0,
    this.error,
    this.seq,
    this.conflictId,
    this.conflictWith,
  });

  /// A new change with a fresh key.
  factory OutboxEntry.create({
    String? id,
    required String userId,
    required String method,
    required String path,
    required String entity,
    required String label,
    String? entityId,
    Map<String, dynamic>? body,
    String? ifMatch,
    Map<String, dynamic>? preview,
    DateTime? now,
  }) => OutboxEntry(
    id: id ?? const Uuid().v4(),
    userId: userId,
    method: method,
    path: path,
    entity: entity,
    entityId: entityId,
    label: label,
    body: body,
    ifMatch: ifMatch,
    preview: preview,
    createdAt: now ?? DateTime.now(),
  );

  final String id;
  final String userId;

  /// POST, PATCH or DELETE.
  final String method;
  final String path;
  final Map<String, dynamic>? body;

  /// The `updatedAt` the edit was based on (sent as `If-Match`).
  final String? ifMatch;

  /// What kind of record, e.g. `todo`.
  final String entity;

  /// The record changed (a local id for one created offline).
  final String? entityId;

  /// The record as the phone shows it until the server answers (same JSON shape as the API).
  /// Null for a delete.
  final Map<String, dynamic>? preview;

  /// For the user: "New To-Do: Buy printer paper".
  final String label;
  final DateTime createdAt;
  final OutboxState state;
  final int attempts;

  /// Why the server refused it, in its own words.
  final String? error;

  /// Order in the queue (set by the store).
  final int? seq;

  /// V31: the conflict's id on the server once reported (VP Finance sees it there).
  final String? conflictId;

  /// V31: who saved the version this change clashed with: `{changedBy: {id, fullName}, changedAt}`.
  final Map<String, dynamic>? conflictWith;

  String? get changedById =>
      (conflictWith?['changedBy'] as Map<String, dynamic>?)?['id'] as String?;
  String? get changedByName =>
      (conflictWith?['changedBy'] as Map<String, dynamic>?)?['fullName']
          as String?;
  DateTime? get changedAt => conflictWith?['changedAt'] is String
      ? DateTime.tryParse(conflictWith!['changedAt'] as String)?.toLocal()
      : null;

  bool get isCreate => method == 'POST' && isLocalId(entityId) && !isUpload;

  /// A file upload (receipt) whose bytes are kept on the phone.
  bool get isUpload => body?[outboxFileKey] is Map;

  /// Where the file to upload is kept on the phone.
  String? get filePath => isUpload
      ? (body![outboxFileKey] as Map<String, dynamic>)['path'] as String?
      : null;
  bool get isDelete => method == 'DELETE';
  bool get needsAttention => state != OutboxState.pending;

  OutboxEntry copyWith({
    OutboxState? state,
    int? attempts,
    String? error,
    bool clearError = false,
    String? ifMatch,
    int? seq,
    String? conflictId,
    Map<String, dynamic>? conflictWith,
    bool clearConflict = false,
  }) => OutboxEntry(
    id: id,
    userId: userId,
    method: method,
    path: path,
    body: body,
    ifMatch: ifMatch ?? this.ifMatch,
    entity: entity,
    entityId: entityId,
    preview: preview,
    label: label,
    createdAt: createdAt,
    state: state ?? this.state,
    attempts: attempts ?? this.attempts,
    error: clearError ? null : (error ?? this.error),
    seq: seq ?? this.seq,
    conflictId: clearConflict ? null : (conflictId ?? this.conflictId),
    conflictWith: clearConflict ? null : (conflictWith ?? this.conflictWith),
  );

  Map<String, Object?> toRow() => {
    'id': id,
    'userId': userId,
    'method': method,
    'path': path,
    'body': body == null ? null : jsonEncode(body),
    'ifMatch': ifMatch,
    'entity': entity,
    'entityId': entityId,
    'preview': preview == null ? null : jsonEncode(preview),
    'label': label,
    'createdAt': createdAt.millisecondsSinceEpoch,
    'state': state.name,
    'attempts': attempts,
    'error': error,
    'conflictId': conflictId,
    'conflictWith': conflictWith == null ? null : jsonEncode(conflictWith),
  };

  factory OutboxEntry.fromRow(Map<String, Object?> r) => OutboxEntry(
    seq: r['seq'] as int?,
    id: r['id']! as String,
    userId: r['userId']! as String,
    method: r['method']! as String,
    path: r['path']! as String,
    body: r['body'] == null
        ? null
        : jsonDecode(r['body']! as String) as Map<String, dynamic>,
    ifMatch: r['ifMatch'] as String?,
    entity: r['entity']! as String,
    entityId: r['entityId'] as String?,
    preview: r['preview'] == null
        ? null
        : jsonDecode(r['preview']! as String) as Map<String, dynamic>,
    label: r['label']! as String,
    createdAt: DateTime.fromMillisecondsSinceEpoch(r['createdAt']! as int),
    state: OutboxState.fromName(r['state']! as String),
    attempts: r['attempts'] as int? ?? 0,
    error: r['error'] as String?,
    conflictId: r['conflictId'] as String?,
    conflictWith: r['conflictWith'] == null
        ? null
        : jsonDecode(r['conflictWith']! as String) as Map<String, dynamic>,
  );
}

/// The queue on the phone. Survives closing the app; cleared only by sign-out or by the user.
abstract class OutboxStore {
  /// Every change of [userId], oldest first.
  Future<List<OutboxEntry>> all(String userId);
  Future<OutboxEntry> add(OutboxEntry entry);
  Future<void> update(OutboxEntry entry);
  Future<void> remove(String id);
  Future<void> clear();

  /// The server id of a record created offline, once known.
  Future<String?> serverIdFor(String localId);
  Future<void> saveServerId(String localId, String serverId);

  /// The signed-in user whose changes may be sent in the background (null after sign-out).
  Future<String?> owner();
  Future<void> setOwner(String? userId);
}

class MemoryOutboxStore implements OutboxStore {
  final List<OutboxEntry> entries = [];
  final Map<String, String> ids = {};
  int _seq = 0;

  @override
  Future<List<OutboxEntry>> all(String userId) async =>
      entries.where((e) => e.userId == userId).toList();

  @override
  Future<OutboxEntry> add(OutboxEntry entry) async {
    final saved = entry.copyWith(seq: ++_seq);
    entries.add(saved);
    return saved;
  }

  @override
  Future<void> update(OutboxEntry entry) async {
    final i = entries.indexWhere((e) => e.id == entry.id);
    if (i >= 0) entries[i] = entry.copyWith(seq: entries[i].seq);
  }

  @override
  Future<void> remove(String id) async =>
      entries.removeWhere((e) => e.id == id);

  String? ownerId;

  @override
  Future<void> clear() async {
    entries.clear();
    ids.clear();
    ownerId = null;
  }

  @override
  Future<String?> owner() async => ownerId;

  @override
  Future<void> setOwner(String? userId) async => ownerId = userId;

  @override
  Future<String?> serverIdFor(String localId) async => ids[localId];

  @override
  Future<void> saveServerId(String localId, String serverId) async =>
      ids[localId] = serverId;
}

class SqliteOutboxStore implements OutboxStore {
  SqliteOutboxStore(this._open);

  final Future<LocalDatabase> Function() _open;
  Future<LocalDatabase>? _db;
  Future<LocalDatabase> get _database => _db ??= _open();

  @override
  Future<List<OutboxEntry>> all(String userId) async {
    final rows = await (await _database).db.query(
      'outbox',
      where: 'userId = ?',
      whereArgs: [userId],
      orderBy: 'seq',
    );
    return rows.map(OutboxEntry.fromRow).toList();
  }

  @override
  Future<OutboxEntry> add(OutboxEntry entry) async {
    final seq = await (await _database).db.insert('outbox', entry.toRow());
    return entry.copyWith(seq: seq);
  }

  @override
  Future<void> update(OutboxEntry entry) async {
    await (await _database).db.update(
      'outbox',
      entry.toRow(),
      where: 'id = ?',
      whereArgs: [entry.id],
    );
  }

  @override
  Future<void> remove(String id) async {
    await (await _database).db.delete(
      'outbox',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  @override
  Future<void> clear() async {
    final db = (await _database).db;
    await db.delete('outbox');
    await db.delete('local_ids');
    await db.delete('meta', where: 'key = ?', whereArgs: ['outboxOwner']);
  }

  @override
  Future<String?> owner() async {
    final rows = await (await _database).db.query(
      'meta',
      where: 'key = ?',
      whereArgs: ['outboxOwner'],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first['value'] as String?;
  }

  @override
  Future<void> setOwner(String? userId) async {
    final db = (await _database).db;
    if (userId == null) {
      await db.delete('meta', where: 'key = ?', whereArgs: ['outboxOwner']);
    } else {
      await db.rawInsert(
        'INSERT OR REPLACE INTO meta (key, value) VALUES (?, ?)',
        ['outboxOwner', userId],
      );
    }
  }

  @override
  Future<String?> serverIdFor(String localId) async {
    final rows = await (await _database).db.query(
      'local_ids',
      where: 'localId = ?',
      whereArgs: [localId],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first['serverId'] as String?;
  }

  @override
  Future<void> saveServerId(String localId, String serverId) async {
    await (await _database).db.rawInsert(
      'INSERT OR REPLACE INTO local_ids (localId, serverId) VALUES (?, ?)',
      [localId, serverId],
    );
  }
}
