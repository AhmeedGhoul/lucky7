/// What went wrong, independent of the HTTP library. The UI turns it into text with
/// `appExceptionMessage` (lib/core/widgets/error_text.dart), so all wording stays in the ARB file.
enum AppErrorKind {
  validation, // 400
  unauthorized, // 401 (after a failed refresh, or bad credentials)
  forbidden, // 403
  notFound, // 404
  conflict, // 409
  rateLimited, // 429
  server, // 5xx
  network, // no connection, DNS, refused
  timeout,
  unknown,
}

class AppException implements Exception {
  const AppException(
    this.kind, {
    this.serverMessage,
    this.details = const [],
    this.statusCode,
    this.code,
    this.conflict,
  });

  final AppErrorKind kind;

  /// The backend's human-readable `message`, when it sent one (never for 5xx).
  final String? serverMessage;

  /// The backend's `details` (validation messages, one per problem).
  final List<String> details;
  final int? statusCode;

  /// The backend's machine-readable `code`, e.g. `STALE_VERSION` (V29).
  final String? code;

  /// V31: on STALE_VERSION, who saved the newer version and when (`{changedBy, changedAt}`).
  final Map<String, dynamic>? conflict;

  @override
  String toString() => 'AppException($kind, $statusCode, $serverMessage)';
}
