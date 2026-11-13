import 'package:decimal/decimal.dart';
import 'package:dio/dio.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api/api_client.dart';
import '../../core/api/providers.dart';
import '../../core/l10n/l10n.dart';
import '../../core/layout/breakpoints.dart';
import '../../core/money/money.dart';
import '../../core/theme/theme_context.dart';
import '../../core/theme/tokens/dimens.dart';
import '../../core/widgets/app_segmented.dart';
import '../../core/widgets/money_text.dart';
import '../../core/widgets/one_line_label.dart';
import '../../core/widgets/sections.dart';
import '../../core/widgets/states.dart';

class MonthStat {
  const MonthStat(
    this.month,
    this.income,
    this.expenses,
    this.net,
    this.apds,
    this.realizations,
  );
  final DateTime month;
  final Decimal income;
  final Decimal expenses;
  final Decimal net;
  final int apds;
  final int realizations;
}

class RankedAccount {
  const RankedAccount(this.name, this.amount, this.share);
  final String name;
  final Decimal amount;
  final String share;
}

class CategoryStat {
  const CategoryStat(
    this.category,
    this.participants,
    this.expected,
    this.collected,
    this.rate,
  );
  final String category;
  final int participants;
  final Decimal expected;
  final Decimal collected;
  final String? rate;
}

/// `GET /statistics`: read-only figures for the last few months.
class Statistics {
  const Statistics({
    required this.monthly,
    required this.avgIncome,
    required this.avgExpenses,
    required this.avgNet,
    required this.best,
    required this.worst,
    required this.topIncome,
    required this.topExpenses,
    required this.exchange,
    required this.ncYear,
    required this.ncTotal,
    required this.ncPaid,
    required this.ncOutstanding,
  });

  factory Statistics.fromJson(Map<String, dynamic> j) {
    DateTime month(String m) {
      final p = m.split('-');
      return DateTime(int.parse(p[0]), int.parse(p[1]));
    }

    List<RankedAccount> ranked(Object? list) => [
      for (final a in list as List<dynamic>? ?? const [])
        RankedAccount(
          (a as Map<String, dynamic>)['name'] as String,
          Money.parse(a['amount']),
          a['share'] as String,
        ),
    ];
    final avg = j['averages'] as Map<String, dynamic>;
    final nc = j['nationalCommittee'] as Map<String, dynamic>;
    return Statistics(
      monthly: [
        for (final m in j['monthly'] as List<dynamic>)
          MonthStat(
            month((m as Map<String, dynamic>)['month'] as String),
            Money.parse(m['income']),
            Money.parse(m['expenses']),
            Money.parse(m['net']),
            m['apds'] as int? ?? 0,
            m['realizations'] as int? ?? 0,
          ),
      ],
      avgIncome: Money.parse(avg['income']),
      avgExpenses: Money.parse(avg['expenses']),
      avgNet: Money.parse(avg['net']),
      best: j['best'] == null ? null : month(j['best'] as String),
      worst: j['worst'] == null ? null : month(j['worst'] as String),
      topIncome: ranked(j['topIncome']),
      topExpenses: ranked(j['topExpenses']),
      exchange: [
        for (final c in j['exchange'] as List<dynamic>? ?? const [])
          CategoryStat(
            (c as Map<String, dynamic>)['category'] as String,
            c['participants'] as int,
            Money.parse(c['expected']),
            Money.parse(c['collected']),
            c['collectionRate'] as String?,
          ),
      ],
      ncYear: nc['year'] as int,
      ncTotal: Money.parse(nc['total']),
      ncPaid: Money.parse(nc['paid']),
      ncOutstanding: Money.parse(nc['outstanding']),
    );
  }

  final List<MonthStat> monthly;
  final Decimal avgIncome;
  final Decimal avgExpenses;
  final Decimal avgNet;
  final DateTime? best;
  final DateTime? worst;
  final List<RankedAccount> topIncome;
  final List<RankedAccount> topExpenses;
  final List<CategoryStat> exchange;
  final int ncYear;
  final Decimal ncTotal;
  final Decimal ncPaid;
  final Decimal ncOutstanding;
}

class StatisticsApi {
  StatisticsApi(this._dio);
  final Dio _dio;

  Future<Statistics> get(int months) => guardApi(() async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/statistics',
      queryParameters: {'months': months},
    );
    return Statistics.fromJson(res.data!);
  });
}

