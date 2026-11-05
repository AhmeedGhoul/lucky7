import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// A label that always stays on one line and is never broken mid-word:
/// it shrinks slightly (down to [minScale]) when it doesn't fit, then ends with "…".
/// Use it for every short label: buttons, chips, segments, nav items, titles.
/// Works inside widgets that measure intrinsic sizes (segmented buttons, tables).
class OneLineLabel extends StatelessWidget {
  const OneLineLabel(
    this.text, {
    super.key,
    this.style,
    this.minScale = 0.85,
    this.textAlign = TextAlign.center,
  });

  final String text;
  final TextStyle? style;
  final double minScale;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) => ShrinkToFit(
    minScale: minScale,
    child: Text(
      text,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      textAlign: textAlign,
      style: style,
    ),
  );
}

/// An app bar title: one line, shrinks a little before ending with "…".
class AppBarTitle extends StatelessWidget {
  const AppBarTitle(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Align(
      alignment: AlignmentDirectional.centerStart,
      child: OneLineLabel(text, minScale: 0.75, textAlign: TextAlign.start),
    ),
  );
}

/// Scales its child down (not below [minScale]) to fit the available width; past that,
/// the child gets the remaining width (a one-line Text then ends with "…").
class ShrinkToFit extends SingleChildRenderObjectWidget {
  const ShrinkToFit({super.key, required this.minScale, super.child});
  final double minScale;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderShrinkToFit(minScale);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderShrinkToFit).minScale = minScale;
}

class _RenderShrinkToFit extends RenderProxyBox {
  _RenderShrinkToFit(this._minScale);

  double _minScale;
  set minScale(double v) {
    if (v == _minScale) return;
    _minScale = v;
    markNeedsLayout();
  }

  double _scale = 1;

  @override
  double computeMinIntrinsicWidth(double height) => 0;

  @override
  double computeMaxIntrinsicWidth(double height) =>
      child?.getMaxIntrinsicWidth(height) ?? 0;

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final c = child;
    if (c == null) return constraints.smallest;
    final (scale, inner) = _plan(c, constraints);
    final s = c.getDryLayout(inner);
    return constraints.constrain(Size(s.width * scale, s.height * scale));
  }

  (double, BoxConstraints) _plan(RenderBox c, BoxConstraints constraints) {
    if (!constraints.hasBoundedWidth) {
      return (1, constraints.loosen());
    }
    final natural = c.getMaxIntrinsicWidth(double.infinity);
    final max = constraints.maxWidth;
    final scale = natural <= max || natural == 0
        ? 1.0
        : math.max(_minScale, max / natural);
    return (scale, BoxConstraints(maxWidth: max / scale));
  }

  @override
  void performLayout() {
    final c = child;
    if (c == null) {
      size = constraints.smallest;
      return;
    }
    final (scale, inner) = _plan(c, constraints);
    _scale = scale;
    c.layout(inner, parentUsesSize: true);
    size = constraints.constrain(
      Size(c.size.width * scale, c.size.height * scale),
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final c = child;
    if (c == null) return;
    if (_scale == 1) {
      context.paintChild(c, offset);
      return;
    }
    context.pushTransform(
      needsCompositing,
      offset,
      Matrix4.diagonal3Values(_scale, _scale, 1),
      (context, offset) => context.paintChild(c, offset),
    );
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    transform.scaleByDouble(_scale, _scale, 1, 1);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      result.addWithPaintTransform(
        transform: Matrix4.diagonal3Values(_scale, _scale, 1),
        position: position,
        hitTest: (result, p) => child?.hitTest(result, position: p) ?? false,
      );
}
