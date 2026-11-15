import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/presentation/session_controller.dart';
import '../api/app_exception.dart';
import '../api/error_mapper.dart';
import '../api/providers.dart';
import '../refresh/refresh_all.dart';
import 'background_sync.dart';
import 'caching_adapter.dart';
import 'network_health.dart';
import 'offline_providers.dart';
import 'outbox.dart';
import 'outbox_files.dart';

/// Error codes the server uses for the outbox (V29).
const staleVersionCode = 'STALE_VERSION';
const inProgressCode = 'IDEMPOTENCY_IN_PROGRESS';

/// `ifMatch` of an edit queued behind another change to the same record: it is sent with the
/// version the server gave that earlier change, so a chain of offline edits is not a conflict.
const chainedVersion = '@previous';

final outboxStoreProvider = Provider<OutboxStore>(
  (ref) => SqliteOutboxStore(() => ref.read(localDatabaseProvider)),
);

/// Sends one change and returns the server's JSON answer; throws like Dio (tests replace it).
typedef OutboxTransport = Future<Map<String, dynamic>?> Function(
  OutboxEntry entry,
);

final outboxTransportProvider = Provider<OutboxTransport>((ref) {
  return (e) async {
    Object? data = e.body;
    final file = e.body?[outboxFileKey];
    if (file is Map<String, dynamic>) {
      // A receipt kept on the phone: sent as the same multipart upload as online.
      final mime = file['mime'] as String?;
      data = FormData.fromMap({
        'file': MultipartFile.fromBytes(
          await ref.read(outboxFilesProvider).read(file['path'] as String),
          filename: file['name'] as String?,
          contentType: mime == null ? null : DioMediaType.parse(mime),
        ),
      });
    }
    final res = await ref
        .read(dioProvider)
        .request<dynamic>(
          e.path,
          data: data,
          options: Options(
            method: e.method,
            headers: {
              if (e.method != 'GET') 'Idempotency-Key': e.id,
              if (e.ifMatch != null) 'If-Match': e.ifMatch,
            },
            extra: {skipCacheExtra: true},
            // Uploads on mobile data can be slow.
            sendTimeout: file is Map ? const Duration(minutes: 2) : null,
          ),
        );
    final answer = res.data;
    return answer is Map<String, dynamic> ? answer : null;
  };
});

class OutboxConfig {
  const OutboxConfig({
    this.firstAnswerWait = const Duration(seconds: 4),
    this.serverErrorRetry = const Duration(seconds: 15),
    this.followConflictsEvery = const Duration(minutes: 1),
  });

  /// How long a save waits for the server before saying "saved on this phone".
  final Duration firstAnswerWait;

  /// After a 5xx or a rate limit, try again after this long (times the number of attempts).
  final Duration serverErrorRetry;

  /// V31: while a conflict waits for a decision (VP Finance's), ask the server this often.
  /// Null: never (tests).
  final Duration? followConflictsEvery;
}

final outboxConfigProvider = Provider<OutboxConfig>(
  (ref) => underTest
      ? const OutboxConfig(followConflictsEvery: null)
      : const OutboxConfig(),
);

/// What the phone has waiting for the server.
class OutboxStatus {
  const OutboxStatus({
    this.entries = const [],
    this.serverIds = const {},
    this.sending = false,
  });

  /// Oldest first.
  final List<OutboxEntry> entries;

  /// Records created offline that the server has accepted: local id → server id.
  final Map<String, String> serverIds;
  final bool sending;

  int get waiting =>
      entries.where((e) => e.state == OutboxState.pending).length;
  int get needAttention => entries.where((e) => e.needsAttention).length;
  bool get isEmpty => entries.isEmpty;

  List<OutboxEntry> of(String entity) =>
      entries.where((e) => e.entity == entity).toList();

  OutboxStatus copyWith({
    List<OutboxEntry>? entries,
    Map<String, String>? serverIds,
    bool? sending,
  }) => OutboxStatus(
    entries: entries ?? this.entries,
    serverIds: serverIds ?? this.serverIds,
    sending: sending ?? this.sending,
  );
}

/// The answer to [OutboxController.submit].
sealed class SubmitResult {
  const SubmitResult();
}

/// The server accepted it straight away; [json] is its answer (null for a delete).
class SentNow extends SubmitResult {
  const SentNow(this.json);
  final Map<String, dynamic>? json;
}

