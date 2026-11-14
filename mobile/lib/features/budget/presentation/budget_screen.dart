import 'dart:async';

import 'package:decimal/decimal.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/api/app_exception.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/money/money.dart';
import '../../../core/refresh/refresh_all.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/theme_context.dart';
import '../../../core/theme/tokens/dimens.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/money_input.dart';
import '../../../core/widgets/money_text.dart';
import '../../../core/widgets/one_line_label.dart';
import '../../../core/widgets/sections.dart';
import '../../../core/widgets/stagger_in.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/surfaces.dart';
import '../../auth/presentation/session_controller.dart';
import '../../reports/domain/pnl.dart';
import '../../reports/presentation/pnl_account_screen.dart' show PnlAccountArgs;
import '../../reports/presentation/pnl_widgets.dart' show pnlAccountLabel;
import '../../transactions/presentation/transaction_providers.dart';
import '../data/budget_api.dart';
import '../domain/budget.dart';
import 'budget_widgets.dart';

/// "Feb 2026" from "2026-02".
String budgetMonthLabel(String ym, {bool short = false}) {
  final d = DateTime(int.parse(ym.substring(0, 4)), int.parse(ym.substring(5)));
  return DateFormat(short ? 'MMM' : 'MMM yyyy').format(d);
}

/// [part] as a share of [whole] for a progress bar (null without a plan). Display only:
/// the double never goes back into money.
double? barShare(Decimal part, Decimal whole) => whole == Decimal.zero
    ? null
    : (part / whole).toDecimal(scaleOnInfinitePrecision: 4).toDouble();

/// The budget's semester as a P&L period, so the P&L shows exactly the same dates.
PnlPeriod? budgetPnlPeriod(BudgetReport r) =>
    r.startDate == null || r.endDate == null
    ? null
    : PnlPeriod.semester(
        Semester(
          id: r.semesterId,
          label: r.semesterLabel,
          start: r.startDate!,
          end: r.endDate!,
        ),
      );

/// Home → Budget (spec §10, V25): the semester budget against the P&L, with advice.
class BudgetScreen extends ConsumerStatefulWidget {
  const BudgetScreen({super.key, this.initialSemesterId});
  final String? initialSemesterId;

  @override
  ConsumerState<BudgetScreen> createState() => _BudgetScreenState();
}

class _BudgetScreenState extends ConsumerState<BudgetScreen> {
  /// The term (start year) and semester (1 or 2) shown. Null until the list is loaded.
  int? _term;
  int? _number;

  /// A semester to jump to (opened from a link, or just imported).
  late String? _jumpTo = widget.initialSemesterId;

  Future<void> _import() async {
    final saved = await context.push<String>(
      '${Routes.budgetImport}?term=${_term ?? ''}&semester=${_number ?? ''}',
    );
    if (saved != null && mounted) setState(() => _jumpTo = saved);
  }

