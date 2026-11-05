import 'package:flutter/material.dart';

import '../theme/theme_context.dart';
import '../theme/tokens/dimens.dart';
import '../layout/breakpoints.dart';
import 'app_card.dart';

/// A titled card for a detail screen.
class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    required this.title,
    required this.child,
    this.icon,
  });
  final String title;
  final IconData? icon;
  final Widget child;

  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Row(
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: Sizes.iconSm,
                  color: context.colors.textSecondary,
                ),
                const SizedBox(width: Space.xs),
              ],
              // Long titles wrap at word boundaries instead of overflowing.
              Flexible(child: Text(title, style: context.text.titleMedium)),
            ],
          ),
        ),
        const SizedBox(height: Space.sm),
        child,
      ],
    ),
  );
}

/// A label / value line. The value is a widget so it can hold an avatar or an amount.
class InfoRow extends StatelessWidget {
  const InfoRow({super.key, required this.label, required this.value});
  final String label;
  final Widget value;

  @override
  Widget build(BuildContext context) {
    final labelText = Text(
      label,
      style: context.text.bodyMedium?.copyWith(
        color: context.colors.textSecondary,
      ),
    );
    final valueBox = DefaultTextStyle.merge(
      style: context.text.bodyMedium,
      child: value,
    );
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.xs),
        // Narrow or big text: the label goes above the value instead of beside it.
        child: LayoutBuilder(
          builder: (context, c) =>
              shouldStack(context, c.maxWidth, minWidth: 280)
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [labelText, const SizedBox(height: 2), valueBox],
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 2, child: labelText),
                    const SizedBox(width: Space.sm),
                    Expanded(flex: 3, child: valueBox),
                  ],
                ),
        ),
      ),
    );
  }
}

/// A tinted, bordered notice with an icon (e.g. "This transaction was reversed").
class NoticeBanner extends StatelessWidget {
  const NoticeBanner({
    super.key,
    required this.icon,
    required this.title,
    required this.color,
    this.lines = const [],
  });
  final IconData icon;
  final String title;
  final Color color;
  final List<Widget> lines;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      container: true,
      liveRegion: false,
      child: Container(
        padding: const EdgeInsets.all(Space.md),
        decoration: BoxDecoration(
          color: c.tintOf(color),
          borderRadius: BorderRadius.circular(Radii.md),
          border: Border.all(color: color),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color),
            const SizedBox(width: Space.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: context.text.titleMedium?.copyWith(color: color),
                  ),
                  ...lines,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A bar pinned to the bottom of a screen holding its main actions side by side.
class StickyActionBar extends StatelessWidget {
  const StickyActionBar({super.key, required this.children, this.header});
  final List<Widget> children;

  /// Optional line above the buttons (e.g. why an action is disabled).
  final Widget? header;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: c.surface,
      elevation: Elevations.overlay,
      child: Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: c.outlineVariant)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: Space.md,
              vertical: Space.sm,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ?header,
                // Buttons share the width evenly.
                Row(
                  children: [
                    for (var i = 0; i < children.length; i++) ...[
                      if (i > 0) const SizedBox(width: Space.sm),
                      Expanded(child: children[i]),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