/// Saved on the phone; it will be sent when the server answers.
class SavedOnPhone extends SubmitResult {
  const SavedOnPhone(this.entry);
  final OutboxEntry entry;
}

sealed class _Outcome {
  const _Outcome();
}

class _Sent extends _Outcome {
  const _Sent(this.json);
  final Map<String, dynamic>? json;
}

class _Queued extends _Outcome {
  const _Queued();
}

class _Refused extends _Outcome {
  const _Refused(this.error);
  final AppException error;
}

/// Whose changes the outbox handles: the signed-in user (the background task sets it from the
/// stored owner, V29).
final outboxUserIdProvider = Provider<String?>(
  (ref) => ref.watch(currentUserProvider)?.id,
);

final outboxProvider = NotifierProvider<OutboxController, OutboxStatus>(
  OutboxController.new,
);

/// V29: sends the phone's changes to the server, one at a time, in the order they were made.
///
/// - Every change carries its own `Idempotency-Key`, so sending it again after a lost answer
///   never saves it twice.
/// - It runs when a change is added, when the server answers again, when the app comes back to
///   the foreground and after a server error (with a growing pause).
/// - A change the server refuses, or that hit a conflict, stops later changes to the same record
///   (they wait for the user's decision); changes to other records keep going.
/// - Records created offline get their server id when accepted; later changes that named them by
///   their local id are sent with the server id.
class OutboxController extends Notifier<OutboxStatus> {
  final _waiters = <String, Completer<_Outcome>>{};
  bool _again = false;
  Timer? _retry;
  String? _userId;

  Future<void> _loaded = Future.value();

  /// Done once the queue of the current user is read from the phone.
  Future<void> get loaded => _loaded;

  /// Reads the queue again (another copy of the app, e.g. the background task, may have sent
  /// some of it), then sends what is left.
  Future<void> reload() async {
    _loaded = _load();
    await _loaded;
    await kick(force: true);
  }

  /// The latest `updatedAt` the server gave each record in this run (for [chainedVersion]).
  final _versions = <String, String>{};

  Timer? _follow;

  @override
  OutboxStatus build() {
    ref.onDispose(() {
      _retry?.cancel();
      _follow?.cancel();
    });
    final every = ref.read(outboxConfigProvider).followConflictsEvery;
    if (every != null) {
      _follow = Timer.periodic(every, (_) {
        final waiting = state.entries.any(
          (e) => e.state == OutboxState.conflict,
        );
        if (waiting && ref.read(networkHealthProvider).isOnline) {
          unawaited(kick());
        }
      });
    }
    ref.listen(outboxUserIdProvider, (_, id) {
      _userId = id;
      _loaded = _load();
    }, fireImmediately: true);
    ref.listen<bool>(networkHealthProvider.select((h) => h.isOnline), (
      was,
      online,
    ) {
      if (online && was == false) unawaited(kick(force: true));
    });
    return const OutboxStatus();
  }

  OutboxStore get _store => ref.read(outboxStoreProvider);

  Future<void> _load() async {
    final user = _userId;
    if (user == null) {
      state = const OutboxStatus();
      return;
    }
    try {
      // Remember whose changes these are, for sending in the background.
      if (await _store.owner() != user) await _store.setOwner(user);
      final entries = await _store.all(user);
      final ids = <String, String>{};
      for (final e in entries) {
        final local = e.entityId;
        if (isLocalId(local)) {
          final server = await _store.serverIdFor(local!);
          if (server != null) ids[local] = server;
        }
      }
      if (!ref.mounted || _userId != user) return;
      state = OutboxStatus(entries: entries, serverIds: ids);
      unawaited(kick());
    } catch (_) {
      // No phone database: changes are sent directly (see submit).
    }
  }

