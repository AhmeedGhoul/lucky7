import 'package:flutter/material.dart';

import '../theme/tokens/dimens.dart';

/// Softly fades the left and right edges of a horizontal scroller, so a chip that
/// continues off-screen reads as "there is more" instead of looking cut off.
class EdgeFade extends StatelessWidget {
  const EdgeFade({super.key, required this.child, this.width = Space.md});
  final Widget child;
  final double width;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final w = constraints.maxWidth;
      if (!w.isFinite || w <= width * 2) return child;
      final stop = width / w;
      return ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (rect) => LinearGradient(
          colors: const [
            Colors.transparent,
            Colors.black,
            Colors.black,
            Colors.transparent,
          ],
          stops: [0, stop, 1 - stop, 1],
        ).createShader(rect),
        child: child,
      );
    },
  );
}
