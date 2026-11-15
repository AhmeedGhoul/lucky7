import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/providers.dart';
import '../../../core/api/server_wake.dart';
import '../../../core/config/server_address.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/theme/theme_context.dart';
import '../../../core/theme/tokens/dimens.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/board.dart';
import '../../../core/widgets/lucky7_logo.dart';
import 'session_controller.dart';

enum _Phase { checking, waking, unreachable }

/// V29: signed in on this phone, the session is restored at once (the saved copy answers while
/// the free server wakes up). Signed out, it waits for the server first (V28): signing in needs it.
/// Lucky7: the badge drops onto the board while two dice roll.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  _Phase _phase = _Phase.checking;
  Timer? _messageTimer;

  @override
  void initState() {
    super.initState();
    Future.microtask(_start);
  }

  @override
  void dispose() {
    _messageTimer?.cancel();
    super.dispose();
  }

  Future<void> _start() async {
    if (!mounted) return;
    setState(() => _phase = _Phase.checking);
    final base = ref.read(serverAddressProvider).effective;
    if (base == null) return _restore(); // debug build without an address
    // Signed in on this phone: open at once. Only when nothing is saved yet to open with (first
    // start after an update) and the server doesn't answer, wait for it like a signed-out start.
    if (await ref.read(tokenStoreProvider).read() != null &&
        await ref.read(sessionProvider.notifier).restore()) {
      return;
    }
    if (!mounted) return;
    final config = ref.read(serverWakeConfigProvider);
    _messageTimer?.cancel();
    _messageTimer = Timer(config.messageDelay, () {
      if (mounted && _phase == _Phase.checking) {
        setState(() => _phase = _Phase.waking);
      }
    });
    final up = await wakeServer(
      check: ref.read(serverCheckProvider),
      base: base,
      config: config,
    );
    _messageTimer?.cancel();
    if (!mounted) return;
    if (up) return _restore();
    setState(() => _phase = _Phase.unreachable);
  }

  Future<void> _restore() =>
      ref.read(sessionProvider.notifier).restore(waitForServer: false);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final (title, body) = switch (_phase) {
      _Phase.checking => (null, null),
      _Phase.waking => (l10n.splashWakingTitle, l10n.splashWakingBody),
      _Phase.unreachable => (
        l10n.splashUnreachableTitle,
        l10n.splashUnreachableBody,
      ),
    };
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: Halftone(
              color: c.brand.withValues(alpha: 0.08),
              alignment: Alignment.bottomLeft,
            ),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: EdgeInsets.symmetric(
                  horizontal: context.gutter,
                  vertical: Space.lg,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: Sizes.maxContentWidth,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const LogoDrop(child: Lucky7Logo(size: 160)),
                      const SizedBox(height: Space.lg),
                      if (_phase != _Phase.unreachable)
                        DiceLoader(semanticLabel: l10n.loading),
                      if (title != null) ...[
                        const SizedBox(height: Space.md),
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            title,
                            key: const Key('splash.title'),
                            textAlign: TextAlign.center,
                            style: context.text.titleMedium,
                          ),
                        ),
                        const SizedBox(height: Space.xs),
                        Text(
                          body!,
                          textAlign: TextAlign.center,
                          style: context.text.bodyMedium?.copyWith(
                            color: c.textSecondary,
                          ),
                        ),
                      ],
                      if (_phase == _Phase.unreachable) ...[
                        const SizedBox(height: Space.lg),
                        AppButton(
                          key: const Key('splash.retry'),
                          label: l10n.splashRetry,
                          icon: Icons.refresh,
                          expand: true,
                          onPressed: _start,
                        ),
                        const SizedBox(height: Space.sm),
                        AppButton.text(
                          key: const Key('splash.continue'),
                          label: l10n.splashContinue,
                          expand: true,
                          onPressed: _restore,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
