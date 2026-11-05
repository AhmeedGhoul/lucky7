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
      builder: (context) => SafeArea(
        child: RadioGroup<TxSort>(
          groupValue: f.sort,
          onChanged: (v) => Navigator.pop(context, v),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (v, label) in [
                (TxSort.dateDesc, l10n.sortDateNewest),
                (TxSort.dateAsc, l10n.sortDateOldest),
                (TxSort.amountDesc, l10n.sortAmountHigh),
                (TxSort.amountAsc, l10n.sortAmountLow),
              ])
                RadioListTile<TxSort>(value: v, title: Text(label)),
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
        title: Text(l10n.tabTransactions),
        actions: [
          IconButton(
            tooltip: l10n.sortBy,
            icon: const Icon(Icons.sort),
            onPressed: () => _pickSort(f),
          ),
          IconButton(
            key: const Key('open-filters'),
            tooltip: l10n.filters,
            icon: Badge(
              isLabelVisible: f.activeCount > 0,
              label: Text('${f.activeCount}'),
              child: const Icon(Icons.filter_list),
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

class _DateBar extends StatelessWidget {
  const _DateBar({
    required this.filters,
    required this.onPreset,
    required this.onShift,
  });
  final TransactionFilters filters;
  final ValueChanged<DatePreset> onPreset;
  final ValueChanged<int> onShift;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final r = filters.range;
    final label = r.isSingleDay
        ? formatDay(r.from)
        : '${formatDay(r.from)} – ${formatDay(r.to)}';
    return Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(
            horizontal: Space.md,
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
                  padding: const EdgeInsets.only(right: Space.xs),
                  child: ChoiceChip(
                    label: Text(text),
                    selected: filters.preset == p,
                    onSelected: (_) => onPreset(p),
                  ),
                ),
            ],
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
              child: Text(
                label,
                textAlign: TextAlign.center,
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
  final DayTotals totals;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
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
          Text(
            [
              l10n.dayIncome(Money.format(totals.income)),
              l10n.dayExpense(Money.format(totals.expense)),
              l10n.dayNet(Money.format(totals.net, signed: true)),
            ].join(' · '),
            style: style,
          ),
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
        padding: const EdgeInsets.symmetric(
          horizontal: Space.md,
          vertical: Space.sm,
        ),
        child: Row(
          children: [
            Container(
              width: Sizes.touchTarget - Space.xs,
              height: Sizes.touchTarget - Space.xs,
              decoration: BoxDecoration(
                color: reversed
                    ? c.surfaceContainer
                    : c.tintOf(tx.typeColor(c)),
                shape: BoxShape.circle,
              ),
              child: Icon(
                tx.typeIcon,
                size: Sizes.iconSm,
                color: reversed ? c.textSecondary : tx.typeColor(c),
              ),
            ),
            const SizedBox(width: Space.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tx.description ?? tx.account.shortName,
                    maxLines: 1,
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
              ),
            ),
            const SizedBox(width: Space.sm),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                TxAmount(tx, key: const Key('tx-row-amount')),
                const SizedBox(height: Space.xxs),
                StatusChip(tx.status),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
