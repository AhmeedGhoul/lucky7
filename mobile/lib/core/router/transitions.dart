import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../layout/content_width.dart';
import '../theme/tokens/dimens.dart';

/// Fade + slight slide. With "reduce motion" on, the page just appears.
CustomTransitionPage<void> fadeThroughPage(GoRouterState state, Widget child) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: ContentWidth(child: child),
    transitionDuration: Motion.medium,
    reverseTransitionDuration: Motion.fast,
    transitionsBuilder: (context, animation, secondary, child) {
      if (MediaQuery.disableAnimationsOf(context)) return child;
      final curved = CurvedAnimation(
        parent: animation,
        curve: Motion.enter,
        reverseCurve: Motion.exit,
      );
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween(
            begin: const Offset(0, 0.04),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}

/// Tab roots: no animation between tabs (like the platform's bottom navigation).
NoTransitionPage<void> tabPage(GoRouterState state, Widget child) =>
    NoTransitionPage<void>(
      key: state.pageKey,
      child: ContentWidth(child: child),
    );
