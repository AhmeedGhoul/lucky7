import 'package:flutter/material.dart';

import '../theme/theme_context.dart';
import '../theme/tokens/dimens.dart';
import '../layout/breakpoints.dart';
import 'one_line_label.dart';

/// A list row: at least 48 dp tall, wraps long text instead of overflowing at large text scales.
class AppListTile extends StatelessWidget {
  const AppListTile({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.semanticLabel,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticLabel,
      button: onTap != null,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: Sizes.touchTarget + Space.xs,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: Space.md,
              vertical: Space.sm,
            ),
            child: LayoutBuilder(
              builder: (context, box) {
                final texts = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(title, style: context.text.titleMedium),
                    if (subtitle != null) ...[
                      const SizedBox(height: Space.xxs),
                      Text(
                        subtitle!,
                        style: context.text.bodyMedium?.copyWith(
                          color: context.colors.textSecondary,
                        ),
                      ),
                    ],
                  ],
                );
                // Narrow or big text: the trailing widget goes under the texts.
                // (A plain icon such as a chevron stays on the right.)
                final stack =
                    trailing != null &&
                    trailing is! Icon &&
                    shouldStack(context, box.maxWidth, minWidth: 300);
                return Row(
                  children: [
                    if (leading != null) ...[
                      leading!,
                      const SizedBox(width: Space.md),
                    ],
                    Expanded(
                      child: stack
                          ? Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                texts,
                                const SizedBox(height: Space.xxs),
                                trailing!,
                              ],
                            )
                          : texts,
                    ),
                    if (trailing != null && !stack) ...[
                      const SizedBox(width: Space.sm),
                      // At most 40% of the row, shrunk to fit.
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: box.maxWidth * 0.4,
                        ),
                        child: ShrinkToFit(minScale: 0.7, child: trailing!),
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
