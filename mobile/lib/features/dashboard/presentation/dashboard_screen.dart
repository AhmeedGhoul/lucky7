import 'package:decimal/decimal.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/offline/conflicts_api.dart';
import '../../../core/offline/outbox_controller.dart';
import '../../../core/offline/connection_banner.dart';
import '../../../core/offline/sync_ui.dart';
import '../../transactions/data/transaction_actions.dart';
import '../../treasury/data/treasury_actions.dart';
import '../../../core/config/features.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/money/money.dart';
import '../../../core/router/routes.dart';
import '../../todos/presentation/todos_screen.dart';
import '../../../core/theme/theme_context.dart';
import '../../../core/theme/tokens/dimens.dart';
import '../../../core/widgets/app_icons.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/lucky7_logo.dart';
import '../../../core/widgets/count_up_money.dart';
import '../../../core/widgets/one_line_label.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/status_chip.dart';
import '../../../core/widgets/surfaces.dart';
import '../../auth/presentation/session_controller.dart';
import '../../../core/widgets/initials_avatar.dart';
import '../../profile/presentation/profile_screen.dart' show roleLabel;
import '../../reports/data/reports_api.dart';
import '../../reports/domain/pnl.dart';
import '../../reports/presentation/pnl_widgets.dart';
import '../../transactions/domain/dates.dart';
import '../../transactions/domain/transaction_filters.dart';
import '../../transactions/presentation/transaction_providers.dart';
import '../../treasury/domain/operation.dart';
import '../../treasury/domain/treasury.dart';
import '../../treasury/presentation/member_positions_sheet.dart';
import '../../treasury/presentation/treasury_labels.dart';
import '../../treasury/presentation/treasury_widgets.dart';
import '../../notifications/notifications.dart';
import '../domain/dashboard.dart';

final dashboardProvider = FutureProvider.autoDispose<Dashboard>(
  (ref) => ref.watch(reportsApiProvider).dashboard(),
);

/// Spec §14.1 dashboard, actuals only. Treasury and member balances are always in separate
/// cards; modules that are not built yet are shown as "coming soon", with no numbers.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final async = ref.watch(dashboardProvider);
    return Scaffold(
      appBar: AppBar(
        // Lucky7: the badge leads the Home title.
        title: Row(
          children: [
            const Lucky7Logo(size: 36),
            const SizedBox(width: Space.sm),
            Flexible(child: AppBarTitle(l10n.tabDashboard)),
            // V30: Live / Waking up / Offline, always current.
            const SizedBox(width: Space.sm),
            const ConnectionBadge(),
          ],
        ),
        actions: const [
          NotificationsButton(),
          _ProfileButton(),
          SizedBox(width: Space.xs),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(dashboardProvider);
            await ref.read(dashboardProvider.future);
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              context.gutter,
              Space.md,
              context.gutter,
              Space.lg + MediaQuery.paddingOf(context).bottom,
            ),
            children: [
              const _Greeting(),
              const SizedBox(height: Space.md),
              // V29: Home's numbers are the server's: waiting changes aren't in them yet.
              const NotCountedNote(
                entities: {movementEntity, transactionEntity},
                padding: EdgeInsets.only(bottom: Space.md),
              ),
              ...async.when(
                loading: () => [
                  const SkeletonCard(lines: 3),
                  const SizedBox(height: Space.sm),
                  const SkeletonCard(),
                ],
                error: (e, _) => [
                  ErrorState(
                    error: e,
                    onRetry: () => ref.invalidate(dashboardProvider),
                  ),
                ],
                data: (d) => _sections(context, d),
              ),
              const SizedBox(height: Space.lg),
              const _QuickActions(),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _sections(BuildContext context, Dashboard d) => [
    if (d.approvalsPending > 0) ...[
      _ApprovalsCard(d.approvalsPending),
      const SizedBox(height: Space.sm),
    ],
    _PlannerCard(d),
    const SizedBox(height: Space.sm),
    _TreasuryCard(d),
    const SizedBox(height: Space.sm),
    _MembersCard(d),
    if (d.exchange != null) ...[
      const SizedBox(height: Space.sm),
      _ExchangeCard(d.exchange!),
    ],
    const SizedBox(height: Space.lg),
    _MonthCard(d),
    const SizedBox(height: Space.lg),
    _Attention(d),
  ];
}

class _Greeting extends ConsumerWidget {
  const _Greeting();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    if (user == null) return const SizedBox.shrink();
    final l10n = context.l10n;
    final c = context.colors;
    return Column(
      key: const Key('dash-greeting'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.dashHello(user.fullName), style: context.text.headlineSmall),
        const SizedBox(height: Space.xxs),
        TonalChip(
          label: roleLabel(l10n, user.role),
          icon: Icons.verified_user_outlined,
          color: c.info,
          compact: true,
        ),
      ],
    );
  }
}

