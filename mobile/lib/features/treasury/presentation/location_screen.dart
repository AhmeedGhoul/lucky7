import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/features.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/money/money.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/theme_context.dart';
import '../../../core/theme/tokens/dimens.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_segmented.dart';
import '../../../core/widgets/money_text.dart';
import '../../../core/widgets/one_line_label.dart';
import '../../../core/widgets/paginated_list_view.dart';
import '../../../core/widgets/sections.dart';
import '../../../core/widgets/states.dart';
import '../../auth/presentation/session_controller.dart';
import '../../transactions/presentation/tx_labels.dart';
import '../domain/operation.dart';
import '../domain/treasury.dart';
import 'treasury_labels.dart';
import 'treasury_providers.dart';
import 'treasury_widgets.dart';

/// One location (spec §6): its book balance, opening balance and movement history.
class LocationScreen extends ConsumerStatefulWidget {
  const LocationScreen({super.key, required this.location});
  final Location location;

  @override
  ConsumerState<LocationScreen> createState() => _LocationScreenState();
}

class _LocationScreenState extends ConsumerState<LocationScreen> {
  bool _allTime = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final key = (location: widget.location, allTime: _allTime);
    return Scaffold(
      appBar: AppBar(title: AppBarTitle(l10n.locationName(widget.location))),
      body: SafeArea(
        bottom: false,
        child: PaginatedListView<LedgerLine>(
          key: ValueKey(key),
          provider: ledgerProvider(key),
          padding: EdgeInsets.only(
            bottom: Space.lg + MediaQuery.paddingOf(context).bottom,
          ),
          header: Padding(
            padding: EdgeInsets.fromLTRB(
              context.gutter,
              context.gutter,
              context.gutter,
              Space.sm,
            ),
            child: _Header(
              location: widget.location,
              allTime: _allTime,
              onRange: (v) => setState(() => _allTime = v),
            ),
          ),
          empty: EmptyState(
            icon: Icons.history,
            title: l10n.locNoMovements,
            message: _allTime
                ? l10n.locNoMovementsAll
                : l10n.locNoMovementsMonth,
          ),
          itemBuilder: (context, line) => LedgerRow(line),
        ),
      ),
    );
  }
}

class _Header extends ConsumerWidget {
  const _Header({
    required this.location,
    required this.allTime,
    required this.onRange,
  });
  final Location location;
  final bool allTime;
  final ValueChanged<bool> onRange;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final c = context.colors;
    final balances = ref.watch(treasuryBalancesProvider).value;
    final balance = balances?.locations[location];
    final cash = !location.isBank;
    final accent = cash ? c.warning : c.primary;
    const gap = SizedBox(height: Space.md);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          key: const Key('loc-hero'),
          padding: const EdgeInsets.all(Space.lg),
          decoration: BoxDecoration(
            color: c.tintOf(accent),
            borderRadius: BorderRadius.circular(Radii.lg),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (!context.largeText) ...[
                    Icon(location.icon, color: accent, size: Sizes.iconSm),
                    const SizedBox(width: Space.xs),
                  ],
                  Expanded(
                    child: Text(
                      cash ? l10n.trPettyCashCaption : l10n.trBankCaption,
                      style: context.text.labelLarge?.copyWith(color: accent),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Space.sm),
              Text(l10n.locBookBalance, style: context.text.bodyMedium),
              if (balance != null)
                HeroAmount(balance, key: const Key('loc-hero-amount'))
              else
                const SkeletonBox(width: 160, height: 36),
            ],
          ),
        ),
        if (balances != null) ...[
          gap,
          _OpeningBalance(
            location: location,
            isSet: balances.openingBalanceSet[location] ?? false,
          ),
        ],
        if (ref.watch(featuresProvider).reconciliation) ...[
          gap,
          AppButton.secondary(
            key: const Key('loc-reconcile'),
            label: l10n.locReconcile,
            icon: context.largeText ? null : Icons.fact_check_outlined,
            expand: true,
            onPressed: () => context.push(
              '${Routes.reconciliationNew}?location=${location.apiValue}',
            ),
          ),
        ],
        gap,
        Semantics(
          header: true,
          child: Text(l10n.locHistory, style: context.text.titleMedium),
        ),
        const SizedBox(height: Space.xs),
        AppSegmented<bool>(
          key: const Key('loc-range'),
          segments: [
            AppSegment(false, l10n.locThisMonth),
            AppSegment(true, l10n.locAllTime),
          ],
          selected: allTime,
          onChanged: onRange,
        ),
      ],
    );
  }
}