  /// Saves [entry] on the phone and tries to send it. Waits up to
  /// [OutboxConfig.firstAnswerWait] for the server:
  /// - accepted → [SentNow];
  /// - refused on this first try → the change is dropped and the [AppException] is thrown, so the
  ///   form shows the server's message exactly as before;
  /// - offline, slow or behind other waiting changes → [SavedOnPhone].
  Future<SubmitResult> submit(OutboxEntry entry) async {
    // Deleting a record that never reached the server: forget it and its changes.
    if (entry.isDelete &&
        isLocalId(entry.entityId) &&
        !state.serverIds.containsKey(entry.entityId)) {
      await _forget(entry.entityId!);
      return const SentNow(null);
    }
    await _loaded;
    final OutboxEntry saved;
    try {
      saved = await _store.add(entry);
    } catch (_) {
      // The phone database couldn't be opened: send it directly, the old way.
      return SentNow(await _sendDirect(entry));
    }
    state = state.copyWith(entries: [...state.entries, saved]);
    final waiter = _waiters[saved.id] = Completer<_Outcome>();
    unawaited(kick());
    final outcome = await waiter.future.timeout(
      ref.read(outboxConfigProvider).firstAnswerWait,
      onTimeout: () => const _Queued(),
    );
    _waiters.remove(saved.id);
    return switch (outcome) {
      _Sent(:final json) => SentNow(json),
      _Refused(:final error) => throw error,
      _Queued() => _savedOnPhone(saved),
    };
  }

  SavedOnPhone _savedOnPhone(OutboxEntry e) {
    // Android: sent by the phone as soon as it has a network, even if the app is closed.
    unawaited(ref.read(backgroundSyncProvider).whenOnline());
    return SavedOnPhone(e);
  }

  /// Sends what is waiting, if the server can be reached. Completes when this run (and any run
  /// asked for meanwhile) is over.
  ///
  /// After a server error the outbox pauses until its retry timer; [force] (the server answered
  /// again, "Send now", the app came back) sends straight away.
  Future<void> kick({bool force = false}) {
    if (force) _paused = false;
    final running = _run;
    if (running != null) {
      _again = true;
      return running;
    }
    return _run = _runLoop();
  }

  Future<void>? _run;

  /// Waiting for the retry timer after a server error (5xx, rate limit, still in progress).
  bool _paused = false;

  Future<void> _runLoop() async {
    await _loaded; // never send from a queue that is still being read
    try {
      do {
        _again = false;
        await _drain();
      } while (_again && ref.mounted);
    } finally {
      _run = null;
      if (ref.mounted && state.sending) state = state.copyWith(sending: false);
    }
  }

  Future<void> _drain() async {
    if (!ref.mounted || _userId == null) return;
    if (_paused) {
      _releaseWaiters();
      return;
    }
    if (!ref.read(networkHealthProvider).isOnline) {
      _releaseWaiters(); // offline: say "saved on this phone" at once
      return;
    }
    final blocked = <String>{};
    var changed = await _followConflicts();
    if (!ref.mounted) return;
    for (final e in List.of(state.entries)) {
      if (!ref.mounted) return;
      final key = e.entityId ?? e.id;
      if (e.state != OutboxState.pending) {
        blocked.add(key);
        continue;
      }
      if (blocked.contains(key)) continue;
      final resolved = await _resolveIds(e);
      if (resolved == null) {
        blocked.add(key); // its record isn't on the server yet
        continue;
      }
      state = state.copyWith(sending: true);
      AppException? error;
      Map<String, dynamic>? json;
      try {
        json = await _send(resolved);
      } on AppException catch (x) {
        error = x;
      }

      if (error == null) {
        await _accepted(e, json);
        changed = true;
        continue;
      }
      switch (error.kind) {
        case AppErrorKind.network || AppErrorKind.timeout:
          // Also when the request never reached the network layer that reports it.
          ref.read(networkHealthProvider.notifier).reportUnreachable();
          _releaseWaiters();
          if (changed) _refreshScreens();
          return; // the network monitor calls kick() when the server answers
        case AppErrorKind.unauthorized:
          _releaseWaiters();
          return; // the session ended: nothing more can be sent
        case AppErrorKind.server || AppErrorKind.rateLimited:
          await _later(e);
          if (changed) _refreshScreens();
          return;
        case AppErrorKind.conflict when error.code == inProgressCode:
          await _later(e);
          if (changed) _refreshScreens();
          return;
        case AppErrorKind.conflict when error.code == staleVersionCode:
          await _needsDecision(e, OutboxState.conflict, error);
          blocked.add(key);
          changed = true;
        default:
          await _needsDecision(e, OutboxState.refused, error);
          blocked.add(key);
          changed = true;
      }
    }
    _releaseWaiters();
    if (changed) _refreshScreens();
  }

