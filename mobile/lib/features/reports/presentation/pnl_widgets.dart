import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/theme_context.dart';
import '../../../core/theme/tokens/dimens.dart';
import '../../../core/widgets/app_icons.dart';
import '../../../core/widgets/one_line_label.dart';
import '../../transactions/domain/done_rules.dart';
import '../../transactions/presentation/tx_labels.dart';
import '../domain/pnl.dart';

/// "LC | Overhead Costs: (Office)" -> "Office"; "LC | Bank Fees" -> "Bank Fees".
/// Inside a group the group name is already shown, so only the part after ":" is kept.
String pnlAccountLabel(String name) {
  final bare = displayAccountName(name);
  final i = bare.indexOf(':');
  final s = (i == -1 ? bare : bare.substring(i + 1)).trim();
  return s.replaceAllMapped(RegExp(r'^\((.*)\)$'), (m) => m[1]!);
}

/// "LC | Direct Revenue" -> "Direct Revenue".
String pnlGroupLabel(String name) => displayAccountName(name).trim();

extension PnlLabels on AppLocalizations {
  String pnlResult(PnlResult r) => switch (r) {
    PnlResult.surplus => pnlSurplus,
    PnlResult.deficit => pnlDeficit,
    PnlResult.breakEven => pnlBreakEven,
  };

  String pnlSectionTitle(String key) => switch (key) {
    'revenue' => pnlRevenue,
    'contraRevenue' => pnlContraRevenue,
    'DIRECT_COST' => pnlDirectCosts,
    'EXPENSE' => pnlExpenses,
    'OVERHEAD' => pnlOverhead,
    'AFFILIATION_FEE' => pnlAffiliation,
    _ => pnlLosses,
  };

  String pnlPeriodKind(PnlPeriodKind k) => switch (k) {
    PnlPeriodKind.month => pnlPeriodMonth,
    PnlPeriodKind.semester => pnlPeriodSemester,
    PnlPeriodKind.year => pnlPeriodYear,
    PnlPeriodKind.term => pnlPeriodTerm,
    PnlPeriodKind.custom => pnlPeriodCustom,
  };
}

/// "November 2026", "2026", the semester label, or the custom range.
String pnlPeriodLabel(PnlPeriod p) => switch (p.kind) {
  PnlPeriodKind.month => DateFormat('MMMM yyyy').format(p.month!),
  PnlPeriodKind.year => '${p.year}',
  PnlPeriodKind.term =>
    'Term ${p.year}.${((p.year! + 1) % 100).toString().padLeft(2, '0')}',
  PnlPeriodKind.semester => p.semester!.label,
  PnlPeriodKind.custom => formatRange(p.range!.from, p.range!.to),
};

/// Surplus / Deficit / Break-even: icon + text + color, so it never relies on color alone.
class PnlResultLabel extends StatelessWidget {
  const PnlResultLabel(
    this.result, {
    super.key,
    this.style,
    this.onHero = false,
  });
  final PnlResult result;
  final TextStyle? style;

  /// On a HeroCard: white icon and word (the word and icon carry the meaning).
  final bool onHero;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (icon, color) = switch (result) {
      PnlResult.surplus => (Icons.trending_up, c.income),
      PnlResult.deficit => (Icons.trending_down, c.expense),
      PnlResult.breakEven => (Icons.trending_flat, c.textSecondary),
    };
    final fg = onHero ? context.hero.fg : color;
    final s = (style ?? context.text.labelLarge)?.copyWith(color: fg);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: fg, size: Sizes.iconSm),
        const SizedBox(width: Space.xxs),
        Flexible(child: OneLineLabel(context.l10n.pnlResult(result), style: s)),
      ],
    );
  }
}

/// Net result amount: shown without a sign, because the label next to it says surplus/deficit.
Decimal pnlNetMagnitude(Decimal net) => net.abs();

/// The icon of a P&L section: the same as its classification everywhere (AppIcons).
IconData pnlSectionIcon(String key) => AppIcons.accountGroup(switch (key) {
  'revenue' => 'REVENUE',
  'contraRevenue' => 'CONTRA_REVENUE',
  _ => key,
});
