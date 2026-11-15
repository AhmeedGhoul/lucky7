import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../l10n/l10n.dart';
import '../router/routes.dart';
import '../theme/theme_context.dart';
import '../theme/tokens/dimens.dart';
import '../widgets/feedback.dart';
import '../widgets/surfaces.dart';
import 'outbox.dart';
import 'outbox_controller.dart';

/// V29: after a save. Accepted by the server: [sentMessage] as before. Kept on the phone: says it
/// will be sent when the server answers (the item already shows in the lists, marked waiting).
void showSubmitResult(
  BuildContext context,
  SubmitResult result,
  String sentMessage,
) {
  switch (result) {
    case SentNow():
      AppSnackbar.success(context, sentMessage);
    case SavedOnPhone():
      AppSnackbar.show(context, context.l10n.syncSavedOnPhone);
  }
}

/// The small mark on a record the server hasn't accepted yet.
class SyncChip extends StatelessWidget {
  const SyncChip(this.state, {super.key});
  final OutboxState state;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final (label, color, icon) = switch (state) {
      OutboxState.pending => (
        l10n.syncWaiting,
        c.info,
        Icons.cloud_upload_outlined,
      ),
      OutboxState.refused => (l10n.syncRefused, c.error, Icons.error_outline),
      OutboxState.conflict => (
        l10n.syncConflict,
        c.warning,
        Icons.sync_problem_outlined,
      ),
    };
    return TonalChip(
      key: Key('sync-chip-${state.name}'),
      label: label,
      color: color,
      icon: icon,
      compact: true,
    );
  }
}

/// V29: above totals and balances: changes on this phone that they don't include yet (nothing is
/// counted before the server accepts it, so nothing is ever counted twice). Hidden when none.
class NotCountedNote extends ConsumerWidget {
  const NotCountedNote({super.key, required this.entities, this.padding});

  /// Which kinds of change matter here, e.g. `transaction`, `movement`.
  final Set<String> entities;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref
        .watch(outboxProvider)
        .entries
        .where((e) => entities.contains(e.entity))
        .length;
    if (count == 0) return const SizedBox.shrink();
    final c = context.colors;
    return Padding(
      padding: padding ?? EdgeInsets.zero,
      child: Semantics(
        container: true,
        child: InkWell(
          key: const Key('not-counted-note'),
          borderRadius: BorderRadius.circular(Radii.md),
          onTap: () => context.push(Routes.outbox),
          child: Container(
            padding: const EdgeInsets.all(Space.sm),
            decoration: BoxDecoration(
              color: c.tintOf(c.info),
              borderRadius: BorderRadius.circular(Radii.md),
            ),
            child: Row(
              children: [
                Icon(Icons.cloud_upload_outlined, color: c.info, size: 20),
                const SizedBox(width: Space.sm),
                Expanded(
                  child: Text(
                    context.l10n.syncNotCounted(count),
                    style: context.text.bodySmall?.copyWith(
                      color: c.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
