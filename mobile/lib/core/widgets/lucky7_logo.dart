import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../theme/theme_context.dart';
import '../theme/tokens/dimens.dart';

/// The Lucky7 badge (assets/brand/lucky7_logo.png). Its label is the app name for screen readers.
class Lucky7Logo extends StatelessWidget {
  const Lucky7Logo({super.key, this.size = 96});
  final double size;

  static const asset = 'assets/brand/lucky7_logo.png';

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: context.l10n.appName,
    excludeSemantics: true,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.18),
      child: Image.asset(
        asset,
        width: size,
        height: size,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.medium,
        // Never a crash over a picture: a red "7" tile if the asset can't load.
        errorBuilder: (context, _, _) => Container(
          width: size,
          height: size,
          color: context.colors.brand,
          alignment: Alignment.center,
          child: Text(
            '7',
            style: TextStyle(
              color: Colors.white,
              fontSize: size * 0.6,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      ),
    ),
  );
}

/// The logo "lands on the board": drops in, overshoots a little and settles with a small wobble.
/// Instant with reduce motion.
class LogoDrop extends StatelessWidget {
  const LogoDrop({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: context.motion(const Duration(milliseconds: 900)),
    curve: Curves.elasticOut,
    builder: (context, t, child) => Opacity(
      opacity: t.clamp(0.0, 1.0),
      child: Transform.translate(
        offset: Offset(0, -Space.xl * (1 - t)),
        child: Transform.rotate(
          angle: 0.12 * (1 - t),
          child: Transform.scale(scale: 0.6 + 0.4 * t, child: child),
        ),
      ),
    ),
    child: child,
  );
}
