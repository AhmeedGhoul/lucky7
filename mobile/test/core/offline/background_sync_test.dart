// V29 step 5: the outbox is sent without the app on screen (Android WorkManager; iOS extra time
// and background refresh), only for the user who was signed in on this phone.
import 'package:dio/dio.dart';
import 'package:fake_async/fake_async.dart';
import 'package:finbardo/core/offline/background_sync.dart';
import 'package:finbardo/core/offline/network_health.dart';
import 'package:finbardo/core/offline/outbox.dart';
import 'package:finbardo/core/offline/outbox_controller.dart';
import 'package:finbardo/features/auth/data/token_store.dart';
import 'package:finbardo/features/auth/domain/session.dart';
import 'package:finbardo/features/auth/domain/user.dart';
import 'package:finbardo/features/auth/presentation/session_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const me = User(
  id: 'u1',
  email: 'vp@x.org',
  fullName: 'VP',
  role: Role.vpFinance,
);

class SignedInSession extends SessionController {
  @override
  SessionState build() => const SignedIn(me);
}

class RecordingSync implements BackgroundSync {
  final calls = <String>[];
  @override
  Future<void> whenOnline() async => calls.add('whenOnline');
  @override
  Future<void> onLeave() async => calls.add('onLeave');
  @override
  Future<void> start() async => calls.add('start');
  @override
  Future<void> stop() async => calls.add('stop');
}

class FixedHealth extends NetworkHealthMonitor {
  FixedHealth(this.initial);
  final Reachability initial;
  @override
  NetworkHealth build() => NetworkHealth(initial);
}

OutboxEntry change(String userId, String path) => OutboxEntry.create(
  userId: userId,
  method: 'PATCH',
  path: path,
  entity: 'todo',
  entityId: path.split('/').last,
  label: path,
);

DioException noConnection() => DioException.connectionError(
  requestOptions: RequestOptions(path: '/x'),
  reason: 'offline',
);

void main() {
  final base = Uri.parse('https://lucky7.example.com');
  const tokens = Tokens(accessToken: 'a', refreshToken: 'r');

  group('sending in the background', () {
    test("sends the signed-in user's waiting changes, in order", () async {
      final store = MemoryOutboxStore();
      await store.setOwner('u1');
      await store.add(change('u1', '/todos/t1'));
      await store.add(change('u1', '/todos/t2'));
      final sent = <String>[];
      final ok = await sendOutboxInBackground(
        base: base,
        store: store,
        tokens: MemoryTokenStore(tokens),
        overrides: [
          outboxTransportProvider.overrideWithValue((e) async {
            sent.add(e.path);
            return {'id': 'x', 'updatedAt': 'v2'};
          }),
        ],
      );
      expect(ok, isTrue);
      expect(sent, ['/todos/t1', '/todos/t2']);
      expect(await store.all('u1'), isEmpty);
    });

    test("never sends another user's changes with this session", () async {
      final store = MemoryOutboxStore();
      await store.setOwner('u1');
      await store.add(change('someone-else', '/todos/t9'));
      var calls = 0;
      await sendOutboxInBackground(
        base: base,
        store: store,
        tokens: MemoryTokenStore(tokens),
        overrides: [
          outboxTransportProvider.overrideWithValue((e) async {
            calls++;
            return null;
          }),
        ],
      );
      expect(calls, 0);
      expect(await store.all('someone-else'), hasLength(1));
    });

    test('signed out (no owner or no session): nothing runs', () async {
      final store = MemoryOutboxStore();
      await store.add(change('u1', '/todos/t1'));
      var calls = 0;
      Future<Map<String, dynamic>?> count(OutboxEntry e) async {
        calls++;
        return null;
      }

      expect(
        await sendOutboxInBackground(
          base: base,
          store: store,
          tokens: MemoryTokenStore(tokens),
          overrides: [outboxTransportProvider.overrideWithValue(count)],
        ),
        isTrue,
      );
      await store.setOwner('u1');
      expect(
        await sendOutboxInBackground(
          base: base,
          store: store,
          tokens: MemoryTokenStore(),
          overrides: [outboxTransportProvider.overrideWithValue(count)],
        ),
        isTrue,
      );
      expect(calls, 0);
    });

    test(
      'server out of reach: kept, and false so Android tries again later',
      () async {
        final store = MemoryOutboxStore();
        await store.setOwner('u1');
        await store.add(change('u1', '/todos/t1'));
        final ok = await sendOutboxInBackground(
          base: base,
          store: store,
          tokens: MemoryTokenStore(tokens),
          overrides: [
            outboxTransportProvider.overrideWithValue(
              (_) async => throw noConnection(),
            ),
          ],
        );
        expect(ok, isFalse);
        expect(await store.all('u1'), hasLength(1));
      },
    );
  });

  group('in the app', () {
    late MemoryOutboxStore store;
    late RecordingSync sync;

    ProviderContainer make({
      required Reachability start,
      OutboxTransport? send,
    }) {
      final c = ProviderContainer(
        overrides: [
          sessionProvider.overrideWith(SignedInSession.new),
          outboxStoreProvider.overrideWithValue(store),
          backgroundSyncProvider.overrideWithValue(sync),
          networkHealthProvider.overrideWith(() => FixedHealth(start)),
          outboxConfigProvider.overrideWithValue(
            const OutboxConfig(
              firstAnswerWait: Duration(seconds: 1),
              serverErrorRetry: Duration(seconds: 15),
            ),
          ),
          if (send != null) outboxTransportProvider.overrideWithValue(send),
        ],
      );
      addTearDown(c.dispose);
      c.listen(outboxProvider, (_, _) {});
      return c;
    }

    setUp(() {
      store = MemoryOutboxStore();
      sync = RecordingSync();
    });

    test(
      'remembers whose changes these are, for the background task',
      () async {
        final c = make(start: Reachability.online);
        await c.read(outboxProvider.notifier).loaded;
        expect(await store.owner(), 'u1');
      },
    );

    test('a change kept on the phone asks Android to send it as soon as there is a network', () async {
      final c = make(start: Reachability.offline);
      final r = await c
          .read(outboxProvider.notifier)
          .submit(change('u1', '/todos/t1'));
      expect(r, isA<SavedOnPhone>());
      expect(sync.calls, ['whenOnline']);
    });

    test('after a server error it waits for the retry instead of hammering the server', () {
      fakeAsync((async) {
        final sent = <String>[];
        var fail = true;
        final c = make(
          start: Reachability.online,
          send: (e) async {
            sent.add(e.path);
            if (fail) {
              throw DioException(
                requestOptions: RequestOptions(path: e.path),
                type: DioExceptionType.badResponse,
                response: Response(
                  requestOptions: RequestOptions(path: e.path),
                  statusCode: 503,
                ),
              );
            }
            return {'id': 'x', 'updatedAt': 'v2'};
          },
        );
        final outbox = c.read(outboxProvider.notifier);
        outbox.submit(change('u1', '/todos/t1'));
        async.flushMicrotasks();
        outbox.submit(change('u1', '/todos/t2'));
        async.elapse(const Duration(seconds: 2));
        expect(sent, ['/todos/t1']); // paused: t2 waits too

        fail = false;
        async.elapse(const Duration(seconds: 15));
        expect(sent, ['/todos/t1', '/todos/t1', '/todos/t2']);
        expect(c.read(outboxProvider).isEmpty, isTrue);
      });
    });
  });
}
