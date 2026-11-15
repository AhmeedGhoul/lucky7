import 'package:flutter/material.dart';

import '../../../core/theme/theme_context.dart';
import '../../../core/theme/tokens/colors.dart';
import '../../../core/widgets/money_text.dart';
import '../../../core/widgets/one_line_label.dart';
import '../../../core/widgets/status_chip.dart';
import '../domain/transaction.dart';

/// The same icon and color for a transaction type everywhere (list rows, detail header).
extension TxVisuals on Transaction {
  IconData get typeIcon => isRefund
      ? Icons.replay
      : (type == TxType.income ? Icons.south_west : Icons.north_east);

  /// Income green, expense red, refund amber: semantic tokens only.
  Color typeColor(AppColors c) =>
      isRefund ? c.warning : (type == TxType.income ? c.income : c.expense);

  /// Done: the only status with a financial effect.
  /// Done and accepted by the server: a Done record still waiting on the phone has not posted
  /// anything yet (V29), so it is drawn like a draft.
  bool get isPosted => status == RecordStatus.done && syncState == null;

  /// The type color when Done, secondary text otherwise (Draft, Pending, reversed).
  Color typeColorIfPosted(AppColors c) =>
      isPosted ? typeColor(c) : c.textSecondary;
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
    // Only Done amounts are real money (spec §4.4): Draft / Pending stay neutral.
    final text = MoneyText(
      tx.isPosted ? tx.signedAmount : tx.amount,
      signed: tx.isPosted,
      reversed: tx.isReversed,
      neutral: !tx.isPosted && !tx.isReversed,
      style: style,
    );
    // Amounts never wrap: they shrink (down to 70%) to fit their slot.
    final fitted = ShrinkToFit(minScale: 0.7, child: text);
    if (context.reduceMotion) return fitted;
    return Hero(
      tag: heroTag(tx.id),
      // Scale the text instead of re-wrapping it while the size changes.
      flightShuttleBuilder: (_, _, _, _, to) => FittedBox(
        fit: BoxFit.contain,
        alignment: AlignmentDirectional.centerStart,
        child: (to.widget as Hero).child,
      ),
      // Material keeps the text styled while it flies in the overlay.
      child: Material(type: MaterialType.transparency, child: fitted),
    );
  }
}
