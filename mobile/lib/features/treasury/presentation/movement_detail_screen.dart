import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/offline/outbox_controller.dart';
import '../data/treasury_actions.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/theme_context.dart';
import '../../../core/theme/tokens/dimens.dart';
import '../../../core/widgets/app_icons.dart';
import '../../../core/widgets/surfaces.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/flow_diagram.dart';
import '../../../core/widgets/money_text.dart';
import '../../../core/widgets/one_line_label.dart';
import '../../../core/widgets/sections.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/timeline.dart';
import '../../auth/presentation/session_controller.dart';
import '../../transactions/presentation/tx_labels.dart';
import '../data/treasury_api.dart';
import '../domain/treasury.dart';
import 'reason_sheet.dart';
import 'treasury_labels.dart';
import 'treasury_providers.dart';
import 'treasury_widgets.dart';

/// One treasury movement: hero, money flow, details, history; Reverse with a reason.
class MovementDetailScreen extends ConsumerWidget {
  const MovementDetailScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final async = ref.watch(movementProvider(id));
    final m = async.value;
    return Scaffold(
      appBar: AppBar(
        title: AppBarTitle(
          m == null ? l10n.mvTitle : l10n.movementTypeLabel(m.type, m.nature),
        ),
      ),
      bottomNavigationBar: m == null ? null : _ActionBar(m),
      body: SafeArea(
        bottom: false,
        child: async.when(
          loading: () => const SkeletonList(count: 6),
          error: (e, _) => ErrorState(
            error: e,
            onRetry: () => ref.invalidate(movementProvider(id)),
          ),
          data: (m) => RefreshIndicator(
            onRefresh: () => ref.refresh(movementProvider(id).future),
            child: _Body(m),
          ),
        ),
      ),
    );
  }
}

/// Reverse is offered while not reversed. An opening balance only to VP Finance (backend rule).
bool canReverse(Movement m, {required bool isVp}) =>
    !m.reversed && (m.type != MovementType.openingBalance || isVp);

class _ActionBar extends ConsumerWidget {
  const _ActionBar(this.m);
  final Movement m;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    if (!ref.watch(canEditProvider) ||
        !canReverse(m, isVp: ref.watch(isVpProvider))) {
      return const SizedBox.shrink();
    }
    return StickyActionBar(
      children: [
        AppButton.destructive(
          key: const Key('mv-reverse'),
          label: l10n.txReverse,
          icon: context.largeText ? null : Icons.undo,
          onPressed: () async {
            final reason = await showReasonSheet(
              context,
              title: l10n.mvReverseTitle,
              body: l10n.mvReverseBody,
              label: l10n.txReverseReason,
              confirm: l10n.txReverse,
              destructive: true,
            );
            if (reason == null || !context.mounted) return;
            try {
              final result = await ref
                  .read(treasuryActionsProvider)
                  .reverse(m.id, reason);
              if (!context.mounted) return;
              refreshTreasury(ref);
              if (result is SavedOnPhone) {
                AppSnackbar.show(context, l10n.syncSavedOnPhone);
                return;
              }
              final now = (result as SentNow).json?['approval'] == null;
              AppSnackbar.success(
                context,
                now ? l10n.mvReversed : l10n.apprSent,
              );
            } catch (e) {
              if (context.mounted) AppSnackbar.error(context, e);
            }
          },
        ),
      ],
    );
  }
}

class _Body extends StatelessWidget {
  const _Body(this.m);
  final Movement m;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    const gap = SizedBox(height: Space.md);
    final from = m.from;
    final to = m.to;
    FlowEnd end(Location? l) {
      if (l != null) {
        return FlowEnd(
          label: l10n.locationName(l),
          icon: l.icon,
          isPerson: false,
        );
      }
      final p = m.person;
      if (p != null) return FlowEnd(label: p.fullName);
      final s = m.nature == MovementNature.correction
          ? l10n.flowSuspense
          : l10n.flowOpeningEquity;
      return FlowEnd(label: s, icon: Icons.help_outline, isPerson: false);
    }

    final fromEnd = end(from);
    final toEnd = end(to);
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.all(context.gutter),
      children: [
        Container(
          key: const Key('mv-hero'),
          padding: const EdgeInsets.all(Space.lg),
          decoration: BoxDecoration(
            color: m.reversed ? c.surfaceContainer : c.tintOf(c.brand),
            borderRadius: BorderRadius.circular(Radii.lg),
            border: Border.all(
              color: (m.reversed ? c.textSecondary : c.brand).withValues(
                alpha: 0.3,
              ),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  IconBadge(
                    m.reversed ? AppIcons.reverse : AppIcons.transfer,
                    color: m.reversed ? c.textSecondary : c.brand,
                    size: 36,
                  ),
                  const SizedBox(width: Space.sm),
                  Expanded(
                    child: Text(
                      l10n.movementTypeLabel(m.type, m.nature),
                      style: context.text.titleSmall,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Space.md),
              HeroAmount(m.amount, reversed: m.reversed),
              const SizedBox(height: Space.sm),
              TonalChip(
                label: formatDay(m.date),
                icon: Icons.event_outlined,
                color: c.textSecondary,
              ),
            ],
          ),
        ),
        if (m.reversed) ...[
          gap,
          NoticeBanner(
            key: const Key('mv-reversed-banner'),
            icon: Icons.undo,
            color: c.error,
            title: m.reversedAt == null
                ? l10n.mvReversedNoActor
                : l10n.mvReversedAt(formatDateTime(m.reversedAt!)),
          ),
        ],
        gap,
        SectionCard(
          title: l10n.txFlowTitle,
          icon: Icons.swap_horiz,
          child: FlowDiagram(
            from: fromEnd,
            to: toEnd,
            semanticLabel: l10n.mvFlowSemantics(fromEnd.label, toEnd.label),
            note: l10n.confirmNoPnl,
          ),
        ),
        gap,
        SectionCard(
          title: l10n.txDetails,
          icon: Icons.info_outline,
          child: Column(
            children: [
              if (m.person != null)
                InfoRow(
                  label: m.nature == MovementNature.loan
                      ? l10n.opLender
                      : l10n.opMember,
                  value: Text(m.person!.fullName),
                ),
              if (m.description != null && m.description!.isNotEmpty)
                InfoRow(label: l10n.txDescription, value: Text(m.description!)),
              for (final a in m.allocations)
                InfoRow(
                  label: l10n.mvAllocation,
                  value: Row(
                    children: [
                      Flexible(
                        child: MoneyText(
                          a.amount,
                          style: context.text.bodyMedium,
                        ),
                      ),
                      AppButton.text(
                        label: l10n.mvOpenExpense,
                        onPressed: () =>
                            context.push(Routes.transaction(a.transactionId)),
                      ),
                    ],
                  ),
                ),
              if (m.createdBy != null)
                InfoRow(label: l10n.mvRecordedBy, value: Text(m.createdBy!)),
            ],
          ),
        ),
        gap,
        SectionCard(
          key: const Key('mv-history'),
          title: l10n.txHistory,
          icon: Icons.history,
          child: Timeline([
            for (final a in m.auditHistory)
              TimelineItem(
                icon: a.action.endsWith('reversed')
                    ? Icons.undo
                    : Icons.add_circle_outline,
                color: a.action.endsWith('reversed') ? c.error : c.info,
                title: a.action.endsWith('reversed')
                    ? l10n.mvEventReversed
                    : l10n.mvEventCreated,
                subtitle: l10n.auditMeta(a.actor ?? '—', formatDateTime(a.at)),
              ),
          ]),
        ),
        gap,
      ],
    );
  }
}
