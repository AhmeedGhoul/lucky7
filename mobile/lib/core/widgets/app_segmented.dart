import 'package:flutter/material.dart';

import 'one_line_label.dart';

class AppSegment<T> {
  const AppSegment(this.value, this.label, {this.icon});
  final T value;
  final String label;
  final IconData? icon;
}

/// A single-choice segmented control whose labels never wrap: no check mark stealing
/// width, labels on one line (shrink slightly, then "…"). Icons are dropped when tight.
class AppSegmented<T> extends StatelessWidget {
  const AppSegmented({
    super.key,
    required this.segments,
    required this.selected,
    required this.onChanged,
    this.showIcons = true,
  });

  final List<AppSegment<T>> segments;
  final T selected;

  /// Null = read-only.
  final ValueChanged<T>? onChanged;
  final bool showIcons;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: SegmentedButton<T>(
      showSelectedIcon: false,
      style: const ButtonStyle(
        padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 8)),
        visualDensity: VisualDensity.standard,
      ),
      segments: [
        for (final s in segments)
          ButtonSegment<T>(
            value: s.value,
            label: OneLineLabel(s.label),
            icon: showIcons && s.icon != null ? Icon(s.icon) : null,
          ),
      ],
      selected: {selected},
      onSelectionChanged: onChanged == null ? null : (v) => onChanged!(v.first),
    ),
  );
}
