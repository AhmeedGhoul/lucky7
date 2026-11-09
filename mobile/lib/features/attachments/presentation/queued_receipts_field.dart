import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/theme_context.dart';
import '../../../core/theme/tokens/dimens.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/sections.dart';
import '../domain/attachment.dart';

/// Receipts on a NEW transaction: picked now, uploaded right after the first save.
class QueuedReceiptsField extends StatelessWidget {
  const QueuedReceiptsField({
    super.key,
    required this.files,
    required this.onAdd,
    required this.onRemove,
  });
  final List<PickedReceipt> files;
  final Future<void> Function() onAdd;
  final void Function(PickedReceipt) onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final small = context.text.bodySmall?.copyWith(color: c.textSecondary);
    return SectionCard(
      key: const Key('tx-proof'),
      title: l10n.txProof,
      icon: Icons.attach_file,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (files.isEmpty)
            Text(l10n.attNone, style: small)
          else
            for (final (i, f) in files.indexed)
              Row(
                key: Key('queued-$i'),
                children: [
                  Icon(
                    f.type == ReceiptType.pdf
                        ? Icons.picture_as_pdf_outlined
                        : Icons.image_outlined,
                    size: Sizes.iconSm,
                    color: c.textSecondary,
                  ),
                  const SizedBox(width: Space.xs),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          f.name,
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(l10n.attQueued, style: small),
                      ],
                    ),
                  ),
                  IconButton(
                    key: Key('queued-remove-$i'),
                    tooltip: l10n.attRemove,
                    onPressed: () => onRemove(f),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
          const SizedBox(height: Space.xs),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton.text(
              key: const Key('attachments-add'),
              label: l10n.attAdd,
              icon: Icons.add_a_photo_outlined,
              onPressed: () => unawaited(onAdd()),
            ),
          ),
        ],
      ),
    );
  }
}
