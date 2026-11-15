// V29: reads are answered from the phone's saved copy when the server is offline or slow.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:finbardo/core/offline/caching_adapter.dart';
import 'package:finbardo/core/offline/network_health.dart';
import 'package:finbardo/core/offline/response_cache.dart';
import 'package:flutter_test/flutter_test.dart';

/// The real network, scripted per test.
class FakeNetwork implements HttpClientAdapter {
  final calls = <String>[];
  Future<ResponseBody> Function(RequestOptions o) answer = (_) async =>
      json200({'live': true});

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    calls.add('${options.method} ${options.uri}');
    return answer(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody json200(Object body, [int status = 200]) =>
    ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: ['application/json; charset=utf-8'],
      },
    );

class FakeHealth implements ReachabilityReporter {
  @override
  Reachability current = Reachability.online;
  final events = <String>[];
  DateTime? servedSavedAt;

  @override
  void reportReachable() {
    events.add('ok');
    current = Reachability.online;
  }

  @override
  void reportUnreachable() {
    events.add('lost');
    current = Reachability.serverUnreachable;
  }

  @override
  void reportServedSaved(DateTime savedAt) => servedSavedAt = savedAt;
}

void main() {
  late FakeNetwork network;
  late MemoryResponseCache cache;
  late FakeHealth health;
  late Dio dio;
  final savedAt = DateTime.utc(2026, 11, 15, 9);

  setUp(() {
    network = FakeNetwork();
    cache = MemoryResponseCache();
    health = FakeHealth();
    dio = Dio(BaseOptions(baseUrl: 'https://api.test'))
      ..httpClientAdapter = CachingAdapter(
        inner: network,
        cache: cache,
        health: health,
        fallbackAfter: const Duration(milliseconds: 50),
        now: () => savedAt,
      );
  });

  Future<void> save(String url, Object body) => cache.write(
    url,
    CachedResponse(
      status: 200,
      body: jsonEncode(body),
      contentType: 'application/json',
      savedAt: savedAt.subtract(const Duration(hours: 1)),
    ),
  );

  test('a live answer is used and saved on the phone', () async {
    final res = await dio.get<Map<String, dynamic>>('/dashboard');
    expect(res.data, {'live': true});
    expect(res.headers.value(savedCopyHeader), isNull);
    final saved = await cache.read('https://api.test/dashboard');
    expect(jsonDecode(saved!.body), {'live': true});
    expect(saved.savedAt, savedAt);
    expect(health.events, ['ok']);
  });

  test(
    'offline: the saved copy answers at once, the network is not tried',
    () async {
      await save('https://api.test/dashboard', {'saved': true});
      health.current = Reachability.offline;
      final res = await dio.get<Map<String, dynamic>>('/dashboard');
      expect(res.data, {'saved': true});
      expect(res.headers.value(savedCopyHeader), isNotNull);
      expect(network.calls, isEmpty);
      expect(health.servedSavedAt, savedAt.subtract(const Duration(hours: 1)));
    },
  );

  test('slow server (waking up): the saved copy after the short delay, the live answer is still saved', () async {
    await save('https://api.test/dashboard', {'saved': true});
    final live = Completer<ResponseBody>();
    network.answer = (_) => live.future;

    final res = await dio.get<Map<String, dynamic>>('/dashboard');
    expect(res.data, {'saved': true});
    expect(health.events, ['lost']);

    live.complete(json200({'live': true}));
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    final saved = await cache.read('https://api.test/dashboard');
    expect(jsonDecode(saved!.body), {'live': true});
    expect(health.events, ['lost', 'ok']); // the app then reloads the screens
  });

  test('no connection: the saved copy if there is one', () async {
    await save('https://api.test/people', {'saved': true});
    network.answer = (o) async => throw DioException.connectionError(
      requestOptions: o,
      reason: 'no route',
    );
    final res = await dio.get<Map<String, dynamic>>('/people');
    expect(res.data, {'saved': true});
    expect(health.events, ['lost']);
  });

  test(
    'no connection and nothing saved: the error reaches the screen',
    () async {
      network.answer = (o) async => throw DioException.connectionError(
        requestOptions: o,
        reason: 'no route',
      );
      await expectLater(
        dio.get<Map<String, dynamic>>('/people'),
        throwsA(isA<DioException>()),
      );
      expect(health.events, ['lost']);
    },
  );

  test('502/503/504 from the proxy count as unreachable', () async {
    await save('https://api.test/treasury', {'saved': true});
    network.answer = (_) async => json200({'message': 'waking'}, 503);
    final res = await dio.get<Map<String, dynamic>>('/treasury');
    expect(res.data, {'saved': true});
    expect(health.events, ['lost']);

    // Nothing saved: the 503 is the answer, as before.
    await expectLater(
      dio.get<Map<String, dynamic>>('/other'),
      throwsA(
        isA<DioException>().having(
          (e) => e.response?.statusCode,
          'status',
          503,
        ),
      ),
    );
  });

  test('a refusal from the server is never hidden by the saved copy', () async {
    await save('https://api.test/users', {'saved': true});
    network.answer = (_) async => json200({'message': 'no'}, 403);
    await expectLater(
      dio.get<Map<String, dynamic>>('/users'),
      throwsA(
        isA<DioException>().having(
          (e) => e.response?.statusCode,
          'status',
          403,
        ),
      ),
    );
    // Not saved over the good copy.
    expect(jsonDecode((await cache.read('https://api.test/users'))!.body), {
      'saved': true,
    });
  });

  test('writes are never answered from or saved in the phone copy', () async {
    health.current = Reachability.offline;
    await save('https://api.test/todos', {'saved': true});
    network.answer = (_) async => json200({'created': true}, 201);
    final res = await dio.post<Map<String, dynamic>>('/todos', data: {'t': 1});
    expect(res.data, {'created': true});
    expect(network.calls, ['POST https://api.test/todos']);
    expect(jsonDecode((await cache.read('https://api.test/todos'))!.body), {
      'saved': true,
    });
  });

  test('files (bytes) and /health are never saved', () async {
    network.answer = (_) async => json200({'x': 1});
    await dio.get<List<int>>(
      '/exports/transactions.xlsx',
      options: Options(responseType: ResponseType.bytes),
    );
    await dio.get<Map<String, dynamic>>('/health');
    expect(cache.entries, isEmpty);
  });

  test('query parameters in any order share one saved copy', () {
    expect(
      cacheKeyFor(Uri.parse('https://api.test/t?b=2&a=1')),
      cacheKeyFor(Uri.parse('https://api.test/t?a=1&b=2')),
    );
    expect(
      cacheKeyFor(Uri.parse('https://api.test/t?page=1')),
      isNot(cacheKeyFor(Uri.parse('https://api.test/t?page=2'))),
    );
  });

  test('a broken phone database never blocks a live answer', () async {
    dio.httpClientAdapter = CachingAdapter(
      inner: network,
      cache: _BrokenCache(),
      health: health,
    );
    final res = await dio.get<Map<String, dynamic>>('/dashboard');
    expect(res.data, {'live': true});
  });
}

class _BrokenCache implements ResponseCache {
  @override
  Future<void> clear() => Future.error(StateError('db'));
  @override
  Future<void> prune({Duration? maxAge, int? maxEntries}) =>
      Future.error(StateError('db'));
  @override
  Future<CachedResponse?> read(String key) => Future.error(StateError('db'));
  @override
  Future<void> write(String key, CachedResponse value) =>
      Future.error(StateError('db'));
}
