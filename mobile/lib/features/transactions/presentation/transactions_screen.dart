import 'package:decimal/decimal.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show mergeSort;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/offline/outbox_controller.dart';
import '../../../core/offline/sync_ui.dart';
import '../data/transaction_actions.dart';
import '../../auth/presentation/session_controller.dart';

import '../../../core/api/paginated.dart';
import '../../../core/config/features.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/money/money.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/theme_context.dart';
import '../../../core/theme/tokens/dimens.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/widgets/money_text.dart';
import '../../../core/widgets/surfaces.dart';
import '../../../core/widgets/stagger_in.dart';
import '../../../core/widgets/pressable.dart';
import '../../../core/widgets/app_icons.dart';
import '../../../core/widgets/edge_fade.dart';
import '../../../core/widgets/one_line_label.dart';
import '../../../core/widgets/paginated_list_view.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/status_chip.dart';
import '../../operations/domain/participant.dart';
import '../../operations/presentation/operations_providers.dart';
import '../../operations/presentation/operations_widgets.dart';
import '../domain/daily_groups.dart';
import '../domain/dates.dart';
import '../domain/transaction.dart';
import '../domain/transaction_filters.dart';
import 'filters_sheet.dart';
import 'transaction_providers.dart';
import 'tx_labels.dart';
import 'tx_visuals.dart';

String _sortLabel(AppLocalizations l10n, TxSort s) => switch (s) {
  TxSort.dateDesc => l10n.sortDateNewest,
  TxSort.dateAsc => l10n.sortDateOldest,
  TxSort.amountDesc => l10n.sortAmountHigh,
  TxSort.amountAsc => l10n.sortAmountLow,
};

/// Room under the last row so the extended FAB (56 dp + 16 dp margin) never covers it.
const listBottomPadding = 56.0 + Space.md * 2;

/// The transaction book (spec §4.5): grouped by day with Done-only daily totals,
/// date chips with previous/next day, filters, search and sort.
class TransactionsScreen extends ConsumerStatefulWidget {
  const TransactionsScreen({super.key});
  @override
  ConsumerState<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends ConsumerState<TransactionsScreen> {
  final _search = TextEditingController();
  Timer? _debounce;

  DateTime get _today => ref.read(clockProvider)();

  void _set(TransactionFilters f) =>
      ref.read(transactionFiltersProvider.notifier).set(f);

  @override
  void initState() {
    super.initState();
    _search.text = ref.read(transactionFiltersProvider).q;
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _pickRange(TransactionFilters f) async {
    final r = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      initialDateRange: DateTimeRange(start: f.range.from, end: f.range.to),
    );
    if (r != null) {
      _set(f.withCustomRange(DayRange(dayOf(r.start), dayOf(r.end)), _today));
    }
  }

  Future<void> _pickSort(TransactionFilters f) async {
    final l10n = context.l10n;
    final s = await showModalBottomSheet<TxSort>(
      context: context,
      // Scrolls when the options don't fit (large text, landscape).
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => SingleChildScrollView(
        child: RadioGroup<TxSort>(
          groupValue: f.sort,
          onChanged: (v) => Navigator.pop(context, v),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final v in TxSort.values)
                RadioListTile<TxSort>(
                  value: v,
                  title: Text(_sortLabel(l10n, v)),
                ),
            ],
          ),
        ),
      ),
    );
    if (s != null) _set(f.withSort(s));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final f = ref.watch(transactionFiltersProvider);
    // New filters → reload the list from page 1.
    ref.listen(
      transactionFiltersProvider,
      (_, _) => ref.invalidate(transactionListProvider),
    );
    final totals = ref.watch(dailyTotalsProvider);

    return Scaffold(
      appBar: AppBar(
        title: AppBarTitle(l10n.tabTransactions),
        actions: [
          IconButton(
            key: const Key('open-sort'),
            tooltip: l10n.sortTooltip(_sortLabel(l10n, f.sort)),
            icon: const Icon(Icons.swap_vert),
            onPressed: () => _pickSort(f),
          ),
          IconButton(
            key: const Key('open-filters'),
            tooltip: l10n.filters,
            icon: Badge(
              isLabelVisible: f.activeCount > 0,
              label: Text('${f.activeCount}'),
              child: const Icon(Icons.tune),
            ),
            onPressed: () async {
              final next = await showFiltersSheet(context, f);
              if (next != null) _set(next);
            },
          ),
        ],
      ),
      floatingActionButton: !ref.watch(canEditProvider)
          ? null
          : FloatingActionButton.extended(
              key: const Key('tx-new'),
              onPressed: () => context.push(Routes.transactionNew),
              icon: const Icon(Icons.add),
              label: Text(l10n.txNew),
            ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Space.md,
                Space.xs,
                Space.md,
                0,
              ),
              child: TextField(
                controller: _search,
                decoration: InputDecoration(
                  hintText: l10n.search,
                  prefixIcon: const Icon(Icons.search),
                ),
                onChanged: (v) {
                  _debounce?.cancel();
                  _debounce = Timer(
                    const Duration(milliseconds: 350),
                    () => _set(
                      ref.read(transactionFiltersProvider).withSearch(v),
                    ),
                  );
                },
              ),
            ),
            _DateBar(
              filters: f,
              onPreset: (p) => p == DatePreset.custom
                  ? _pickRange(f)
                  : _set(f.withPreset(p, _today)),
              onShift: (d) => _set(f.shiftDay(d, _today)),
            ),
            Expanded(
              child: _GroupedList(totals: totals, byDate: f.sort.byDate),
            ),
          ],
        ),
      ),
    );
  }
}

