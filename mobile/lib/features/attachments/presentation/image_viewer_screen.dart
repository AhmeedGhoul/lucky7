import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/widgets/one_line_label.dart';
import '../../../core/api/app_exception.dart';
import '../../../core/widgets/states.dart';
import '../data/attachments_api.dart';
import '../domain/attachment.dart';

/// A receipt photo full screen, with pinch-to-zoom. The image comes from a signed URL
/// made for this view only.
class ImageViewerScreen extends ConsumerStatefulWidget {
  const ImageViewerScreen({super.key, required this.attachment});
  final Attachment attachment;

  @override
  ConsumerState<ImageViewerScreen> createState() => _ImageViewerScreenState();
}

class _ImageViewerScreenState extends ConsumerState<ImageViewerScreen> {
  late Future<SignedUrl> _url = _load();

  Future<SignedUrl> _load() =>
      ref.read(attachmentsApiProvider).downloadUrl(widget.attachment.id);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      key: const Key('image-viewer'),
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: AppBarTitle(widget.attachment.fileName),
      ),
      body: SafeArea(
        child: FutureBuilder<SignedUrl>(
          future: _url,
          builder: (context, snap) {
            if (snap.hasError) {
              return SingleChildScrollView(
                child: ErrorState(
                  error: snap.error!,
                  onRetry: () => setState(() => _url = _load()),
                ),
              );
            }
            final url = snap.data?.url;
            if (url == null) {
              return const Center(child: CircularProgressIndicator());
            }
            return InteractiveViewer(
              maxScale: 6,
              child: Center(
                child: Image.network(
                  url.toString(),
                  fit: BoxFit.contain,
                  loadingBuilder: (context, child, progress) => progress == null
                      ? child
                      : const Center(child: CircularProgressIndicator()),
                  errorBuilder: (_, _, _) => SingleChildScrollView(
                    child: ErrorState(
                      title: l10n.attOpenFailed,
                      error: const AppException(AppErrorKind.network),
                      onRetry: () => setState(() => _url = _load()),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
