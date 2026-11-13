import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../theme/theme_context.dart';
import '../theme/tokens/dimens.dart';
import 'app_button.dart';
import 'board.dart';
import 'error_text.dart';

/// Centered, scrollable (works with pull-to-refresh and 200% text) message layout.
class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.body,
    this.action,
  });
  final IconData icon;
  final Color iconColor;
  final String title;
  final String body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: constraints.hasBoundedHeight ? constraints.maxHeight : 0,
          ),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(Space.lg),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: Sizes.maxContentWidth,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Large icon on a soft tint of its color; it lands with a bounce.
                    ExcludeSemantics(
                      child: BounceIn(
                        child: Container(
                          width: Sizes.emptyIcon,
                          height: Sizes.emptyIcon,
                          decoration: BoxDecoration(
                            color: context.colors.tintOf(iconColor),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: context.colors.tileBorder,
                              width: 1.5,
                            ),
                          ),
                          child: Icon(
                            icon,
                            size: Sizes.iconLg * 0.75,
                            color: iconColor,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: Space.md),
                    Text(
                      title,
                      style: context.text.titleMedium,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: Space.xs),
                    Text(
                      body,
                      style: context.text.bodyMedium?.copyWith(
                        color: context.colors.textSecondary,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    if (action != null) ...[
                      const SizedBox(height: Space.lg),
                      action!,
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    this.title,
    this.message,
    this.icon = Icons.inbox_outlined,
    this.actionLabel,
    this.onAction,
  });
  final String? title;
  final String? message;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return _Message(
      icon: icon,
      iconColor: context.colors.brand,
      title: title ?? l10n.emptyListTitle,
      body: message ?? l10n.emptyListBody,
      action: actionLabel != null && onAction != null
          ? AppButton(label: actionLabel!, onPressed: onAction)
          : null,
    );
  }
}

/// Shows the backend's message (or ours) and a Retry button.
class ErrorState extends StatelessWidget {
  const ErrorState({
    super.key,
    required this.error,
    required this.onRetry,
    this.title,
  });
  final Object error;
  final VoidCallback onRetry;
  final String? title;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return _Message(
      icon: Icons.error_outline,
      iconColor: context.colors.error,
      title: title ?? l10n.errorTitle,
      body: appExceptionMessage(l10n, error),
      action: AppButton.secondary(
        label: l10n.retry,
        icon: Icons.refresh,
        onPressed: onRetry,
      ),
    );
  }
}

/// A placeholder block with a soft shimmer sweeping across it. Static with reduce motion.
class SkeletonBox extends StatefulWidget {
  const SkeletonBox({
    super.key,
    this.width,
    this.height = Space.md,
    this.radius = Radii.sm,
  });
  final double? width;
  final double height;
  final double radius;

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Motion.skeletonPulse,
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
    final c = context.colors;
    final radius = BorderRadius.circular(widget.radius);
    if (context.reduceMotion) {
      return Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(color: c.skeleton, borderRadius: radius),
      );
    }
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        // The highlight band travels from left (-1) to right (+1) of the box.
        final x = -2 + 4 * _c.value;
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: radius,
            gradient: LinearGradient(
              begin: Alignment(x - 1, 0),
              end: Alignment(x + 1, 0),
              colors: [c.skeleton, c.skeletonHighlight, c.skeleton],
            ),
          ),
        );
      },
    );
  }
}

/// Skeleton for a list: [count] rows shaped like AppListTile.
class SkeletonList extends StatelessWidget {
  const SkeletonList({super.key, this.count = 8});
  final int count;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: context.l10n.loading,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: count,
        itemBuilder: (context, _) => const Padding(
          padding: EdgeInsets.symmetric(
            horizontal: Space.md,
            vertical: Space.sm,
          ),
          child: Row(
            children: [
              SkeletonBox(
                width: Sizes.iconBadge,
                height: Sizes.iconBadge,
                radius: Radii.md,
              ),
              SizedBox(width: Space.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SkeletonBox(height: Space.md),
                    SizedBox(height: Space.xs),
                    SkeletonBox(width: 120, height: Space.sm),
                  ],
                ),
              ),
              SizedBox(width: Space.md),
              // Amount + status, like a transaction row.
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  SkeletonBox(width: 72, height: Space.md),
                  SizedBox(height: Space.xs),
                  SkeletonBox(width: 48, height: Space.sm, radius: Radii.pill),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Skeleton shaped like a card with a label and a big figure (dashboard, summaries).
class SkeletonCard extends StatelessWidget {
  const SkeletonCard({super.key, this.lines = 2});

  /// Label / value lines under the figure.
  final int lines;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: context.l10n.loading,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(Space.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SkeletonBox(width: 96, height: Space.sm),
              const SizedBox(height: Space.sm),
              const SkeletonBox(width: 180, height: Space.xl),
              for (var i = 0; i < lines; i++) ...[
                const SizedBox(height: Space.md),
                const Row(
                  children: [
                    Expanded(child: SkeletonBox(height: Space.sm)),
                    SizedBox(width: Space.xl),
                    SkeletonBox(width: 72, height: Space.sm),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
