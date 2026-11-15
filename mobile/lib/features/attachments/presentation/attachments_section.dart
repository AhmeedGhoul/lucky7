import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../auth/presentation/session_controller.dart';

import 'package:url_launcher/url_launcher.dart';

import '../../../core/api/app_exception.dart';
import '../../../core/offline/network_health.dart';
import '../../../core/offline/outbox.dart';
import '../../../core/offline/outbox_controller.dart';
import '../../../core/offline/outbox_files.dart';
import '../../../core/offline/sync_ui.dart';
import '../../../core/router/routes.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/theme/theme_context.dart';
import '../../../core/theme/tokens/dimens.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/error_text.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/sections.dart';
import '../data/attachments_api.dart';
import '../domain/attachment.dart';
import 'attachment_upload.dart';
import 'image_viewer_screen.dart';
import 'receipt_picker_sheet.dart';

/// Opens a receipt with a fresh signed URL: images full screen in the app, PDFs in the
/// phone's own viewer. The link is made per request and expires after a few minutes.
Future<void> openAttachment(
  BuildContext context,
  WidgetRef ref,
  Attachment a,
) async {
  final l10n = context.l10n;
  if (a.isImage) {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => ImageViewerScreen(attachment: a)),
    );
    return;
  }
  try {
    final signed = await ref.read(attachmentsApiProvider).downloadUrl(a.id);
    final ok = await launchUrl(
      signed.url,
      mode: LaunchMode.externalApplication,
    );
    if (!ok && context.mounted) {
      AppSnackbar.show(context, l10n.attOpenFailed, kind: SnackKind.error);
    }
  } catch (e) {
    if (context.mounted) AppSnackbar.error(context, e);
  }
}

/// Receipts / proof of one saved record: thumbnails, add (camera, gallery, PDF) with progress
/// and retry, and remove while the record is Draft / Pending. On Done records it is add-only.
class AttachmentsSection extends ConsumerStatefulWidget {
  const AttachmentsSection({
    super.key,
    required this.parent,
    this.addOnlyNote = false,
  });
  final AttachmentParent parent;

  /// Show the "proof can be added, not removed" note (Done records).
  final bool addOnlyNote;

  @override
  ConsumerState<AttachmentsSection> createState() => _AttachmentsSectionState();
}

class _AttachmentsSectionState extends ConsumerState<AttachmentsSection> {
  final List<UploadState> _uploads = [];

  Future<void> _add() async {
    final file = await pickReceipt(context, ref);
    if (file == null || !mounted) return;
    // V29: no server to upload to right now (or the record is only on this phone): keep it.
    if (isLocalId(widget.parent.id) ||
        !ref.read(networkHealthProvider).isOnline) {
      await _queue(file);
      return;
    }
    await _upload(UploadState(file));
  }

  /// Kept on the phone and sent by the outbox (after its record, if that is waiting too).
  Future<void> _queue(PickedReceipt file) async {
    final l10n = context.l10n;
    try {
      final result = await ref
          .read(receiptActionsProvider)
          .queue(widget.parent, file);
      if (!mounted) return;
      if (result is SentNow) {
        ref.invalidate(attachmentsProvider(widget.parent));
      }
      showSubmitResult(context, result, l10n.attUploaded);
    } catch (e) {
      if (mounted) {
        AppSnackbar.show(
          context,
          uploadErrorText(l10n, e),
          kind: SnackKind.error,
        );
      }
    }
  }

  Future<void> _upload(UploadState start) async {
    final l10n = context.l10n;
    setState(() {
      _uploads.remove(start);
      _uploads.add(start);
    });
    var current = start;
    void replace(UploadState next) {
      if (!mounted) return;
      setState(() {
        final i = _uploads.indexOf(current);
        if (i >= 0) _uploads[i] = next;
        current = next;
      });
    }

    try {
      await ref
          .read(attachmentsApiProvider)
          .upload(
            widget.parent,
            start.file,
            onProgress: (sent, total) =>
                replace(current.withProgress(sent / total)),
          );
      if (!mounted) return;
      setState(() => _uploads.remove(current));
      ref.invalidate(attachmentsProvider(widget.parent));
      AppSnackbar.success(context, l10n.attUploaded);
    } catch (e) {
      // V29: the connection dropped: keep the receipt on the phone instead of losing it.
      if (e is AppException &&
          (e.kind == AppErrorKind.network || e.kind == AppErrorKind.timeout) &&
          mounted) {
        setState(() => _uploads.remove(current));
        ref.read(networkHealthProvider.notifier).reportUnreachable();
        await _queue(start.file);
        return;
      }
      replace(current.withError(e));
    }
  }

