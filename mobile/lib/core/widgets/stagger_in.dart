import 'package:flutter/material.dart';

import '../theme/theme_context.dart';
import '../theme/tokens/dimens.dart';

/// List-item entrance: fades in and rises 12 dp, each item a little after the previous one.
/// Only when [enabled] (the screen's first load); later rows, pagination and refreshes
/// appear instantly. Off with reduce motion.
class StaggerIn extends StatefulWidget {
  const StaggerIn({
    super.key,
    required this.index,
    required this.enabled,
    required this.child,
  });
  final int index;
  final bool enabled;
  final Widget child;

  /// Items past this index don't wait longer (long lists stay snappy).
  static const maxStagger = 8;
  static const step = Duration(milliseconds: 35);

  @override
  State<StaggerIn> createState() => _StaggerInState();
}

class _StaggerInState extends State<StaggerIn>
    with SingleTickerProviderStateMixin {
  AnimationController? _c;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c != null || !widget.enabled || context.reduceMotion) return;
    final delay = StaggerIn.step * widget.index.clamp(0, StaggerIn.maxStagger);
    final c = AnimationController(vsync: this, duration: delay + Motion.medium);
    _c = c;
    c.forward();
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    if (c == null) return widget.child;
    final delay = StaggerIn.step * widget.index.clamp(0, StaggerIn.maxStagger);
    final total = c.duration!.inMicroseconds;
    final t = CurvedAnimation(
      parent: c,
      curve: Interval(delay.inMicroseconds / total, 1, curve: Motion.enter),
    );
    return AnimatedBuilder(
      animation: t,
      child: widget.child,
      // Lucky7: rows are "dealt" like cards: they rise, settle from a tiny tilt and fade in.
      builder: (context, child) => Opacity(
        opacity: t.value,
        child: Transform.translate(
          offset: Offset(0, Space.md * (1 - t.value)),
          child: Transform.rotate(angle: -0.025 * (1 - t.value), child: child),
        ),
      ),
    );
  }
}
