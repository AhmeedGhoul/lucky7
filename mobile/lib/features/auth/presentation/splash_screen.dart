import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/theme_context.dart';
import '../../../core/theme/tokens/dimens.dart';
import '../../../core/widgets/board.dart';
import '../../../core/widgets/lucky7_logo.dart';
import 'session_controller.dart';

/// Restores the session from the stored token; the router then moves on.
/// Lucky7: the badge drops onto the board while two dice roll.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(sessionProvider.notifier).restore());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: Halftone(
              color: context.colors.brand.withValues(alpha: 0.08),
              alignment: Alignment.bottomLeft,
            ),
          ),
          Center(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const LogoDrop(child: Lucky7Logo(size: 160)),
                  const SizedBox(height: Space.lg),
                  DiceLoader(semanticLabel: context.l10n.loading),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