  /// Picks the term and semester to show: a requested one, else the current semester if it
  /// has a budget, else the latest budget, else today's term and semester.
  void _settle(List<BudgetSemester> all) {
    final today = ref.read(clockProvider)();
    final jump = all.where((s) => s.semesterId == _jumpTo).firstOrNull;
    if (jump != null) {
      _term = jump.termStart;
      _number = jump.number;
      _jumpTo = null;
      return;
    }
    if (_term != null) return;
    final withBudget = all.where((s) => s.hasBudget);
    final pick =
        withBudget.where((s) => s.current).firstOrNull ??
        withBudget.firstOrNull;
    _term = pick?.termStart ?? termStartOf(today);
    _number = pick?.number ?? semesterOf(today);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final canEdit = ref.watch(canEditProvider);
    final async = ref.watch(budgetSemestersProvider);
    return Scaffold(
      appBar: AppBar(
        title: AppBarTitle(l10n.budgetSemesterTitle),
        actions: [
          if (canEdit)
            IconButton(
              key: const Key('budget-import'),
              tooltip: l10n.budgetImport,
              icon: const Icon(Icons.upload_file_outlined),
              onPressed: () => unawaited(_import()),
            ),
        ],
      ),
      body: async.when(
        loading: () => const SkeletonList(),
        error: (e, _) => ErrorState(
          error: e,
          onRetry: () => ref.invalidate(budgetSemestersProvider),
        ),
        data: (semesters) {
          _settle(semesters);
          final term = _term!;
          final number = _number!;
          final shown = semesters
              .where(
                (s) => s.hasBudget && s.termStart == term && s.number == number,
              )
              .firstOrNull;
          return Column(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                  context.gutter,
                  Space.sm,
                  context.gutter,
                  Space.xs,
                ),
                child: TermSemesterPicker(
                  term: term,
                  semester: number,
                  onTerm: (t) => setState(() => _term = t),
                  onSemester: (n) => setState(() => _number = n),
                ),
              ),
              Expanded(
                child: shown != null
                    ? _ReportLoader(
                        key: ValueKey(shown.semesterId),
                        semesterId: shown.semesterId,
                      )
                    : EmptyState(
                        key: const Key('budget-empty'),
                        icon: Icons.savings_outlined,
                        title: l10n.budgetNoneFor(
                          l10n.budgetSemesterN(number),
                          termName(term),
                        ),
                        message: l10n.budgetEmptyBody,
                        actionLabel: canEdit ? l10n.budgetImport : null,
                        onAction: canEdit ? () => unawaited(_import()) : null,
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Loads the report of the chosen month (or the whole semester) and shows the month filter.
class _ReportLoader extends ConsumerStatefulWidget {
  const _ReportLoader({super.key, required this.semesterId});
  final String semesterId;

  @override
  ConsumerState<_ReportLoader> createState() => _ReportLoaderState();
}

class _ReportLoaderState extends ConsumerState<_ReportLoader> {
  String? _month;

  @override
  Widget build(BuildContext context) {
    final key = (semesterId: widget.semesterId, month: _month);
    return switch (ref.watch(budgetReportProvider(key))) {
      AsyncData(:final value) => RefreshIndicator(
        onRefresh: () async => refreshAll(ref),
        child: BudgetReportView(
          value,
          onMonth: (m) => setState(() => _month = m),
        ),
      ),
      AsyncError(:final error) => ErrorState(
        error: error,
        onRetry: () => ref.invalidate(budgetReportProvider(key)),
      ),
      _ => const SkeletonList(),
    };
  }
}

/// Whole semester · Feb · Mar · …: the figures of one month, or of all of them.
class _MonthFilter extends StatelessWidget {
  const _MonthFilter(this.r, {required this.onMonth});
  final BudgetReport r;
  final ValueChanged<String?> onMonth;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SingleChildScrollView(
      key: const Key('budget-months'),
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        children: [
          ChoiceChip(
            key: const Key('budget-month-all'),
            label: Text(l10n.budgetWholeSemester),
            selected: r.month == null,
            onSelected: (_) => onMonth(null),
          ),
          for (final m in r.semesterMonths) ...[
            const SizedBox(width: Space.xs),
            ChoiceChip(
              key: Key('budget-month-chip-$m'),
              label: Text(budgetMonthLabel(m, short: true)),
              selected: r.month == m,
              onSelected: (_) => onMonth(m),
            ),
          ],
        ],
      ),
    );
  }
}

class BudgetReportView extends StatefulWidget {
  const BudgetReportView(this.r, {super.key, this.onMonth});
  final BudgetReport r;

  /// Picks one month (or null = whole semester). Without it, no month filter is shown.
  final ValueChanged<String?>? onMonth;

  @override
  State<BudgetReportView> createState() => _BudgetReportViewState();
}

class _BudgetReportViewState extends State<BudgetReportView> {
  bool _allAdvice = false;
  bool _costsChart = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final r = widget.r;
    const gap = SizedBox(height: Space.md);
    final revenue = r.accounts.where((a) => !a.isCost).toList();
    final costs = r.accounts.where((a) => a.isCost).toList();
    final advice = _allAdvice ? r.advice : r.advice.take(4).toList();
    var i = 0;
    Widget dealt(Widget w) => StaggerIn(index: i++, enabled: true, child: w);
    return ListView(
      key: const Key('budget-report'),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        context.gutter,
        Space.sm,
        context.gutter,
        Space.xl + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        if (widget.onMonth != null && r.semesterMonths.length > 1) ...[
          _MonthFilter(r, onMonth: widget.onMonth!),
          const SizedBox(height: Space.sm),
        ],
        dealt(_ResultHero(r)),
        gap,
        dealt(
          _MeterCard(
            key: const Key('budget-meter-revenue'),
            title: l10n.budgetRevenue,
            icon: Icons.trending_up,
            f: r.revenue,
            higherIsBetter: true,
          ),
        ),
        const SizedBox(height: Space.sm),
        dealt(
          _MeterCard(
            key: const Key('budget-meter-costs'),
            title: l10n.budgetCosts,
            icon: Icons.trending_down,
            f: r.costs,
            higherIsBetter: false,
          ),
        ),
        if (r.advice.isNotEmpty) ...[
          gap,
          SectionHeader(
            l10n.budgetAdvice,
            actionLabel: r.advice.length > 4
                ? (_allAdvice
                      ? l10n.budgetShowLess
                      : l10n.budgetShowAll(r.advice.length))
                : null,
            onAction: () => setState(() => _allAdvice = !_allAdvice),
          ),
          for (final a in advice) ...[
            dealt(_AdviceTile(a, onTap: () => _openFor(context, r, a))),
            const SizedBox(height: Space.xs),
          ],
        ],
        if (r.month == null) ...[
          gap,
          SectionHeader(l10n.budgetByMonth),
          AppCard(
            key: const Key('budget-chart'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(
                      value: false,
                      label: Text(l10n.budgetRevenue),
                    ),
                    ButtonSegment(value: true, label: Text(l10n.budgetCosts)),
                  ],
                  selected: {_costsChart},
                  onSelectionChanged: (s) =>
                      setState(() => _costsChart = s.first),
                ),
                const SizedBox(height: Space.md),
                _MonthChart(r.monthly, costs: _costsChart),
                const SizedBox(height: Space.xs),
                _Legend(costs: _costsChart),
              ],
            ),
          ),
        ],
        if (revenue.isNotEmpty) ...[
          gap,
          SectionHeader(l10n.budgetRevenueAccounts),
          for (final a in revenue) ...[
            dealt(_AccountRow(r, a)),
            const SizedBox(height: Space.xs),
          ],
        ],
        if (costs.isNotEmpty) ...[
          gap,
          SectionHeader(l10n.budgetCostAccounts),
          for (final a in costs) ...[
            dealt(_AccountRow(r, a)),
            const SizedBox(height: Space.xs),
          ],
        ],
      ],
    );
  }

  void _openFor(BuildContext context, BudgetReport r, BudgetAdvice a) {
    final account = r.accounts.where((x) => x.id == a.accountId).firstOrNull;
    if (account != null) unawaited(showBudgetAccountSheet(context, r, account));
  }
}

