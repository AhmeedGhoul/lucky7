import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';

import '../theme/theme_context.dart';
import 'money_text.dart';

/// A [MoneyText] that counts up from zero the first time it is shown (display only).
///
/// The intermediate numbers are Decimal: `amount × t`, with the animation fraction `t`
/// rounded to 3 decimals, so no money ever passes through a double. The last frame is
/// always exactly [amount]. It plays once per screen: a new value later (pull-to-refresh)
/// is shown straight away. Never animates with reduce motion. Screen readers always hear
/// the final amount.
class CountUpMoney extends StatefulWidget {
  const CountUpMoney(
    this.amount, {
    super.key,
    this.style,
    this.signed = false,
    this.duration = const Duration(milliseconds: 600),
  });

  final Decimal amount;
  final TextStyle? style;
  final bool signed;
  final Duration duration;

  /// The value shown at animation fraction [t] (0..1). Exact at t = 1.
  static Decimal valueAt(Decimal amount, double t) {
    if (t >= 1) return amount;
    if (t <= 0) return Decimal.zero;
    final f = Decimal.parse(t.toStringAsFixed(3));
    return (amount * f).round(scale: 3);
  }

  @override
  State<CountUpMoney> createState() => _CountUpMoneyState();
}

class _CountUpMoneyState extends State<CountUpMoney>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: widget.duration,
  );
  late final Animation<double> _t = CurvedAnimation(
    parent: _c,
    curve: Curves.easeOutCubic,
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (context.reduceMotion) {
      _c.value = 1;
    } else {
      _c.forward().whenComplete(() {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void didUpdateWidget(CountUpMoney old) {
    super.didUpdateWidget(old);
    // A refreshed value: no replay, show it now.
    if (old.amount != widget.amount) _c.value = 1;
    _started = true;
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final finalText = MoneyText(
      widget.amount,
      style: widget.style,
      signed: widget.signed,
    );
    if (_c.isCompleted) return finalText;
    // The invisible final value keeps the width steady (no jitter while counting)
    // and is what screen readers hear; the counting number is drawn on top.
    return Stack(
      alignment: AlignmentDirectional.centerStart,
      children: [
        Opacity(opacity: 0, alwaysIncludeSemantics: true, child: finalText),
        ExcludeSemantics(
          child: AnimatedBuilder(
            animation: _t,
            builder: (context, _) => MoneyText(
              CountUpMoney.valueAt(widget.amount, _t.value),
              style: widget.style,
              signed: widget.signed,
            ),
          ),
        ),
      ],
    );
  }
}
