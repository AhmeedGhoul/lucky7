import 'package:flutter/material.dart';

import '../theme/theme_context.dart';
import '../theme/tokens/colors.dart';
import '../theme/tokens/dimens.dart';

class TimelineItem {
  const TimelineItem({
    required this.icon,
    required this.title,
    this.subtitle,
    this.color,
  });
  final IconData icon;
  final String title;
  final String? subtitle;

  /// The icon color (defaults to secondary text).
  final Color? color;
}

/// A vertical timeline: an icon per event, joined by a line, oldest first.
class Timeline extends StatelessWidget {
  const Timeline(this.items, {super.key});
  final List<TimelineItem> items;

  static const double _dot = 36;

  /// The event's own color; otherwise the latest event in brand blue, older ones grey.
  Color _color(AppColors c, int i) =>
      items[i].color ?? (i == items.length - 1 ? c.brand : c.textSecondary);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      children: [
        for (var i = 0; i < items.length; i++)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: _dot,
                  child: Column(
                    children: [
                      Container(
                        width: _dot,
                        height: _dot,
                        decoration: BoxDecoration(
                          color: c.tintOf(_color(c, i)),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: _color(c, i).withValues(alpha: 0.35),
                          ),
                        ),
                        child: Icon(
                          items[i].icon,
                          size: Sizes.iconSm,
                          color: _color(c, i),
                        ),
                      ),
                      if (i < items.length - 1)
                        Expanded(
                          child: Container(width: 2, color: c.outlineVariant),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: Space.sm),
                Expanded(
                  child: Semantics(
                    container: true,
                    child: Padding(
                      padding: EdgeInsets.only(
                        top: Space.xs,
                        bottom: i < items.length - 1 ? Space.md : 0,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(items[i].title, style: context.text.titleSmall),
                          if (items[i].subtitle != null)
                            Text(
                              items[i].subtitle!,
                              style: context.text.bodySmall?.copyWith(
                                color: c.textSecondary,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
