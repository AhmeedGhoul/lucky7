import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../money/money.dart';
import '../theme/theme_context.dart';
import '../theme/tokens/typography.dart';

/// An amount in TND. With [signed], positives are green with "+", negatives red with "−":
/// the sign is always shown, so the meaning never depends on color alone.
class MoneyText extends StatelessWidget {
  const MoneyText(
    this.amount, {
    super.key,
    this.signed = false,
    this.style,
    this.withCurrency = true,
    this.reversed = false,
    this.neutral = false,
  });

  final Decimal amount;
  final bool signed;
  final TextStyle? style;
  final bool withCurrency;

  /// A reversed (cancelled) amount: grey, struck through, never green or red.
  final bool reversed;

  /// No financial effect yet (Draft / Pending): secondary text color, no sign.
  final bool neutral;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final color = reversed || neutral
        ? c.textSecondary
        : !signed || amount == Decimal.zero
        ? null
        : (amount > Decimal.zero ? c.income : c.expense);
    final text = Money.format(
      amount,
      withCurrency: withCurrency,
      signed: signed && !reversed && !neutral,
    );
    final plain = Money.format(amount.abs(), withCurrency: false);
    final spoken = reversed
        ? l10n.amountReversed(plain)
        : neutral
        ? l10n.amountNeutral(plain)
        : amount < Decimal.zero
        ? l10n.amountNegative(plain)
        : (signed && amount > Decimal.zero
              ? l10n.amountPositive(plain)
              : l10n.amountNeutral(plain));
    final base = style ?? context.text.bodyLarge!;
    return Semantics(
      label: spoken,
      excludeSemantics: true,
      child: Text(
        text,
        softWrap: false,
        style: base.copyWith(
          color: color ?? base.color,
          fontFeatures: AppTypography.tabular,
          decoration: reversed ? TextDecoration.lineThrough : null,
          decorationColor: reversed ? c.textSecondary : null,
        ),
      ),
    );
  }
}
