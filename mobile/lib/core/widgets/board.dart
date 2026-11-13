import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/theme_context.dart';
import '../theme/tokens/brand.dart';
import '../theme/tokens/dimens.dart';

/// Lucky7 board-game kit: the "board tile" surface, a rolling-dice loader, a coin burst for
/// good news, the dashed route line and a halftone dot pattern. All original artwork, drawn in
/// code. Every animation respects reduce motion.

/// How far a tile's hard shadow sits from it (and how far a press pushes the tile down).
const _tileShadow = Offset(3, 4);

/// A card that looks like a printed board tile: ink outline, a hard offset shadow, and a press
/// that pushes the tile down onto its shadow. Purely visual: taps are handled by [child].
class BoardTile extends StatefulWidget {
  const BoardTile({
    super.key,
    required this.child,
    this.pressable = false,
    this.color,
    this.gradient,
    this.borderColor,
    this.radius = Radii.lg,
    this.shadow = true,
  });

  final Widget child;

  /// Show the press-down effect (only for tappable tiles).
  final bool pressable;
  final Color? color;
  final Gradient? gradient;
  final Color? borderColor;
  final double radius;

  /// The hard offset shadow (off for flat, nested surfaces).
  final bool shadow;

  @override
  State<BoardTile> createState() => _BoardTileState();
}

class _BoardTileState extends State<BoardTile> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final pressed = _down && widget.pressable && !context.reduceMotion;
    final shadowOffset = pressed ? const Offset(1, 1) : _tileShadow;
    final tile = AnimatedContainer(
      duration: context.motion(Motion.press),
      curve: Motion.standard,
      transform: Matrix4.translationValues(
        pressed ? _tileShadow.dx - 1 : 0,
        pressed ? _tileShadow.dy - 1 : 0,
        0,
      ),
      decoration: BoxDecoration(
        color: widget.gradient == null ? (widget.color ?? c.card) : null,
        gradient: widget.gradient,
        borderRadius: BorderRadius.circular(widget.radius),
        border: Border.all(
          color: widget.borderColor ?? c.tileBorder,
          width: dark ? 1 : 1.5,
        ),
        boxShadow: [
          if (widget.shadow)
            BoxShadow(
              color: dark ? c.shadow.withValues(alpha: 0.55) : c.shadow,
              offset: shadowOffset,
            ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(widget.radius - 1),
        child: widget.child,
      ),
    );
    if (!widget.pressable) return tile;
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: tile,
    );
  }
}

/// Two dice tumbling: the app's loading animation. A plain still pair with reduce motion.
class DiceLoader extends StatefulWidget {
  const DiceLoader({super.key, this.size = 36, this.semanticLabel});
  final double size;
  final String? semanticLabel;

  @override
  State<DiceLoader> createState() => _DiceLoaderState();
}

class _DiceLoaderState extends State<DiceLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (context.reduceMotion) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return Semantics(
      label: widget.semanticLabel,
      child: RepaintBoundary(
        child: SizedBox(
          width: s * 2.4,
          height: s * 1.6,
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              final t = _c.value;
              Widget die(double phase, double x) {
                final local = (t + phase) % 1;
                // A hop: up then down, with a full turn while in the air.
                final hop = math.sin(local * math.pi).abs();
                final face =
                    1 + ((local * 6).floor() + (phase * 6).round()) % 6;
                return Positioned(
                  left: x,
                  bottom: hop * s * 0.45,
                  child: Transform.rotate(
                    angle: local * math.pi * 2,
                    child: Die(face: face, size: s),
                  ),
                );
              }

              return Stack(children: [die(0, 0), die(0.5, s * 1.3)]);
            },
          ),
        ),
      ),
    );
  }
}

/// One die, drawn in code: ivory body, ink outline, red or ink pips.
class Die extends StatelessWidget {
  const Die({super.key, required this.face, this.size = 32, this.red = false});
  final int face;
  final double size;
  final bool red;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size.square(size),
      painter: _DiePainter(
        face.clamp(1, 6),
        body: red ? Brand.red : Brand.ivory,
        pip: red ? Brand.white : Brand.ink,
      ),
    ),
  );
}

class _DiePainter extends CustomPainter {
  _DiePainter(this.face, {required this.body, required this.pip});
  final int face;
  final Color body;
  final Color pip;

