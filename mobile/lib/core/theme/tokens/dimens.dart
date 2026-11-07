import 'package:flutter/animation.dart';

/// Spacing scale (dp). Widgets use these, never raw numbers.
abstract final class Space {
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double xxl = 48;
}

abstract final class Radii {
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 28; // bottom sheets
  static const double pill = 999;
}

abstract final class Elevations {
  static const double flat = 0;
  static const double raised = 1;
  static const double overlay = 3;
  static const double modal = 6;
}

/// Minimum touch target (WCAG / Material): 48 x 48 dp.
abstract final class Sizes {
  static const double touchTarget = 48;
  static const double iconSm = 18;
  static const double icon = 24;
  static const double iconLg = 48;
  static const double iconBadge = 40;
  static const double emptyIcon = 72;
  static const double maxContentWidth = 600;
}

abstract final class Motion {
  static const Duration fast = Duration(milliseconds: 150);
  static const Duration medium = Duration(milliseconds: 250);
  static const Duration slow = Duration(milliseconds: 400);
  static const Duration skeletonPulse = Duration(milliseconds: 1100);

  /// Card / tile press feedback (scale down while pressed).
  static const Duration press = Duration(milliseconds: 100);
  static const double pressScale = 0.98;
  static const Curve standard = Curves.easeInOutCubic;
  static const Curve enter = Curves.easeOutCubic;
  static const Curve exit = Curves.easeInCubic;
}
