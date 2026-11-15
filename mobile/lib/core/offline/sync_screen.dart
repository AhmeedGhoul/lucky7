import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../api/app_exception.dart';
import '../l10n/l10n.dart';
import '../router/routes.dart';
import '../theme/theme_context.dart';
import '../theme/tokens/dimens.dart';
import '../widgets/app_button.dart';
import '../widgets/app_card.dart';
import '../widgets/feedback.dart';
import '../widgets/one_line_label.dart';
import '../widgets/states.dart';
import 'connection_banner.dart';
import 'network_health.dart';
import 'outbox.dart';
import 'outbox_controller.dart';
import 'sync_ui.dart';

/// V29: every change kept on this phone, oldest first, and what the user can do with it.
/// - Waiting: sent by itself; "Send now" when the server is reachable; can be discarded.
/// - Not saved (refused): the server's reason; send again or discard.
/// - Changed elsewhere (conflict): keep their version (discard mine) or apply mine again.
class SyncScreen extends ConsumerWidget {
  const SyncScreen({super.key, this.now = DateTime.now});

  final DateTime Function() now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final outbox = ref.watch(outboxProvider);
    final online = ref.watch(networkHealthProvider).isOnline;
    final controller = ref.read(outboxProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: AppBarTitle(l10n.syncScreenTitle),
        actions: [
          if (outbox.waiting > 0)
            TextButton(
              key: const Key('sync.send-now'),
              onPressed: outbox.sending
                  ? null
                  : () async {
                      if (!online) {
                        await ref
                            .read(networkHealthProvider.notifier)
                            .checkNow();
                      }
                      await controller.kick(force: true);
                    },
              child: Text(l10n.syncSendNow),
            ),
        ],
      ),
      body: SafeArea(
        child: outbox.isEmpty
            ? EmptyState(
                icon: Icons.cloud_done_outlined,
                message: l10n.syncScreenEmpty,
              )
            : ListView(
                padding: const EdgeInsets.all(Space.md),
                children: [
                  Text(
                    l10n.syncScreenIntro,
                    style: context.text.bodyMedium?.copyWith(
                      color: context.colors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: Space.md),
                  for (final e in outbox.entries) ...[
                    _EntryCard(entry: e, now: now()),
                    const SizedBox(height: Space.sm),
                  ],
                ],
              ),
      ),
    );
  }
}

class _EntryCard extends ConsumerWidget {
  const _EntryCard({required this.entry, required this.now});
  final OutboxEntry entry;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final c = context.colors;
    final controller = ref.read(outboxProvider.notifier);

    Future<void> discard() async {
      final ok = await showConfirmSheet(
        context,
        title: l10n.syncDiscardConfirmTitle,
        message: l10n.syncDiscardConfirmBody,
        confirmLabel: l10n.syncDiscard,
        destructive: true,
      );
      if (ok) await controller.discard(entry.id);
    }

    final message = switch (entry.state) {
      OutboxState.pending => null,
      OutboxState.refused =>
        entry.error == null || entry.error!.trim().isEmpty
            ? l10n.syncRefusedNoReason
            : l10n.syncRefusedBody(entry.error!),
      OutboxState.conflict =>
        entry.changedByName == null || entry.changedAt == null
            ? l10n.syncConflictBody
            : '${l10n.conflictWith(entry.changedByName!, formatSavedAt(entry.changedAt!, now))}. '
                  '${controller.canApplyMine(entry) ? l10n.syncConflictBody : l10n.conflictVpDecides}',
    };