  /// Path and body with every local id replaced by its server id; null while one is unknown.
  Future<OutboxEntry?> _resolveIds(OutboxEntry e) async {
    final ids = Map.of(state.serverIds);
    final locals = <String>{
      ..._localIdsIn(e.path),
      if (e.body != null) ..._localIdsIn(e.body.toString()),
    }..remove(e.isCreate ? e.entityId : null);
    for (final l in locals) {
      if (ids.containsKey(l)) continue;
      final server = await _store.serverIdFor(l);
      if (server == null) return null;
      ids[l] = server;
    }
    final ifMatch = e.ifMatch == chainedVersion
        ? _versions[e.entityId] ??
              (ids[e.entityId] == null ? null : _versions[ids[e.entityId]])
        : e.ifMatch;
    if (locals.isEmpty && ifMatch == e.ifMatch) return e;
    String swap(String s) {
      for (final l in locals) {
        s = s.replaceAll(l, ids[l]!);
      }
      return s;
    }

    Object? deep(Object? v) => switch (v) {
      String s => swap(s),
      Map<String, dynamic> m => {
        for (final x in m.entries) x.key: deep(x.value),
      },
      List<dynamic> l => [for (final x in l) deep(x)],
      _ => v,
    };
    return OutboxEntry(
      id: e.id,
      userId: e.userId,
      method: e.method,
      path: swap(e.path),
      body: e.body == null ? null : deep(e.body) as Map<String, dynamic>,
      ifMatch: ifMatch,
      entity: e.entity,
      entityId: e.entityId,
      label: e.label,
      createdAt: e.createdAt,
    );
  }

  static final _localRe = RegExp('$localIdPrefix[0-9a-f-]{36}');
  static Iterable<String> _localIdsIn(String s) =>
      _localRe.allMatches(s).map((m) => m.group(0)!);

  Future<Map<String, dynamic>?> _send(OutboxEntry e) async {
    try {
      return await ref.read(outboxTransportProvider)(e);
    } catch (x) {
      throw mapError(x is DioException && x.error != null ? x.error! : x);
    }
  }

  /// The old way, without the outbox (no phone database).
  Future<Map<String, dynamic>?> _sendDirect(OutboxEntry e) => _send(e);

  Future<void> _accepted(OutboxEntry e, Map<String, dynamic>? json) async {
    var ids = state.serverIds;
    final serverId = json?['id'];
    if (e.isCreate && serverId is String) {
      await _store.saveServerId(e.entityId!, serverId);
      ids = {...ids, e.entityId!: serverId};
    }
    final version = json?['updatedAt'];
    if (version is String && e.entityId != null) {
      _versions[e.entityId!] = version;
      if (ids[e.entityId] != null) _versions[ids[e.entityId]!] = version;
    }
    await _store.remove(e.id);
    await _deleteFile(e);
    state = state.copyWith(
      entries: state.entries.where((x) => x.id != e.id).toList(),
      serverIds: ids,
    );
    _complete(e.id, _Sent(json));
  }

  Future<void> _needsDecision(
    OutboxEntry e,
    OutboxState s,
    AppException error,
  ) async {
    final waiter = _waiters.remove(e.id);
    if (waiter != null && !waiter.isCompleted && s == OutboxState.refused) {
      // Refused on its first try while the form is still open: the form shows why.
      await _store.remove(e.id);
      await _deleteFile(e);
      state = state.copyWith(
        entries: state.entries.where((x) => x.id != e.id).toList(),
      );
      waiter.complete(_Refused(error));
      return;
    }
    final isConflict = s == OutboxState.conflict;
    // A new clash is a new conflict: its earlier server id (if any) is forgotten.
    final base = isConflict ? e.copyWith(clearConflict: true) : e;
    final updated = base.copyWith(
      state: s,
      attempts: e.attempts + 1,
      error: error.serverMessage ?? error.details.join(' '),
      conflictWith: isConflict ? error.conflict : null,
    );
    await _store.update(updated);
    _replace(updated);
    if (waiter != null && !waiter.isCompleted) waiter.complete(const _Queued());
    if (isConflict) await _reportConflict(updated);
  }

  // ---- V31: conflicts are reported to the server; VP Finance sees them all ----

  static const _reportable = {'transaction', 'todo'};

