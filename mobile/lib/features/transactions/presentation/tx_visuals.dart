import 'package:flutter/material.dart';

import '../../../core/theme/theme_context.dart';
import '../../../core/theme/tokens/colors.dart';
import '../../../core/widgets/money_text.dart';
import '../domain/transaction.dart';

/// The same icon and color for a transaction type everywhere (list rows, detail header).
extension TxVisuals on Transaction {
  IconData get typeIcon => isRefund
      ? Icons.replay
      : (type == TxType.income ? Icons.south_west : Icons.north_east);

  /// Income green, expense red, refund amber: semantic tokens only.
  Color typeColor(AppColors c) =>
      isRefund ? c.warning : (type == TxType.income ? c.income : c.expense);
}

/// The amount of a transaction, shared by the list row and the detail header so it can
/// fly between them (Hero). Reversed amounts are grey and struck through. With reduce
/// motion there is no flight.
class TxAmount extends StatelessWidget {
  const TxAmount(this.tx, {super.key, this.style});
  final Transaction tx;
  final TextStyle? style;

  static Object heroTag(String id) => 'tx-amount-$id';

  @override
  Widget build(BuildContext context) {
    final text = MoneyText(
      tx.signedAmount,
      signed: !tx.isReversed,
      reversed: tx.isReversed,
      style: style,
    );
    if (context.reduceMotion) return text;
    return Hero(
      tag: heroTag(tx.id),
      // Scale the text instead of re-wrapping it while the size changes.
      flightShuttleBuilder: (_, _, _, _, to) => FittedBox(
        fit: BoxFit.contain,
        alignment: AlignmentDirectional.centerStart,
        child: (to.widget as Hero).child,
      ),
      // Material keeps the text styled while it flies in the overlay.
      child: Material(type: MaterialType.transparency, child: text),
    );
  }
}
