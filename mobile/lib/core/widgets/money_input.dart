import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/l10n.dart';
import '../money/money.dart';
import '../money/money_input_formatter.dart';
import 'app_text_field.dart';

/// Amount field: TND, at most 3 decimals, gives a [Decimal] (never a double).
class MoneyInput extends StatelessWidget {
  const MoneyInput({
    super.key,
    required this.controller,
    this.label,
    this.onChanged,
    this.allowZero = false,
    this.textInputAction = TextInputAction.next,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String? label;
  final ValueChanged<Decimal?>? onChanged;
  final bool allowZero;
  final TextInputAction textInputAction;
  final ValueChanged<String>? onSubmitted;

  /// Validation used by the field (exposed for tests and forms).
  static String? validate(
    AppLocalizations l10n,
    String? text, {
    bool allowZero = false,
  }) {
    if (text == null || text.trim().isEmpty) return l10n.errorAmountRequired;
    final value = Money.tryParseInput(text);
    if (value == null) return l10n.errorAmountInvalid;
    if (!allowZero && value <= Decimal.zero) return l10n.errorAmountPositive;
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AppTextField(
      label: label ?? l10n.amountLabel,
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [
        MoneyInputFormatter(),
        FilteringTextInputFormatter.deny(RegExp(r'\s')),
      ],
      suffixText: Money.currency,
      textInputAction: textInputAction,
      onSubmitted: onSubmitted,
      validator: (v) => validate(l10n, v, allowZero: allowZero),
      onChanged: onChanged == null
          ? null
          : (v) => onChanged!(Money.tryParseInput(v)),
    );
  }
}