  /// Tells the server about a conflict (once per attempt: sent again it is the same conflict).
  Future<void> _reportConflict(OutboxEntry e) async {
    if (!_reportable.contains(e.entity) || e.conflictId != null) return;
    final serverId = isLocalId(e.entityId)
        ? state.serverIds[e.entityId]
        : e.entityId;
    try {
      final answer = await _send(
        _request(e, 'POST', '/sync-conflicts', {
          'clientChangeId': '${e.id}:${e.attempts}',
          'entityType': e.entity,
          'entityId': ?serverId,
          'label': e.label,
          'attempted': ?e.body,
          'changedById': ?e.changedById,
          'changedAt': ?e.conflictWith?['changedAt'],
        }),
      );
      final id = answer?['id'];
      if (id is String && ref.mounted) {
        final reported = (_find(e.id) ?? e).copyWith(conflictId: id);
        await _store.update(reported);
        _replace(reported);
      }
    } catch (_) {
      // Reported again the next time the outbox runs.
    }
  }

  /// Before sending: conflicts not reported yet are reported; decisions taken on the server (by
  /// VP Finance, or by the owner on another screen) are carried out here.
  Future<bool> _followConflicts() async {
    var changed = false;
    for (final e in List.of(state.entries)) {
      if (!ref.mounted) return changed;
      if (e.state != OutboxState.conflict) continue;
      final id = e.conflictId;
      if (id == null) {
        await _reportConflict(e);
        continue;
      }
      Map<String, dynamic>? c;
      try {
        c = await _send(_request(e, 'GET', '/sync-conflicts/$id'));
      } catch (_) {
        continue; // asked again next time
      }
      if (c?['status'] != 'RESOLVED') continue;
      changed = true;
      if (c?['resolution'] == 'APPLY_MINE') {
        await _reapply(e);
      } else {
        await _drop(e);
      }
    }
    return changed;
  }

  OutboxEntry _request(
    OutboxEntry e,
    String method,
    String path, [
    Map<String, dynamic>? body,
  ]) => OutboxEntry(
    id: '${e.id}-$method-${path.hashCode}',
    userId: e.userId,
    method: method,
    path: path,
    body: body,
    entity: e.entity,
    label: e.label,
    createdAt: e.createdAt,
  );

  /// Whether this user may apply their change over the newer version: over their own earlier
  /// change (another phone), or as VP Finance; over someone else's, VP Finance decides.
  bool canApplyMine(OutboxEntry e) {
    final me = ref.read(currentUserProvider);
    if (me == null) return false;
    return me.isVp || e.changedById == null || e.changedById == me.id;
  }

  Future<void> _later(OutboxEntry e) async {
    final updated = e.copyWith(attempts: e.attempts + 1);
    await _store.update(updated);
    _replace(updated);
    _releaseWaiters();
    _paused = true;
    _retry?.cancel();
    final base = ref.read(outboxConfigProvider).serverErrorRetry;
    _retry = Timer(
      base * updated.attempts.clamp(1, 8),
      () => kick(force: true),
    );
  }

  void _replace(OutboxEntry e) => state = state.copyWith(
    entries: [for (final x in state.entries) x.id == e.id ? e : x],
  );

  void _complete(String id, _Outcome o) {
    final w = _waiters.remove(id);
    if (w != null && !w.isCompleted) w.complete(o);
  }

  void _releaseWaiters() {
    for (final w in _waiters.values) {
      if (!w.isCompleted) w.complete(const _Queued());
    }
    _waiters.clear();
  }

  void _refreshScreens() => refreshAllWith(ref.invalidate);

  // ---- The user's decisions (sync screen) ----

  /// Send a refused change again (e.g. after the VP fixed a setting).
  Future<void> retry(String id) async {
    final e = _find(id);
    if (e == null) return;
    final updated = e.copyWith(state: OutboxState.pending, clearError: true);
    await _store.update(updated);
    _replace(updated);
    unawaited(kick(force: true));
  }

  /// Conflict: apply my change on top of the latest server version. With a reported conflict the
  /// decision goes to the server first (over someone else's change it is refused: VP Finance
  /// decides).
  Future<void> applyMineAgain(String id) async {
    final e = _find(id);
    if (e == null) return;
    if (e.conflictId != null) await _decide(e, 'APPLY_MINE');
    await _reapply(e);
  }

  /// Conflict: keep the server's version; my change is dropped.
  Future<void> keepTheirs(String id) async {
    final e = _find(id);
    if (e == null) return;
    if (e.conflictId != null) await _decide(e, 'KEEP_SERVER');
    await _drop(e);
  }

