import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:finbardo/core/api/api_client.dart';
import 'package:finbardo/core/api/app_exception.dart';
import 'package:finbardo/features/auth/data/token_store.dart';
import 'package:flutter_test/flutter_test.dart';

/// A fake backend: access token "access-N" is valid only for the current N.
class FakeBackend implements HttpClientAdapter {
  int generation = 1;
  int refreshCalls = 0;
  bool refreshFails = false;

  /// V29: the refresh never reaches the server (offline, or the server is still asleep).
  bool refreshUnreachable = false;
  final List<String> seen = [];

  String get validAccess => 'access-$generation';

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? body,
    Future<void>? cancel,
  ) async {
    await Future<void>.delayed(
      const Duration(milliseconds: 5),
    ); // let requests overlap
    seen.add('${o.method} ${o.path} ${o.headers['Authorization'] ?? '-'}');
    if (o.path == '/auth/refresh') {
      refreshCalls++;
      await Future<void>.delayed(const Duration(milliseconds: 20));
      if (refreshUnreachable) {
        throw DioException.connectionError(
          requestOptions: o,
          reason: 'Network is unreachable',
        );
      }
      final sent = (o.data as Map)['refreshToken'];
      if (refreshFails || sent != 'refresh-$generation') {
        return _json(401, {'message': 'Invalid refresh token'});
      }
      generation++;
      return _json(200, {
        'accessToken': validAccess,
        'refreshToken': 'refresh-$generation',
        'expiresIn': 900,
      });
    }
    if (o.path == '/auth/login') {
      return _json(401, {'message': 'Invalid email or password'});
    }
    if (o.headers['Authorization'] != 'Bearer $validAccess') {
      return _json(401, {'message': 'Unauthorized'});
    }
    return _json(200, {'ok': o.path});
  }

  ResponseBody _json(int status, Object body) => ResponseBody.fromString(
    jsonEncode(body),
    status,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );

  @override
  void close({bool force = false}) {}
}

