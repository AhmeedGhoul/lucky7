import 'accepted_screen.dart' show AcceptedCard;

import 'dart:async';

import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../transactions/presentation/transaction_providers.dart';
import '../../../core/widgets/surfaces.dart';

import 'package:intl/intl.dart';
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
import '../../transactions/domain/dates.dart';
import '../../transactions/presentation/tx_labels.dart' show formatRange;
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
    // V13: a past month is loaded from GIS first, then the list is reloaded.
    final today = ref.watch(clockProvider)();
    // V41: a custom range loads each of its past months.
    final pastMonths = [
      for (final m in f.months)
        if (m.isBefore(monthOf(today))) m,
    ];
    AsyncValue<void>? monthLoad;
    DateTime? month;
    for (final m in pastMonths) {
      final load = ref.watch(gisMonthProvider(m));
      ref.listen(gisMonthProvider(m), (prev, next) {
        if (next is AsyncData && prev is! AsyncData) {
          ref.invalidate(participantListProvider);
          ref.invalidate(participantsSummaryProvider);
        }
      });
      // Show the first month still loading (or failed), else the last one.
      if (monthLoad == null || monthLoad is AsyncData) {
        monthLoad = load;
        month = m;
      }
    }
    final summary = ref.watch(participantsSummaryProvider).value;
    final counts = summary?.counts;
    final programmeCounts = summary?.programmeCounts;
    String tab(ProgrammeGroup g) {
      final o = f.direction == ExchangeDirection.ogx ? 'o' : 'i';
      final name = switch (g) {
        ProgrammeGroup.gv => '${o}GV',
        ProgrammeGroup.gt => '${o}GT',
        ProgrammeGroup.unknown => l10n.opsProgrammeOther,
      };
      final n = programmeCounts?[g];
      return n == null ? name : '$name · $n';
    }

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
            key: const Key('ops-nc'),
            tooltip: l10n.ncTitle,
            icon: const Icon(Icons.account_balance_outlined),
            onPressed: () => context.push(Routes.nationalCommittee),
          ),
          IconButton(
            key: const Key('ops-open-filters'),
            tooltip: l10n.filters,
            icon: Badge(
              isLabelVisible: f.activeCount > 0,
              label: Text('${f.activeCount}'),
              child: const Icon(Icons.tune),
            ),
            onPressed: () async {
              final next = await showOperationsFiltersSheet(
                context,
                f,
                today: ref.read(clockProvider)(),
              );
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
            // V11: GV / GT tabs inside the segment (plus "Other" while GIS sent an unknown programme).
            Padding(
              padding: EdgeInsets.symmetric(horizontal: context.gutter),
              child: SizedBox(
                width: double.infinity,
                child: AppSegmented<ProgrammeGroup>(
                  key: const Key('ops-programme'),
                  segments: [
                    for (final g in ProgrammeGroup.values)
                      if (g != ProgrammeGroup.unknown ||
                          (programmeCounts?[g] ?? 0) > 0 ||
                          f.programme == g)
                        AppSegment(g, tab(g)),
                  ],
                  selected: f.programme,
                  onChanged: (g) => _set(f.copyWith(programme: g)),
                ),
              ),
            ),
            // V11: the small month filter; the team works month by month.
            OperationsMonthBar(
              month: f.month,
              range: f.range,
              onRange: (r) => _set(f.withRange(r)),
              today: today,
              onChanged: (m) => _set(f.withMonth(m)),
            ),
            if (monthLoad != null && month != null)
              _MonthLoadNote(load: monthLoad, month: month),
            Expanded(
              child: PaginatedListView<ParticipantListItem>(
                provider: participantListProvider,
                padding: EdgeInsets.only(
                  bottom: Space.lg + MediaQuery.paddingOf(context).bottom,
                ),
                header: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const _SyncCard(),
                    // V35: the OGX forecast (accepted, not yet approved).
                    if (f.direction == ExchangeDirection.ogx)
                      const AcceptedCard(),
                    const _SummaryStrip(),
                  ],
                ),
                empty: EmptyState(
                  icon: AppIcons.exchange,
                  title: l10n.opsEmptyTitle,
                  message: f.activeCount > 0 || f.q.isNotEmpty
                      ? l10n.opsEmptyFiltered
                      : l10n.opsEmptyBody,
                ),
                itemBuilder: (context, p) => ParticipantRow(p),
                // V11: oGTa / oGTe (iGTa / iGTe) separators in the GT tab.
                sliverBuilder: f.programme == ProgrammeGroup.gt
                    ? (context, items) => [
                        SliverList.list(children: withSeparators(items)),
                      ]
                    : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Rows of the GT tab with a header before each category (oGTa, then oGTe). The API sorts
/// by category, so each category is one block.
List<Widget> withSeparators(List<ParticipantListItem> items) {
  final out = <Widget>[];
  ExchangeCategory? current;
  for (final (i, p) in items.indexed) {
    if (i == 0 || p.category != current) {
      current = p.category;
      out.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(Space.md, Space.md, Space.md, 0),
          child: SectionHeader(
            current?.label ?? '—',
            key: Key('ops-sep-${current?.apiValue ?? 'none'}'),
          ),
        ),
      );
    } else {
      out.add(const Divider(height: 1));
    }
    out.add(ParticipantRow(p));
  }
  return out;
}