  Future<void> _decide(OutboxEntry e, String resolution) async {
    try {
      await _send(
        _request(e, 'POST', '/sync-conflicts/${e.conflictId}/resolve', {
          'resolution': resolution,
        }),
      );
    } on AppException catch (x) {
      // Already decided (by VP Finance meanwhile): its decision is carried out instead.
      if (x.kind == AppErrorKind.conflict) {
        await _followConflicts();
        throw const AppException(AppErrorKind.conflict);
      }
      rethrow;
    }
  }

  /// Send it again on the latest version (a new clash is a new conflict).
  Future<void> _reapply(OutboxEntry e) async {
    final resolved = await _resolveIds(e) ?? e;
    final current = await _send(_request(e, 'GET', resolved.path));
    final version = current?['updatedAt'];
    final updated = e.copyWith(
      state: OutboxState.pending,
      clearError: true,
      clearConflict: true,
      ifMatch: version is String ? version : null,
    );
    await _store.update(updated);
    _replace(updated);
    unawaited(kick(force: true));
  }

  Future<void> _drop(OutboxEntry e) async {
    await _store.remove(e.id);
    await _deleteFile(e);
    if (!ref.mounted) return;
    state = state.copyWith(
      entries: state.entries.where((x) => x.id != e.id).toList(),
    );
    _refreshScreens();
    unawaited(kick(force: true));
  }

  /// Drop a change (and, for a record created offline, everything after it on that record).
  Future<void> discard(String id) async {
    final e = _find(id);
    if (e == null) return;
    if (e.isCreate) {
      await _forget(e.entityId!);
    } else {
      await _store.remove(e.id);
      await _deleteFile(e);
      state = state.copyWith(
        entries: state.entries.where((x) => x.id != e.id).toList(),
      );
    }
    _refreshScreens();
    unawaited(kick()); // later changes to that record may go now
  }

  Future<void> _forget(String localId) async {
    final drop = state.entries.where((x) => x.entityId == localId).toList();
    for (final x in drop) {
      await _store.remove(x.id);
      await _deleteFile(x);
    }
    state = state.copyWith(
      entries: state.entries.where((x) => x.entityId != localId).toList(),
    );
  }

  /// The `If-Match` for a new edit of record [id] based on [version]: chained when another change
  /// to it is still waiting.
  String? ifMatchFor(String id, String? version) =>
      state.entries.any((e) => e.entityId == id) ? chainedVersion : version;

  /// A sent or dropped receipt's file is not kept.
  Future<void> _deleteFile(OutboxEntry e) async {
    final path = e.filePath;
    if (path == null) return;
    try {
      await ref.read(outboxFilesProvider).delete(path);
    } catch (_) {}
  }

  /// Sign-out: nothing of this user stays on the phone.
  Future<void> clearAll() async {
    try {
      await _store.clear();
      await ref.read(outboxFilesProvider).clear();
    } catch (_) {}
    _releaseWaiters();
    state = const OutboxStatus();
  }

  OutboxEntry? _find(String id) {
    for (final e in state.entries) {
      if (e.id == id) return e;
    }
    return null;
  }
}

/// The server list with the phone's waiting changes on top (V29): created records first,
/// edited ones as the phone shows them, deleted ones gone. A conflict shows the server's
/// version, marked; a refused change shows the user's version, marked.
List<T> overlayOutbox<T>(
  List<T> base,
  OutboxStatus outbox, {
  required String entity,
  required String Function(T) idOf,
  required T Function(Map<String, dynamic> preview, OutboxState state)
  fromPreview,
  required T Function(T item, OutboxState state) mark,
}) {
  final list = [...base];
  for (final e in outbox.of(entity)) {
    final local = e.entityId;
    final server = local == null ? null : outbox.serverIds[local];
    final i = list.indexWhere((t) {
      final id = idOf(t);
      return id == local || (server != null && id == server);
    });
    final keepServer =
        e.state == OutboxState.conflict ||
        (e.isDelete && e.state == OutboxState.refused);
    if (keepServer) {
      if (i >= 0) list[i] = mark(list[i], e.state);
      continue;
    }
    if (e.isDelete) {
      if (i >= 0) list.removeAt(i);
      continue;
    }
    final preview = e.preview;
    if (preview == null) continue;
    final item = fromPreview(preview, e.state);
    if (i >= 0) {
      list[i] = item;
    } else if (e.isCreate) {
      list.insert(0, item);
    }
  }
  return list;
}
