import 'dart:async';

import 'package:dio/dio.dart';

import '../../features/auth/data/token_store.dart';

/// Adds the access token and refreshes it on 401.
///
/// The backend rotates refresh tokens on every use and treats reuse of an old one as theft
/// (it revokes the whole session). So only ONE refresh may run at a time: concurrent 401s
/// wait for the same refresh, then retry with the new access token.
class AuthInterceptor extends Interceptor {
  AuthInterceptor({
    required this.tokens,
    required this.retryClient,
    required this.refreshClient,
    required this.onSessionExpired,
  });

  final TokenStore tokens;

  /// Used to replay requests (has this interceptor too, so the retry is authenticated).
  final Dio retryClient;

  /// A bare client WITHOUT this interceptor, used only to call /auth/refresh.
  final Dio refreshClient;

  /// Called once when the session can't be renewed (tokens are already cleared).
  final FutureOr<void> Function() onSessionExpired;

  static const _retriedKey = 'auth.retried';
  static const _sentTokenKey = 'auth.sentToken';
  static const _noAuthPaths = {'/auth/login', '/auth/refresh'};

  /// The running refresh: a new access token, null when the session is over, or the
  /// [DioException] when the server couldn't be reached (V29: offline never signs out).
  Completer<Object?>? _refreshing;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (!_noAuthPaths.contains(options.path)) {
      final access = (tokens.cached ?? await tokens.read())?.accessToken;
      if (access != null) {
        options.headers['Authorization'] = 'Bearer $access';
        options.extra[_sentTokenKey] = access;
      }
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final req = err.requestOptions;
    final eligible =
        err.response?.statusCode == 401 &&
        !_noAuthPaths.contains(req.path) &&
        req.extra[_retriedKey] != true &&
        req.extra[_sentTokenKey] != null;
    if (!eligible) return handler.next(err);

    // Another request, or the background notification check (another isolate, same secure
    // storage), may already have renewed the tokens: read the storage again, never only the
    // memory copy. Renewing with a retired refresh token would make the server end the session.
    final current = (await tokens.read())?.accessToken;
    final Object? outcome =
        current != null && current != req.extra[_sentTokenKey]
        ? current
        : await _refreshOnce();
    if (outcome is DioException) return handler.next(outcome);
    if (outcome is! String) return handler.next(err);
    final fresh = outcome;

    try {
      req.extra[_retriedKey] = true;
      req.headers.remove('Authorization'); // onRequest adds the new one
      handler.resolve(await retryClient.fetch<dynamic>(req));
    } on DioException catch (e) {
      handler.next(e);
    }
  }

  /// Single-flight refresh. Returns the new access token, null if the session is over, or the
  /// network error when the server couldn't be reached: then the tokens are kept (V29), so a
  /// phone that is offline or waiting for the sleeping server is never signed out.
  Future<Object?> _refreshOnce() {
    final running = _refreshing;
    if (running != null) return running.future;
    final completer = _refreshing = Completer<Object?>();
    unawaited(() async {
      Object? result;
      try {
        // The newest refresh token is the one in storage (see onError).
        final refresh = (await tokens.read())?.refreshToken;
        if (refresh != null) {
          final res = await refreshClient.post<Map<String, dynamic>>(
            '/auth/refresh',
            data: {'refreshToken': refresh},
          );
          final data = res.data!;
          final next = Tokens(
            accessToken: data['accessToken'] as String,
            refreshToken: data['refreshToken'] as String,
          );
          await tokens.write(next);
          result = next.accessToken;
        }
      } on DioException catch (e) {
        // Only an answer from the server ends the session; no answer keeps it.
        result = e.response == null ? e : null;
      } catch (_) {
        result = null;
      }
      if (result == null) {
        await tokens.clear();
        await onSessionExpired();
      }
      _refreshing = null;
      completer.complete(result);
    }());
    return completer.future;
  }
}
