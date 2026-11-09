import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_list_tile.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/surfaces.dart';
import '../data/receipt_picker.dart';
import '../domain/attachment.dart';

/// "Take a photo" / "Choose a picture" / "Choose a PDF". Returns the choice, or null.
Future<ReceiptSource?> showReceiptPickerSheet(BuildContext context) =>
    showModalBottomSheet<ReceiptSource>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => const ReceiptPickerSheet(),
    );

class ReceiptPickerSheet extends StatelessWidget {
  const ReceiptPickerSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    Widget option(
      Key key,
      IconData icon,
      String title,
      String hint,
      ReceiptSource s,
    ) => AppListTile(
      key: key,
      leading: Icon(icon),
      title: title,
      subtitle: hint,
      onTap: () => Navigator.pop(context, s),
    );
    return SheetScaffold(
      key: const Key('receipt-picker-sheet'),
      title: l10n.attPickerTitle,
      message: l10n.attPickerMessage,
      body: [
        option(
          const Key('pick-camera'),
          Icons.photo_camera_outlined,
          l10n.attTakePhoto,
          l10n.attTakePhotoHint,
          ReceiptSource.camera,
        ),
        option(
          const Key('pick-gallery'),
          Icons.photo_library_outlined,
          l10n.attChooseImage,
          l10n.attChooseImageHint,
          ReceiptSource.gallery,
        ),
        option(
          const Key('pick-pdf'),
          Icons.picture_as_pdf_outlined,
          l10n.attChoosePdf,
          l10n.attChoosePdfHint,
          ReceiptSource.pdf,
        ),
      ],
      actions: [
        AppButton.text(
          label: l10n.cancel,
          expand: true,
          onPressed: () => Navigator.pop(context),
        ),
      ],
    );
  }
}

/// Opens the sheet, then the chosen picker, and checks the file (type by content, ≤ 10 MB).
/// Shows a clear message and returns null on cancel, refused permission or a bad file.
Future<PickedReceipt?> pickReceipt(BuildContext context, WidgetRef ref) async {
  final source = await showReceiptPickerSheet(context);
  if (source == null || !context.mounted) return null;
  final l10n = context.l10n;
  try {
    final file = await ref.read(receiptPickerProvider).pick(source);
    if (file == null || !context.mounted) return null;
    switch (checkReceipt(file)) {
      case ReceiptProblem.tooBig:
        AppSnackbar.show(context, l10n.attTooBig, kind: SnackKind.error);
        return null;
      case ReceiptProblem.wrongType:
        AppSnackbar.show(context, l10n.attWrongType, kind: SnackKind.error);
        return null;
      case null:
        return file;
    }
  } on ReceiptPermissionDenied catch (e) {
    if (context.mounted) {
      AppSnackbar.show(
        context,
        e.source == ReceiptSource.camera
            ? l10n.attCameraDenied
            : l10n.attPhotosDenied,
        kind: SnackKind.error,
      );
    }
    return null;
  } catch (e) {
    if (context.mounted) AppSnackbar.error(context, e);
    return null;
  }
}
