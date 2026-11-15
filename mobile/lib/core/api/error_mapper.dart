import 'package:dio/dio.dart';

import 'app_exception.dart';

/// Converts anything thrown by dio (or elsewhere) into an [AppException].
/// Backend error body: `{statusCode, error, message, details?, path, timestamp}`.
AppException mapError(Object error) {
  if (error is AppException) return error;
  if (error is! DioException) return const AppException(AppErrorKind.unknown);

  switch (error.type) {
    case DioExceptionType.connectionTimeout:
    case DioExceptionType.sendTimeout:
    case DioExceptionType.receiveTimeout:
    case DioExceptionType.transformTimeout:
      return const AppException(AppErrorKind.timeout);
    case DioExceptionType.connectionError:
      return const AppException(AppErrorKind.network);
    case DioExceptionType.badResponse:
      return _fromResponse(error.response);
    case DioExceptionType.unknown:
      // SocketException etc. arrive here on some platforms.
      return error.response != null
          ? _fromResponse(error.response)
          : const AppException(AppErrorKind.network);
    case DioExceptionType.cancel:
    case DioExceptionType.badCertificate:
      return const AppException(AppErrorKind.unknown);
  }
}

AppException _fromResponse(Response<dynamic>? response) {
  final status = response?.statusCode;
  final body = response?.data;
  String? message;
  String? code;
  Map<String, dynamic>? conflict;
  var details = const <String>[];
  if (body is Map) {
    final x = body['conflict'];
    if (x is Map<String, dynamic>) conflict = x;
    final c = body['code'];
    if (c is String && c.isNotEmpty) code = c;
    final m = body['message'];
    if (m is String && m.trim().isNotEmpty) message = m;
    if (m is List) details = m.whereType<String>().toList();
    final d = body['details'];
    if (d is List) details = d.whereType<String>().toList();
  }
  final kind = switch (status) {
    400 || 422 => AppErrorKind.validation,
    401 => AppErrorKind.unauthorized,
    403 => AppErrorKind.forbidden,
    404 => AppErrorKind.notFound,
    409 => AppErrorKind.conflict,
    429 => AppErrorKind.rateLimited,
    final s? when s >= 500 => AppErrorKind.server,
    _ => AppErrorKind.unknown,
  };
  // 5xx messages are generic on the backend; never show internals.
  if (kind == AppErrorKind.server) message = null;
  // "Validation failed" alone is not helpful when we have the details.
  if (message == 'Validation failed' && details.isNotEmpty) message = null;
  return AppException(
    kind,
    serverMessage: message,
    details: details,
    statusCode: status,
    code: code,
    conflict: conflict,
  );
}