/// Where the semester stands: the result so far against the plan, and how far in we are.
class _ResultHero extends StatelessWidget {
  const _ResultHero(this.r);
  final BudgetReport r;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final h = context.hero;
    final ahead = r.net.actual >= r.net.plannedToDate;
    return HeroCard(
      key: const Key('budget-hero'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${r.semesterLabel} · ${l10n.budgetTerm(r.term)}',
            style: context.overline.copyWith(color: h.muted),
          ),
          const SizedBox(height: Space.xs),
          Text(
            r.month == null
                ? l10n.budgetResultSoFar
                : l10n.budgetResultIn(budgetMonthLabel(r.month!)),
            style: context.text.titleMedium?.copyWith(color: h.fg),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: MoneyText(
              r.net.actual,
              key: const Key('budget-net-actual'),
              signed: true,
              neutral: true,
              style: context.amounts.hero.copyWith(color: h.fg),
            ),
          ),
          Text(
            l10n.budgetPlannedSoFar(Money.format(r.net.plannedToDate)),
            style: context.text.bodyMedium?.copyWith(color: h.muted),
          ),
          const SizedBox(height: Space.sm),
          HeroChip(
            icon: ahead ? Icons.emoji_events_outlined : Icons.flag_outlined,
            label: ahead ? l10n.budgetAheadOfPlan : l10n.budgetBehindPlan,
          ),
          const SizedBox(height: Space.md),
          Text(
            r.month == null
                ? l10n.budgetElapsed(r.elapsedPercent)
                : l10n.budgetMonthElapsed(r.elapsedPercent),
            style: context.text.labelMedium?.copyWith(color: h.muted),
          ),
          const SizedBox(height: Space.xxs),
          _AnimatedBar(
            value: r.elapsedPercent / 100,
            color: h.fg,
            track: h.chip,
          ),
          if (budgetPnlPeriod(r) != null) ...[
            const SizedBox(height: Space.sm),
            TextButton.icon(
              key: const Key('budget-open-pnl'),
              style: TextButton.styleFrom(
                foregroundColor: h.fg,
                padding: EdgeInsets.zero,
              ),
              icon: const Icon(Icons.query_stats_outlined),
              label: Text(l10n.budgetOpenPnl),
              onPressed: () =>
                  context.push(Routes.pnl, extra: budgetPnlPeriod(r)),
            ),
          ],
        ],
      ),
    );
  }
}

