import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../theme/theme_context.dart';
import '../theme/tokens/dimens.dart';
import 'one_line_label.dart';

enum RecordStatus {
  draft('DRAFT'),
  pending('PENDING'),
  done('DONE'),
  voided('VOIDED');

  const RecordStatus(this.apiValue);
  final String apiValue;
  static RecordStatus fromApi(String v) =>
      values.firstWhere((s) => s.apiValue == v);
}

/// Draft / Pending / Done (+ Voided). Icon + text, so it never relies on color alone.
class StatusChip extends StatelessWidget {
  const StatusChip(this.status, {super.key, this.compact = false});
  final RecordStatus status;

  /// Smaller padding and text, for list rows.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final (label, icon, color) = switch (status) {
      RecordStatus.draft => (
        l10n.statusDraft,
        Icons.edit_note,
        c.textSecondary,
      ),
      RecordStatus.pending => (l10n.statusPending, Icons.schedule, c.warning),
      RecordStatus.done => (l10n.statusDone, Icons.check_circle, c.success),
      RecordStatus.voided => (l10n.statusVoided, Icons.block, c.error),
    };
    return Semantics(
      label: l10n.statusSemantics(label),
      excludeSemantics: true,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? Space.xs : Space.sm,
          vertical: compact ? 2 : Space.xxs,
        ),
        decoration: BoxDecoration(
          color: c.surfaceContainer,
          borderRadius: BorderRadius.circular(Radii.pill),
          border: Border.all(color: color),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: compact ? 14 : Sizes.iconSm, color: color),
            const SizedBox(width: Space.xxs),
            Flexible(
              child: OneLineLabel(
                label,
                style:
                    (compact
                            ? context.text.labelSmall
                            : context.text.labelMedium)
                        ?.copyWith(color: color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