/// Label left, amount right; stacked when narrow or with big text.
class _Row extends StatelessWidget {
  const _Row({required this.label, required this.amount, super.key});
  final Widget label;
  final Widget amount;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.xxs),
      child: LayoutBuilder(
        builder: (context, box) =>
            shouldStack(context, box.maxWidth, minWidth: 260)
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [label, amount],
              )
            : Row(
                children: [
                  Expanded(child: label),
                  const SizedBox(width: Space.sm),
                  Flexible(
                    child: Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: amount,
                    ),
                  ),
                ],
              ),
      ),
    ),
  );
}

/// The hero of Home: the treasury total, big, with the three locations as chips.
class _TreasuryCard extends StatelessWidget {
  const _TreasuryCard(this.d);
  final Dashboard d;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return HeroCard(
      key: const Key('dash-treasury'),
      onTap: () => context.go(Routes.treasury),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.dashTreasuryTotal.toUpperCase(),
                  style: context.overline.copyWith(color: context.hero.muted),
                ),
              ),
              Icon(Icons.chevron_right, color: context.hero.muted),
            ],
          ),
          const SizedBox(height: Space.xs),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: CountUpMoney(
              d.treasuryTotal,
              key: const Key('dash-treasury-total'),
              style: context.amounts.hero.copyWith(color: context.hero.fg),
            ),
          ),
          const SizedBox(height: Space.md),
          LayoutBuilder(
            builder: (context, box) {
              // Two per row when there is room, one per row otherwise.
              final two = !shouldStack(context, box.maxWidth, minWidth: 300);
              final w = two ? (box.maxWidth - Space.xs) / 2 : box.maxWidth;
              return Wrap(
                spacing: Space.xs,
                runSpacing: Space.xs,
                children: [
                  for (final l in Location.values)
                    SizedBox(
                      width: w,
                      child: HeroChip(
                        key: Key('dash-loc-${l.apiValue}'),
                        icon: context.largeText ? null : l.icon,
                        label: l10n.locationName(l),
                        trailing: SlotAmount(
                          d.locations[l]!,
                          style: context.amounts.small.copyWith(
                            color: context.hero.fg,
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Spec §3.2/§14.1: money with members is a separate card, never added to the treasury total.
class _MembersCard extends StatelessWidget {
  const _MembersCard(this.d);
  final Dashboard d;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    Widget figure(String key, String label, Decimal amount) => Column(
      key: Key(key),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: context.overline),
        const SizedBox(height: Space.xxs),
        SlotAmount(
          amount,
          key: Key('$key-amount'),
          style: context.amounts.large,
        ),
      ],
    );
    final held = figure('dash-held', l10n.dashHeldByMembers, d.memberHeldFunds);
    final owed = figure('dash-owed', l10n.dashOwedToMembers, d.owedToMembers);
    return AppCard(
      key: const Key('dash-members'),
      onTap: () => context.go(Routes.treasury),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (!context.largeText) ...[
                IconBadge(AppIcons.withMembers, color: c.info),
                const SizedBox(width: Space.sm),
              ],
              Expanded(
                child: Text(
                  l10n.dashMembersTitle,
                  style: context.text.titleSmall,
                ),
              ),
              Icon(Icons.chevron_right, color: c.textSecondary),
            ],
          ),
          const SizedBox(height: Space.md),
          LayoutBuilder(
            builder: (context, box) =>
                shouldStack(context, box.maxWidth, minWidth: 300)
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      held,
                      const SizedBox(height: Space.sm),
                      owed,
                    ],
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: held),
                      Container(
                        width: 1,
                        height: Space.xxl,
                        margin: const EdgeInsets.symmetric(
                          horizontal: Space.md,
                        ),
                        color: c.outlineVariant,
                      ),
                      Expanded(child: owed),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _MonthCard extends StatelessWidget {
  const _MonthCard(this.d);
  final Dashboard d;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    return AppCard(
      key: const Key('dash-month'),
      onTap: () => context.push(Routes.pnlMonth(d.month)),
      padding: const EdgeInsets.all(Space.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.dashThisMonth(d.monthLabel),
                  style: context.text.titleSmall,
                ),
              ),
              Icon(Icons.chevron_right, color: c.textSecondary),
            ],
          ),
          const SizedBox(height: Space.sm),
          // The result: word + icon (never color alone) and the big net figure.
          MergeSemantics(
            key: const Key('dash-net'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PnlResultLabel(d.result),
                const SizedBox(height: Space.xxs),
                SlotAmount(
                  pnlNetMagnitude(d.net),
                  style: context.amounts.large,
                ),
              ],
            ),
          ),
          const SizedBox(height: Space.md),
          _Row(
            key: const Key('dash-income'),
            label: Text(
              l10n.dashIncome,
              style: context.text.bodyMedium?.copyWith(color: c.textSecondary),
            ),
            amount: SlotAmount(d.income, style: context.amounts.row),
          ),
          _Row(
            key: const Key('dash-expenses'),
            label: Text(
              l10n.dashExpenses,
              style: context.text.bodyMedium?.copyWith(color: c.textSecondary),
            ),
            amount: SlotAmount(-d.expenses, style: context.amounts.row),
          ),
          const SizedBox(height: Space.md),
          Text(l10n.dashTrend.toUpperCase(), style: context.overline),
          const SizedBox(height: Space.sm),
          NetTrendChart(d.trend),
        ],
      ),
    );
  }
}