class _DateBar extends StatefulWidget {
  const _DateBar({
    required this.filters,
    required this.onPreset,
    required this.onShift,
  });
  final TransactionFilters filters;
  final ValueChanged<DatePreset> onPreset;
  final ValueChanged<int> onShift;

  @override
  State<_DateBar> createState() => _DateBarState();
}

class _DateBarState extends State<_DateBar> {
  final _chipKeys = {for (final p in DatePreset.values) p: GlobalKey()};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _reveal(animate: false),
    );
  }

  @override
  void didUpdateWidget(_DateBar old) {
    super.didUpdateWidget(old);
    if (old.filters.preset != widget.filters.preset) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _reveal());
    }
  }

  /// Scrolls the chip row so the selected chip is fully visible, keeping the row's
  /// side padding as a margin (the first chip is never cut off).
  void _reveal({bool animate = true}) {
    final ctx = _chipKeys[widget.filters.preset]?.currentContext;
    if (!mounted || ctx == null) return;
    final duration = animate && !context.reduceMotion
        ? Motion.medium
        : Duration.zero;
    for (final policy in [
      ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      ScrollPositionAlignmentPolicy.keepVisibleAtStart,
    ]) {
      Scrollable.ensureVisible(
        ctx,
        duration: duration,
        curve: Motion.standard,
        alignmentPolicy: policy,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final filters = widget.filters;
    final onPreset = widget.onPreset;
    final onShift = widget.onShift;
    final l10n = context.l10n;
    final r = filters.range;
    final label = formatRange(r.from, r.to);
    return Column(
      children: [
        EdgeFade(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(
              horizontal: Space.sm,
              vertical: Space.xs,
            ),
            child: Row(
              children: [
                for (final (p, text) in [
                  (DatePreset.today, l10n.filterToday),
                  (DatePreset.yesterday, l10n.filterYesterday),
                  (DatePreset.thisWeek, l10n.filterThisWeek),
                  (DatePreset.thisMonth, l10n.filterThisMonth),
                  // V42: this term and the last one (1 February → 31 January).
                  (DatePreset.thisTerm, 'This term'),
                  (DatePreset.lastTerm, 'Last term'),
                  (DatePreset.custom, l10n.filterCustom),
                ])
                  Padding(
                    key: _chipKeys[p],
                    // The margin travels with the chip, so ensureVisible keeps it too.
                    padding: const EdgeInsets.symmetric(horizontal: Space.xxs),
                    child: ChoiceChip(
                      label: Text(text, maxLines: 1, softWrap: false),
                      selected: filters.preset == p,
                      onSelected: (_) => onPreset(p),
                    ),
                  ),
              ],
            ),
          ),
        ),
        Row(
          children: [
            IconButton(
              tooltip: l10n.filterPreviousDay,
              icon: const Icon(Icons.chevron_left),
              onPressed: () => onShift(-1),
            ),
            Expanded(
              child: OneLineLabel(
                label,
                key: const Key('date-range'),
                minScale: 0.8,
                style: context.text.titleSmall,
              ),
            ),
            IconButton(
              tooltip: l10n.filterNextDay,
              icon: const Icon(Icons.chevron_right),
              onPressed: () => onShift(1),
            ),
          ],
        ),
      ],
    );
  }
}

