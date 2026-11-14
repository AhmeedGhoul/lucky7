import '../api/app_exception.dart';
import '../l10n/l10n.dart';

/// The readable message for an error: the backend's own message when it sent one,
/// otherwise our wording for that kind of error.
String appExceptionMessage(AppLocalizations l10n, Object error) {
  if (error is! AppException) return l10n.errUnknown;
  // A long list (one line per refused cell…) is never dumped on screen: 3 lines, then a count.
  if (error.details.isNotEmpty) {
    final shown = error.details.take(3).join('\n');
    final more = error.details.length - 3;
    return more > 0 ? '$shown\n${l10n.errAndMore(more)}' : shown;
  }
  final server = error.serverMessage;
  if (server != null && error.kind != AppErrorKind.unauthorized) return server;
  return switch (error.kind) {
    AppErrorKind.validation => l10n.errValidation,
    AppErrorKind.unauthorized => l10n.errUnauthorized,
    AppErrorKind.forbidden => l10n.errForbidden,
    AppErrorKind.notFound => l10n.errNotFound,
    AppErrorKind.conflict => l10n.errConflict,
    AppErrorKind.rateLimited => l10n.errRateLimited,
    AppErrorKind.server => l10n.errServer,
    AppErrorKind.network => l10n.errNetwork,
    AppErrorKind.timeout => l10n.errTimeout,
    AppErrorKind.unknown => l10n.errUnknown,
  };
}
