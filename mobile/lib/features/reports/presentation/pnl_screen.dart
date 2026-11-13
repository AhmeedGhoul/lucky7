import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/theme_context.dart';
import '../../../core/theme/tokens/dimens.dart';
import '../../../core/widgets/count_up_money.dart';
import '../../../core/widgets/money_text.dart';
import '../../../core/widgets/surfaces.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/one_line_label.dart';
import '../../../core/widgets/sections.dart';
import '../../../core/widgets/states.dart';
import '../../transactions/presentation/transaction_providers.dart';
import '../../treasury/presentation/treasury_widgets.dart';
import '../domain/pnl.dart';
import 'pnl_account_screen.dart';
import 'pnl_period_sheet.dart';
import 'pnl_widgets.dart';
import 'reports_providers.dart';

/// Spec §9.1 P&L: account-by-account income and expense for a period, grouped by the Chart
/// of Accounts. Every figure comes from the backend (journal lines of Done events only).
class PnlScreen extends ConsumerStatefulWidget {
  const PnlScreen({super.key, this.initial});

  /// Defaults to the current month.
  final PnlPeriod? initial;

  @override
  ConsumerState<PnlScreen> createState() => _PnlScreenState();
}

class _PnlScreenState extends ConsumerState<PnlScreen> {
  late PnlPeriod _period =
      widget.initial ?? PnlPeriod.month(ref.read(clockProvider)());

