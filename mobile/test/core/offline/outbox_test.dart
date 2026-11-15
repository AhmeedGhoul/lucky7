// V29: the outbox keeps changes made on the phone and sends them, in order, exactly once.
import 'dart:async';

import 'package:dio/dio.dart';
import 'package:fake_async/fake_async.dart';
import 'package:finbardo/core/api/app_exception.dart';
import 'package:finbardo/core/config/server_address.dart';
import 'package:finbardo/core/offline/local_database.dart';
import 'package:finbardo/core/offline/network_health.dart';
import 'package:finbardo/core/offline/outbox.dart';
import 'package:finbardo/core/offline/outbox_controller.dart';
import 'package:finbardo/features/auth/domain/session.dart';
import 'package:finbardo/features/auth/domain/user.dart';
import 'package:finbardo/features/auth/presentation/session_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const me = User(
  id: 'u1',
  email: 'vp@x.org',
  fullName: 'VP Finance',
  role: Role.vpFinance,
);

class SignedInSession extends SessionController {
  @override
  SessionState build() => const SignedIn(me);
}

/// The server, scripted: records every request; [answer] decides each one.
class FakeServer {
  final sent = <OutboxEntry>[];
  FutureOr<Map<String, dynamic>?> Function(OutboxEntry e) answer = (e) =>
      e.method == 'POST'
      ? {'id': 'srv-${e.id.substring(0, 4)}', 'updatedAt': 'v1'}
      : {'id': e.path.split('/').last, 'updatedAt': 'v2'};

  Future<Map<String, dynamic>?> call(OutboxEntry e) async {
    sent.add(e);
    return answer(e);
  }
}

DioException httpError(int status, {String? code, String message = 'No'}) =>
    DioException(
      requestOptions: RequestOptions(path: '/x'),
      type: DioExceptionType.badResponse,
      response: Response(
        requestOptions: RequestOptions(path: '/x'),
        statusCode: status,
        data: {'statusCode': status, 'message': message, 'code': ?code},
      ),
    );

DioException noConnection() => DioException.connectionError(
  requestOptions: RequestOptions(path: '/x'),
  reason: 'offline',
);

class FixedHealth extends NetworkHealthMonitor {
  FixedHealth(this.initial);
  final Reachability initial;
  @override
  NetworkHealth build() => NetworkHealth(initial);
  void set(Reachability r) => state = NetworkHealth(r);
}

