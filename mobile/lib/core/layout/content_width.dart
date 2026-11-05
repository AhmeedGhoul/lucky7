import 'package:flutter/material.dart';

import '../theme/tokens/dimens.dart';

/// Caps a page at [Sizes.maxContentWidth] and centers it on wide screens (landscape, tablets).
/// The sides keep the scaffold background, so nothing looks cut off.
class ContentWidth extends StatelessWidget {
  const ContentWidth({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Theme.of(context).scaffoldBackgroundColor,
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: Sizes.maxContentWidth),
        child: child,
      ),
    ),
  );
}