final statisticsApiProvider = Provider<StatisticsApi>(
  (ref) => StatisticsApi(ref.watch(dioProvider)),
);

final statisticsProvider = FutureProvider.autoDispose.family<Statistics, int>(
  (ref, months) => ref.watch(statisticsApiProvider).get(months),
);

const _categoryNames = {
  'OGV': 'oGV',
  'OGTA': 'oGTa',
  'OGTE': 'oGTe',
  'IGV': 'iGV',
  'IGTA': 'iGTa',
  'IGTE': 'iGTe',
};

/// Income vs expenses per month, averages, best and worst month, where the money comes from and
/// goes, exchange collection by product and the National Committee year.
class StatisticsScreen extends ConsumerStatefulWidget {
  const StatisticsScreen({super.key});

  @override
  ConsumerState<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends ConsumerState<StatisticsScreen> {
  int _months = 6;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final async = ref.watch(statisticsProvider(_months));
    return Scaffold(
      appBar: AppBar(title: AppBarTitle(l10n.statsTitle)),
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(statisticsProvider);
            await ref.read(statisticsProvider(_months).future);
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              context.gutter,
              Space.sm,
              context.gutter,
              Space.xl + MediaQuery.paddingOf(context).bottom,
            ),
            children: [
              AppSegmented<int>(
                key: const Key('stats-months'),
                segments: [
                  AppSegment(3, l10n.statsMonths(3)),
                  AppSegment(6, l10n.statsMonths(6)),
                  AppSegment(12, l10n.statsMonths(12)),
                ],
                selected: _months,
                onChanged: (v) => setState(() => _months = v),
              ),
              const SizedBox(height: Space.md),
              ...async.when(
                loading: () => [
                  const SizedBox(height: 320, child: SkeletonList(count: 4)),
                ],
                error: (e, _) => [
                  SizedBox(
                    height: 320,
                    child: ErrorState(
                      error: e,
                      onRetry: () => ref.invalidate(statisticsProvider),
                    ),
                  ),
                ],
                data: (s) => _body(context, s),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _body(BuildContext context, Statistics s) {
    final l10n = context.l10n;
    final c = context.colors;
    String month(DateTime? d) =>
        d == null ? '—' : DateFormat('MMMM yyyy').format(d);
    const gap = SizedBox(height: Space.sm);
    return [
      SectionCard(
        key: const Key('stats-chart'),
        title: l10n.statsIncomeVsExpenses,
        icon: Icons.bar_chart,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _IncomeExpenseChart(s.monthly),
            const SizedBox(height: Space.xs),
            Wrap(
              spacing: Space.md,
              children: [
                _Legend(color: c.income, label: l10n.statsIncome),
                _Legend(color: c.expense, label: l10n.statsExpenses),
              ],
            ),
          ],
        ),
      ),
      gap,
      SectionCard(
        key: const Key('stats-averages'),
        title: l10n.statsAverages,
        icon: Icons.functions,
        child: Column(
          children: [
            InfoRow(label: l10n.statsIncome, value: MoneyText(s.avgIncome)),
            InfoRow(label: l10n.statsExpenses, value: MoneyText(s.avgExpenses)),
            InfoRow(
              label: l10n.statsNet,
              value: MoneyText(s.avgNet, signed: true),
            ),
            InfoRow(label: l10n.statsBest, value: Text(month(s.best))),
            InfoRow(label: l10n.statsWorst, value: Text(month(s.worst))),
          ],
        ),
      ),
      gap,
      SectionCard(
        key: const Key('stats-exchange-counts'),
        title: l10n.statsApdsTitle,
        icon: Icons.flight_takeoff,
        child: Column(
          children: [
            for (final m in s.monthly)
              InfoRow(
                label: DateFormat('MMM yyyy').format(m.month),
                value: Text(l10n.statsApdsRealizations(m.apds, m.realizations)),
              ),
          ],
        ),
      ),
      gap,
      _RankedCard(
        key: const Key('stats-top-expenses'),
        title: l10n.statsTopExpenses,
        icon: Icons.trending_down,
        items: s.topExpenses,
      ),
      gap,
      _RankedCard(
        key: const Key('stats-top-income'),
        title: l10n.statsTopIncome,
        icon: Icons.trending_up,
        items: s.topIncome,
      ),
      gap,
      SectionCard(
        key: const Key('stats-collection'),
        title: l10n.statsCollection,
        icon: Icons.groups_outlined,
        child: s.exchange.isEmpty
            ? Text(l10n.statsNothing)
            : Column(
                children: [
                  for (final e in s.exchange)
                    InfoRow(
                      label:
                          '${_categoryNames[e.category] ?? e.category} · ${e.participants}',
                      value: Text(
                        e.rate == null
                            ? Money.format(e.collected)
                            : l10n.statsCollected(
                                Money.format(e.collected),
                                Money.format(e.expected),
                                e.rate!,
                              ),
                      ),
                    ),
                ],
              ),
      ),
      gap,
      SectionCard(
        key: const Key('stats-nc'),
        title: l10n.statsNc('${s.ncYear}'),
        icon: Icons.account_balance_outlined,
        child: Column(
          children: [
            InfoRow(label: l10n.ncDue, value: MoneyText(s.ncTotal)),
            InfoRow(label: l10n.ncPaid, value: MoneyText(s.ncPaid)),
            InfoRow(label: l10n.ncLeft, value: MoneyText(s.ncOutstanding)),
          ],
        ),
      ),
    ];
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 12,
        height: 12,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(3),
        ),
      ),
      const SizedBox(width: Space.xxs),
      Text(label, style: context.text.bodySmall),
    ],
  );
}

