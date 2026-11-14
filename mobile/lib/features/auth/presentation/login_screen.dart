import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/server_address.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/widgets/sections.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/board.dart';
import '../../../core/widgets/lucky7_logo.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/theme/theme_context.dart';
import '../../../core/theme/tokens/dimens.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/error_text.dart';
import '../../../core/widgets/feedback.dart';
import '../data/device_lock.dart';
import '../domain/session.dart';
import 'server_address_sheet.dart';
import 'session_controller.dart';

final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

String? validateEmail(AppLocalizations l10n, String? v) {
  if (v == null || v.trim().isEmpty) return l10n.errorEmailRequired;
  if (!_emailPattern.hasMatch(v.trim())) return l10n.errorEmailInvalid;
  return null;
}

String? validatePassword(AppLocalizations l10n, String? v) =>
    v == null || v.isEmpty ? l10n.errorPasswordRequired : null;

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _passwordFocus = FocusNode();
  bool _obscure = true;
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    setState(() => _error = null);
    if (!(_form.currentState?.validate() ?? false)) return;
    if (ref.read(serverAddressProvider).effective == null) {
      setState(() => _error = context.l10n.serverAddressRequired);
      return;
    }
    setState(() => _submitting = true);
    try {
      await ref
          .read(sessionProvider.notifier)
          .login(_email.text, _password.text, beforeEnter: _offerQuickUnlock);
      TextInput.finishAutofillContext();
    } catch (e) {
      if (!mounted) return;
      unawaited(HapticFeedback.heavyImpact());
      setState(() => _error = appExceptionMessage(context.l10n, e));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  /// V26: once per phone, after the first password login, offer quick unlock.
  /// Turning it on needs one successful Face ID / fingerprint / passcode check.
  Future<void> _offerQuickUnlock() async {
    final lock = ref.read(deviceLockProvider);
    if (!mounted ||
        await lock.isEnabled() ||
        await lock.wasOffered() ||
        !await lock.isAvailable()) {
      return;
    }
    await lock.markOffered();
    if (!mounted) return;
    final l10n = context.l10n;
    final yes = await showConfirmSheet(
      context,
      title: l10n.quickUnlockOfferTitle,
      message: l10n.quickUnlockOfferBody,
      confirmLabel: l10n.quickUnlockOfferYes,
    );
    if (yes && await lock.authenticate(l10n.quickUnlockEnableReason)) {
      await lock.setEnabled(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final session = ref.watch(sessionProvider);
    final expired = session is SignedOut && session.expired;
    final banner = _error ?? (expired ? l10n.sessionExpired : null);

    final form = AutofillGroup(
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.loginTitle, style: context.text.headlineSmall),
            const SizedBox(height: Space.xxs),
            Text(
              l10n.loginSubtitle,
              style: context.text.bodyMedium?.copyWith(color: c.textSecondary),
            ),
            const SizedBox(height: Space.lg),
            if (banner != null) ...[
              Semantics(
                liveRegion: true,
                child: NoticeBanner(
                  icon: Icons.error_outline,
                  title: banner,
                  color: c.error,
                ),
              ),
              const SizedBox(height: Space.md),
            ],
            AppTextField(
              key: const Key('login.email'),
              label: l10n.emailLabel,
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [
                AutofillHints.email,
                AutofillHints.username,
              ],
              validator: (v) => validateEmail(l10n, v),
              onSubmitted: (_) => _passwordFocus.requestFocus(),
              enabled: !_submitting,
            ),
            const SizedBox(height: Space.md),
            AppTextField(
              key: const Key('login.password'),
              label: l10n.passwordLabel,
              controller: _password,
              focusNode: _passwordFocus,
              obscureText: _obscure,
              keyboardType: TextInputType.visiblePassword,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.password],
              validator: (v) => validatePassword(l10n, v),
              onSubmitted: (_) => _submit(),
              enabled: !_submitting,
              suffix: IconButton(
                tooltip: _obscure ? l10n.showPassword : l10n.hidePassword,
                icon: Icon(_obscure ? Icons.visibility : Icons.visibility_off),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
            const SizedBox(height: Space.lg),
            AppButton(
              key: const Key('login.submit'),
              label: l10n.signIn,
              expand: true,
              loading: _submitting,
              onPressed: _submit,
            ),
            // Test builds only: pick which computer to talk to. Compiled out of release.
            if (kDebugMode) ...[
              const SizedBox(height: Space.sm),
              const _ServerAddressRow(),
            ],
          ],
        ),
      ),
    );

    // Light status-bar icons over the red header.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _BrandHeader(),
              // The form card overlaps the bottom of the header.
              Transform.translate(
                offset: const Offset(0, -Space.xl),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: Sizes.maxContentWidth,
                    ),
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: context.gutter),
                      child: _Entrance(
                        delay: true,
                        child: AppCard(
                          padding: const EdgeInsets.all(Space.lg),
                          child: form,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(height: MediaQuery.paddingOf(context).bottom),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Server: http://… · Change" under the sign-in button (debug builds only).
class _ServerAddressRow extends ConsumerWidget {
  const _ServerAddressRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final address = ref.watch(serverAddressProvider).effective;
    // An address can't be wrapped mid-word: it stays on one line and shrinks to fit.
    return Column(
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            address == null
                ? l10n.serverAddressNotSet
                : l10n.serverAddressCurrent(address.toString()),
            key: const Key('login.server-address'),
            maxLines: 1,
            softWrap: false,
            style: context.text.bodySmall?.copyWith(
              color: context.colors.textSecondary,
            ),
          ),
        ),
        AppButton.text(
          key: const Key('login.server'),
          label: l10n.serverAddressChange,
          onPressed: () => showServerAddressSheet(context),
        ),
      ],
    );
  }
}