void main() {
  late FakeBackend backend;
  late MemoryTokenStore tokens;
  late int expiredCalls;
  late Dio dio;

  setUp(() {
    backend = FakeBackend();
    // Stored access token is stale: the server is already at generation 1 but we hold "access-0".
    tokens = MemoryTokenStore(
      const Tokens(accessToken: 'access-0', refreshToken: 'refresh-1'),
    );
    expiredCalls = 0;
    dio = createApiClient(
      baseUrl: Uri.parse('http://test'),
      tokens: tokens,
      onSessionExpired: () => expiredCalls++,
      adapter: backend,
    );
  });

  Future<Object?> get(String path) => guardApi(
    () async => (await dio.get<Map<String, dynamic>>(path)).data!['ok'],
  );

  test('adds the bearer token', () async {
    tokens = MemoryTokenStore(
      const Tokens(accessToken: 'access-1', refreshToken: 'refresh-1'),
    );
    dio = createApiClient(
      baseUrl: Uri.parse('http://test'),
      tokens: tokens,
      onSessionExpired: () {},
      adapter: backend,
    );
    expect(await get('/a'), '/a');
    expect(backend.seen.single, 'GET /a Bearer access-1');
    expect(backend.refreshCalls, 0);
  });

  test('renewed by the background check (another isolate): the app uses the saved keys and never reuses the retired one', () async {
    final shared = _SharedStore(
      const Tokens(accessToken: 'access-1', refreshToken: 'refresh-1'),
    );
    dio = createApiClient(
      baseUrl: Uri.parse('http://test'),
      tokens: shared,
      onSessionExpired: () => expiredCalls++,
      adapter: backend,
    );
    expect(await get('/before'), '/before');
    // The background isolate renews: the server rotates, storage gets the new pair,
    // this isolate's memory still holds the old one.
    backend.generation = 2;
    shared.writeFromAnotherIsolate(
      const Tokens(accessToken: 'access-2', refreshToken: 'refresh-2'),
    );
    expect(await get('/save'), '/save');
    expect(backend.refreshCalls, 0); // no second renewal with the retired key
    expect(expiredCalls, 0); // still signed in
    expect(shared.cached!.accessToken, 'access-2');
  });

  test('5 concurrent 401s trigger exactly ONE refresh, then all are retried and succeed', () async {
    final results = await Future.wait([
      for (var i = 0; i < 5; i++) get('/r$i'),
    ]);
    expect(results, [for (var i = 0; i < 5; i++) '/r$i']);
    expect(backend.refreshCalls, 1);
    expect(tokens.cached!.accessToken, 'access-2');
    expect(tokens.cached!.refreshToken, 'refresh-2');
    expect(expiredCalls, 0);
  });

  test('a request after the refresh uses the new token directly', () async {
    await get('/first');
    backend.seen.clear();
    await get('/second');
    expect(backend.seen, ['GET /second Bearer access-2']);
    expect(backend.refreshCalls, 1);
  });

  test('failed refresh: tokens cleared, session expired once, requests fail as unauthorized', () async {
    backend.refreshFails = true;
    final results = await Future.wait([
      for (var i = 0; i < 3; i++)
        get('/r$i').then<Object?>((v) => v, onError: (Object e) => e),
    ]);
    for (final r in results) {
      expect(
        r,
        isA<AppException>().having(
          (e) => e.kind,
          'kind',
          AppErrorKind.unauthorized,
        ),
      );
    }
    expect(backend.refreshCalls, 1);
    expect(expiredCalls, 1);
    expect(tokens.cached, isNull);
  });

  test('V29: a refresh that never reaches the server keeps the session (no sign-out)', () async {
    backend.refreshUnreachable = true;
    final results = await Future.wait([
      for (var i = 0; i < 3; i++)
        get('/r$i').then<Object?>((v) => v, onError: (Object e) => e),
    ]);
    for (final r in results) {
      expect(
        r,
        isA<AppException>().having((e) => e.kind, 'kind', AppErrorKind.network),
      );
    }
    expect(backend.refreshCalls, 1);
    expect(expiredCalls, 0);
    expect(tokens.cached?.refreshToken, 'refresh-1');

    // Back online: the same tokens renew normally.
    backend.refreshUnreachable = false;
    expect(await get('/after'), '/after');
    expect(expiredCalls, 0);
  });

  test('a 401 from /auth/login never triggers a refresh', () async {
    await expectLater(
      guardApi(
        () => dio.post<void>(
          '/auth/login',
          data: {'email': 'a@b.c', 'password': 'x'},
        ),
      ),
      throwsA(
        isA<AppException>().having(
          (e) => e.serverMessage,
          'message',
          'Invalid email or password',
        ),
      ),
    );
    expect(backend.refreshCalls, 0);
    expect(backend.seen.single, 'POST /auth/login -'); // no token sent to login
  });

  test(
    'a retried request that is still 401 is not refreshed again (no loop)',
    () async {
      tokens = MemoryTokenStore(
        const Tokens(accessToken: 'access-0', refreshToken: 'refresh-1'),
      );
      final broken = _AlwaysUnauthorized(backend);
      dio = createApiClient(
        baseUrl: Uri.parse('http://test'),
        tokens: tokens,
        onSessionExpired: () {},
        adapter: broken,
      );
      await expectLater(get('/x'), throwsA(isA<AppException>()));
      expect(backend.refreshCalls, 1);
    },
  );
}

/// Refresh works, but the resource always answers 401.
class _AlwaysUnauthorized implements HttpClientAdapter {
  _AlwaysUnauthorized(this.inner);
  final FakeBackend inner;
  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? b,
    Future<void>? c,
  ) async {
    if (o.path == '/auth/refresh') return inner.fetch(o, b, c);
    return ResponseBody.fromString(
      '{"message":"nope"}',
      401,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// Secure storage seen from two isolates: each keeps its own memory copy ([cached]),
/// [read] goes back to the shared storage.
class _SharedStore implements TokenStore {
  _SharedStore(Tokens t) : _storage = t, _memory = t;
  Tokens? _storage;
  Tokens? _memory;

  void writeFromAnotherIsolate(Tokens t) => _storage = t;

  @override
  Tokens? get cached => _memory;
  @override
  Future<Tokens?> read() async => _memory = _storage;
  @override
  Future<void> write(Tokens t) async => _memory = _storage = t;
  @override
  Future<void> clear() async => _memory = _storage = null;
}