/// Wraps the paginated list and inserts day headers between items.
class _GroupedList extends ConsumerStatefulWidget {
  const _GroupedList({required this.totals, required this.byDate});
  final Map<DateTime, DayTotals> totals;
  final bool byDate;

  @override
  ConsumerState<_GroupedList> createState() => _GroupedListState();
}

class _GroupedListState extends ConsumerState<_GroupedList> {
  /// Rows animate in on the first load only (not on pagination or refresh).
  bool _entered = false;

  String _emptyTitle(AppLocalizations l10n, TransactionFilters f) {
    // A search or extra filter: the generic message says why.
    if (f.q.isNotEmpty || f.activeCount > 0) return l10n.txEmptyTitle;
    return switch (f.preset) {
      DatePreset.today => l10n.txEmptyToday,
      DatePreset.yesterday => l10n.txEmptyYesterday,
      DatePreset.thisWeek => l10n.txEmptyWeek,
      DatePreset.thisMonth => l10n.txEmptyMonth,
      DatePreset.thisTerm || DatePreset.lastTerm => l10n.txEmptyTitle,
      DatePreset.custom => l10n.txEmptyTitle,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final f = ref.watch(transactionFiltersProvider);
    final serverItems = ref.watch(
      transactionListProvider.select(
        (PaginatedState<Transaction> s) => s.items,
      ),
    );
    // V29: this phone's waiting changes on top; new ones placed by their date.
    final outbox = ref.watch(outboxProvider);
    final items = withOutbox(serverItems, outbox);
    if (items.length != serverItems.length &&
        (f.sort == TxSort.dateDesc || f.sort == TxSort.dateAsc)) {
      mergeSort(
        items,
        compare: (a, b) => f.sort == TxSort.dateDesc
            ? b.date.compareTo(a.date)
            : a.date.compareTo(b.date),
      );
    }
    final animate = !_entered && items.isNotEmpty;
    if (animate) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _entered = true);
    }
    final hasMore = ref.watch(
      transactionListProvider.select(
        (PaginatedState<Transaction> s) => s.hasMore,
      ),
    );
    final newestFirst = f.sort == TxSort.dateDesc;
    // Decision V5: exchange payments as read-only rows. Day and period totals stay the
    // backend's (Done transactions only), so nothing is counted twice.
    final exchange = showsExchangeRows(ref.watch(featuresProvider), f)
        ? matchingExchangeRows(
            ref
                    .watch(exchangeTxRowsProvider((f.range.from, f.range.to)))
                    .value ??
                const [],
            f.q,
            newestFirst: newestFirst,
          )
        : const <ExchangeTxRow>[];
    final entries = groupByDay(
      items,
      widget.totals,
      byDate: widget.byDate,
      exchange: visibleExchangeRows(
        exchange,
        items,
        hasMore: hasMore,
        newestFirst: newestFirst,
      ),
      newestFirst: newestFirst,
    );
    final periodTotals = ref.watch(periodTotalsProvider);
    final pendingTotals = ref.watch(pendingTotalsProvider);

    return PaginatedListView<Transaction>(
      provider: transactionListProvider,
      separator: false,
      padding: EdgeInsets.only(
        bottom: listBottomPadding + MediaQuery.paddingOf(context).bottom,
      ),
      header: periodTotals == null && outbox.isEmpty
          ? null
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // V29: waiting changes are in the list but not in these totals.
                NotCountedNote(
                  entities: const {transactionEntity},
                  padding: EdgeInsets.fromLTRB(
                    context.gutter,
                    Space.sm,
                    context.gutter,
                    0,
                  ),
                ),
                if (periodTotals != null)
                  PeriodSummary(periodTotals, pending: pendingTotals),
              ],
            ),
      // No transactions but exchange payments on those days: show them instead.
      empty: items.isEmpty && entries.isNotEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                for (final e in entries)
                  if (e is DayHeaderEntry)
                    DayHeader(e.day, e.totals)
                  else if (e is ExchangeEntry)
                    ExchangeTxRowTile(e.row, key: ValueKey('ex-${e.row.id}')),
              ],
            )
          : EmptyState(
              icon: Icons.receipt_long_outlined,
              title: _emptyTitle(l10n, f),
              message: f.q.isEmpty && f.activeCount == 0
                  ? l10n.txEmptyHint
                  : l10n.txEmptyBody,
            ),
      itemBuilder: (context, tx) => TransactionRow(tx),
      sliverBuilder: (context, _) {
        var index = 0;
        Widget row(Transaction tx) => StaggerIn(
          key: ValueKey('in-${tx.id}'),
          index: index++,
          enabled: animate,
          child: TransactionRow(tx),
        );
        Widget entry(TxListEntry e) => switch (e) {
          TxEntry(:final tx) => row(tx),
          ExchangeEntry(:final row) => ExchangeTxRowTile(
            row,
            key: ValueKey('ex-${row.id}'),
          ),
          DayHeaderEntry() => const SizedBox.shrink(),
        };
        if (!widget.byDate) {
          return [
            SliverList.list(
              children: [
                for (final e in entries)
                  if (e is TxEntry) row(e.tx),
              ],
            ),
          ];
        }
        // One group per day: its header sticks while the day scrolls by.
        final groups = <(DayHeaderEntry, List<TxListEntry>)>[];
        for (final e in entries) {
          if (e is DayHeaderEntry) {
            groups.add((e, []));
          } else if (groups.isNotEmpty) {
            groups.last.$2.add(e);
          }
        }
        return [
          for (final (h, txs) in groups)
            SliverMainAxisGroup(
              key: ValueKey('day-${h.day}'),
              slivers: [
                PinnedHeaderSliver(child: DayHeader(h.day, h.totals)),
                SliverList.list(children: [for (final t in txs) entry(t)]),
                const SliverToBoxAdapter(child: SizedBox(height: Space.sm)),
              ],
            ),
        ];
      },
    );
  }
}