class _RankedCard extends StatelessWidget {
  const _RankedCard({
    super.key,
    required this.title,
    required this.icon,
    required this.items,
  });
  final String title;
  final IconData icon;
  final List<RankedAccount> items;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SectionCard(
      title: title,
      icon: icon,
      child: items.isEmpty
          ? Text(l10n.statsNothing)
          : Column(
              children: [
                for (final a in items)
                  InfoRow(
                    // "LC | Overhead Costs: (Office)" → "Overhead Costs: (Office)"
                    label: '${a.name.replaceFirst('LC | ', '')} · ${a.share}%',
                    value: MoneyText(a.amount),
                  ),
              ],
            ),
    );
  }
}

class _IncomeExpenseChart extends StatelessWidget {
  const _IncomeExpenseChart(this.months);
  final List<MonthStat> months;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final scale = MediaQuery.textScalerOf(context).scale(1);
    double y(Decimal d) => d.toDouble(); // display only, never used as money
    final maxY = months.fold<double>(
      0,
      (m, p) => [m, y(p.income), y(p.expenses)].reduce((a, b) => a > b ? a : b),
    );
    final labelStyle = context.text.bodySmall?.copyWith(color: c.textSecondary);
    final spoken = [
      for (final m in months)
        '${DateFormat('MMMM').format(m.month)}: ${Money.format(m.income)} / ${Money.format(m.expenses)}',
    ].join('; ');
    return Semantics(
      label: l10n.statsChartSemantics(spoken),
      excludeSemantics: true,
      child: SizedBox(
        height: 160 + 20 * scale,
        child: BarChart(
          BarChartData(
            minY: 0,
            maxY: maxY == 0 ? 1 : maxY * 1.1,
            barTouchData: const BarTouchData(enabled: false),
            borderData: FlBorderData(show: false),
            gridData: const FlGridData(show: false),
            titlesData: FlTitlesData(
              leftTitles: const AxisTitles(),
              rightTitles: const AxisTitles(),
              topTitles: const AxisTitles(),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 20 * scale,
                  getTitlesWidget: (v, meta) {
                    final i = v.toInt();
                    if (i < 0 || i >= months.length) {
                      return const SizedBox.shrink();
                    }
                    return SideTitleWidget(
                      meta: meta,
                      child: Text(
                        DateFormat('MMM').format(months[i].month),
                        style: labelStyle,
                      ),
                    );
                  },
                ),
              ),
            ),
            barGroups: [
              for (final (i, m) in months.indexed)
                BarChartGroupData(
                  x: i,
                  barsSpace: 2,
                  barRods: [
                    BarChartRodData(
                      toY: y(m.income),
                      width: months.length > 6 ? 6 : 10,
                      color: c.income,
                      borderRadius: BorderRadius.circular(Radii.sm),
                    ),
                    BarChartRodData(
                      toY: y(m.expenses),
                      width: months.length > 6 ? 6 : 10,
                      color: c.expense,
                      borderRadius: BorderRadius.circular(Radii.sm),
                    ),
                  ],
                ),
            ],
          ),
          duration: context.reduceMotion ? Duration.zero : Motion.medium,
        ),
      ),
    );
  }
}
