import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/offline/sync_ui.dart';
import '../../transactions/data/transaction_actions.dart';
import '../data/treasury_actions.dart';
import '../../auth/presentation/session_controller.dart';

import '../../../core/config/features.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/money/money.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/theme_context.dart';
import '../../../core/theme/tokens/dimens.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/money_text.dart';
import '../../../core/widgets/one_line_label.dart';
import '../../../core/widgets/sections.dart';
import '../../../core/widgets/states.dart';
import '../domain/operation.dart';
import '../domain/treasury.dart';
import 'member_positions_sheet.dart';
import 'treasury_labels.dart';
import 'term_opening_card.dart';
import 'treasury_providers.dart';
import 'treasury_widgets.dart';

/// Treasury home (spec §3.2, §6): the three LC money locations and their total, then — kept
/// apart, never added in — the money held by, owed to and advanced to members.
class TreasuryScreen extends ConsumerWidget {
  const TreasuryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final async = ref.watch(treasuryBalancesProvider);
    Future<void> refresh() async {
      ref
        ..invalidate(memberPositionsProvider)
        ..invalidate(treasuryBalancesProvider);
      await ref.read(treasuryBalancesProvider.future);
    }

    return Scaffold(
      appBar: AppBar(
        title: AppBarTitle(l10n.tabTreasury),
        actions: [
          IconButton(
            key: const Key('open-activity'),
            tooltip: l10n.trActivity,
            icon: const Icon(Icons.history),
            onPressed: () => context.push(Routes.treasuryActivity),
          ),
          if (ref.watch(featuresProvider).reconciliation)
            IconButton(
              key: const Key('open-reconciliations'),
              tooltip: l10n.recListTitle,
              icon: const Icon(Icons.fact_check_outlined),
              onPressed: () => context.push(Routes.reconciliations),
            ),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: async.when(
          loading: () => const SkeletonList(count: 6),
          error: (e, _) => ErrorState(
            error: e,
            onRetry: () => ref.invalidate(treasuryBalancesProvider),
          ),
          data: (b) => RefreshIndicator(onRefresh: refresh, child: _Body(b)),
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body(this.b);
  final TreasuryBalances b;

  bool get _empty =>
      b.locations.values.every((v) => v == Decimal.zero) &&
      !b.openingBalanceSet.values.any((v) => v);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    const gap = SizedBox(height: Space.md);
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.all(context.gutter),
      children: [
        // V29: balances are the server's: waiting operations and transactions aren't in them.
        const NotCountedNote(
          entities: {movementEntity, transactionEntity},
          padding: EdgeInsets.only(bottom: Space.md),
        ),
        // V42: a new term: the VP chooses how each account starts.
        const TermOpeningCard(),
        if (_empty) ...[
          NoticeBanner(
            key: const Key('treasury-empty'),
            icon: Icons.inbox_outlined,
            color: c.info,
            title: l10n.trEmptyTitle,
            lines: [Text(l10n.trEmptyBody, style: context.text.bodyMedium)],
          ),
          gap,
        ],
        _TotalCard(b),
        gap,
        for (final l in Location.values) ...[
          _LocationCard(location: l, balance: b.locations[l]!),
          const SizedBox(height: Space.sm),
        ],
        gap,
        Semantics(
          header: true,
          child: Text(l10n.trActions, style: context.text.titleMedium),
        ),
        const SizedBox(height: Space.sm),
        _QuickActions(b),
        const SizedBox(height: Space.lg),
        _PeopleSection(b),
        if (b.correctionsSuspense != Decimal.zero) ...[
          gap,
          _ControlCard(
            key: const Key('suspense-card'),
            icon: Icons.help_outline,
            title: l10n.trSuspenseTitle,
            amount: b.correctionsSuspense,
            body: l10n.trSuspenseBody,
          ),
        ],
        if (b.loansPayable != Decimal.zero) ...[
          gap,
          _ControlCard(
            key: const Key('loans-card'),
            icon: Icons.handshake_outlined,
            title: l10n.trLoansTitle,
            amount: b.loansPayable,
            body: l10n.trLoansBody,
          ),
        ],
        gap,
      ],
    );
  }
}

class _TotalCard extends StatelessWidget {
  const _TotalCard(this.b);
  final TreasuryBalances b;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    return Container(
      key: const Key('treasury-total'),
      padding: const EdgeInsets.all(Space.lg),
      decoration: BoxDecoration(
        color: c.tintOf(c.primary),
        borderRadius: BorderRadius.circular(Radii.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.trTotal, style: context.text.labelLarge),
          const SizedBox(height: Space.xs),
          HeroAmount(b.treasuryTotal, key: const Key('treasury-total-amount')),
          const SizedBox(height: Space.xs),
          Text(
            l10n.trTotalExplain,
            style: context.text.bodySmall?.copyWith(color: c.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _LocationCard extends StatelessWidget {
  const _LocationCard({required this.location, required this.balance});
  final Location location;
  final Decimal balance;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final cash = !location.isBank;
    // Petty Cash looks different on purpose: it is a cash box, not a bank account.
    final accent = cash ? c.warning : c.primary;
    final caption = cash ? l10n.trPettyCashCaption : l10n.trBankCaption;
    final title = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.locationName(location), style: context.text.titleMedium),
        Text(
          caption,
          style: context.text.bodySmall?.copyWith(color: c.textSecondary),
        ),
      ],
    );
    final amount = SlotAmount(
      balance,
      key: Key('loc-amount-${location.apiValue}'),
    );
    return Card(
      key: Key('loc-${location.apiValue}'),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.md),
        side: cash
            ? BorderSide(color: accent, width: 1.5)
            : BorderSide(color: c.outlineVariant),
      ),
      color: cash ? c.tintOf(accent) : null,
      child: InkWell(
        onTap: () => context.push(Routes.treasuryLocation(location.apiValue)),
        child: Padding(
          padding: const EdgeInsets.all(Space.md),
          child: LayoutBuilder(
            builder: (context, box) {
              final icon = context.largeText
                  ? null
                  : Icon(location.icon, color: accent);
              if (shouldStack(context, box.maxWidth, minWidth: 300)) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    title,
                    const SizedBox(height: Space.xxs),
                    amount,
                  ],
                );
              }
              return Row(
                children: [
                  if (icon != null) ...[icon, const SizedBox(width: Space.sm)],
                  Expanded(child: title),
                  const SizedBox(width: Space.sm),
                  Flexible(
                    child: Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: amount,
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

class _QuickActions extends ConsumerWidget {
  const _QuickActions(this.b);
  final TreasuryBalances b;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(canEditProvider)) return const SizedBox.shrink();
    final l10n = context.l10n;
    final features = ref.watch(featuresProvider);
    // VP decision V3: no new advances, but open ones can still be returned.
    final canReturnAdvance =
        features.advances || b.memberAdvances > Decimal.zero;
    final actions = <(String, IconData, String, String)>[
      (
        'transfer',
        Icons.swap_horiz,
        l10n.opTransfer,
        Routes.treasuryOperation(OperationKind.transfer.name),
      ),
      (
        'deposit',
        Icons.south_west,
        l10n.opDeposit,
        Routes.treasuryOperation(OperationKind.deposit.name),
      ),
      (
        'withdrawal',
        Icons.north_east,
        l10n.opWithdrawal,
        Routes.treasuryOperation(OperationKind.withdrawal.name),
      ),
      (
        'handover',
        Icons.move_down,
        l10n.opHandover,
        Routes.treasuryOperation(OperationKind.handover.name),
      ),
      (
        'reimburse',
        Icons.replay,
        l10n.opReimburse,
        Routes.treasuryOperation(OperationKind.reimbursement.name),
      ),
      if (features.advances)
        (
          'advance',
          Icons.outbound_outlined,
          l10n.opAdvance,
          Routes.treasuryOperation(OperationKind.advance.name),
        ),
      if (canReturnAdvance)
        (
          'advance-return',
          Icons.assignment_return_outlined,
          advanceReturnLabel(l10n, features),
          Routes.treasuryOperation(OperationKind.advanceReturn.name),
        ),
      if (features.reconciliation)
        (
          'reconcile',
          Icons.fact_check_outlined,
          l10n.opReconcile,
          Routes.reconciliationNew,
        ),
    ];
    return LayoutBuilder(
      builder: (context, box) {
        // Tiles get wider with the text size, so labels never wrap.
        final scale = MediaQuery.textScalerOf(context).scale(1);
        final cols = (box.maxWidth / (120 * scale)).floor().clamp(2, 4);
        final w = (box.maxWidth - Space.sm * (cols - 1)) / cols;
        return Wrap(
          spacing: Space.sm,
          runSpacing: Space.sm,
          children: [
            for (final (key, icon, label, route) in actions)
              SizedBox(
                width: w,
                child: AppCard(
                  key: Key('action-$key'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: Space.xs,
                    vertical: Space.sm,
                  ),
                  onTap: () => context.push(route),
                  child: Column(
                    children: [
                      Icon(icon, color: context.colors.primary),
                      const SizedBox(height: Space.xxs),
                      OneLineLabel(label, style: context.text.labelLarge),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Spec §3.2: separate control balances, never merged with treasury.
class _PeopleSection extends ConsumerWidget {
  const _PeopleSection(this.b);
  final TreasuryBalances b;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final c = context.colors;
    final positions = ref.watch(memberPositionsProvider).value;
    final rows = [
      (MemberBalanceKind.held, b.memberHeldFunds),
      (MemberBalanceKind.owed, b.owedToMembers),
      (MemberBalanceKind.advances, b.memberAdvances),
    ];
    return SectionCard(
      key: const Key('people-section'),
      title: l10n.trPeopleTitle,
      icon: Icons.groups_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.trPeopleExplain,
            style: context.text.bodySmall?.copyWith(color: c.textSecondary),
          ),
          const SizedBox(height: Space.xs),
          for (final (kind, total) in rows)
            _PeopleRow(
              kind: kind,
              total: total,
              count: positions?.of(kind).length,
              onTap: () => showMemberPositions(context, kind),
            ),
        ],
      ),
    );
  }
}

class _PeopleRow extends StatelessWidget {
  const _PeopleRow({
    required this.kind,
    required this.total,
    required this.count,
    required this.onTap,
  });
  final MemberBalanceKind kind;
  final Decimal total;
  final int? count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final label = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.memberKindTitle(kind), style: context.text.bodyLarge),
        if (count != null)
          Text(
            l10n.trPeopleCount(count!),
            style: context.text.bodySmall?.copyWith(color: c.textSecondary),
          ),
      ],
    );
    final amount = SlotAmount(total, key: Key('people-amount-${kind.name}'));
    return InkWell(
      key: Key('people-${kind.name}'),
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: Sizes.touchTarget),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: Space.xs),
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
                      Icon(Icons.chevron_right, color: c.textSecondary),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class _ControlCard extends StatelessWidget {
  const _ControlCard({
    super.key,
    required this.icon,
    required this.title,
    required this.amount,
    required this.body,
  });
  final IconData icon;
  final String title;
  final Decimal amount;
  final String body;

  @override
  Widget build(BuildContext context) => SectionCard(
    title: title,
    icon: icon,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: MoneyText(amount, style: context.text.titleLarge),
        ),
        const SizedBox(height: Space.xxs),
        Text(
          body,
          style: context.text.bodySmall?.copyWith(
            color: context.colors.textSecondary,
          ),
        ),
        Text(
          context.l10n.trNotInTotal(Money.format(amount)),
          style: context.text.bodySmall?.copyWith(
            color: context.colors.textSecondary,
          ),
        ),
      ],
    ),
  );
}