/// Lucky7 header: a red board banner with a halftone, the badge dropping in, the name and the
/// tagline, and a dashed route along the bottom.
class _BrandHeader extends StatelessWidget {
  const _BrandHeader();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final top = MediaQuery.paddingOf(context).top;
    // Short screens (small phones, landscape) get a compact header so the form stays in view.
    final short = MediaQuery.sizeOf(context).height < 720;
    final logo = short || MediaQuery.textScalerOf(context).scale(1) > 1.6
        ? 56.0
        : 88.0;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [c.heroStart, c.heroEnd],
        ),
        border: Border(bottom: BorderSide(color: c.tileBorder, width: 2)),
      ),
      constraints: BoxConstraints(
        minHeight: MediaQuery.sizeOf(context).height * (short ? 0.28 : 0.34),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: Halftone(color: c.onHero.withValues(alpha: 0.12)),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              context.gutter + Space.xs,
              top + (short ? Space.md : Space.xl),
              context.gutter + Space.xs,
              Space.xl + (short ? Space.md : Space.xl),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                LogoDrop(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(logo * 0.2),
                      border: Border.all(color: c.tileBorder, width: 2),
                      boxShadow: [
                        BoxShadow(color: c.shadow, offset: const Offset(3, 4)),
                      ],
                    ),
                    child: Lucky7Logo(size: logo),
                  ),
                ),
                SizedBox(height: short ? Space.xs : Space.md),
                _Entrance(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Semantics(
                        header: true,
                        label: l10n.appName,
                        excludeSemantics: true,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(
                            l10n.appName,
                            style: context.text.displaySmall?.copyWith(
                              color: c.onHero,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -0.5,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: Space.xxs),
                      DashedRoute(color: c.onHero, width: 64, height: 3),
                      const SizedBox(height: Space.xs),
                      Text(
                        l10n.loginTagline,
                        style: context.text.titleMedium?.copyWith(
                          color: c.onHeroMuted,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Fades in and slides up 16 dp (300 ms). Instant with reduce motion.
class _Entrance extends StatelessWidget {
  const _Entrance({required this.child, this.delay = false});
  final Widget child;

  /// Starts a little later (the form after the header).
  final bool delay;

  @override
  Widget build(BuildContext context) {
    final d = context.motion(Duration(milliseconds: delay ? 400 : 300));
    if (d == Duration.zero) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: d,
      curve: delay
          ? const Interval(0.25, 1, curve: Motion.enter)
          : Motion.enter,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, Space.md * (1 - t)),
          child: child,
        ),
      ),
      child: child,
    );
  }
}
