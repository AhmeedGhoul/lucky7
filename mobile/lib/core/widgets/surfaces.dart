import 'package:flutter/material.dart';

import '../theme/theme_context.dart';
import '../theme/tokens/hero.dart';
import '../theme/tokens/dimens.dart';
import 'app_button.dart';
import 'one_line_label.dart';
import 'board.dart';

/// The one prominent card of a screen (e.g. the treasury total). Its look comes from
/// [appHeroStyle] (one switch for the whole app) unless [style] is given. Content reads
/// its colors with `context.hero.fg` / `.muted`.
class HeroCard extends StatelessWidget {
  const HeroCard({
    super.key,
    required this.child,
    this.onTap,
    this.style,
    this.padding = const EdgeInsets.all(Space.lg),
  });
  final Widget child;
  final VoidCallback? onTap;
  final HeroStyle? style;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final p = HeroPalette.of(
      context.colors,
      Theme.of(context).brightness,
      style ?? appHeroStyle,
    );
    final radius = BorderRadius.circular(Radii.lg);
    Widget content = Padding(padding: padding, child: child);
    if (p.accentBar != null) {
      // A thin brand bar on the leading edge, as tall as the content.
      content = Stack(
        children: [
          content,
          PositionedDirectional(
            start: 0,
            top: 0,
            bottom: 0,
            width: Space.xxs,
            child: ColoredBox(color: p.accentBar!),
          ),
        ],
      );
    }
    // Lucky7: a board tile with a soft halftone in the corner (printed board art).
    if (p.gradientEnd != null) {
      content = Stack(
        children: [
          Positioned.fill(child: Halftone(color: p.fg.withValues(alpha: 0.10))),
          content,
          // A light sweeps across the banner once when it appears.
          const Positioned.fill(child: ShineSweep()),
        ],
      );
    }
    return BoardTile(
      pressable: onTap != null,
      color: p.background,
      borderColor: p.border,
      gradient: p.gradientEnd == null
          ? null
          : LinearGradient(
              begin: AlignmentDirectional.topStart,
              end: AlignmentDirectional.bottomEnd,
              colors: [p.background, p.gradientEnd!],
            ),
      child: DecoratedBox(
        decoration: BoxDecoration(borderRadius: radius),
        child: Material(
          type: MaterialType.transparency,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: HeroScope(
              palette: p,
              child: IconTheme.merge(
                data: IconThemeData(color: p.fg),
                child: DefaultTextStyle.merge(
                  style: TextStyle(color: p.fg),
                  child: content,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// An icon on a soft tint of its color, in a rounded square. Decorative.
class IconBadge extends StatelessWidget {
  const IconBadge(
    this.icon, {
    super.key,
    this.color,
    this.size = Sizes.iconBadge,
  });
  final IconData icon;

  /// Defaults to the brand blue.
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fg = color ?? c.brand;
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: c.tintOf(fg),
          borderRadius: BorderRadius.circular(Radii.md),
          // Lucky7: a crisp outline in the icon's own colour, like a printed token.
          border: Border.all(color: fg.withValues(alpha: 0.45), width: 1.2),
        ),
        child: Icon(icon, size: size * 0.5, color: fg),
      ),
    );
  }
}

/// A small pill: soft tint background, colored icon + one-line text (never color alone).
class TonalChip extends StatelessWidget {
  const TonalChip({
    super.key,
    required this.label,
    required this.color,
    this.icon,
    this.compact = false,
  });
  final String label;
  final Color color;
  final IconData? icon;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? Space.xs : Space.sm,
        vertical: compact ? 2 : Space.xxs,
      ),
      decoration: BoxDecoration(
        color: c.tintOf(color),
        borderRadius: BorderRadius.circular(Radii.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: compact ? 14 : Sizes.iconSm, color: color),
            const SizedBox(width: Space.xxs),
          ],
          Flexible(
            child: OneLineLabel(
              label,
              style:
                  (compact ? context.text.labelSmall : context.text.labelMedium)
                      ?.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}

/// The title above a group of cards, with an optional text action on the right
/// ("See all"). Same look on every screen.
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.actionLabel, this.onAction});
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final hasAction = actionLabel != null && onAction != null;
    return Padding(
      padding: EdgeInsets.only(top: Space.xs, bottom: hasAction ? 0 : Space.sm),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: context.text.titleMedium),
                  // Lucky7: a short dashed "route" under every section title.
                  const SizedBox(height: Space.xxs),
                  const DashedRoute(width: 36, height: 3),
                ],
              ),
            ),
          ),
          if (hasAction)
            AppButton.text(label: actionLabel!, onPressed: onAction),
        ],
      ),
    );
  }
}

/// The standard bottom-sheet body: title, optional message, content, then actions
/// stacked full width (primary first). Scrolls, keeps clear of the keyboard and insets.
class SheetScaffold extends StatelessWidget {
  const SheetScaffold({
    super.key,
    required this.title,
    this.message,
    this.body = const [],
    this.actions = const [],
  });
  final String title;
  final String? message;
  final List<Widget> body;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        Space.lg,
        0,
        Space.lg,
        Space.lg + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetTitle(title),
          if (message != null) ...[
            const SizedBox(height: Space.xs),
            Text(
              message!,
              style: context.text.bodyLarge?.copyWith(
                color: context.colors.textSecondary,
              ),
            ),
          ],
          if (body.isNotEmpty) ...[const SizedBox(height: Space.md), ...body],
          if (actions.isNotEmpty) ...[
            const SizedBox(height: Space.lg),
            for (var i = 0; i < actions.length; i++) ...[
              if (i > 0) const SizedBox(height: Space.xs),
              actions[i],
            ],
          ],
        ],
      ),
    );
  }
}

/// A pill on a [HeroCard]: icon + label (+ an optional trailing widget such as an amount).
/// Sits on a slightly darker inset of the gradient so white text keeps ≥ 4.5:1.
class HeroChip extends StatelessWidget {
  const HeroChip({super.key, required this.label, this.icon, this.trailing});
  final String label;
  final IconData? icon;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: Space.sm,
        vertical: Space.xs,
      ),
      decoration: BoxDecoration(
        color: context.hero.chip,
        borderRadius: BorderRadius.circular(Radii.md),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: Sizes.iconSm, color: context.hero.fg),
            const SizedBox(width: Space.xs),
          ],
          // The name above, the amount under it: both get the full width, so a name like
          // "Bank Account 1" is never cut to "Bank A…".
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                OneLineLabel(
                  label,
                  textAlign: TextAlign.start,
                  style: context.text.labelMedium?.copyWith(
                    color: context.hero.muted,
                  ),
                ),
                if (trailing != null)
                  // The amount shrinks to fit rather than overflow (large text, narrow chip).
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: DefaultTextStyle.merge(
                      style: TextStyle(color: context.hero.fg),
                      child: trailing!,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The title of a bottom sheet: same style everywhere, announced as a header.
class SheetTitle extends StatelessWidget {
  const SheetTitle(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(text, style: context.text.titleLarge),
  );
}