  Future<void> _remove(Attachment a) async {
    final l10n = context.l10n;
    final ok = await showConfirmSheet(
      context,
      title: l10n.attRemoveTitle,
      message: l10n.attRemoveBody,
      confirmLabel: l10n.attRemove,
      destructive: true,
    );
    if (!ok || !mounted) return;
    try {
      await ref.read(attachmentsApiProvider).delete(a.id);
      if (!mounted) return;
      ref.invalidate(attachmentsProvider(widget.parent));
      AppSnackbar.success(context, l10n.attRemoved);
    } catch (e) {
      if (mounted) AppSnackbar.error(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final files = ref.watch(attachmentsProvider(widget.parent));
    final small = context.text.bodySmall?.copyWith(color: c.textSecondary);
    return SectionCard(
      key: const Key('attachments'),
      title: l10n.txProof,
      icon: Icons.attach_file,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          switch (files) {
            AsyncData(:final value)
                when value.isEmpty &&
                    _uploads.isEmpty &&
                    !_hasWaiting(ref, widget.parent) =>
              Text(
                l10n.attNone,
                key: const Key('attachments-none'),
                style: small,
              ),
            AsyncData(:final value) => Wrap(
              spacing: Space.xs,
              runSpacing: Space.xs,
              children: [
                for (final a in value)
                  AttachmentThumb(
                    key: Key('attachment-${a.id}'),
                    attachment: a,
                    onOpen: () => unawaited(openAttachment(context, ref, a)),
                    onRemove: a.canDelete && ref.watch(canEditProvider)
                        ? () => unawaited(_remove(a))
                        : null,
                  ),
              ],
            ),
            AsyncError(:final error) => _ErrorLine(
              appExceptionMessage(l10n, error),
            ),
            _ => const LinearProgressIndicator(),
          },
          // V29: receipts kept on this phone, waiting to be sent.
          WaitingReceipts(parent: widget.parent),
          for (final u in _uploads) ...[
            const SizedBox(height: Space.sm),
            UploadRow(
              state: u,
              onRetry: () => unawaited(_upload(u)),
              onDismiss: () => setState(() => _uploads.remove(u)),
            ),
          ],
          if (widget.addOnlyNote) ...[
            const SizedBox(height: Space.xs),
            Text(
              l10n.attAddOnly,
              key: const Key('attachments-add-only'),
              style: small,
            ),
          ],
          if (ref.watch(canEditProvider)) ...[
            const SizedBox(height: Space.xs),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppButton.text(
                key: const Key('attachments-add'),
                label: l10n.attAdd,
                icon: Icons.add_a_photo_outlined,
                onPressed: () => unawaited(_add()),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

bool _hasWaiting(WidgetRef ref, AttachmentParent parent) =>
    waitingReceiptsFor(ref.watch(outboxProvider), parent).isNotEmpty;

/// The outbox's receipts for [parent] (by its id, or the server id it got).
List<OutboxEntry> waitingReceiptsFor(
  OutboxStatus outbox,
  AttachmentParent parent,
) => [
  for (final e in outbox.of(receiptEntity))
    if (e.path == parent.path ||
        e.entityId == parent.id ||
        outbox.serverIds[e.entityId] == parent.id)
      e,
];

/// V29: receipts kept on this phone: their preview (from the phone), "Waiting to sync" or
/// "Not saved" (e.g. too big for the server), tap to review.
class WaitingReceipts extends ConsumerWidget {
  const WaitingReceipts({super.key, required this.parent});
  final AttachmentParent parent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final waiting = waitingReceiptsFor(ref.watch(outboxProvider), parent);
    if (waiting.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: Space.sm),
      child: Wrap(
        spacing: Space.xs,
        runSpacing: Space.xs,
        children: [for (final e in waiting) _WaitingReceipt(e)],
      ),
    );
  }
}

class _WaitingReceipt extends ConsumerWidget {
  const _WaitingReceipt(this.entry);
  final OutboxEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final file = entry.body![outboxFileKey] as Map<String, dynamic>;
    final name = file['name'] as String? ?? '';
    final isPdf = (file['mime'] as String?) == 'application/pdf';
    final fallback = Center(
      child: Icon(
        isPdf ? Icons.picture_as_pdf_outlined : Icons.image_outlined,
        color: c.textSecondary,
        size: Sizes.icon,
      ),
    );
    return SizedBox(
      key: Key('waiting-receipt-${entry.id}'),
      width: AttachmentThumb.size,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Material(
            color: c.surfaceContainer,
            borderRadius: BorderRadius.circular(Radii.sm),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => context.push(Routes.outbox),
              child: SizedBox.square(
                dimension: AttachmentThumb.size,
                child: isPdf
                    ? fallback
                    : FutureBuilder(
                        future: ref
                            .read(outboxFilesProvider)
                            .read(file['path'] as String),
                        builder: (_, snap) => snap.data == null
                            ? fallback
                            : Image.memory(
                                snap.data!,
                                fit: BoxFit.cover,
                                cacheWidth: 264,
                                errorBuilder: (_, _, _) => fallback,
                              ),
                      ),
              ),
            ),
          ),
          const SizedBox(height: Space.xxs),
          Text(
            name,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: context.text.bodySmall?.copyWith(color: c.textSecondary),
          ),
          const SizedBox(height: Space.xxs),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: SyncChip(entry.state),
          ),
        ],
      ),
    );
  }
}