/// A bar that fills up when it appears (instant with reduce motion).
class _AnimatedBar extends StatelessWidget {
  const _AnimatedBar({
    required this.value,
    required this.color,
    required this.track,
    this.mark,
    this.markColor,
  });
  final double value;
  final Color color;
  final Color track;

  /// The "planned so far" tick, 0..1.
  final double? mark;
  final Color? markColor;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: value.clamp(0, 1)),
    duration: context.motion(const Duration(milliseconds: 900)),
    curve: Curves.easeOutCubic,
    builder: (context, v, _) => LayoutBuilder(
      builder: (context, box) => SizedBox(
        height: 12,
        child: Stack(
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: track,
                  borderRadius: BorderRadius.circular(Radii.pill),
                ),
              ),
            ),
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: box.maxWidth * v,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(Radii.pill),
                ),
              ),
            ),
            if (mark != null)
              Positioned(
                left: (box.maxWidth * mark!.clamp(0, 1)) - 1.5,
                top: -2,
                bottom: -2,
                width: 3,
                child: ColoredBox(color: markColor ?? color),
              ),
          ],
        ),
      ),
    ),
  );
}

/// Revenue or costs: actual against the semester plan, with the "so far" tick.
class _MeterCard extends StatelessWidget {
  const _MeterCard({
    super.key,
    required this.title,
    required this.icon,
    required this.f,
    required this.higherIsBetter,
  });
  final String title;
  final IconData icon;
  final BudgetFigures f;
  final bool higherIsBetter;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final good = higherIsBetter
        ? f.actual >= f.plannedToDate
        : f.actual <= f.plannedToDate;
    final color = good ? c.success : (higherIsBetter ? c.warning : c.error);
    final progress = barShare(f.actual, f.planned);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconBadge(icon, color: color, size: 36),
              const SizedBox(width: Space.sm),
              Expanded(child: Text(title, style: context.text.titleMedium)),
              if (progress != null)
                Text(
                  '${(progress * 100).round()}%',
                  style: context.amounts.row.copyWith(color: color),
                ),
            ],
          ),
          const SizedBox(height: Space.sm),
          Wrap(
            spacing: Space.xs,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: [
              MoneyText(f.actual, style: context.amounts.large),
              Text(
                l10n.budgetOfPlanned(Money.format(f.planned)),
                style: context.text.bodyMedium?.copyWith(
                  color: c.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.sm),
          _AnimatedBar(
            value: progress ?? 0,
            color: color,
            track: c.surfaceHigh,
            mark: barShare(f.plannedToDate, f.planned),
            markColor: c.tileBorder,
          ),
          const SizedBox(height: Space.xs),
          Text(
            good
                ? (higherIsBetter
                      ? l10n.budgetRevenueGood(Money.format(f.plannedToDate))
                      : l10n.budgetCostsGood(Money.format(f.plannedToDate)))
                : (higherIsBetter
                      ? l10n.budgetRevenueBad(Money.format(f.plannedToDate))
                      : l10n.budgetCostsBad(Money.format(f.plannedToDate))),
            style: context.text.bodySmall?.copyWith(color: c.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _AdviceTile extends StatelessWidget {
  const _AdviceTile(this.a, {required this.onTap});
  final BudgetAdvice a;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (icon, color) = switch (a.tone) {
      AdviceTone.alert => (Icons.warning_amber_rounded, c.error),
      AdviceTone.warning => (Icons.notifications_active_outlined, c.warning),
      AdviceTone.good => (Icons.thumb_up_alt_outlined, c.success),
    };
    return AppCard(
      key: Key('budget-advice-${a.id}'),
      onTap: a.accountId == null ? null : onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconBadge(icon, color: color, size: 36),
          const SizedBox(width: Space.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(a.title, style: context.text.titleSmall),
                const SizedBox(height: Space.xxs),
                Text(
                  a.body,
                  style: context.text.bodySmall?.copyWith(
                    color: c.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Planned (light) and actual (solid) per month, for revenue or costs. Display only.
class _MonthChart extends StatelessWidget {
  const _MonthChart(this.months, {required this.costs});
  final List<BudgetMonthTotals> months;
  final bool costs;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final scale = MediaQuery.textScalerOf(context).scale(1);
    double y(Decimal d) => d.toDouble(); // display only, never used as money
    final planned = [
      for (final m in months) costs ? m.plannedCosts : m.plannedRevenue,
    ];
    final actual = [
      for (final m in months) costs ? m.actualCosts : m.actualRevenue,
    ];
    final maxY = [
      ...planned,
      ...actual,
    ].fold<double>(0, (m, v) => y(v) > m ? y(v) : m);
    final color = costs ? c.expense : c.income;
    final spoken = [
      for (final (i, m) in months.indexed)
        '${budgetMonthLabel(m.month)}: ${Money.format(actual[i])} / ${Money.format(planned[i])}',
    ].join('; ');
    return Semantics(
      label: l10n.budgetChartSemantics(spoken),
      excludeSemantics: true,
      child: SizedBox(
        height: 170 + 20 * scale,
        child: BarChart(
          BarChartData(
            minY: 0,
            maxY: maxY <= 0 ? 1 : maxY * 1.15,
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
                        budgetMonthLabel(months[i].month, short: true),
                        style: context.text.bodySmall?.copyWith(
                          color: c.textSecondary,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            barGroups: [
              for (final (i, _) in months.indexed)
                BarChartGroupData(
                  x: i,
                  barsSpace: 3,
                  barRods: [
                    BarChartRodData(
                      toY: y(planned[i]),
                      width: months.length > 6 ? 7 : 10,
                      color: color.withValues(alpha: 0.28),
                      borderSide: BorderSide(color: color, width: 1),
                      borderRadius: BorderRadius.circular(Radii.sm),
                    ),
                    BarChartRodData(
                      toY: y(actual[i]),
                      width: months.length > 6 ? 7 : 10,
                      color: color,
                      borderRadius: BorderRadius.circular(Radii.sm),
                    ),
                  ],
                ),
            ],
          ),
          duration: context.motion(const Duration(milliseconds: 600)),
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.costs});
  final bool costs;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final color = costs ? c.expense : c.income;
    Widget item(Color fill, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: fill,
            border: Border.all(color: color),
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: Space.xxs),
        Text(label, style: context.text.bodySmall),
      ],
    );
    return Wrap(
      spacing: Space.md,
      runSpacing: Space.xxs,
      children: [
        item(color.withValues(alpha: 0.28), l10n.budgetPlanned),
        item(color, l10n.budgetActual),
      ],
    );
  }
}

/// One account: actual of planned, a bar, and a status in words.
class _AccountRow extends StatelessWidget {
  const _AccountRow(this.r, this.a);
  final BudgetReport r;
  final BudgetAccount a;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final color = a.status.isAlert
        ? c.error
        : a.status.isBad
        ? c.warning
        : a.status.isGood
        ? c.success
        : c.info;
    return AppCard(
      key: Key('budget-account-${a.id}'),
      onTap: () => unawaited(showBudgetAccountSheet(context, r, a)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(pnlAccountLabel(a.name), style: context.text.titleSmall),
          const SizedBox(height: Space.xxs),
          Wrap(
            spacing: Space.xs,
            runSpacing: Space.xxs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                l10n.budgetActualOfPlanned(
                  Money.format(a.figures.actual),
                  Money.format(a.figures.planned),
                ),
                style: context.text.bodySmall?.copyWith(color: c.textSecondary),
              ),
              TonalChip(
                label: budgetStatusLabel(l10n, a.status),
                color: color,
                compact: true,
              ),
            ],
          ),
          const SizedBox(height: Space.xs),
          _AnimatedBar(
            value:
                barShare(a.figures.actual, a.figures.planned) ??
                (a.figures.actual > Decimal.zero ? 1 : 0),
            color: color,
            track: c.surfaceHigh,
            mark: barShare(a.figures.plannedToDate, a.figures.planned),
            markColor: c.tileBorder,
          ),
        ],
      ),
    );
  }
}

String budgetStatusLabel(AppLocalizations l10n, BudgetStatus s) => switch (s) {
  BudgetStatus.noPlan => l10n.budgetStatusNoPlan,
  BudgetStatus.onTrack => l10n.budgetStatusOnTrack,
  BudgetStatus.ahead => l10n.budgetStatusAhead,
  BudgetStatus.reached => l10n.budgetStatusReached,
  BudgetStatus.behind => l10n.budgetStatusBehind,
  BudgetStatus.near => l10n.budgetStatusNear,
  BudgetStatus.fast => l10n.budgetStatusFast,
  BudgetStatus.over => l10n.budgetStatusOver,
  BudgetStatus.unplanned => l10n.budgetStatusUnplanned,
};

/// One account month by month; each planned amount can be changed (kept in the history).
Future<void> showBudgetAccountSheet(
  BuildContext context,
  BudgetReport r,
  BudgetAccount a,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => _AccountSheet(r: r, a: a),
);

class _AccountSheet extends ConsumerWidget {
  const _AccountSheet({required this.r, required this.a});
  final BudgetReport r;
  final BudgetAccount a;

  Future<void> _edit(BuildContext context, WidgetRef ref, BudgetMonth m) async {
    final l10n = context.l10n;
    final amount = TextEditingController(
      text: m.planned == Decimal.zero ? '' : m.planned.toStringAsFixed(3),
    );
    final reason = TextEditingController();
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheet) => SheetScaffold(
        key: const Key('budget-edit-sheet'),
        title: l10n.budgetEditTitle(budgetMonthLabel(m.month)),
        message: pnlAccountLabel(a.name),
        actions: [
          AppButton(
            key: const Key('budget-edit-save'),
            label: l10n.budgetEditSave,
            expand: true,
            onPressed: () => Navigator.pop(sheet, true),
          ),
        ],
        body: [
          MoneyInput(
            key: const Key('budget-edit-amount'),
            controller: amount,
            label: l10n.budgetPlanned,
            allowZero: true,
          ),
          const SizedBox(height: Space.sm),
          TextField(
            key: const Key('budget-edit-reason'),
            controller: reason,
            maxLength: 500,
            decoration: InputDecoration(labelText: l10n.budgetEditReason),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final value = Money.tryParseInput(amount.text) ?? Decimal.zero;
    try {
      await ref
          .read(budgetApiProvider)
          .edit(
            r.semesterId,
            accountId: a.id,
            month: m.month,
            amount: value.toStringAsFixed(3),
            reason: reason.text,
          );
      refreshAll(ref);
      if (context.mounted) {
        Navigator.pop(context);
        AppSnackbar.success(context, l10n.budgetEdited);
      }
    } on AppException catch (e) {
      if (context.mounted) AppSnackbar.error(context, e);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final c = context.colors;
    final canEdit = ref.watch(canEditProvider);
    final history = ref.watch(
      budgetHistoryProvider((semesterId: r.semesterId, accountId: a.id)),
    );
    return SheetScaffold(
      key: const Key('budget-account-sheet'),
      title: pnlAccountLabel(a.name),
      message: l10n.budgetActualOfPlanned(
        Money.format(a.figures.actual),
        Money.format(a.figures.planned),
      ),
      body: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final m in a.monthly)
              InfoRow(
                key: Key('budget-month-${m.month}'),
                label: budgetMonthLabel(m.month),
                value: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        l10n.budgetActualOfPlanned(
                          Money.format(m.actual),
                          Money.format(m.planned),
                        ),
                        textAlign: TextAlign.end,
                        style: context.text.bodyMedium,
                      ),
                    ),
                    if (canEdit)
                      IconButton(
                        key: Key('budget-edit-${m.month}'),
                        tooltip: l10n.budgetEditTitle(
                          budgetMonthLabel(m.month),
                        ),
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: () => unawaited(_edit(context, ref, m)),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: Space.md),
            if (budgetPnlPeriod(r) != null)
              AppButton.secondary(
                key: const Key('budget-account-pnl'),
                label: l10n.budgetSeeInPnl,
                icon: Icons.receipt_long_outlined,
                expand: true,
                onPressed: () {
                  Navigator.pop(context);
                  context.push(
                    Routes.pnlAccount(a.id),
                    extra: PnlAccountArgs(
                      name: pnlAccountLabel(a.name),
                      total: a.figures.actual,
                      period: budgetPnlPeriod(r)!,
                    ),
                  );
                },
              ),
            const SizedBox(height: Space.md),
            Text(l10n.budgetHistory, style: context.text.titleSmall),
            const SizedBox(height: Space.xs),
            switch (history) {
              AsyncData(:final value) when value.isEmpty => Text(
                l10n.budgetHistoryNone,
                style: context.text.bodySmall?.copyWith(color: c.textSecondary),
              ),
              AsyncData(:final value) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final h in value.take(20))
                    Padding(
                      padding: const EdgeInsets.only(bottom: Space.xs),
                      child: Text(
                        [
                          budgetMonthLabel(h.month),
                          '${h.oldAmount == null ? '—' : Money.format(h.oldAmount!)} → ${Money.format(h.newAmount)}',
                          h.imported ? l10n.budgetHistoryImport : h.changedBy,
                          DateFormat('d MMM yyyy').format(h.changedAt),
                          if (h.reason != null) h.reason!,
                        ].join(' · '),
                        style: context.text.bodySmall,
                      ),
                    ),
                ],
              ),
              _ => const SizedBox.shrink(),
            },
          ],
        ),
      ],
    );
  }
}
