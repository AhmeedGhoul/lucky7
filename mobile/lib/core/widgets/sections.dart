import 'package:flutter/material.dart';

import '../theme/theme_context.dart';
import '../theme/tokens/dimens.dart';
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
              Text(title, style: context.text.titleMedium),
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
  Widget build(BuildContext context) => MergeSemantics(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: context.text.bodyMedium?.copyWith(
                color: context.colors.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: Space.sm),
          Expanded(
            flex: 3,
            child: DefaultTextStyle.merge(
              style: context.text.bodyMedium,
              child: value,
            ),
          ),
        ],
      ),
    ),
  );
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
  const StickyActionBar({super.key, required this.children});
  final List<Widget> children;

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
            child: Row(
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0) const SizedBox(width: Space.sm),
                  Expanded(child: children[i]),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