    return AppCard(
      key: Key('sync-entry-${entry.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(entry.label, style: context.text.titleSmall),
          const SizedBox(height: Space.xxs),
          Wrap(
            spacing: Space.xs,
            runSpacing: Space.xxs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SyncChip(entry.state),
              Text(
                l10n.syncSaved(formatSavedAt(entry.createdAt, now)),
                style: context.text.bodySmall?.copyWith(color: c.textSecondary),
              ),
            ],
          ),
          if (message != null) ...[
            const SizedBox(height: Space.xs),
            Text(message, style: context.text.bodyMedium),
          ],
          const SizedBox(height: Space.sm),
          Wrap(
            spacing: Space.xs,
            runSpacing: Space.xs,
            children: switch (entry.state) {
              OutboxState.pending => [
                AppButton.text(
                  key: Key('sync-discard-${entry.id}'),
                  label: l10n.syncDiscard,
                  onPressed: discard,
                ),
              ],
              OutboxState.refused => [
                AppButton.secondary(
                  key: Key('sync-retry-${entry.id}'),
                  label: l10n.syncRetry,
                  onPressed: () => controller.retry(entry.id),
                ),
                AppButton.text(
                  key: Key('sync-discard-${entry.id}'),
                  label: l10n.syncDiscard,
                  onPressed: discard,
                ),
              ],
              OutboxState.conflict => [
                // Over someone else's change only VP Finance applies it (V31).
                if (controller.canApplyMine(entry))
                  AppButton.secondary(
                    key: Key('sync-mine-${entry.id}'),
                    label: l10n.syncApplyMine,
                    onPressed: () => _guard(
                      context,
                      () => controller.applyMineAgain(entry.id),
                    ),
                  ),
                AppButton.text(
                  key: Key('sync-theirs-${entry.id}'),
                  label: l10n.syncKeepServer,
                  onPressed: () =>
                      _guard(context, () => controller.keepTheirs(entry.id)),
                ),
              ],
            },
          ),
        ],
      ),
    );
  }
}

Future<void> _guard(
  BuildContext context,
  Future<void> Function() action,
) async {
  try {
    await action();
  } on AppException catch (e) {
    if (!context.mounted) return;
    if (e.kind == AppErrorKind.conflict) {
      AppSnackbar.show(context, context.l10n.conflictAlreadyDecided);
    } else {
      AppSnackbar.error(context, e);
    }
  } catch (e) {
    if (context.mounted) AppSnackbar.error(context, e);
  }
}

/// V29: under the connection bar, above the tabs: how many changes wait, or need a decision.
/// Hidden while they are being sent normally.
class OutboxBar extends ConsumerWidget {
  const OutboxBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final outbox = ref.watch(outboxProvider);
    final online = ref.watch(networkHealthProvider).isOnline;
    final l10n = context.l10n;
    final c = context.colors;

    final attention = outbox.needAttention;
    final waiting = outbox.waiting;
    final show = attention > 0 || (waiting > 0 && (!online || !outbox.sending));
    final duration = context.motion(const Duration(milliseconds: 200));
    if (!show) {
      return AnimatedSize(
        duration: duration,
        child: const SizedBox(width: double.infinity),
      );
    }
    final color = attention > 0 ? c.error : c.info;
    return AnimatedSize(
      duration: duration,
      child: Semantics(
        container: true,
        liveRegion: true,
        child: Material(
          color: c.tintOf(color),
          child: InkWell(
            key: const Key('outbox-bar'),
            onTap: () => context.push(Routes.outbox),
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: color.withValues(alpha: 0.4)),
                ),
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: Space.md,
                vertical: Space.xs,
              ),
              child: Row(
                children: [
                  Icon(
                    attention > 0
                        ? Icons.error_outline
                        : Icons.cloud_upload_outlined,
                    color: color,
                    size: 20,
                  ),
                  const SizedBox(width: Space.sm),
                  Expanded(
                    child: Text(
                      attention > 0
                          ? l10n.syncBarAttention(attention)
                          : l10n.syncBarWaiting(waiting),
                      style: context.text.bodySmall?.copyWith(
                        color: c.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: Space.xs),
                  Text(
                    l10n.syncBarOpen,
                    style: context.text.labelLarge?.copyWith(color: c.primary),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
