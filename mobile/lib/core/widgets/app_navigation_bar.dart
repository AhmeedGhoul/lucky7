import 'package:flutter/material.dart';

import '../layout/breakpoints.dart';
import '../theme/theme_context.dart';
import '../theme/tokens/dimens.dart';
import 'one_line_label.dart';

class AppDestination {
  const AppDestination({
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });
  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

/// Bottom navigation that holds at any width and text size:
/// equal-width destinations, every icon on the same line (fixed-size indicator, top-aligned),
/// labels on one line (shrink slightly, then "…"). With a very large system font only the
/// selected label is shown. Sits above the gesture / 3-button bar (SafeArea).
class AppNavigationBar extends StatelessWidget {
  const AppNavigationBar({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<AppDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  /// Above this text size, unselected labels are hidden.
  static const selectedOnlyTextScale = 1.6;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final selectedOnly = context.textScale >= selectedOnlyTextScale;
    return Material(
      color: c.surface,
      elevation: Elevations.raised,
      child: SafeArea(
        top: false,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < destinations.length; i++)
              Expanded(
                child: _Item(
                  key: Key('nav-$i'),
                  d: destinations[i],
                  selected: i == selectedIndex,
                  showLabel: !selectedOnly || i == selectedIndex,
                  onTap: () => onSelected(i),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Item extends StatelessWidget {
  const _Item({
    super.key,
    required this.d,
    required this.selected,
    required this.showLabel,
    required this.onTap,
  });
  final AppDestination d;
  final bool selected;
  final bool showLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = selected ? c.onPrimaryContainer : c.textSecondary;
    return Semantics(
      button: true,
      selected: selected,
      label: d.label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: Sizes.touchTarget + Space.md,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: Space.xxs,
              vertical: Space.sm,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedContainer(
                  key: const Key('nav-icon'),
                  duration: context.reduceMotion ? Duration.zero : Motion.fast,
                  width: 56,
                  height: 32,
                  decoration: BoxDecoration(
                    color: selected ? c.primaryContainer : Colors.transparent,
                    borderRadius: BorderRadius.circular(Radii.pill),
                  ),
                  child: Icon(
                    selected ? d.selectedIcon : d.icon,
                    color: color,
                    size: Sizes.icon,
                  ),
                ),
                if (showLabel) ...[
                  const SizedBox(height: Space.xxs),
                  OneLineLabel(
                    d.label,
                    minScale: 0.8,
                    style: context.text.labelMedium?.copyWith(
                      color: selected ? c.textPrimary : c.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