/// Set once per location, by VP Finance only (the backend refuses anyone else).
class _OpeningBalance extends ConsumerWidget {
  const _OpeningBalance({required this.location, required this.isSet});
  final Location location;
  final bool isSet;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final c = context.colors;
    if (isSet) {
      return Row(
        key: const Key('opening-set'),
        children: [
          Icon(
            Icons.check_circle_outline,
            color: c.success,
            size: Sizes.iconSm,
          ),
          const SizedBox(width: Space.xs),
          Expanded(
            child: Text(l10n.openingIsSet, style: context.text.bodyMedium),
          ),
        ],
      );
    }
    if (!ref.watch(isVpProvider)) {
      return NoticeBanner(
        key: const Key('opening-fm-note'),
        icon: Icons.lock_outline,
        color: c.info,
        title: l10n.openingNotSet,
        lines: [Text(l10n.openingFmNote, style: context.text.bodyMedium)],
      );
    }
    return NoticeBanner(
      key: const Key('opening-vp'),
      icon: Icons.flag_outlined,
      color: c.info,
      title: l10n.openingNotSet,
      lines: [
        Text(l10n.openingVpNote, style: context.text.bodyMedium),
        const SizedBox(height: Space.sm),
        AppButton(
          key: const Key('set-opening-balance'),
          label: l10n.openingSet,
          onPressed: () => context.push(
            '${Routes.treasuryOperation(OperationKind.openingBalance.name)}'
            '?location=${location.apiValue}',
          ),
        ),
      ],
    );
  }
}

/// The screen behind a history line, or null when it has none (or it is hidden).
String? ledgerLineRoute(LedgerLine line, {required bool reconciliation}) {
  final id = line.sourceId;
  if (id == null) return null;
  return switch (line.source) {
    LedgerSource.transaction => Routes.transaction(id),
    LedgerSource.movement => Routes.movement(id),
    // Still listed, but not opened while Reconcile is hidden (VP decision V2).
    LedgerSource.reconciliation =>
      reconciliation ? Routes.reconciliation(id) : null,
    // VP §10: an exchange payment opens its participant in Operations.
    LedgerSource.exchange =>
      line.participantId == null
          ? null
          : Routes.participant(line.participantId!),
    LedgerSource.other => null,
  };
}

/// One line of a location's history: what it was, the change and the balance after it.
class LedgerRow extends ConsumerWidget {
  const LedgerRow(this.line, {super.key});
  final LedgerLine line;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reconciliation = ref.watch(featuresProvider).reconciliation;
    final c = context.colors;
    final l10n = context.l10n;
    final route = ledgerLineRoute(line, reconciliation: reconciliation);
    final (icon, kind) = switch (line.source) {
      LedgerSource.transaction => (
        Icons.receipt_long_outlined,
        l10n.srcTransaction,
      ),
      LedgerSource.movement => (Icons.swap_horiz, l10n.srcMovement),
      LedgerSource.reconciliation => (
        Icons.fact_check_outlined,
        l10n.srcReconciliation,
      ),
      LedgerSource.exchange => (Icons.flight_takeoff_outlined, l10n.opsBadge),
      LedgerSource.other => (Icons.more_horiz, l10n.srcOther),
    };
    final meta = [
      formatDay(line.date),
      kind,
      if (line.isReversal) l10n.srcReversal,
    ].join(' · ');
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(line.description, style: context.text.bodyLarge),
        Text(
          meta,
          style: context.text.bodySmall?.copyWith(color: c.textSecondary),
        ),
      ],
    );
    final amounts = Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        MoneyText(line.change, signed: true, style: context.text.titleMedium),
        Text(
          l10n.locBalanceAfter(Money.format(line.balance)),
          style: context.text.bodySmall?.copyWith(color: c.textSecondary),
        ),
      ],
    );
    return InkWell(
      key: Key('ledger-${line.sourceId}-${line.change}'),
      onTap: route == null ? null : () => context.push(route),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: Sizes.touchTarget),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: context.gutter,
            vertical: Space.sm,
          ),
          child: LayoutBuilder(
            builder: (context, box) {
              if (shouldStack(context, box.maxWidth, minWidth: 320)) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    text,
                    const SizedBox(height: Space.xxs),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: amounts,
                    ),
                  ],
                );
              }
              return Row(
                children: [
                  if (!context.largeText) ...[
                    Icon(icon, color: c.textSecondary),
                    const SizedBox(width: Space.sm),
                  ],
                  Expanded(child: text),
                  const SizedBox(width: Space.sm),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerEnd,
                      child: amounts,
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