  Future<void> _choose() async {
    final p = await showPnlPeriodSheet(context, _period);
    if (p != null && mounted) setState(() => _period = p);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final async = ref.watch(pnlReportProvider(_period));
    return Scaffold(
      appBar: AppBar(title: AppBarTitle(l10n.pnlTitle)),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _PeriodBar(
              period: _period,
              onChoose: _choose,
              onStep: (d) => setState(() => _period = _period.step(d)!),
            ),
            Expanded(
              child: async.when(
                loading: () => const SkeletonList(count: 6),
                error: (e, _) => ErrorState(
                  error: e,
                  onRetry: () => ref.invalidate(pnlReportProvider(_period)),
                ),
                data: (r) => RefreshIndicator(
                  onRefresh: () async {
                    ref.invalidate(pnlReportProvider(_period));
                    await ref.read(pnlReportProvider(_period).future);
                  },
                  child: _Body(report: r, period: _period),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PeriodBar extends StatelessWidget {
  const _PeriodBar({
    required this.period,
    required this.onChoose,
    required this.onStep,
  });
  final PnlPeriod period;
  final VoidCallback onChoose;
  final ValueChanged<int> onStep;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final canStep = period.step(1) != null;
    final chip = ActionChip(
      key: const Key('pnl-period'),
      avatar: const Icon(Icons.date_range, size: Sizes.iconSm),
      label: OneLineLabel(
        '${l10n.pnlPeriodKind(period.kind)} · ${pnlPeriodLabel(period)}',
      ),
      onPressed: onChoose,
    );
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: context.gutter,
        vertical: Space.xs,
      ),
      child: Row(
        children: [
          if (canStep)
            IconButton(
              key: const Key('pnl-prev'),
              tooltip: l10n.pnlPrevious,
              icon: const Icon(Icons.chevron_left),
              onPressed: () => onStep(-1),
            ),
          Expanded(child: Center(child: chip)),
          if (canStep)
            IconButton(
              key: const Key('pnl-next'),
              tooltip: l10n.pnlNext,
              icon: const Icon(Icons.chevron_right),
              onPressed: () => onStep(1),
            ),
        ],
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.report, required this.period});
  final PnlReport report;
  final PnlPeriod period;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    const gap = SizedBox(height: Space.md);
    final sections = [
      report.revenue,
      report.contraRevenue,
      ...report.costs,
    ].where((s) => !s.isEmpty);
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        context.gutter,
        Space.xs,
        context.gutter,
        Space.lg + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        PnlSummaryCard(report),
        gap,
        if (report.isEmpty) ...[
          EmptyState(
            key: const Key('pnl-empty'),
            icon: Icons.receipt_long_outlined,
            title: l10n.pnlEmptyTitle,
            message: l10n.pnlEmptyBody,
          ),
          gap,
        ],
        if (report.cash != null) ...[_CashCard(report.cash!), gap],
        for (final s in sections) ...[
          _SectionCard(section: s, period: period),
          gap,
        ],
        NoticeBanner(
          key: const Key('pnl-excluded'),
          icon: Icons.info_outline,
          color: context.colors.info,
          title: l10n.pnlExcludedTitle,
          lines: [Text(l10n.pnlExcludedBody, style: context.text.bodyMedium)],
        ),
      ],
    );
  }
}

/// Gross revenue, refunds & discounts (subtracted), net revenue, expenses and the result.
/// The P&L at a glance: the result as the big figure on a HeroCard, then how it is made.
class PnlSummaryCard extends StatelessWidget {
  const PnlSummaryCard(this.r, {super.key});
  final PnlReport r;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return HeroCard(
      key: const Key('pnl-summary'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MergeSemantics(
            key: const Key('pnl-result'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                HeroChip(
                  label: l10n.pnlResult(r.result),
                  icon: switch (r.result) {
                    PnlResult.surplus => Icons.trending_up,
                    PnlResult.deficit => Icons.trending_down,
                    PnlResult.breakEven => Icons.trending_flat,
                  },
                ),
                const SizedBox(height: Space.sm),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: CountUpMoney(
                    pnlNetMagnitude(r.net),
                    key: const Key('pnl-net'),
                    style: context.amounts.hero.copyWith(
                      color: context.hero.fg,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: Space.md),
          Container(height: 1, color: context.hero.fg.withValues(alpha: 0.2)),
          const SizedBox(height: Space.sm),
          _Line(
            key: const Key('pnl-gross'),
            label: l10n.pnlGrossRevenue,
            amount: r.revenue.total,
          ),
          // Shown on its own line and subtracted (spec §9.1).
          _Line(
            key: const Key('pnl-contra'),
            label: l10n.pnlContraRevenue,
            amount: -r.contraRevenue.total,
          ),
          _Line(
            key: const Key('pnl-net-revenue'),
            label: l10n.pnlNetRevenue,
            amount: r.netRevenue,
            strong: true,
          ),
          _Line(
            key: const Key('pnl-expenses'),
            label: l10n.pnlTotalExpenses,
            amount: -r.totalExpenses,
            strong: true,
          ),
        ],
      ),
    );
  }
}

/// A label / amount line on the hero card.
class _Line extends StatelessWidget {
  const _Line({
    super.key,
    required this.label,
    required this.amount,
    this.strong = false,
  });
  final String label;
  final Decimal amount;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return _LabelAmount(
      label: Text(
        label,
        style: (strong ? context.text.titleSmall : context.text.bodyMedium)
            ?.copyWith(color: strong ? context.hero.fg : context.hero.muted),
      ),
      amount: SlotAmount(
        amount,
        style: (strong ? context.amounts.row : context.amounts.small).copyWith(
          color: context.hero.fg,
        ),
      ),
    );
  }
}

/// Label left, amount right; stacked when narrow or with big text.
class _LabelAmount extends StatelessWidget {
  const _LabelAmount({required this.label, required this.amount});
  final Widget label;
  final Widget amount;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: Sizes.touchTarget - Space.sm),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.xxs),
      child: LayoutBuilder(
        builder: (context, box) =>
            shouldStack(context, box.maxWidth, minWidth: 280)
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

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.section, required this.period});
  final PnlSection section;
  final PnlPeriod period;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    return AppCard(
      key: Key('pnl-section-${section.key}'),
      padding: const EdgeInsets.symmetric(vertical: Space.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Tap the section title: every record of every account in it, for the period.
          InkWell(
            key: Key('pnl-section-open-${section.key}'),
            onTap: () => context.push(
              Routes.pnlAccount(
                '$pnlSectionPrefix${pnlSectionApi(section.key)}',
              ),
              extra: PnlAccountArgs(
                name: l10n.pnlSectionTitle(section.key),
                total: section.total,
                period: period,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: Space.md,
                vertical: Space.xxs,
              ),
              child: Semantics(
                header: true,
                child: Row(
                  children: [
                    if (!context.largeText) ...[
                      IconBadge(
                        pnlSectionIcon(section.key),
                        color: section.key == 'revenue' ? c.success : c.info,
                        size: 36,
                      ),
                      const SizedBox(width: Space.sm),
                    ],
                    Expanded(
                      child: _LabelAmount(
                        label: Text(
                          l10n.pnlSectionTitle(section.key),
                          style: context.text.titleMedium,
                        ),
                        amount: SlotAmount(
                          section.total,
                          key: Key('pnl-section-total-${section.key}'),
                          style: context.amounts.row,
                        ),
                      ),
                    ),
                    const Icon(Icons.chevron_right),
                  ],
                ),
              ),
            ),
          ),
          if (section.key == 'contraRevenue')
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.md),
              child: Text(
                l10n.pnlContraExplain,
                style: context.text.bodySmall?.copyWith(color: c.textSecondary),
              ),
            ),
          for (final g in section.groups)
            // A top-level account (no group node) is shown as a plain account row.
            if (g.accounts.length == 1 && g.accounts.single.id == g.id)
              _AccountRow(account: g.accounts.single, period: period)
            else
              _GroupTile(group: g, period: period, sectionKey: section.key),
        ],
      ),
    );
  }
}

