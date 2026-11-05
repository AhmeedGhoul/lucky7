import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/theme_context.dart';
import '../../../core/theme/tokens/dimens.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/one_line_label.dart';
import '../../../core/widgets/paginated_list_view.dart';
import '../../../core/widgets/states.dart';
import '../../transactions/domain/done_rules.dart';
import '../../treasury/presentation/treasury_widgets.dart';
import '../domain/pnl.dart';
import 'pnl_widgets.dart';
import 'reports_providers.dart';

/// What the P&L passes to the drill-down (route `extra`).
class PnlAccountArgs {
  const PnlAccountArgs({
    required this.name,
    required this.total,
    required this.period,
  });
  final String name;
  final Decimal total;
  final PnlPeriod period;
}

/// The route of the record behind a journal line, or null when it has no screen yet.
String? pnlSourceRoute(PnlEntry e) => switch (e.source) {
  PnlSource.transaction => Routes.transaction(e.sourceId),
  PnlSource.movement => Routes.movement(e.sourceId),
  PnlSource.reconciliation => Routes.reconciliation(e.sourceId),
  PnlSource.other => null,
};

/// Spec §9.1 drill-down: every posted journal line behind one P&L account's amount.
class PnlAccountScreen extends StatelessWidget {
  const PnlAccountScreen({
    super.key,
    required this.accountId,
    required this.args,
  });
  final String accountId;
  final PnlAccountArgs args;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: AppBarTitle(args.name)),
      body: SafeArea(
        bottom: false,
        child: PaginatedListView<PnlEntry>(
          provider: pnlEntriesProvider((
            accountId: accountId,
            period: args.period,
          )),
          padding: EdgeInsets.only(
            bottom: Space.lg + MediaQuery.paddingOf(context).bottom,
          ),
          header: Padding(
            padding: EdgeInsets.fromLTRB(
              context.gutter,
              Space.sm,
              context.gutter,
              Space.sm,
            ),
            child: AppCard(
              key: const Key('pnl-account-header'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(args.name, style: context.text.titleMedium),
                  Text(
                    pnlPeriodLabel(args.period),
                    style: context.text.bodySmall?.copyWith(
                      color: context.colors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: Space.xs),
                  Text(l10n.pnlAccountTotal, style: context.text.labelLarge),
                  HeroAmount(args.total, key: const Key('pnl-account-total')),
                ],
              ),
            ),
          ),
          empty: EmptyState(
            icon: Icons.receipt_long_outlined,
            title: l10n.pnlNoEntries,
          ),
          itemBuilder: (context, e) => PnlEntryRow(e),
        ),
      ),
    );
  }
}

class PnlEntryRow extends StatelessWidget {
  const PnlEntryRow(this.e, {super.key});
  final PnlEntry e;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final route = pnlSourceRoute(e);
    final source = switch (e.source) {
      PnlSource.transaction => l10n.pnlSourceTransaction,
      PnlSource.movement => l10n.pnlSourceMovement,
      PnlSource.reconciliation => l10n.pnlSourceReconciliation,
      PnlSource.other => null,
    };
    final meta = [
      DateFormat('d MMM yyyy').format(e.date),
      ?source,
      if (e.isReversal) l10n.pnlReversal,
    ].join(' · ');
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(displayAccountName(e.description), style: context.text.bodyLarge),
        Text(
          meta,
          style: context.text.bodySmall?.copyWith(color: c.textSecondary),
        ),
      ],
    );
    final amount = SlotAmount(
      e.amount,
      key: Key('pnl-entry-amount-${e.entryId}'),
      style: context.text.bodyLarge,
    );
    return InkWell(
      key: Key('pnl-entry-${e.entryId}'),
      onTap: route == null ? null : () => context.push(route),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: Sizes.touchTarget),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: context.gutter,
            vertical: Space.sm,
          ),
          child: LayoutBuilder(
            builder: (context, box) =>
                shouldStack(context, box.maxWidth, minWidth: 300)
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [text, amount],
                  )
                : Row(
                    children: [
                      Expanded(child: text),
                      const SizedBox(width: Space.sm),
                      Flexible(
                        child: Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: amount,
                        ),
                      ),
                      if (route != null)
                        Icon(Icons.chevron_right, color: c.textSecondary),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
