import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/presentation/session_controller.dart';
import '../api/app_exception.dart';
import '../l10n/l10n.dart';
import '../theme/theme_context.dart';
import '../theme/tokens/dimens.dart';
import '../widgets/app_button.dart';
import '../widgets/app_card.dart';
import '../widgets/app_segmented.dart';
import '../widgets/feedback.dart';
import '../widgets/one_line_label.dart';
import '../widgets/states.dart';
import '../widgets/surfaces.dart';
import 'conflicts_api.dart';
import 'connection_banner.dart' show formatSavedAt;
import 'outbox_controller.dart';

/// V31: edits made offline that clashed with a newer version. VP Finance sees everyone's and
/// decides; others see their own: they can keep the newer version, and apply theirs only over their
/// own earlier change. The decision is carried out by the phone that made the change.
class ConflictsScreen extends ConsumerStatefulWidget {
  const ConflictsScreen({super.key, this.now = DateTime.now});

  final DateTime Function() now;

  @override
  ConsumerState<ConflictsScreen> createState() => _ConflictsScreenState();
}

class _ConflictsScreenState extends ConsumerState<ConflictsScreen> {
  bool _open = true;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isVp = ref.watch(isVpProvider);
    final async = ref.watch(conflictsProvider(_open));
    return Scaffold(
      appBar: AppBar(title: AppBarTitle(l10n.conflictsTitle)),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => ref.refresh(conflictsProvider(_open).future),
          child: ListView(
            padding: const EdgeInsets.all(Space.md),
            children: [
              Text(
                isVp ? l10n.conflictsIntroVp : l10n.conflictsIntro,
                style: context.text.bodyMedium?.copyWith(
                  color: context.colors.textSecondary,
                ),
              ),
              const SizedBox(height: Space.md),
              AppSegmented<bool>(
                key: const Key('conflicts-filter'),
                selected: _open,
                onChanged: (v) => setState(() => _open = v),
                segments: [
                  AppSegment(true, l10n.conflictsOpen),
                  AppSegment(false, l10n.conflictsDecided),
                ],
              ),
              const SizedBox(height: Space.md),
              ...async.when(
                loading: () => [const LinearProgressIndicator()],
                error: (e, _) => [
                  ErrorState(
                    error: e,
                    onRetry: () => ref.invalidate(conflictsProvider(_open)),
                  ),
                ],
                data: (items) => items.isEmpty
                    ? [
                        EmptyState(
                          icon: Icons.verified_outlined,
                          message: _open
                              ? l10n.conflictsNoneOpen
                              : l10n.conflictsNoneDecided,
                        ),
                      ]
                    : [
                        for (final c in items) ...[
                          ConflictCard(conflict: c, now: widget.now()),
                          const SizedBox(height: Space.sm),
                        ],
                      ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ConflictCard extends ConsumerStatefulWidget {
  const ConflictCard({super.key, required this.conflict, required this.now});
  final SyncConflict conflict;
  final DateTime now;

  @override
  ConsumerState<ConflictCard> createState() => _ConflictCardState();
}

class _ConflictCardState extends ConsumerState<ConflictCard> {
  bool _busy = false;

  Future<void> _decide({required bool applyMine}) async {
    final l10n = context.l10n;
    setState(() => _busy = true);
    try {
      await ref
          .read(conflictsApiProvider)
          .resolve(widget.conflict.id, applyMine: applyMine);
      // This phone's own change: carry out the decision now.
      await ref.read(outboxProvider.notifier).kick(force: true);
      if (!mounted) return;
      ref.invalidate(conflictsProvider);
      AppSnackbar.success(context, l10n.conflictDecidedDone);
    } on AppException catch (e) {
      if (!mounted) return;
      ref.invalidate(conflictsProvider);
      if (e.kind == AppErrorKind.conflict) {
        AppSnackbar.show(context, l10n.conflictAlreadyDecided);
      } else {
        AppSnackbar.error(context, e);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final x = widget.conflict;
    final me = ref.watch(currentUserProvider);
    final mine = x.owner.id == me?.id;
    final small = context.text.bodySmall?.copyWith(color: c.textSecondary);
    final withWhom = x.changedBy == null || x.changedAt == null
        ? l10n.conflictWithUnknown
        : l10n.conflictWith(
            x.changedBy!.fullName,
            formatSavedAt(x.changedAt!, widget.now),
          );
    return AppCard(
      key: Key('conflict-${x.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(x.label, style: context.text.titleSmall),
          const SizedBox(height: Space.xxs),
          if (!mine) Text(l10n.conflictBy(x.owner.fullName), style: small),
          Text(withWhom, style: small),
          const SizedBox(height: Space.xs),
          if (!x.isOpen)
            TonalChip(
              label: x.appliedMine
                  ? l10n.conflictDecidedApply(x.resolvedBy?.fullName ?? '—')
                  : l10n.conflictDecidedKeep(x.resolvedBy?.fullName ?? '—'),
              color: x.appliedMine ? c.info : c.success,
              compact: true,
            )
          else ...[
            if (mine && !x.canApplyMine)
              Padding(
                padding: const EdgeInsets.only(bottom: Space.xs),
                child: Text(
                  l10n.conflictVpDecides,
                  key: Key('conflict-vp-decides-${x.id}'),
                  style: context.text.bodyMedium,
                ),
              ),
            Wrap(
              spacing: Space.xs,
              runSpacing: Space.xs,
              children: [
                if (x.canApplyMine)
                  AppButton.secondary(
                    key: Key('conflict-apply-${x.id}'),
                    label: mine
                        ? l10n.conflictApplyMine
                        : l10n.conflictApplyTheirs(x.owner.fullName),
                    loading: _busy,
                    onPressed: _busy ? null : () => _decide(applyMine: true),
                  ),
                if (x.canKeepServer)
                  AppButton.text(
                    key: Key('conflict-keep-${x.id}'),
                    label: l10n.conflictKeepCurrent,
                    onPressed: _busy ? null : () => _decide(applyMine: false),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
