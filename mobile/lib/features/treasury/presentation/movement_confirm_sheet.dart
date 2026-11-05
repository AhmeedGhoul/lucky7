import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/theme_context.dart';
import '../../../core/theme/tokens/dimens.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/flow_diagram.dart';
import '../../../core/widgets/money_text.dart';
import '../domain/operation.dart';
import 'treasury_labels.dart';
import 'treasury_widgets.dart';

FlowEnd flowEndOf(AppLocalizations l10n, FlowSide s) => switch (s) {
  LocationSide(:final location) => FlowEnd(
    label: l10n.locationName(location),
    icon: location.icon,
    isPerson: false,
  ),
  PersonSide(:final person) => FlowEnd(label: person.fullName),
  LenderSide(:final person) => FlowEnd(label: person.fullName),
  OutsideSide(:final correction) => FlowEnd(
    label: l10n.flowSideName(s),
    icon: correction ? Icons.help_outline : Icons.flag_outlined,
    isPerson: false,
  ),
};

/// Shows the money flow in plain words before anything is sent. True = confirmed.
Future<bool> showMovementConfirm(
  BuildContext context,
  OperationDraft d,
) async =>
    await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => MovementConfirmSheet(draft: d),
    ) ??
    false;

class MovementConfirmSheet extends StatelessWidget {
  const MovementConfirmSheet({super.key, required this.draft});
  final OperationDraft draft;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final (from, to) = draft.flow;
    final sentence = l10n.flowSentence(draft);
    final effect = l10n.flowPersonEffect(draft);
    final secondary = context.text.bodyMedium?.copyWith(color: c.textSecondary);
    return SingleChildScrollView(
      key: const Key('movement-confirm'),
      padding: EdgeInsets.fromLTRB(
        Space.lg,
        0,
        Space.lg,
        Space.lg + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.confirmTitle(l10n.operationTitle(draft.kind)),
            style: context.text.headlineSmall,
          ),
          const SizedBox(height: Space.md),
          HeroAmount(draft.amount),
          const SizedBox(height: Space.md),
          FlowDiagram(
            from: flowEndOf(l10n, from),
            to: flowEndOf(l10n, to),
            semanticLabel: sentence,
          ),
          const SizedBox(height: Space.md),
          Text(
            sentence,
            key: const Key('confirm-sentence'),
            style: context.text.bodyLarge,
          ),
          if (effect != null) ...[
            const SizedBox(height: Space.xs),
            Text(effect, key: const Key('confirm-effect'), style: secondary),
          ],
          if (draft.lines.isNotEmpty) ...[
            const SizedBox(height: Space.sm),
            for (final l in draft.lines)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: Space.xxs),
                child: Wrap(
                  spacing: Space.xs,
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    Text(
                      l.expense.description ?? l.expense.account,
                      style: context.text.bodyMedium,
                    ),
                    MoneyText(l.amount, style: context.text.bodyMedium),
                  ],
                ),
              ),
          ],
          if (!draft.affectsPnl) ...[
            const SizedBox(height: Space.sm),
            Row(
              key: const Key('confirm-no-pnl'),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline, size: Sizes.iconSm, color: c.info),
                const SizedBox(width: Space.xs),
                Expanded(child: Text(l10n.confirmNoPnl, style: secondary)),
              ],
            ),
          ],
          const SizedBox(height: Space.lg),
          AppButton(
            key: const Key('op-confirm'),
            label: l10n.confirmSend,
            expand: true,
            haptic: true,
            onPressed: () => Navigator.pop(context, true),
          ),
          const SizedBox(height: Space.xs),
          AppButton.text(
            label: l10n.cancel,
            expand: true,
            onPressed: () => Navigator.pop(context, false),
          ),
        ],
      ),
    );
  }
}