/// Bars of the monthly net result: up = surplus (green), down = deficit (red).
/// Screen readers get the values as text.
class NetTrendChart extends StatelessWidget {
  const NetTrendChart(this.points, {super.key});
  final List<TrendPoint> points;

  // Drawing only: the chart library needs doubles. Amounts shown as text stay Decimal.
  static double _y(Decimal v) => v.toDouble();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final spoken = points
        .map((p) => '${p.label} ${Money.format(p.net)}')
        .join(', ');
    final labelStyle = context.text.bodySmall?.copyWith(color: c.textSecondary);
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final maxAbs = points.fold<double>(
      0,
      (m, p) => _y(p.net).abs() > m ? _y(p.net).abs() : m,
    );
    final limit = maxAbs == 0 ? 1.0 : maxAbs * 1.1;
    return Semantics(
      key: const Key('dash-trend'),
      label: l10n.dashTrendSemantics(spoken),
      excludeSemantics: true,
      child: SizedBox(
        height: 120 + 20 * scale,
        child: BarChart(
          BarChartData(
            minY: -limit,
            maxY: limit,
            barTouchData: const BarTouchData(enabled: false),
            borderData: FlBorderData(show: false),
            gridData: FlGridData(
              drawVerticalLine: false,
              checkToShowHorizontalLine: (v) => v == 0,
              getDrawingHorizontalLine: (_) =>
                  FlLine(color: c.outlineVariant, strokeWidth: 1),
            ),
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
                    if (i < 0 || i >= points.length) {
                      return const SizedBox.shrink();
                    }
                    final m = PnlPeriod.tryMonth(points[i].month)?.month;
                    return SideTitleWidget(
                      meta: meta,
                      child: Text(
                        m == null ? '' : DateFormat('MMM').format(m),
                        style: i == points.length - 1
                            ? labelStyle?.copyWith(
                                color: c.textPrimary,
                                fontWeight: FontWeight.w700,
                              )
                            : labelStyle,
                      ),
                    );
                  },
                ),
              ),
            ),
            barGroups: [
              for (final (i, p) in points.indexed)
                BarChartGroupData(
                  x: i,
                  barRods: [
                    BarChartRodData(
                      toY: _y(p.net),
                      width: 18,
                      // The current month (last bar) in full color, past months softer.
                      color: (p.net < Decimal.zero ? c.expense : c.income)
                          .withValues(alpha: i == points.length - 1 ? 1 : 0.45),
                      borderRadius: BorderRadius.circular(Radii.sm),
                      backDrawRodData: BackgroundBarChartRodData(
                        show: true,
                        fromY: -limit,
                        toY: limit,
                        color: c.surfaceContainer,
                      ),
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

class _Attention extends ConsumerWidget {
  const _Attention(this.d);
  final Dashboard d;

  void _openStale(BuildContext context, WidgetRef ref) {
    final today = ref.read(clockProvider)();
    // Same rule as the backend count: Draft or Pending, dated on or before staleUntil.
    final f = TransactionFilters.initial(today)
        .withCustomRange(DayRange(DateTime(2000), dayOf(d.staleUntil)), today)
        .withSheet(statuses: {RecordStatus.draft, RecordStatus.pending});
    ref.read(transactionFiltersProvider.notifier).set(f);
    context.go(Routes.transactions);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final c = context.colors;
    final stale = d.staleDrafts + d.stalePending;
    final features = ref.watch(featuresProvider);
    final items = <(String, IconData, Color, String, Decimal?, VoidCallback)>[
      if (d.heldPositions.count > 0)
        (
          'held',
          Icons.account_balance_wallet_outlined,
          c.warning,
          l10n.dashAttnHeld(d.heldPositions.count),
          d.heldPositions.total,
          () => showMemberPositions(context, MemberBalanceKind.held),
        ),
      if (d.owedPositions.count > 0)
        (
          'owed',
          Icons.replay,
          c.warning,
          l10n.dashAttnOwed(d.owedPositions.count),
          d.owedPositions.total,
          () => showMemberPositions(context, MemberBalanceKind.owed),
        ),
      if (d.advancePositions.count > 0)
        (
          'advances',
          Icons.outbound_outlined,
          c.warning,
          l10n.dashAttnAdvances(d.advancePositions.count),
          d.advancePositions.total,
          () => showMemberPositions(context, MemberBalanceKind.advances),
        ),
      // Reconcile is hidden by VP decision V2 (open ones: docs/decisions.md Q7).
      if (features.reconciliation && d.reconciliationsUnderInvestigation > 0)
        (
          'recs',
          Icons.fact_check_outlined,
          c.error,
          l10n.dashAttnRecs(d.reconciliationsUnderInvestigation),
          null,
          () => context.push(Routes.reconciliations),
        ),
      if (stale > 0)
        (
          'stale',
          Icons.schedule,
          c.textSecondary,
          l10n.dashAttnStale(stale, d.staleDays),
          null,
          () => _openStale(context, ref),
        ),
    ];
    return Column(
      key: const Key('dash-attention'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(l10n.dashAttention),
        if (items.isEmpty)
          AppCard(
            key: const Key('attn-none'),
            child: Row(
              children: [
                IconBadge(AppIcons.allClear, color: c.success),
                const SizedBox(width: Space.md),
                Expanded(
                  child: Text(l10n.dashAllClear, style: context.text.bodyLarge),
                ),
              ],
            ),
          )
        else
          for (final (key, icon, color, title, amount, onTap) in items)
            Padding(
              padding: const EdgeInsets.only(bottom: Space.xs),
              child: AppCard(
                key: Key('attn-$key'),
                onTap: onTap,
                padding: const EdgeInsets.symmetric(
                  horizontal: Space.md,
                  vertical: Space.sm,
                ),
                child: Row(
                  children: [
                    if (!context.largeText) ...[
                      IconBadge(icon, color: color),
                      const SizedBox(width: Space.md),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: context.text.titleSmall),
                          if (amount != null)
                            Text(
                              Money.format(amount),
                              style: context.amounts.small.copyWith(
                                color: c.textSecondary,
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: Space.xs),
                    Icon(Icons.chevron_right, color: c.textSecondary),
                  ],
                ),
              ),
            ),
      ],
    );
  }
}

/// V17: VP Finance sees what waits for approval first.
class _ApprovalsCard extends ConsumerWidget {
  const _ApprovalsCard(this.count);
  final int count;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(isVpProvider)) return const SizedBox.shrink();
    return AppCard(
      key: const Key('dash-approvals'),
      onTap: () => context.push(Routes.approvals),
      child: Row(
        children: [
          Icon(Icons.fact_check_outlined, color: context.colors.warning),
          const SizedBox(width: Space.sm),
          Expanded(
            child: Text(
              context.l10n.apprHomeCard(count),
              style: context.text.titleMedium,
            ),
          ),
          const Icon(Icons.chevron_right),
        ],
      ),
    );
  }
}

/// To-Do, National Committee and statistics in one card: what to do next, at a glance.
class _PlannerCard extends ConsumerWidget {
  const _PlannerCard(this.d);
  final Dashboard d;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final c = context.colors;
    final nc = d.nationalCommittee.where((m) => m.outstanding > Decimal.zero);
    final ncLeft = nc.fold(Decimal.zero, (s, m) => s + m.outstanding);
    final ncLate = nc.any((m) => m.overdue);
    final todoLine = d.todoOpen == 0
        ? l10n.dashTodoNone
        : l10n.dashTodoOpen(d.todoOpen, d.todoOverdue, d.todoDueToday);
    Widget row({
      required Key key,
      required IconData icon,
      required Color color,
      required String title,
      required String subtitle,
      required VoidCallback onTap,
    }) => InkWell(
      key: key,
      onTap: onTap,
      borderRadius: BorderRadius.circular(Radii.sm),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.xs),
        child: Row(
          children: [
            Icon(icon, color: color),
            const SizedBox(width: Space.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: context.text.titleSmall),
                  Text(
                    subtitle,
                    style: context.text.bodySmall?.copyWith(
                      color: c.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right),
          ],
        ),
      ),
    );
    return AppCard(
      key: const Key('dash-planner'),
      child: Column(
        children: [
          row(
            key: const Key('dash-todos'),
            icon: Icons.checklist,
            color: d.todoOverdue > 0 ? c.error : c.brand,
            title: l10n.todoTitle,
            subtitle: todoLine,
            onTap: () => context.go(Routes.todos),
          ),
          row(
            key: const Key('dash-nc'),
            icon: Icons.account_balance_outlined,
            color: ncLate ? c.error : (nc.isEmpty ? c.success : c.warning),
            title: l10n.ncTitle,
            subtitle: nc.isEmpty
                ? l10n.dashNcNothing
                : l10n.dashNcLeft(Money.format(ncLeft)),
            onTap: () => context.go(Routes.nationalCommittee),
          ),
          row(
            key: const Key('dash-budget'),
            icon: Icons.savings_outlined,
            color: d.budget == null
                ? c.brand
                : d.budget!.alerts > 0
                ? c.error
                : d.budget!.warnings > 0
                ? c.warning
                : c.success,
            title: l10n.budgetTitle,
            subtitle: d.budget == null
                ? l10n.dashBudgetNone
                : l10n.dashBudgetLine(
                    Money.format(d.budget!.revenueActual),
                    Money.format(d.budget!.revenuePlanned),
                    Money.format(d.budget!.costsActual),
                    Money.format(d.budget!.costsPlanned),
                  ),
            onTap: () => context.go(Routes.budget),
          ),
          row(
            key: const Key('dash-stats'),
            icon: Icons.insights_outlined,
            color: c.brand,
            title: l10n.statsTitle,
            subtitle: l10n.dashStatsHint,
            onTap: () => context.go(Routes.statistics),
          ),
        ],
      ),
    );
  }
}

class _QuickActions extends ConsumerWidget {
  const _QuickActions();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(canEditProvider)) return const SizedBox.shrink();
    final l10n = context.l10n;
    final features = ref.watch(featuresProvider);
    // (key, icon, label, open). Forms are pushed; other tabs are opened with go (no duplicate pages).
    final actions = <(String, IconData, String, VoidCallback)>[
      (
        'new',
        Icons.add,
        l10n.dashNewTransaction,
        () => context.push(Routes.transactionNew),
      ),
      (
        'transfer',
        Icons.swap_horiz,
        l10n.dashTransfer,
        () =>
            context.push(Routes.treasuryOperation(OperationKind.transfer.name)),
      ),
      (
        'nc',
        AppIcons.nationalCommittee,
        l10n.dashPayNc,
        () => context.go(Routes.nationalCommittee),
      ),
      ('todo', Icons.add_task, l10n.dashAddTodo, () => showTodoSheet(context)),
      (
        'operations',
        Icons.flight_takeoff,
        l10n.dashOperations,
        () => context.go(Routes.operations),
      ),
      (
        'stats',
        Icons.insights_outlined,
        l10n.dashStatistics,
        () => context.push(Routes.statistics),
      ),
      if (features.reconciliation)
        (
          'reconcile',
          Icons.fact_check_outlined,
          l10n.dashReconcile,
          () => context.push(Routes.reconciliationNew),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(l10n.dashQuickActions),
        LayoutBuilder(
          builder: (context, box) {
            // Tiles get wider with the text size, so labels never wrap.
            final scale = MediaQuery.textScalerOf(context).scale(1);
            final cols = (box.maxWidth / (110 * scale)).floor().clamp(1, 3);
            final w = (box.maxWidth - Space.sm * (cols - 1)) / cols;
            return Wrap(
              spacing: Space.sm,
              runSpacing: Space.sm,
              children: [
                for (final (key, icon, label, open) in actions)
                  SizedBox(
                    width: w,
                    child: AppCard(
                      key: Key('dash-action-$key'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: Space.xs,
                        vertical: Space.md,
                      ),
                      onTap: open,
                      child: Column(
                        children: [
                          IconBadge(icon),
                          const SizedBox(height: Space.xs),
                          OneLineLabel(label, style: context.text.labelLarge),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// Modules of §14.1 that are not built yet. Title and badge only: never a number.
/// The avatar in Home's app bar: opens the profile (account, Users, sync, sign out).
class _ProfileButton extends ConsumerWidget {
  const _ProfileButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    // V31: a red dot when a change on this phone, or a conflict, waits for a decision.
    final attention =
        ref.watch(outboxProvider.select((o) => o.needAttention)) > 0 ||
        (ref.watch(canEditProvider) &&
            ref.watch(openConflictCountProvider) > 0);
    return IconButton(
      key: const Key('open-profile'),
      tooltip: context.l10n.profileTitle,
      onPressed: () => context.push(Routes.profile),
      icon: Badge(
        key: const Key('profile-attention'),
        isLabelVisible: attention,
        smallSize: 10,
        backgroundColor: context.colors.error,
        child: InitialsAvatar(name: user?.fullName, size: 32),
      ),
    );
  }
}

/// R11: what exchange participants still owe. Opens Operations.
class _ExchangeCard extends StatelessWidget {
  const _ExchangeCard(this.e);
  final ExchangeSummary e;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    return AppCard(
      key: const Key('dash-exchange'),
      onTap: () => context.go(Routes.operations),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (!context.largeText) ...[
                IconBadge(AppIcons.exchange, color: c.accent),
                const SizedBox(width: Space.sm),
              ],
              Expanded(
                child: Text(
                  l10n.dashExchangeTitle,
                  style: context.text.titleSmall,
                ),
              ),
              Icon(Icons.chevron_right, color: c.textSecondary),
            ],
          ),
          const SizedBox(height: Space.md),
          Text(l10n.dashExchangeOutstanding, style: context.overline),
          const SizedBox(height: Space.xxs),
          SlotAmount(
            e.outstanding,
            key: const Key('dash-exchange-outstanding'),
            style: context.amounts.large,
          ),
          const SizedBox(height: Space.sm),
          Wrap(
            spacing: Space.xs,
            runSpacing: Space.xxs,
            children: [
              TonalChip(
                key: const Key('dash-exchange-unpaid'),
                label: l10n.dashExchangeUnpaid(e.unpaidCount),
                icon: Icons.schedule,
                color: e.unpaidCount > 0 ? c.warning : c.success,
                compact: true,
              ),
              if (e.needsReviewCount > 0)
                TonalChip(
                  key: const Key('dash-exchange-review'),
                  label: l10n.dashExchangeReview(e.needsReviewCount),
                  icon: Icons.flag_outlined,
                  color: c.warning,
                  compact: true,
                ),
            ],
          ),
        ],
      ),
    );
  }
}