/// "Loading October 2026 from AIESEC GIS…", or why it could not be loaded.
class _MonthLoadNote extends StatelessWidget {
  const _MonthLoadNote({required this.load, required this.month});
  final AsyncValue<void> load;
  final DateTime month;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final label = DateFormat('MMMM yyyy').format(month);
    final style = context.text.bodySmall?.copyWith(
      color: context.colors.textSecondary,
    );
    return switch (load) {
      AsyncLoading() => Padding(
        key: const Key('ops-month-loading'),
        padding: EdgeInsets.symmetric(horizontal: context.gutter),
        child: Row(
          children: [
            const SizedBox.square(
              dimension: Sizes.iconSm,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: Space.xs),
            Expanded(child: Text(l10n.opsMonthLoading(label), style: style)),
          ],
        ),
      ),
      AsyncError() => Padding(
        key: const Key('ops-month-failed'),
        padding: EdgeInsets.symmetric(horizontal: context.gutter),
        child: Text(l10n.opsMonthLoadFailed(label), style: style),
      ),
      _ => const SizedBox.shrink(),
    };
  }
}

/// ‹ November 2026 ›: steps month by month (never past this month), or "All months".
class OperationsMonthBar extends StatelessWidget {
  const OperationsMonthBar({
    super.key,
    required this.month,
    required this.today,
    required this.onChanged,
    this.range,
    this.onRange,
  });

  /// First day of the month shown; null = all months (or a custom [range]).
  final DateTime? month;
  final DateTime today;
  final ValueChanged<DateTime?> onChanged;

  /// V41: a custom range of days, as in Transactions.
  final DayRange? range;
  final ValueChanged<DayRange>? onRange;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final r = range;
    // With a custom range, the arrows step from the month it ends in.
    final m = month ?? (r == null ? null : monthOf(r.to));
    final current = monthOf(today);
    final label = r != null
        ? formatRange(r.from, r.to)
        : m == null
        ? l10n.opsAllMonths
        : DateFormat('MMMM yyyy').format(m);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: context.gutter),
      child: Row(
        children: [
          IconButton(
            key: const Key('ops-month-prev'),
            tooltip: l10n.opsPrevMonth,
            icon: const Icon(Icons.chevron_left),
            onPressed: () => onChanged(
              DateTime((m ?? current).year, (m ?? current).month - 1),
            ),
          ),
          Expanded(
            child: Center(
              child: Tooltip(
                message: l10n.opsMonthNote,
                child: ActionChip(
                  key: const Key('ops-month'),
                  avatar: const Icon(Icons.calendar_month, size: Sizes.iconSm),
                  label: OneLineLabel(label),
                  // Tap: back to this month, or (on this month) all months.
                  onPressed: () =>
                      onChanged(m == current && r == null ? null : current),
                ),
              ),
            ),
          ),
          IconButton(
            key: const Key('ops-month-next'),
            tooltip: l10n.opsNextMonth,
            icon: const Icon(Icons.chevron_right),
            onPressed: m == null || !m.isBefore(current)
                ? null
                : () => onChanged(DateTime(m.year, m.month + 1)),
          ),
          if (onRange != null)
            IconButton(
              key: const Key('ops-range'),
              tooltip: l10n.filterCustom,
              isSelected: r != null,
              icon: const Icon(Icons.date_range_outlined),
              selectedIcon: const Icon(Icons.date_range),
              onPressed: () async {
                final base = m ?? current;
                final picked = await showDateRangePicker(
                  context: context,
                  firstDate: DateTime(2020),
                  lastDate: DateTime(today.year + 1, 12, 31),
                  initialDateRange: r == null
                      ? DateTimeRange(
                          start: base,
                          end: DateTime(base.year, base.month + 1, 0),
                        )
                      : DateTimeRange(start: r.from, end: r.to),
                );
                if (picked != null) {
                  onRange!(DayRange(dayOf(picked.start), dayOf(picked.end)));
                }
              },
            ),
        ],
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
