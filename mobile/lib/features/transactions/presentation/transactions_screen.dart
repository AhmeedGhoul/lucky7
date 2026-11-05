import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/paginated.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/money/money.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/theme_context.dart';
import '../../../core/theme/tokens/dimens.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/widgets/edge_fade.dart';
import '../../../core/widgets/one_line_label.dart';
import '../../../core/widgets/paginated_list_view.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/status_chip.dart';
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
      floatingActionButton: FloatingActionButton.extended(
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
class _GroupedList extends ConsumerWidget {
  const _GroupedList({required this.totals, required this.byDate});
  final Map<DateTime, DayTotals> totals;
  final bool byDate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final items = ref.watch(
      transactionListProvider.select(
        (PaginatedState<Transaction> s) => s.items,
      ),
    );
    final entries = groupByDay(items, totals, byDate: byDate);
    // The header goes above the first transaction of its day.
    final headerFor = <String, DayHeaderEntry>{};
    for (var i = 0; i < entries.length - 1; i++) {
      final e = entries[i];
      final next = entries[i + 1];
      if (e is DayHeaderEntry && next is TxEntry) headerFor[next.tx.id] = e;
    }
    return PaginatedListView<Transaction>(
      provider: transactionListProvider,
      separator: false,
      padding: EdgeInsets.only(
        bottom: listBottomPadding + MediaQuery.paddingOf(context).bottom,
      ),
      empty: EmptyState(
        icon: Icons.receipt_long_outlined,
        title: l10n.txEmptyTitle,
        message: l10n.txEmptyBody,
      ),
      itemBuilder: (context, tx) {
        final header = headerFor[tx.id];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (header != null) DayHeader(header.day, header.totals),
            TransactionRow(tx),
          ],
        );
      },
    );
  }
}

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
    // Only the parts that say something; Net only when there is both money in and out.
    final parts = t == null
        ? const <String>[]
        : [
            if (t.income != Money.zero) l10n.dayIncome(Money.format(t.income)),
            if (t.expense != Money.zero)
              l10n.dayExpense(Money.format(t.expense)),
            if (t.income != Money.zero && t.expense != Money.zero)
              l10n.dayNet(Money.format(t.net, signed: true)),
          ];
    final style = context.text.labelMedium?.copyWith(color: c.textSecondary);
    return Container(
      color: c.surfaceLow,
      padding: const EdgeInsets.symmetric(
        horizontal: Space.md,
        vertical: Space.xs,
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: Space.sm,
        children: [
          Text(formatDay(day), style: context.text.titleSmall),
          if (parts.isNotEmpty)
            Text(parts.join(' · '), key: const Key('day-totals'), style: style),
        ],
      ),
    );
  }
}

class TransactionRow extends StatelessWidget {
  const TransactionRow(this.tx, {super.key});
  final Transaction tx;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final who = tx.counterparty?.fullName;
    final subtitle = [
      l10n.typeLabel(tx),
      tx.account.shortName,
      ?who,
    ].join(' · ');
    final reversed = tx.isReversed;
    return InkWell(
      onTap: () => context.push(Routes.transaction(tx.id)),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: context.gutter,
          vertical: Space.sm,
        ),
        child: LayoutBuilder(
          builder: (context, box) {
            final icon = Container(
              width: Sizes.touchTarget - Space.xs,
              height: Sizes.touchTarget - Space.xs,
              decoration: BoxDecoration(
                color: tx.isPosted
                    ? c.tintOf(tx.typeColor(c))
                    : c.surfaceContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(
                tx.typeIcon,
                size: Sizes.iconSm,
                color: tx.typeColorIfPosted(c),
              ),
            );
            final texts = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tx.description ?? tx.account.shortName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodyLarge?.copyWith(
                    decoration: reversed ? TextDecoration.lineThrough : null,
                  ),
                ),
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
            final amount = TxAmount(tx, key: const Key('tx-row-amount'));
            final chip = StatusChip(tx.status, compact: true);
            // Narrow or big text: amount and status go on their own line under the title.
            if (shouldStack(context, box.maxWidth, minWidth: 300)) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  icon,
                  const SizedBox(width: Space.sm),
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
                          children: [amount, chip],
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
                const SizedBox(width: Space.sm),
                Expanded(child: texts),
                const SizedBox(width: Space.sm),
                // Compact trailing block: never more than 40% of the row.
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: box.maxWidth * 0.4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      amount,
                      const SizedBox(height: Space.xxs),
                      chip,
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
