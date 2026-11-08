import 'dart:async';

import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/app_exception.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/theme_context.dart';
import '../../../core/theme/tokens/dimens.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_icons.dart';
import '../../../core/widgets/app_segmented.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/initials_avatar.dart';
import '../../../core/widgets/money_text.dart';
import '../../../core/widgets/one_line_label.dart';
import '../../../core/widgets/paginated_list_view.dart';
import '../../../core/widgets/pressable.dart';
import '../../../core/widgets/states.dart';
import '../../auth/presentation/session_controller.dart';
import '../../transactions/presentation/transactions_screen.dart'
    show SlotAmountText;
import '../data/operations_api.dart';
import '../domain/operations_filters.dart';
import '../domain/participant.dart';
import 'operations_filters_sheet.dart';
import 'operations_providers.dart';
import 'operations_widgets.dart';

/// R11: exchange participants synced from AIESEC GIS, with what they owe the LC.
/// Nothing on this screen posts: only a recorded payment does (on the participant screen).
class OperationsScreen extends ConsumerStatefulWidget {
  const OperationsScreen({super.key});

  @override
  ConsumerState<OperationsScreen> createState() => _OperationsScreenState();
}

class _OperationsScreenState extends ConsumerState<OperationsScreen> {
  final _search = TextEditingController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _search.text = ref.read(operationsFiltersProvider).q;
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _set(OperationsFilters f) =>
      ref.read(operationsFiltersProvider.notifier).set(f);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final f = ref.watch(operationsFiltersProvider);
    // New filters → reload the list from page 1.
    ref.listen(
      operationsFiltersProvider,
      (_, _) => ref.invalidate(participantListProvider),
    );
    final counts = ref.watch(participantsSummaryProvider).value?.counts;
    String segment(ExchangeDirection d) {
      final n = counts?[d];
      return n == null
          ? l10n.directionName(d)
          : '${l10n.directionName(d)} · $n';
    }

    return Scaffold(
      appBar: AppBar(
        title: AppBarTitle(l10n.tabOperations),
        actions: [
          IconButton(
            key: const Key('ops-open-filters'),
            tooltip: l10n.filters,
            icon: Badge(
              isLabelVisible: f.activeCount > 0,
              label: Text('${f.activeCount}'),
              child: const Icon(Icons.tune),
            ),
            onPressed: () async {
              final next = await showOperationsFiltersSheet(context, f);
              if (next != null) _set(next);
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                context.gutter,
                Space.xs,
                context.gutter,
                Space.sm,
              ),
              child: TextField(
                key: const Key('ops-search'),
                controller: _search,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: l10n.opsSearch,
                  prefixIcon: const Icon(Icons.search),
                ),
                onChanged: (v) {
                  _debounce?.cancel();
                  _debounce = Timer(
                    const Duration(milliseconds: 350),
                    () => _set(
                      ref.read(operationsFiltersProvider).copyWith(q: v.trim()),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: context.gutter),
              child: SizedBox(
                width: double.infinity,
                child: AppSegmented<ExchangeDirection>(
                  key: const Key('ops-segments'),
                  segments: [
                    for (final d in ExchangeDirection.values)
                      AppSegment(d, segment(d)),
                  ],
                  selected: f.direction,
                  onChanged: (d) => _set(f.copyWith(direction: d)),
                ),
              ),
            ),
            const SizedBox(height: Space.xs),
            Expanded(
              child: PaginatedListView<ParticipantListItem>(
                provider: participantListProvider,
                padding: EdgeInsets.only(
                  bottom: Space.lg + MediaQuery.paddingOf(context).bottom,
                ),
                header: const Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [_SyncCard(), _SummaryStrip()],
                ),
                empty: EmptyState(
                  icon: AppIcons.exchange,
                  title: l10n.opsEmptyTitle,
                  message: f.activeCount > 0 || f.q.isNotEmpty
                      ? l10n.opsEmptyFiltered
                      : l10n.opsEmptyBody,
                ),
                itemBuilder: (context, p) => ParticipantRow(p),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Total due, paid and outstanding of the current filter (all pages).
class _SummaryStrip extends ConsumerWidget {
  const _SummaryStrip();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final c = context.colors;
    final s = ref.watch(participantsSummaryProvider).value;
    if (s == null) return const SizedBox.shrink();
    Widget cell(String key, String label, Decimal amount) => MergeSemantics(
      key: Key(key),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          OneLineLabel(
            label.toUpperCase(),
            textAlign: TextAlign.start,
            style: context.overline,
          ),
          const SizedBox(height: Space.xxs),
          SlotAmountText(amount),
        ],
      ),
    );
    final cells = [
      cell('ops-sum-due', l10n.opsSumDue, s.expected),
      cell('ops-sum-paid', l10n.opsSumPaid, s.paid),
      cell('ops-sum-outstanding', l10n.opsSumOutstanding, s.outstanding),
    ];
    return Padding(
      key: const Key('ops-summary'),
      padding: EdgeInsets.fromLTRB(
        context.gutter,
        Space.xs,
        context.gutter,
        Space.sm,
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: Space.md,
          vertical: Space.sm,
        ),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(Radii.lg),
          border: Border.all(color: c.outlineVariant),
        ),
        child: LayoutBuilder(
          builder: (context, box) =>
              shouldStack(context, box.maxWidth, minWidth: 330)
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, w) in cells.indexed) ...[
                      if (i > 0) const SizedBox(height: Space.xs),
                      w,
                    ],
                  ],
                )
              : Row(
                  children: [
                    for (final (i, w) in cells.indexed) ...[
                      if (i > 0) const SizedBox(width: Space.sm),
                      Expanded(child: w),
                    ],
                  ],
                ),
        ),
      ),
    );
  }
}

