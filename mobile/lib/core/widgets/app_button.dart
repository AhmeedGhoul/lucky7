import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/theme_context.dart';
import 'one_line_label.dart';
import '../theme/tokens/dimens.dart';

enum AppButtonVariant { primary, secondary, text, destructive }

/// The app's button. While [onPressed]'s future runs, it shows a spinner and ignores taps
/// (no double submit). Pass [loading] to control that state from outside instead.
class AppButton extends StatefulWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.icon,
    this.loading,
    this.expand = false,
    this.haptic = false,
  });

  const AppButton.secondary({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading,
    this.expand = false,
  }) : variant = AppButtonVariant.secondary,
       haptic = false;
  const AppButton.text({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading,
    this.expand = false,
  }) : variant = AppButtonVariant.text,
       haptic = false;
  const AppButton.destructive({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading,
    this.expand = false,
  }) : variant = AppButtonVariant.destructive,
       haptic = true;

  final String label;

  /// Null = disabled.
  final FutureOr<void> Function()? onPressed;
  final AppButtonVariant variant;
  final IconData? icon;
  final bool? loading;
  final bool expand;

  /// Haptic feedback on press (use for important confirmations).
  final bool haptic;

  @override
  State<AppButton> createState() => _AppButtonState();
}

class _AppButtonState extends State<AppButton> {
  bool _running = false;

  bool get _loading => widget.loading ?? _running;

  Future<void> _handle() async {
    if (_loading) return;
    if (widget.haptic) unawaited(HapticFeedback.mediumImpact());
    final result = widget.onPressed!();
    if (result is Future<void>) {
      setState(() => _running = true);
      try {
        await result;
      } finally {
        if (mounted) setState(() => _running = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final enabled = widget.onPressed != null && !_loading;
    final onPressed = enabled ? _handle : null;
    final spinnerColor = switch (widget.variant) {
      AppButtonVariant.primary => c.onPrimary,
      AppButtonVariant.destructive => c.onError,
      _ => c.primary,
    };
    final child = _loading
        ? SizedBox.square(
            dimension: Sizes.iconSm,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: spinnerColor,
            ),
          )
        : OneLineLabel(widget.label);
    final icon = _loading || widget.icon == null
        ? null
        : Icon(widget.icon, size: Sizes.iconSm);

    Widget button = switch (widget.variant) {
      AppButtonVariant.primary =>
        icon == null
            ? FilledButton(onPressed: onPressed, child: child)
            : FilledButton.icon(onPressed: onPressed, icon: icon, label: child),
      AppButtonVariant.destructive => FilledButton.icon(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: c.error,
          foregroundColor: c.onError,
        ),
        icon: icon ?? const SizedBox.shrink(),
        label: child,
      ),
      AppButtonVariant.secondary =>
        icon == null
            ? OutlinedButton(onPressed: onPressed, child: child)
            : OutlinedButton.icon(
                onPressed: onPressed,
                icon: icon,
                label: child,
              ),
      AppButtonVariant.text =>
        icon == null
            ? TextButton(onPressed: onPressed, child: child)
            : TextButton.icon(onPressed: onPressed, icon: icon, label: child),
    };
    // Lucky7: filled buttons sit on a hard ink shadow and press down onto it.
    if (enabled &&
        (widget.variant == AppButtonVariant.primary ||
            widget.variant == AppButtonVariant.destructive)) {
      button = _GamePiece(child: button);
    }
    if (widget.expand) button = SizedBox(width: double.infinity, child: button);
    return Semantics(
      button: true,
      enabled: enabled,
      label: _loading
          ? '${widget.label}, ${MaterialLocalizations.of(context).refreshIndicatorSemanticLabel}'
          : null,
      excludeSemantics: _loading,
      child: button,
    );
  }
}

/// A filled button's hard ink shadow; pressing pushes the button down onto it.
class _GamePiece extends StatefulWidget {
  const _GamePiece({required this.child});
  final Widget child;

  @override
  State<_GamePiece> createState() => _GamePieceState();
}

class _GamePieceState extends State<_GamePiece> {
  static const _depth = Offset(2, 3);
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final pressed = _down && !context.reduceMotion;
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedContainer(
        duration: context.motion(Motion.press),
        curve: Motion.standard,
        transform: Matrix4.translationValues(
          pressed ? _depth.dx : 0,
          pressed ? _depth.dy : 0,
          0,
        ),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(Radii.md),
          boxShadow: [
            BoxShadow(
              color: dark ? c.shadow.withValues(alpha: 0.55) : c.shadow,
              offset: pressed ? Offset.zero : _depth,
            ),
          ],
        ),
        child: widget.child,
      ),
    );
  }
}