  static const _pips = <int, List<Offset>>{
    1: [Offset(.5, .5)],
    2: [Offset(.27, .27), Offset(.73, .73)],
    3: [Offset(.27, .27), Offset(.5, .5), Offset(.73, .73)],
    4: [Offset(.27, .27), Offset(.73, .27), Offset(.27, .73), Offset(.73, .73)],
    5: [
      Offset(.27, .27),
      Offset(.73, .27),
      Offset(.5, .5),
      Offset(.27, .73),
      Offset(.73, .73),
    ],
    6: [
      Offset(.27, .25),
      Offset(.73, .25),
      Offset(.27, .5),
      Offset(.73, .5),
      Offset(.27, .75),
      Offset(.73, .75),
    ],
  };

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(size.width * 0.22),
    );
    canvas.drawRRect(r, Paint()..color = body);
    canvas.drawRRect(
      r.deflate(size.width * 0.03),
      Paint()
        ..color = Brand.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width * 0.06,
    );
    final p = Paint()..color = pip;
    for (final o in _pips[face]!) {
      canvas.drawCircle(
        Offset(o.dx * size.width, o.dy * size.height),
        size.width * 0.085,
        p,
      );
    }
  }

  @override
  bool shouldRepaint(_DiePainter old) =>
      old.face != face || old.body != body || old.pip != pip;
}

/// A short burst of coins, dice pips and money-mint confetti from a point: shown over the
/// screen when something good is saved ("Collect!"). Decorative, never blocks taps.
abstract final class CoinBurst {
  static void show(BuildContext context, {Offset? from}) {
    if (context.reduceMotion) return;
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;
    final size = MediaQuery.sizeOf(context);
    final origin = from ?? Offset(size.width / 2, size.height - 120);
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => IgnorePointer(
        child: _Burst(origin: origin, onDone: () => entry.remove()),
      ),
    );
    overlay.insert(entry);
  }
}

class _Burst extends StatefulWidget {
  const _Burst({required this.origin, required this.onDone});
  final Offset origin;
  final VoidCallback onDone;

  @override
  State<_Burst> createState() => _BurstState();
}

class _BurstState extends State<_Burst> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..forward().whenComplete(widget.onDone);
  late final List<_Particle> _parts = _Particle.spray(18);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (_, _) => CustomPaint(
      size: Size.infinite,
      painter: _BurstPainter(_parts, widget.origin, _c.value),
    ),
  );
}

class _Particle {
  _Particle(this.angle, this.speed, this.spin, this.kind);
  final double angle;
  final double speed;
  final double spin;
  final int kind; // 0 coin, 1 red pip, 2 mint note

  static List<_Particle> spray(int n) {
    final r = math.Random();
    return [
      for (var i = 0; i < n; i++)
        _Particle(
          -math.pi / 2 + (r.nextDouble() - 0.5) * math.pi * 0.9,
          260 + r.nextDouble() * 260,
          (r.nextDouble() - 0.5) * 12,
          i % 3,
        ),
    ];
  }
}

class _BurstPainter extends CustomPainter {
  _BurstPainter(this.parts, this.origin, this.t);
  final List<_Particle> parts;
  final Offset origin;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final fade = (1 - Curves.easeIn.transform(t)).clamp(0.0, 1.0);
    for (final p in parts) {
      final d = p.speed * t;
      final pos =
          origin +
          Offset(math.cos(p.angle) * d, math.sin(p.angle) * d + 380 * t * t);
      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      canvas.rotate(p.spin * t);
      switch (p.kind) {
        case 0:
          canvas.drawCircle(
            Offset.zero,
            7,
            Paint()..color = Brand.gold.withValues(alpha: fade),
          );
          canvas.drawCircle(
            Offset.zero,
            7,
            Paint()
              ..color = Brand.ink.withValues(alpha: fade)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.5,
          );
        case 1:
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              const Rect.fromLTWH(-5, -5, 10, 10),
              const Radius.circular(3),
            ),
            Paint()..color = Brand.red.withValues(alpha: fade),
          );
        default:
          canvas.drawRect(
            const Rect.fromLTWH(-8, -4, 16, 8),
            Paint()..color = Brand.mint.withValues(alpha: fade),
          );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_BurstPainter old) => old.t != t;
}