/// A square preview: the image itself (signed URL), or a PDF badge. Tap opens it.
class AttachmentThumb extends ConsumerWidget {
  const AttachmentThumb({
    super.key,
    required this.attachment,
    required this.onOpen,
    this.onRemove,
  });
  final Attachment attachment;
  final VoidCallback onOpen;
  final VoidCallback? onRemove;

  static const double size = 88;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l10n = context.l10n;
    final a = attachment;
    final fallback = Center(
      child: Icon(
        a.isPdf ? Icons.picture_as_pdf_outlined : Icons.image_outlined,
        color: c.textSecondary,
        size: Sizes.icon,
      ),
    );
    return SizedBox(
      width: size,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            label: l10n.attOpen(a.fileName),
            child: Material(
              color: c.surfaceContainer,
              borderRadius: BorderRadius.circular(Radii.sm),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onOpen,
                child: SizedBox.square(
                  dimension: size,
                  child: a.isImage
                      ? _SignedImage(attachment: a, fallback: fallback)
                      : fallback,
                ),
              ),
            ),
          ),
          const SizedBox(height: Space.xxs),
          Text(
            a.fileName,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: context.text.bodySmall?.copyWith(color: c.textSecondary),
          ),
          // Below the preview, so it never covers the image or steals a tap meant to open it.
          if (onRemove != null)
            AppButton.text(
              key: Key('remove-${a.id}'),
              label: l10n.attRemove,
              onPressed: onRemove,
            ),
        ],
      ),
    );
  }
}

/// Loads an image through a short-lived signed URL; shows [fallback] while loading or on error.
class _SignedImage extends ConsumerStatefulWidget {
  const _SignedImage({required this.attachment, required this.fallback});
  final Attachment attachment;
  final Widget fallback;

  @override
  ConsumerState<_SignedImage> createState() => _SignedImageState();
}

class _SignedImageState extends ConsumerState<_SignedImage> {
  late final Future<SignedUrl> _url = ref
      .read(attachmentsApiProvider)
      .downloadUrl(widget.attachment.id);

  @override
  Widget build(BuildContext context) => FutureBuilder<SignedUrl>(
    future: _url,
    builder: (context, snap) {
      final url = snap.data?.url;
      if (url == null) return widget.fallback;
      return Image.network(
        url.toString(),
        fit: BoxFit.cover,
        cacheWidth: 264, // 3× the tile: sharp, but small in memory
        errorBuilder: (_, _, _) => widget.fallback,
      );
    },
  );
}

/// An upload in progress (bar + percent) or failed (message + Retry / dismiss).
class UploadRow extends StatelessWidget {
  const UploadRow({
    super.key,
    required this.state,
    required this.onRetry,
    required this.onDismiss,
  });
  final UploadState state;
  final VoidCallback onRetry;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final s = state;
    return Column(
      key: Key(s.failed ? 'upload-failed' : 'upload-progress'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          s.file.name,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          style: context.text.bodyMedium,
        ),
        const SizedBox(height: Space.xxs),
        if (!s.failed) ...[
          LinearProgressIndicator(value: s.progress == 0 ? null : s.progress),
          const SizedBox(height: Space.xxs),
          Text(
            l10n.attUploading((s.progress * 100).round()),
            style: context.text.bodySmall?.copyWith(color: c.textSecondary),
          ),
        ] else ...[
          _ErrorLine(
            '${l10n.attUploadFailed}: ${uploadErrorText(l10n, s.error!)}',
          ),
          Wrap(
            spacing: Space.xs,
            children: [
              AppButton.text(
                key: const Key('upload-retry'),
                label: l10n.retry,
                icon: Icons.refresh,
                onPressed: onRetry,
              ),
              AppButton.text(
                key: const Key('upload-dismiss'),
                label: l10n.cancel,
                onPressed: onDismiss,
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _ErrorLine extends StatelessWidget {
  const _ErrorLine(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: context.text.bodySmall?.copyWith(color: context.colors.error),
  );
}