/// A Chart-of-Accounts group: its total, and its accounts when opened.
class _GroupTile extends StatefulWidget {
  const _GroupTile({
    required this.group,
    required this.period,
    required this.sectionKey,
  });
  final PnlGroup group;
  final PnlPeriod period;

  /// Revenue and its refunds can share a group (e.g. "Direct Revenue"), so keys include it.
  final String sectionKey;

  @override
  State<_GroupTile> createState() => _GroupTileState();
}

class _GroupTileState extends State<_GroupTile> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final g = widget.group;
    final name = pnlGroupLabel(g.name);
    final duration = context.reduceMotion ? Duration.zero : Motion.medium;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          expanded: _open,
          label: l10n.expandSemantics(
            name,
            _open ? l10n.expanded : l10n.collapsed,
          ),
          child: InkWell(
            key: Key('pnl-group-${widget.sectionKey}-${g.id}'),
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: Space.md,
                vertical: Space.xxs,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _LabelAmount(
                      label: Text(name, style: context.text.bodyLarge),
                      amount: SlotAmount(
                        g.total,
                        key: Key(
                          'pnl-group-total-${widget.sectionKey}-${g.id}',
                        ),
                        style: context.text.bodyLarge,
                      ),
                    ),
                  ),
                  AnimatedRotation(
                    turns: _open ? 0.5 : 0,
                    duration: duration,
                    curve: Motion.standard,
                    child: Icon(Icons.expand_more, color: c.textSecondary),
                  ),
                ],
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: duration,
          curve: Motion.standard,
          alignment: Alignment.topCenter,
          child: _open
              ? Padding(
                  padding: const EdgeInsetsDirectional.only(start: Space.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final a in g.accounts)
                        _AccountRow(
                          account: a,
                          period: widget.period,
                          inGroup: true,
                        ),
                    ],
                  ),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

class _AccountRow extends StatelessWidget {
  const _AccountRow({
    required this.account,
    required this.period,
    this.inGroup = false,
  });
  final PnlAccountRow account;
  final PnlPeriod period;
  final bool inGroup;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final name = inGroup
        ? pnlAccountLabel(account.name)
        : pnlGroupLabel(account.name);
    return InkWell(
      key: Key('pnl-account-${account.id}'),
      onTap: () => context.push(
        Routes.pnlAccount(account.id),
        extra: PnlAccountArgs(
          name: name,
          total: account.amount,
          period: period,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Space.md,
          vertical: Space.xxs,
        ),
        child: Row(
          children: [
            Expanded(
              child: _LabelAmount(
                label: Text(
                  name,
                  style: context.text.bodyMedium?.copyWith(
                    color: inGroup ? c.textSecondary : null,
                  ),
                ),
                amount: SlotAmount(
                  account.amount,
                  key: Key('pnl-amount-${account.id}'),
                  style: context.text.bodyMedium,
                ),
              ),
            ),
            Icon(Icons.chevron_right, color: c.textSecondary),
          ],
        ),
      ),
    );
  }
}

/// Bank 1, Bank 2 and Petty Cash on the last day of the period: next to the P&L, never in it.
class _CashCard extends StatelessWidget {
  const _CashCard(this.cash);
  final PnlCash cash;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    Widget row(
      String key,
      String label,
      Decimal amount, {
      bool strong = false,
    }) => InfoRow(
      key: Key('pnl-cash-$key'),
      label: label,
      value: MoneyText(amount, style: strong ? context.amounts.row : null),
    );
    return SectionCard(
      key: const Key('pnl-cash'),
      title: l10n.pnlCashTitle(DateFormat('d MMM yyyy').format(cash.asOf)),
      icon: Icons.account_balance_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          row('bank1', l10n.exportBank1, cash.bank1),
          row('bank2', l10n.exportBank2, cash.bank2),
          row('petty', l10n.exportPettyCash, cash.pettyCash),
          const Divider(),
          row('total', l10n.pnlCashTotal, cash.total, strong: true),
        ],
      ),
    );
  }
}
