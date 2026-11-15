import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../features/auth/data/token_store.dart';
import '../offline/caching_adapter.dart';
import '../offline/network_health.dart';
import '../offline/response_cache.dart';
import 'auth_interceptor.dart';
import 'error_mapper.dart';

BaseOptions _options(Uri baseUrl) => BaseOptions(
  baseUrl: baseUrl.toString().replaceAll(RegExp(r'/$'), ''),
  connectTimeout: const Duration(seconds: 10),
  receiveTimeout: const Duration(seconds: 20),
  sendTimeout: const Duration(seconds: 20),
  contentType: Headers.jsonContentType,
  responseType: ResponseType.json,
);

/// Builds the app's dio client: auth (with refresh), error mapping, safe debug logging.
/// With [cache] and [health] (V29), reads are answered from the phone's saved copy when the
/// server is offline or slow (see [CachingAdapter]).
Dio createApiClient({
  required Uri baseUrl,
  required TokenStore tokens,
  required FutureOr<void> Function() onSessionExpired,
  HttpClientAdapter? adapter,
  ResponseCache? cache,
  ReachabilityReporter? health,
}) {
  final dio = Dio(_options(baseUrl));
  final refreshClient = Dio(_options(baseUrl));
  if (adapter != null) {
    dio.httpClientAdapter = adapter;
    refreshClient.httpClientAdapter = adapter;
  }
  if (cache != null && health != null) {
    dio.httpClientAdapter = CachingAdapter(
      inner: dio.httpClientAdapter,
      cache: cache,
      health: health,
    );
  }
  dio.interceptors.add(
    AuthInterceptor(
      tokens: tokens,
      retryClient: dio,
      refreshClient: refreshClient,
      onSessionExpired: onSessionExpired,
    ),
  );
  if (kDebugMode) dio.interceptors.add(SafeLogInterceptor());
  // Last: every error leaving the client is an AppException (in DioException.error).
  dio.interceptors.add(
    InterceptorsWrapper(
      onError: (e, handler) => handler.next(e.copyWith(error: mapError(e))),
    ),
  );
  return dio;
}

/// Logs method, path and status only: never headers, bodies, tokens or passwords.
class SafeLogInterceptor extends Interceptor {
  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    debugPrint(
      '[api] ${response.requestOptions.method} ${response.requestOptions.path} → ${response.statusCode}',
    );
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    debugPrint(
      '[api] ${err.requestOptions.method} ${err.requestOptions.path} ✗ ${err.response?.statusCode ?? err.type.name}',
    );
    handler.next(err);
  }
}

/// Runs a request and rethrows any failure as an AppException.
Future<T> guardApi<T>(Future<T> Function() call) async {
  try {
    return await call();
  } catch (e) {
    throw mapError(e is DioException && e.error != null ? e.error! : e);
  }
}