void main() {
  late FakeServer server;
  late OutboxStore store;

  ProviderContainer make({
    Reachability start = Reachability.online,
    Duration wait = const Duration(seconds: 4),
  }) {
    final c = ProviderContainer(
      overrides: [
        sessionProvider.overrideWith(SignedInSession.new),
        outboxStoreProvider.overrideWithValue(store),
        outboxTransportProvider.overrideWithValue(server.call),
        outboxConfigProvider.overrideWithValue(
          OutboxConfig(
            firstAnswerWait: wait,
            serverErrorRetry: const Duration(seconds: 15),
          ),
        ),
        networkHealthProvider.overrideWith(() => FixedHealth(start)),
        defaultServerAddressProvider.overrideWithValue(
          Uri.parse('https://lucky7.example.com'),
        ),
        serverAddressStoreProvider.overrideWithValue(
          MemoryServerAddressStore(),
        ),
      ],
    );
    addTearDown(c.dispose);
    c.listen(outboxProvider, (_, _) {});
    return c;
  }

  OutboxEntry change(
    String method,
    String path, {
    String? entityId,
    Map<String, dynamic>? body,
    String? ifMatch,
  }) => OutboxEntry.create(
    userId: me.id,
    method: method,
    path: path,
    entity: 'todo',
    entityId: entityId,
    body: body,
    ifMatch: ifMatch,
    label: '$method $path',
  );

  void goOnline(ProviderContainer c) =>
      (c.read(networkHealthProvider.notifier) as FixedHealth).set(
        Reachability.online,
      );

  Future<void> settle() async {
    for (var i = 0; i < 20; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  setUp(() {
    server = FakeServer();
    store = MemoryOutboxStore();
  });

  test(
    'online: sent at once with its own Idempotency-Key, nothing left waiting',
    () async {
      final c = make();
      final e = change(
        'POST',
        '/todos',
        entityId: newLocalId(),
        body: {'title': 'A'},
      );
      final r = await c.read(outboxProvider.notifier).submit(e);
      expect(r, isA<SentNow>());
      expect((r as SentNow).json?['id'], startsWith('srv-'));
      expect(server.sent.single.id, e.id); // the key the server stores
      expect(c.read(outboxProvider).isEmpty, isTrue);
      expect(await store.all(me.id), isEmpty);
    },
  );

  test('offline: saved on the phone at once, then sent in order when the server answers', () async {
    final c = make(start: Reachability.offline);
    final outbox = c.read(outboxProvider.notifier);
    final a = await outbox.submit(
      change('PATCH', '/todos/t1', entityId: 't1', body: {'n': 1}),
    );
    final b = await outbox.submit(
      change('PATCH', '/todos/t2', entityId: 't2', body: {'n': 2}),
    );
    expect(a, isA<SavedOnPhone>());
    expect(b, isA<SavedOnPhone>());
    expect(server.sent, isEmpty);
    expect(c.read(outboxProvider).waiting, 2);

    goOnline(c);
    await settle();
    expect(server.sent.map((e) => e.path), ['/todos/t1', '/todos/t2']);
    expect(c.read(outboxProvider).isEmpty, isTrue);
  });

  test('a lost answer: sent again later with the SAME key (the server answers from what it stored)', () async {
    final c = make();
    var calls = 0;
    server.answer = (e) {
      calls++;
      if (calls == 1) throw noConnection(); // saved on the server, answer lost
      return {'id': 't1', 'updatedAt': 'v2'};
    };
    final e = change('PATCH', '/todos/t1', entityId: 't1', body: {'x': 1});
    final r = await c.read(outboxProvider.notifier).submit(e);
    expect(r, isA<SavedOnPhone>());
    // The lost connection marked the server out of reach; it answers again.
    goOnline(c);
    await settle();
    expect(server.sent.map((s) => s.id), [e.id, e.id]);
    expect(c.read(outboxProvider).isEmpty, isTrue);
  });

  test(
    'refused on the first try: the form gets the error, nothing is kept',
    () async {
      final c = make();
      server.answer = (_) => throw httpError(400, message: 'title is required');
      await expectLater(
        c
            .read(outboxProvider.notifier)
            .submit(change('POST', '/todos', entityId: newLocalId())),
        throwsA(
          isA<AppException>()
              .having((x) => x.kind, 'kind', AppErrorKind.validation)
              .having((x) => x.serverMessage, 'message', 'title is required'),
        ),
      );
      expect(c.read(outboxProvider).isEmpty, isTrue);
    },
  );

  test('refused later: kept with the reason; later changes to that record wait, others go', () async {
    final c = make(start: Reachability.offline);
    final outbox = c.read(outboxProvider.notifier);
    await outbox.submit(change('PATCH', '/todos/t1', entityId: 't1'));
    await outbox.submit(change('PATCH', '/todos/t1', entityId: 't1'));
    await outbox.submit(change('PATCH', '/todos/t2', entityId: 't2'));
    server.answer = (e) => e.path == '/todos/t1'
        ? throw httpError(403, message: 'Only VP Finance can reassign')
        : {'id': 't2', 'updatedAt': 'v2'};

    goOnline(c);
    await settle();
    final s = c.read(outboxProvider);
    expect(server.sent.map((e) => e.path), ['/todos/t1', '/todos/t2']);
    expect(s.entries.length, 2);
    expect(s.entries.first.state, OutboxState.refused);
    expect(s.entries.first.error, 'Only VP Finance can reassign');
    expect(s.entries.last.state, OutboxState.pending); // waits for the decision
    expect(s.needAttention, 1);

    // Discarding the refused change lets the next one go.
    server.answer = (_) => {'id': 't1', 'updatedAt': 'v3'};
    await outbox.discard(s.entries.first.id);
    await settle();
    expect(c.read(outboxProvider).isEmpty, isTrue);
  });

  test('conflict (STALE_VERSION): the server wins until the user re-applies on the latest version', () async {
    final c = make(start: Reachability.offline);
    final outbox = c.read(outboxProvider.notifier);
    await outbox.submit(
      change(
        'PATCH',
        '/todos/t1',
        entityId: 't1',
        ifMatch: 'v1',
        body: {'title': 'Mine'},
      ),
    );
    server.answer = (e) => e.ifMatch == 'v1'
        ? throw httpError(409, code: staleVersionCode, message: 'changed')
        : e.method == 'GET'
        ? {'id': 't1', 'updatedAt': 'v7', 'title': 'Theirs'}
        : {'id': 't1', 'updatedAt': 'v8', 'title': 'Mine'};

    goOnline(c);
    await settle();
    final entry = c.read(outboxProvider).entries.single;
    expect(entry.state, OutboxState.conflict);

    await outbox.applyMineAgain(entry.id);
    await settle();
    expect(server.sent.last.method, 'PATCH');
    expect(server.sent.last.ifMatch, 'v7');
    expect(c.read(outboxProvider).isEmpty, isTrue);
  });

  test('created offline then edited offline: the edit uses the server id and the version the create got', () async {
    final c = make(start: Reachability.offline);
    final outbox = c.read(outboxProvider.notifier);
    final local = newLocalId();
    await outbox.submit(
      change('POST', '/todos', entityId: local, body: {'title': 'A'}),
    );
    final ifMatch = outbox.ifMatchFor(local, null);
    expect(ifMatch, chainedVersion);
    await outbox.submit(
      change(
        'PATCH',
        '/todos/$local',
        entityId: local,
        ifMatch: ifMatch,
        body: {'title': 'B'},
      ),
    );
    server.answer = (e) => e.method == 'POST'
        ? {'id': '11111111-1111-4111-8111-111111111111', 'updatedAt': 'v1'}
        : {'id': '11111111-1111-4111-8111-111111111111', 'updatedAt': 'v2'};

    goOnline(c);
    await settle();
    expect(server.sent.map((e) => '${e.method} ${e.path}'), [
      'POST /todos',
      'PATCH /todos/11111111-1111-4111-8111-111111111111',
    ]);
    expect(server.sent.last.ifMatch, 'v1');
    expect(
      await store.serverIdFor(local),
      '11111111-1111-4111-8111-111111111111',
    );
  });

  test('deleting a record that never reached the server forgets it: nothing is sent', () async {
    final c = make(start: Reachability.offline);
    final outbox = c.read(outboxProvider.notifier);
    final local = newLocalId();
    await outbox.submit(change('POST', '/todos', entityId: local));
    await outbox.submit(change('PATCH', '/todos/$local', entityId: local));
    final r = await outbox.submit(
      change('DELETE', '/todos/$local', entityId: local),
    );
    expect(r, isA<SentNow>());
    expect(c.read(outboxProvider).isEmpty, isTrue);
    goOnline(c);
    await settle();
    expect(server.sent, isEmpty);
  });

  test('a server error (5xx) keeps it waiting and tries again later', () {
    fakeAsync((async) {
      final c = make(wait: const Duration(seconds: 1));
      var fail = true;
      server.answer = (_) =>
          fail ? throw httpError(500) : {'id': 't1', 'updatedAt': 'v2'};
      unawaited(
        c
            .read(outboxProvider.notifier)
            .submit(change('PATCH', '/todos/t1', entityId: 't1')),
      );
      async.flushMicrotasks();
      expect(server.sent.length, 1);
      expect(c.read(outboxProvider).waiting, 1);

      fail = false;
      async.elapse(const Duration(seconds: 16));
      expect(server.sent.length, 2);
      expect(c.read(outboxProvider).isEmpty, isTrue);
    });
  });

  test(
    '"still being saved" (409 in progress) is not a refusal: it is tried again',
    () {
      fakeAsync((async) {
        final c = make(wait: const Duration(seconds: 1));
        var first = true;
        server.answer = (_) {
          if (first) {
            first = false;
            throw httpError(409, code: inProgressCode);
          }
          return {'id': 't1', 'updatedAt': 'v2'};
        };
        unawaited(
          c
              .read(outboxProvider.notifier)
              .submit(change('PATCH', '/todos/t1', entityId: 't1')),
        );
        async.flushMicrotasks();
        expect(
          c.read(outboxProvider).entries.single.state,
          OutboxState.pending,
        );
        async.elapse(const Duration(seconds: 16));
        expect(c.read(outboxProvider).isEmpty, isTrue);
      });
    },
  );

  test(
    'changes survive closing the app and are sent at the next start',
    () async {
      final first = make(start: Reachability.offline);
      await first
          .read(outboxProvider.notifier)
          .submit(change('PATCH', '/todos/t1', entityId: 't1'));
      first.dispose();

      final next = make();
      await settle();
      expect(server.sent.single.path, '/todos/t1');
      expect(next.read(outboxProvider).isEmpty, isTrue);
    },
  );

  group('lists show the waiting changes', () {
    OutboxEntry e(
      String method,
      String id,
      OutboxState s, {
      Map<String, dynamic>? preview,
    }) => OutboxEntry(
      id: '$method-$id',
      userId: me.id,
      method: method,
      path: '/todos/$id',
      entity: 'todo',
      entityId: id,
      label: '',
      createdAt: DateTime(2026),
      state: s,
      preview: preview,
    );

    List<String> view(List<String> base, List<OutboxEntry> entries) =>
        overlayOutbox<String>(
          base,
          OutboxStatus(entries: entries),
          entity: 'todo',
          idOf: (t) => t.split(':').first,
          fromPreview: (j, s) => '${j['id']}:${j['v']}:${s.name}',
          mark: (t, s) => '$t:${s.name}',
        );

    test('created on top, edited in place, deleted gone', () {
      final local = newLocalId();
      expect(
        view(
          ['a:1', 'b:1', 'c:1'],
          [
            OutboxEntry(
              id: 'p',
              userId: me.id,
              method: 'POST',
              path: '/todos',
              entity: 'todo',
              entityId: local,
              label: '',
              createdAt: DateTime(2026),
              preview: {'id': local, 'v': 0},
            ),
            e('PATCH', 'a', OutboxState.pending, preview: {'id': 'a', 'v': 2}),
            e('DELETE', 'b', OutboxState.pending),
          ],
        ),
        ['$local:0:pending', 'a:2:pending', 'c:1'],
      );
    });

    test('a conflict shows the server version, marked; a refused edit shows mine, marked', () {
      expect(
        view(
          ['a:1', 'b:1'],
          [
            e('PATCH', 'a', OutboxState.conflict, preview: {'id': 'a', 'v': 2}),
            e('PATCH', 'b', OutboxState.refused, preview: {'id': 'b', 'v': 2}),
          ],
        ),
        ['a:1:conflict', 'b:2:refused'],
      );
    });
  });

  test(
    'the phone database keeps the queue in order, with its local ids',
    () async {
      sqfliteFfiInit();
      final db = LocalDatabase.open(
        factory: databaseFactoryFfi,
        path: inMemoryDatabasePath,
      );
      addTearDown(() async => (await db).close());
      final s = SqliteOutboxStore(() => db);
      final a = await s.add(
        change(
          'POST',
          '/todos',
          entityId: newLocalId(),
          body: {'amount': '798.180'},
        ),
      );
      final b = await s.add(
        change('PATCH', '/todos/t1', entityId: 't1', ifMatch: 'v1'),
      );
      await s.update(b.copyWith(state: OutboxState.refused, error: 'No'));
      final all = await s.all(me.id);
      expect(all.map((x) => x.id), [a.id, b.id]);
      expect(all.first.body, {
        'amount': '798.180',
      }); // money stays an exact string
      expect(all.last.state, OutboxState.refused);
      expect(all.last.error, 'No');
      expect(await s.all('someone-else'), isEmpty);

      await s.saveServerId(a.entityId!, 'srv-1');
      expect(await s.serverIdFor(a.entityId!), 'srv-1');
      await s.remove(a.id);
      expect((await s.all(me.id)).single.id, b.id);
      await s.clear();
      expect(await s.all(me.id), isEmpty);
      expect(await s.serverIdFor(a.entityId!), isNull);
    },
  );

  group('V31 conflicts are reported; decisions are carried out', () {
    Map<String, dynamic> stale(String byId, String byName) => {
      'statusCode': 409,
      'message': 'changed',
      'code': staleVersionCode,
      'conflict': {
        'changedBy': {'id': byId, 'fullName': byName},
        'changedAt': '2026-11-15T09:00:00.000Z',
      },
    };

    DioException staleError(String byId, String byName) => DioException(
      requestOptions: RequestOptions(path: '/x'),
      type: DioExceptionType.badResponse,
      response: Response(
        requestOptions: RequestOptions(path: '/x'),
        statusCode: 409,
        data: stale(byId, byName),
      ),
    );

    test('a clash is reported with who saved the newer version; the server id is kept', () async {
      final c = make(start: Reachability.offline);
      await c
          .read(outboxProvider.notifier)
          .submit(
            change(
              'PATCH',
              '/todos/t1',
              entityId: 't1',
              ifMatch: 'v1',
              body: {'title': 'Mine'},
            ),
          );
      server.answer = (e) => e.path == '/sync-conflicts'
          ? {'id': 'sc-1'}
          : throw staleError('u-lina', 'Lina FM');
      goOnline(c);
      await settle();
      final e = c.read(outboxProvider).entries.single;
      expect(e.state, OutboxState.conflict);
      expect(e.changedByName, 'Lina FM');
      expect(e.conflictId, 'sc-1');
      final report = server.sent.firstWhere((x) => x.path == '/sync-conflicts');
      expect(report.body, containsPair('changedById', 'u-lina'));
      expect(report.body, containsPair('entityType', 'todo'));
      expect(report.body?['clientChangeId'], '${e.id}:1');
      // [me] is VP Finance: may apply over anyone's change.
      expect(c.read(outboxProvider.notifier).canApplyMine(e), isTrue);
    });

    test('VP Finance decided "keep the current version": the phone drops its change', () async {
      final c = make(start: Reachability.offline);
      await c
          .read(outboxProvider.notifier)
          .submit(change('PATCH', '/todos/t1', entityId: 't1', ifMatch: 'v1'));
      var decided = false;
      server.answer = (e) {
        if (e.path == '/sync-conflicts') return {'id': 'sc-2'};
        if (e.path == '/sync-conflicts/sc-2') {
          return {
            'id': 'sc-2',
            'status': decided ? 'RESOLVED' : 'OPEN',
            'resolution': 'KEEP_SERVER',
          };
        }
        throw staleError('u-lina', 'Lina FM');
      };
      goOnline(c);
      await settle();
      expect(c.read(outboxProvider).entries.single.state, OutboxState.conflict);

      decided = true;
      await c.read(outboxProvider.notifier).kick();
      await settle();
      expect(c.read(outboxProvider).isEmpty, isTrue);
    });

    test('VP Finance decided "apply": the phone sends its change again on the latest version', () async {
      final c = make(start: Reachability.offline);
      await c
          .read(outboxProvider.notifier)
          .submit(
            change(
              'PATCH',
              '/todos/t1',
              entityId: 't1',
              ifMatch: 'v1',
              body: {'title': 'Mine'},
            ),
          );
      var decided = false;
      server.answer = (e) {
        if (e.path == '/sync-conflicts') return {'id': 'sc-3'};
        if (e.path == '/sync-conflicts/sc-3') {
          return {
            'id': 'sc-3',
            'status': decided ? 'RESOLVED' : 'OPEN',
            'resolution': 'APPLY_MINE',
          };
        }
        if (e.method == 'GET') return {'id': 't1', 'updatedAt': 'v9'};
        if (e.ifMatch == 'v1') throw staleError('u-lina', 'Lina FM');
        return {'id': 't1', 'updatedAt': 'v10'};
      };
      goOnline(c);
      await settle();
      decided = true;
      await c.read(outboxProvider.notifier).kick();
      await settle();
      final patches = server.sent.where((x) => x.method == 'PATCH').toList();
      expect(patches.map((x) => x.ifMatch), ['v1', 'v9']);
      expect(patches.last.body, {'title': 'Mine'});
      expect(c.read(outboxProvider).isEmpty, isTrue);
    });

    test('"Keep their version" on the phone tells the server, then drops the change', () async {
      final c = make(start: Reachability.offline);
      await c
          .read(outboxProvider.notifier)
          .submit(change('PATCH', '/todos/t1', entityId: 't1', ifMatch: 'v1'));
      server.answer = (e) {
        if (e.path == '/sync-conflicts') return {'id': 'sc-4'};
        if (e.path == '/sync-conflicts/sc-4')
          return {'id': 'sc-4', 'status': 'OPEN'};
        if (e.path == '/sync-conflicts/sc-4/resolve')
          return {'id': 'sc-4', 'status': 'RESOLVED'};
        throw staleError('u-lina', 'Lina FM');
      };
      goOnline(c);
      await settle();
      final id = c.read(outboxProvider).entries.single.id;
      await c.read(outboxProvider.notifier).keepTheirs(id);
      expect(
        server.sent
            .where((x) => x.path == '/sync-conflicts/sc-4/resolve')
            .single
            .body,
        {'resolution': 'KEEP_SERVER'},
      );
      expect(c.read(outboxProvider).isEmpty, isTrue);
    });
  });
}