/// Last GIS sync. VP Finance can start one; Finance Manager only sees the time.
class _SyncCard extends ConsumerStatefulWidget {
  const _SyncCard();

  @override
  ConsumerState<_SyncCard> createState() => _SyncCardState();
}

class _SyncCardState extends ConsumerState<_SyncCard> {
  bool _running = false;

  Future<void> _sync() async {
    setState(() => _running = true);
    try {
      await ref.read(operationsApiProvider).syncNow();
      if (!mounted) return;
      AppSnackbar.success(context, context.l10n.opsSyncDone);
    } on AppException catch (e) {
      if (!mounted) return;
      AppSnackbar.error(context, e);
    } finally {
      if (mounted) {
        setState(() => _running = false);
        ref.invalidate(syncStatusProvider);
        refreshOperations(ref);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final isVp = ref.watch(isVpProvider);
    final status = ref.watch(syncStatusProvider).value;
    if (status == null) return const SizedBox.shrink();
    final last = status.latest;
    final secondary = context.text.bodySmall?.copyWith(color: c.textSecondary);
    final lines = <Widget>[
      Text(
        last == null
            ? l10n.opsSyncNever
            : l10n.opsSyncLast(formatSyncTime(last.startedAt)),
        key: const Key('ops-sync-last'),
        style: context.text.bodyMedium,
      ),
      if (isVp && last != null)
        Text(
          last.succeeded
              ? l10n.opsSyncResult(last.inserted, last.updated, last.flagged)
              : l10n.opsSyncFailed,
          key: const Key('ops-sync-result'),
          style: secondary?.copyWith(color: last.succeeded ? null : c.error),
        ),
      if (!status.enabled)
        Text(
          l10n.opsSyncDisabled,
          key: const Key('ops-sync-disabled'),
          style: secondary,
        ),
    ];
    return Padding(
      padding: EdgeInsets.fromLTRB(context.gutter, Space.xs, context.gutter, 0),
      child: Container(
        key: const Key('ops-sync'),
        padding: const EdgeInsets.all(Space.sm),
        decoration: BoxDecoration(
          color: c.surfaceContainer,
          borderRadius: BorderRadius.circular(Radii.lg),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!context.largeText) ...[
                  Icon(Icons.sync, size: Sizes.iconSm, color: c.textSecondary),
                  const SizedBox(width: Space.xs),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: lines,
                  ),
                ),
              ],
            ),
            if (isVp && status.enabled) ...[
              const SizedBox(height: Space.xs),
              AppButton.secondary(
                key: const Key('ops-sync-now'),
                label: l10n.opsSyncNow,
                icon: Icons.sync,
                loading: _running,
                expand: true,
                onPressed: _running ? null : _sync,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// One participant: name, category, duration, amount due and payment status.
class ParticipantRow extends StatelessWidget {
  const ParticipantRow(this.p, {super.key});
  final ParticipantListItem p;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final a = p.amounts;
    return Pressable(
      child: InkWell(
        key: Key('participant-${p.id}'),
        onTap: () => context.push(Routes.participant(p.id)),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: context.gutter,
            vertical: Space.sm,
          ),
          child: LayoutBuilder(
            builder: (context, box) {
              final chips = Wrap(
                spacing: Space.xs,
                runSpacing: Space.xxs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  CategoryChip(p.category),
                  Text(
                    l10n.durationName(p.duration),
                    style: context.text.bodySmall?.copyWith(
                      color: c.textSecondary,
                    ),
                  ),
                  if (p.needsReview) const NeedsReviewMarker(),
                ],
              );
              final amount = a.expected == null
                  ? Text(
                      l10n.opsStatusToBeSet,
                      style: context.text.bodyMedium?.copyWith(
                        color: c.textSecondary,
                      ),
                    )
                  : FittedBox(
                      fit: BoxFit.scaleDown,
                      child: MoneyText(a.expected!, style: context.amounts.row),
                    );
              final name = Text(
                p.fullName,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: context.text.titleSmall,
              );
              final avatar = InitialsAvatar(name: p.fullName);
              if (shouldStack(context, box.maxWidth, minWidth: 300)) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (!context.largeText) ...[
                      avatar,
                      const SizedBox(width: Space.sm),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          name,
                          const SizedBox(height: Space.xxs),
                          chips,
                          const SizedBox(height: Space.xxs),
                          Wrap(
                            spacing: Space.sm,
                            runSpacing: Space.xxs,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [amount, PaymentStatusChip(a.status)],
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              }
              return Row(
                children: [
                  avatar,
                  const SizedBox(width: Space.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        name,
                        const SizedBox(height: Space.xxs),
                        chips,
                      ],
                    ),
                  ),
                  const SizedBox(width: Space.sm),
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: box.maxWidth * 0.4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        amount,
                        const SizedBox(height: Space.xxs),
                        PaymentStatusChip(a.status),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
