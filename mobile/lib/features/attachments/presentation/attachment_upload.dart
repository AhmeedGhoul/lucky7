import '../../../core/api/app_exception.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/widgets/error_text.dart';
import '../domain/attachment.dart';

/// One upload in flight (or failed, waiting for Retry).
class UploadState {
  const UploadState(this.file, {this.progress = 0, this.error});
  final PickedReceipt file;
  final double progress;
  final Object? error;
  bool get failed => error != null;

  UploadState withProgress(double p) => UploadState(file, progress: p);
  UploadState withError(Object e) => UploadState(file, progress: 0, error: e);
}

/// The text for an upload error: the backend's 413 / 415 get the same clear messages
/// as the checks on the phone; anything else uses the shared error wording.
String uploadErrorText(AppLocalizations l10n, Object error) {
  if (error is AppException) {
    if (error.statusCode == 413) return l10n.attTooBig;
    if (error.statusCode == 415) return l10n.attWrongType;
  }
  return appExceptionMessage(l10n, error);
}
