import 'package:flutter/widgets.dart';

import '../theme/tokens/dimens.dart';

/// Window size classes (logical dp width). Tune layouts per class, never per device.
/// - compact: < 360 (small phones, big system font with display zoom)
/// - standard: 360–599 (most phones in portrait)
/// - medium: ≥ 600 (large phones in landscape, foldables, tablets)
enum WindowClass { compact, standard, medium }

abstract final class Breakpoints {
  static const double standard = 360;
  static const double medium = 600;

  static WindowClass of(double width) => width < standard
      ? WindowClass.compact
      : (width < medium ? WindowClass.standard : WindowClass.medium);
}

extension LayoutContext on BuildContext {
  WindowClass get windowClass => Breakpoints.of(MediaQuery.sizeOf(this).width);
  bool get isCompact => windowClass == WindowClass.compact;
  bool get isMedium => windowClass == WindowClass.medium;

  /// Side padding of screens: a little tighter on small screens, roomier on wide ones.
  double get gutter => switch (windowClass) {
    WindowClass.compact => Space.sm,
    WindowClass.standard => Space.md,
    WindowClass.medium => Space.lg,
  };

  /// The system text size factor (1.0 = default; clamped to 2.0 in app.dart).
  double get textScale => MediaQuery.textScalerOf(this).scale(100) / 100;

  /// Big system font: drop decorative icons from tight rows, prefer short labels.
  bool get largeText => textScale >= 1.3;
}

/// True when [width] is too narrow for side-by-side text at the current text size:
/// a row with a label and a value (or a from → to) should then stack vertically.
/// [minWidth] is the width (at text size 1.0) the side-by-side layout needs.
bool shouldStack(BuildContext context, double width, {double minWidth = 260}) =>
    width / (MediaQuery.textScalerOf(context).scale(100) / 100) < minWidth;