/// The dashed "route" line of the board (decorative), from start to end of its box.
class DashedRoute extends StatelessWidget {
  const DashedRoute({super.key, this.color, this.height = 4, this.width});
  final Color? color;
  final double height;
  final double? width;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size(width ?? 40, height),
      painter: _DashPainter(color ?? context.colors.brand),
    ),
  );
}

class _DashPainter extends CustomPainter {
  _DashPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = size.height
      ..strokeCap = StrokeCap.round;
    const dash = 7.0, gap = 5.0;
    for (var x = size.height / 2; x < size.width; x += dash + gap) {
      canvas.drawLine(
        Offset(x, size.height / 2),
        Offset(
          math.min(x + dash, size.width - size.height / 2),
          size.height / 2,
        ),
        p,
      );
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => old.color != color;
}

/// A soft halftone dot pattern (like printed board art), fading from one corner.
class Halftone extends StatelessWidget {
  const Halftone({
    super.key,
    required this.color,
    this.alignment = Alignment.topRight,
  });
  final Color color;
  final Alignment alignment;

  @override
  // Its own layer, marked complex and static: painted once and cached by the engine, so
  // scrolling and the count-up figures above it never repaint the dots.
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: CustomPaint(
        painter: _HalftonePainter(color, alignment),
        size: Size.infinite,
        isComplex: true,
      ),
    ),
  );
}

class _HalftonePainter extends CustomPainter {
  _HalftonePainter(this.color, this.alignment);
  final Color color;
  final Alignment alignment;

  @override
  void paint(Canvas canvas, Size size) {
    final corner = alignment.alongSize(size);
    final reach = size.shortestSide * 0.9;
    final p = Paint()..color = color;
    const step = 9.0;
    for (var y = step / 2; y < size.height; y += step) {
      for (var x = step / 2; x < size.width; x += step) {
        final d = (Offset(x, y) - corner).distance / reach;
        if (d >= 1) continue;
        canvas.drawCircle(Offset(x, y), (1 - d) * 2.2, p);
      }
    }
  }

  @override
  bool shouldRepaint(_HalftonePainter old) =>
      old.color != color || old.alignment != alignment;
}

/// Lucky7 scrolling: lists stop cleanly at the end. No Android "stretch" and no iOS bounce
/// (pull-to-refresh still works: it listens to the overscroll at the top).
class BoardScrollBehavior extends MaterialScrollBehavior {
  const BoardScrollBehavior();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) => child;

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const ClampingScrollPhysics();
}

/// Lucky7 page transition: the new screen is "placed on the board": it rises a little,
/// grows from 96% and fades in. Going back plays it in reverse.
class BoardPageTransitionsBuilder extends PageTransitionsBuilder {
  const BoardPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final t = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    return FadeTransition(
      opacity: t,
      child: SlideTransition(
        position: Tween(
          begin: const Offset(0, 0.03),
          end: Offset.zero,
        ).animate(t),
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.96, end: 1).animate(t),
          child: child,
        ),
      ),
    );
  }
}

/// A light band that sweeps once across a banner when it appears (like light on a glossy
/// game card). Decorative; nothing with reduce motion.
class ShineSweep extends StatefulWidget {
  const ShineSweep({super.key});

  @override
  State<ShineSweep> createState() => _ShineSweepState();
}

class _ShineSweepState extends State<ShineSweep>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!context.reduceMotion && _c.status == AnimationStatus.dismissed) {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (context.reduceMotion) return const SizedBox.shrink();
    return IgnorePointer(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final t = Curves.easeInOut.transform(_c.value);
            if (t == 0 || t == 1) return const SizedBox.shrink();
            final x = -1.6 + 3.2 * t;
            return DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment(x - 0.5, -1),
                  end: Alignment(x + 0.5, 1),
                  colors: [
                    Brand.white.withValues(alpha: 0),
                    Brand.white.withValues(alpha: 0.22),
                    Brand.white.withValues(alpha: 0),
                  ],
                  stops: const [0.35, 0.5, 0.65],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// A child that lands with a small bounce the first time it is shown (empty-state icons).
class BounceIn extends StatelessWidget {
  const BounceIn({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: context.motion(const Duration(milliseconds: 700)),
    curve: Curves.elasticOut,
    builder: (context, t, child) => Transform.translate(
      offset: Offset(0, -Space.lg * (1 - t)),
      child: Transform.scale(scale: 0.7 + 0.3 * t, child: child),
    ),
    child: child,
  );
}