/// In / Out / Net of the selected period, Done records only (backend totals).
class PeriodSummary extends StatelessWidget {
  const PeriodSummary(this.t, {super.key, this.pending});
  final DayTotals t;

  /// V12: Pending reminders of the period: shown under the totals, never added to them.
  final DayTotals? pending;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    Widget cell(
      String key,
      String label,
      Decimal amount, {
      bool signed = false,
    }) => MergeSemantics(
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
          SlotAmountText(amount, signed: signed),
        ],
      ),
    );
    final cells = [
      cell('sum-in', l10n.txSummaryIn, t.income),
      cell('sum-out', l10n.txSummaryOut, t.expense),
      cell('sum-net', l10n.txSummaryNet, t.net, signed: true),
    ];
    return Padding(
      key: const Key('period-summary'),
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LayoutBuilder(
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
                          if (i > 0)
                            Container(
                              width: 1,
                              height: Space.xl,
                              margin: const EdgeInsets.symmetric(
                                horizontal: Space.sm,
                              ),
                              color: c.outlineVariant,
                            ),
                          Expanded(child: w),
                        ],
                      ],
                    ),
            ),
            if (pending != null && !pending!.isZero) ...[
              const SizedBox(height: Space.xs),
              Text(
                l10n.txSummaryPending(
                  Money.format(pending!.income, signed: true),
                  Money.format(-pending!.expense, signed: true),
                ),
                key: const Key('sum-pending'),
                style: context.text.bodySmall?.copyWith(color: c.textSecondary),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A one-line amount in the row style that shrinks instead of wrapping.
class SlotAmountText extends StatelessWidget {
  const SlotAmountText(this.amount, {super.key, this.signed = false});
  final Decimal amount;
  final bool signed;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: AlignmentDirectional.centerStart,
    child: MoneyText(amount, signed: signed, style: context.amounts.row),
  );
}

/// Sticky day header: the date on the left, the day's net on the right (Done only).
class DayHeader extends StatelessWidget {
  const DayHeader(this.day, this.totals, {super.key});
  final DateTime day;

  /// Null = no Done record that day: only the date is shown.
  final DayTotals? totals;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final t = totals;
    return Container(
      color: c.background,
      padding: EdgeInsets.fromLTRB(
        context.gutter,
        Space.sm,
        context.gutter,
        Space.xs,
      ),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                formatDay(day),
                style: context.text.labelLarge?.copyWith(
                  color: c.textSecondary,
                ),
              ),
            ),
          ),
          if (t != null) ...[
            const SizedBox(width: Space.sm),
            Semantics(
              label: l10n.dayNet(Money.format(t.net, signed: true)),
              excludeSemantics: true,
              child: MoneyText(
                t.net,
                key: const Key('day-totals'),
                signed: true,
                style: context.amounts.small,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A feed row: account-group badge, title, counterpart · account, amount on the right
/// with a small status chip underneath when it is not plain Done.
class TransactionRow extends StatelessWidget {
  const TransactionRow(this.tx, {super.key});
  final Transaction tx;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final who = tx.counterparty?.fullName;
    final subtitle = [?who, tx.account.shortName].join(' · ');
    final reversed = tx.isReversed;
    // Done is the normal case: only Draft / Pending / Reversed get a chip.
    final Widget? chip = tx.syncState != null
        ? SyncChip(tx.syncState!)
        : reversed
        ? TonalChip(
            label: l10n.txReversed,
            icon: Icons.undo,
            color: c.textSecondary,
            compact: true,
          )
        : tx.isPosted
        ? null
        : StatusChip(tx.status, compact: true);
    return Pressable(
      child: InkWell(
        onTap: () => context.push(Routes.transaction(tx.id)),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: context.gutter,
            vertical: Space.sm,
          ),
          child: LayoutBuilder(
            builder: (context, box) {
              final badge = IconBadge(
                AppIcons.accountGroup(tx.account.classification),
                color: tx.typeColorIfPosted(c),
              );
              final texts = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tx.description ?? tx.account.shortName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.titleSmall?.copyWith(
                      decoration: reversed ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.bodySmall?.copyWith(
                      color: c.textSecondary,
                    ),
                  ),
                ],
              );
              final amount = TxAmount(
                tx,
                key: const Key('tx-row-amount'),
                style: context.amounts.row,
              );
              // Narrow or big text: amount and status go under the title.
              if (shouldStack(context, box.maxWidth, minWidth: 300)) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (!context.largeText) ...[
                      badge,
                      const SizedBox(width: Space.sm),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          texts,
                          const SizedBox(height: Space.xxs),
                          Wrap(
                            spacing: Space.sm,
                            runSpacing: Space.xxs,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [amount, ?chip],
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              }
              return Row(
                children: [
                  badge,
                  const SizedBox(width: Space.md),
                  Expanded(child: texts),
                  const SizedBox(width: Space.sm),
                  // Never more than 40% of the row.
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: box.maxWidth * 0.4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        amount,
                        if (chip != null) ...[
                          const SizedBox(height: Space.xxs),
                          chip,
                        ],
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

/// The search box also searches participant names; order follows the list's sort.
List<ExchangeTxRow> matchingExchangeRows(
  List<ExchangeTxRow> rows,
  String q, {
  required bool newestFirst,
}) {
  final needle = q.trim().toLowerCase();
  final out = [
    for (final r in rows)
      if (needle.isEmpty || r.participantName.toLowerCase().contains(needle)) r,
  ];
  out.sort(
    (a, b) => newestFirst ? b.date.compareTo(a.date) : a.date.compareTo(b.date),
  );
  return out;
}

/// A read-only exchange payment with an "Operations" badge. Opens the participant.
class ExchangeTxRowTile extends StatelessWidget {
  const ExchangeTxRowTile(this.row, {super.key});
  final ExchangeTxRow row;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final subtitle = [
      ?row.category?.label,
      l10n.methodName(row.method),
    ].join(' · ');
    final badge = TonalChip(
      key: const Key('ops-badge'),
      label: l10n.opsBadge,
      icon: AppIcons.exchange,
      color: c.accent,
      compact: true,
    );
    final amount = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerEnd,
      child: MoneyText(
        row.amount,
        reversed: row.reversed,
        style: context.amounts.row.copyWith(color: c.income),
      ),
    );
    return Pressable(
      child: InkWell(
        onTap: () => context.push(Routes.participant(row.participantId)),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: context.gutter,
            vertical: Space.sm,
          ),
          child: LayoutBuilder(
            builder: (context, box) {
              final texts = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.opsTxRowTitle(row.participantName),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.titleSmall?.copyWith(
                      decoration: row.reversed
                          ? TextDecoration.lineThrough
                          : null,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.bodySmall?.copyWith(
                      color: c.textSecondary,
                    ),
                  ),
                ],
              );
              final icon = IconBadge(AppIcons.exchange, color: c.accent);
              if (shouldStack(context, box.maxWidth, minWidth: 300)) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (!context.largeText) ...[
                      icon,
                      const SizedBox(width: Space.sm),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          texts,
                          const SizedBox(height: Space.xxs),
                          Wrap(
                            spacing: Space.sm,
                            runSpacing: Space.xxs,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [amount, badge],
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              }
              return Row(
                children: [
                  icon,
                  const SizedBox(width: Space.md),
                  Expanded(child: texts),
                  const SizedBox(width: Space.sm),
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: box.maxWidth * 0.4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        amount,
                        const SizedBox(height: Space.xxs),
                        badge,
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
