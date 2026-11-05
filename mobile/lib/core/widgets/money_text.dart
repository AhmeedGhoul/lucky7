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
  });

  final Decimal amount;
  final bool signed;
  final TextStyle? style;
  final bool withCurrency;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final color = !signed || amount == Decimal.zero
        ? null
        : (amount > Decimal.zero ? c.income : c.expense);
    final text = Money.format(
      amount,
      withCurrency: withCurrency,
      signed: signed,
    );
    final plain = Money.format(amount.abs(), withCurrency: false);
    final spoken = amount < Decimal.zero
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
        style: base.copyWith(
          color: color ?? base.color,
          fontFeatures: AppTypography.tabular,
        ),
      ),
    );
  }
}
