import 'package:flutter/material.dart';

import '../theme/theme_context.dart';
import '../theme/tokens/dimens.dart';

/// Press feedback for tappable surfaces: scales down slightly while the finger is down.
/// Purely visual (taps are still handled by the child's InkWell). Off with reduce motion
/// or when there is no tap handler.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, this.enabled = true});
  final Widget child;
  final bool enabled;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled || context.reduceMotion) return widget.child;
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _down ? Motion.pressScale : 1,
        duration: Motion.press,
        curve: Motion.standard,
        child: widget.child,
      ),
    );
  }
}
