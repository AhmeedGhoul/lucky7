import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/theme/theme_context.dart';
import '../../../core/theme/tokens/dimens.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/lucky7_logo.dart';
import '../../../core/widgets/sections.dart';
import 'session_controller.dart';

/// V26: shown at start-up when quick unlock is on. The system Face ID / fingerprint /
/// passcode prompt opens by itself; "Use email and password" signs out to the login.
class UnlockScreen extends ConsumerStatefulWidget {
  const UnlockScreen({super.key});

  @override
  ConsumerState<UnlockScreen> createState() => _UnlockScreenState();
}

class _UnlockScreenState extends ConsumerState<UnlockScreen> {
  bool _busy = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _unlock();
    });
  }

  Future<void> _unlock() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    final ok = await ref
        .read(sessionProvider.notifier)
        .unlock(context.l10n.unlockReason);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _failed = !ok;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    return Scaffold(
      body: SafeArea(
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
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(child: Lucky7Logo(size: 120)),
                  const SizedBox(height: Space.lg),
                  AppCard(
                    padding: const EdgeInsets.all(Space.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          l10n.unlockTitle,
                          style: context.text.headlineSmall,
                        ),
                        const SizedBox(height: Space.xxs),
                        Text(
                          l10n.unlockBody,
                          style: context.text.bodyMedium?.copyWith(
                            color: c.textSecondary,
                          ),
                        ),
                        const SizedBox(height: Space.lg),
                        if (_failed) ...[
                          Semantics(
                            liveRegion: true,
                            child: NoticeBanner(
                              icon: Icons.error_outline,
                              title: l10n.unlockFailed,
                              color: c.error,
                            ),
                          ),
                          const SizedBox(height: Space.md),
                        ],
                        AppButton(
                          key: const Key('unlock.retry'),
                          label: l10n.unlockButton,
                          icon: Icons.face_unlock_outlined,
                          expand: true,
                          loading: _busy,
                          onPressed: _unlock,
                        ),
                        const SizedBox(height: Space.sm),
                        AppButton.text(
                          key: const Key('unlock.password'),
                          label: l10n.unlockUsePassword,
                          expand: true,
                          onPressed: _busy
                              ? null
                              : () =>
                                    ref.read(sessionProvider.notifier).logout(),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
