import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/theme_context.dart';
import '../../../core/theme/tokens/dimens.dart';
import '../../../core/widgets/money_text.dart';
import '../../../core/widgets/one_line_label.dart';
import '../../../core/widgets/paginated_list_view.dart';
import '../../../core/widgets/states.dart';
import '../../transactions/presentation/tx_labels.dart';
import '../domain/treasury.dart';
import 'treasury_labels.dart';
import 'treasury_providers.dart';

/// V14: every treasury operation (deposit, withdrawal, transfer, handover, reimbursement…),
/// newest first, with who recorded it. A row opens the operation and its audit trail.
/// These are movements of money, not transactions: they never change the P&L.
class TreasuryActivityScreen extends StatelessWidget {
  const TreasuryActivityScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: AppBarTitle(l10n.trActivity)),
      body: SafeArea(
        bottom: false,
        child: PaginatedListView<Movement>(
          provider: treasuryActivityProvider,
          padding: EdgeInsets.only(
            bottom: Space.lg + MediaQuery.paddingOf(context).bottom,
          ),
          empty: EmptyState(
            icon: Icons.history,
            title: l10n.trActivityEmpty,
            message: l10n.trActivityEmptyBody,
          ),
          itemBuilder: (context, m) => ActivityRow(m),
        ),
      ),
    );
  }
}

class ActivityRow extends StatelessWidget {
  const ActivityRow(this.m, {super.key});
  final Movement m;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final where = [
      if (m.from != null) l10n.locationName(m.from!),
      if (m.to != null) l10n.locationName(m.to!),
    ].join(' → ');
    final title = [
      l10n.activityLabel(m),
      if (m.person != null) m.person!.fullName else if (where.isNotEmpty) where,
    ].join(' · ');
    final by = l10n.trActivityBy(formatDay(m.date), m.createdBy ?? '—');
    return InkWell(
      key: Key('activity-${m.id}'),
      onTap: () => context.push(Routes.movement(m.id)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: Sizes.touchTarget),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: context.gutter,
            vertical: Space.sm,
          ),
          child: LayoutBuilder(
            builder: (context, box) {
              final text = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: context.text.bodyLarge),
                  Text(
                    m.reversed ? '$by · ${l10n.txReversed}' : by,
                    style: context.text.bodySmall?.copyWith(
                      color: c.textSecondary,
                    ),
                  ),
                  if (m.description != null && m.description!.isNotEmpty)
                    Text(
                      m.description!,
                      style: context.text.bodySmall?.copyWith(
                        color: c.textSecondary,
                      ),
                    ),
                ],
              );
              final amount = MoneyText(
                m.amount,
                reversed: m.reversed,
                style: context.amounts.row,
              );
              // Narrow screen or large text: the amount goes under the text.
              return shouldStack(context, box.maxWidth, minWidth: 320)
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [text, const SizedBox(height: 2), amount],
                    )
                  : Row(
                      children: [
                        Expanded(child: text),
                        const SizedBox(width: Space.sm),
                        amount,
                      ],
                    );
            },
          ),
        ),
      ),
    );
  }
}
