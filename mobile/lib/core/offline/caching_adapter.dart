import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import 'network_health.dart';
import 'response_cache.dart';

/// Header added to an answer that came from the phone's saved copy (V29).
const savedCopyHeader = 'x-lucky7-saved-at';

/// Request option: never answer this GET from the saved copy (and don't save it).
const skipCacheExtra = 'offline.skipCache';

/// V29: sits under Dio (below the auth and error interceptors) and makes reading instant.
///
/// For a GET that returns JSON:
/// - **Server reachable:** the request goes out. If it answers within [fallbackAfter], that
///   answer is used and saved. If it is slower (the free server is waking up) and a saved copy
///   exists, the saved copy is shown at once and the live answer is still awaited in the
///   background: when it arrives it is saved and the monitor turns online (screens reload).
/// - **Offline or server unreachable:** the saved copy is shown immediately, without waiting
///   for the network. Without a saved copy the request is tried normally.
/// - **Network error, timeout, 502/503/504:** the saved copy if there is one, else the error.
///
/// Writes (POST/PATCH/PUT/DELETE), files and non-200 answers pass through untouched and are
/// never saved. A 401 is never hidden: it reaches the auth interceptor, which refreshes the token.
class CachingAdapter implements HttpClientAdapter {
  CachingAdapter({
    required this.inner,
    required this.cache,
    required this.health,
    this.fallbackAfter = const Duration(seconds: 2),
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final HttpClientAdapter inner;
  final ResponseCache cache;
  final ReachabilityReporter health;
  final Duration fallbackAfter;
  final DateTime Function() _now;

  static const _unreachableStatuses = {502, 503, 504};
  static const _neverCached = {'/health'};

  bool _cacheable(RequestOptions o) =>
      o.method.toUpperCase() == 'GET' &&
      o.responseType == ResponseType.json &&
      o.extra[skipCacheExtra] != true &&
      !_neverCached.contains(o.uri.path);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (!_cacheable(options)) {
      return _passThrough(options, requestStream, cancelFuture);
    }
    final key = cacheKeyFor(options.uri);
    final saved = await _read(key);

    if (saved != null && health.current != Reachability.online) {
      return _fromSaved(saved);
    }

    final live = _fetchAndSave(key, options, requestStream, cancelFuture);
    if (saved == null) {
      try {
        return await live;
      } on _Unreachable catch (u) {
        return u.response; // nothing saved: the 502/503/504 reaches the app as usual
      }
    }

    // Race the live answer against the fallback delay.
    final winner = Completer<ResponseBody>();
    final timer = Timer(fallbackAfter, () {
      if (!winner.isCompleted) {
        health.reportUnreachable(); // slow: treat as waking up
        winner.complete(_fromSaved(saved));
      }
    });
    unawaited(
      live.then(
        (body) {
          timer.cancel();
          if (!winner.isCompleted) winner.complete(body);
        },
        onError: (Object e, StackTrace st) {
          timer.cancel();
          if (winner.isCompleted) return;
          if (_isUnreachable(e)) {
            winner.complete(_fromSaved(saved));
          } else {
            winner.completeError(e, st);
          }
        },
      ),
    );
    return winner.future;
  }

  Future<CachedResponse?> _read(String key) async {
    try {
      return await cache.read(key);
    } catch (_) {
      return null; // a broken phone database never blocks the app
    }
  }

  /// The live request. Reports reachability and saves a 200 JSON answer. A 502/503/504 is
  /// thrown as [_Unreachable] so the caller can fall back to the saved copy.
  Future<ResponseBody> _fetchAndSave(
    String key,
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final ResponseBody response;
    try {
      response = await inner.fetch(options, requestStream, cancelFuture);
    } catch (e) {
      if (_isNetworkError(e)) health.reportUnreachable();
      rethrow;
    }
    if (_unreachableStatuses.contains(response.statusCode)) {
      health.reportUnreachable();
      throw _Unreachable(response);
    }
    health.reportReachable();
    if (response.statusCode != 200) return response;

    final bytes = await _collect(response.stream);
    final contentType = response.headers['content-type']?.join(';');
    if (contentType == null || contentType.contains('json')) {
      try {
        await cache.write(
          key,
          CachedResponse(
            status: 200,
            body: utf8.decode(bytes),
            contentType: contentType,
            savedAt: _now(),
          ),
        );
      } catch (_) {
        // Saving is best effort: the live answer is still used.
      }
    }
    return ResponseBody.fromBytes(
      bytes,
      response.statusCode,
      statusMessage: response.statusMessage,
      headers: response.headers,
      isRedirect: response.isRedirect,
    )..redirects = response.redirects;
  }

  Future<ResponseBody> _passThrough(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    try {
      final response = await inner.fetch(options, requestStream, cancelFuture);
      if (_unreachableStatuses.contains(response.statusCode)) {
        health.reportUnreachable();
      } else {
        health.reportReachable();
      }
      return response;
    } catch (e) {
      if (_isNetworkError(e)) health.reportUnreachable();
      rethrow;
    }
  }

  ResponseBody _fromSaved(CachedResponse saved) {
    health.reportServedSaved(saved.savedAt);
    return ResponseBody.fromString(
      saved.body,
      saved.status,
      headers: {
        Headers.contentTypeHeader: [
          saved.contentType ?? Headers.jsonContentType,
        ],
        savedCopyHeader: [saved.savedAt.toUtc().toIso8601String()],
      },
    );
  }

  bool _isUnreachable(Object e) => e is _Unreachable || _isNetworkError(e);

  /// Errors where the server was never reached (as opposed to an answer saying no).
  static bool _isNetworkError(Object e) {
    if (e is DioException) {
      return switch (e.type) {
        DioExceptionType.connectionError ||
        DioExceptionType.connectionTimeout ||
        DioExceptionType.receiveTimeout ||
        DioExceptionType.sendTimeout => true,
        DioExceptionType.unknown => e.response == null,
        _ => false,
      };
    }
    // dart:io SocketException / HttpException / TimeoutException from the native adapter.
    final name = e.runtimeType.toString();
    return name.contains('Socket') ||
        name.contains('HttpException') ||
        e is TimeoutException;
  }

  static Future<Uint8List> _collect(Stream<Uint8List> stream) async {
    final builder = BytesBuilder(copy: false);
    await for (final chunk in stream) {
      builder.add(chunk);
    }
    return builder.takeBytes();
  }

  @override
  void close({bool force = false}) => inner.close(force: force);
}

/// A 502/503/504 from the proxy in front of the sleeping server: not the server's answer.
class _Unreachable implements Exception {
  const _Unreachable(this.response);
  final ResponseBody response;
}
