import 'package:flutter/material.dart';

import '../theme/tokens/dimens.dart';
import 'board.dart';

/// The standard card: a Lucky7 board tile (ink outline, hard shadow). Tappable cards get ink
/// and press down onto their shadow.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(Space.md),
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return BoardTile(
      pressable: onTap != null,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}
