import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/theme_context.dart';
import '../../../core/theme/tokens/dimens.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/error_text.dart';
import '../domain/session.dart';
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
    setState(() => _submitting = true);
    try {
      await ref
          .read(sessionProvider.notifier)
          .login(_email.text, _password.text);
      TextInput.finishAutofillContext();
    } catch (e) {
      if (!mounted) return;
      unawaited(HapticFeedback.heavyImpact());
      setState(() => _error = appExceptionMessage(context.l10n, e));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final session = ref.watch(sessionProvider);
    final expired = session is SignedOut && session.expired;
    final banner = _error ?? (expired ? l10n.sessionExpired : null);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(Space.lg),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: Sizes.maxContentWidth,
              ),
              child: AutofillGroup(
                child: Form(
                  key: _form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        l10n.appName,
                        style: context.text.headlineLarge?.copyWith(
                          color: c.brand,
                        ),
                      ),
                      const SizedBox(height: Space.xs),
                      Text(l10n.loginTitle, style: context.text.headlineSmall),
                      const SizedBox(height: Space.xxs),
                      Text(
                        l10n.loginSubtitle,
                        style: context.text.bodyMedium?.copyWith(
                          color: c.textSecondary,
                        ),
                      ),
                      const SizedBox(height: Space.xl),
                      if (banner != null) ...[
                        Semantics(
                          liveRegion: true,
                          child: Container(
                            padding: const EdgeInsets.all(Space.sm),
                            decoration: BoxDecoration(
                              color: c.surfaceContainer,
                              borderRadius: BorderRadius.circular(Radii.md),
                              border: Border.all(color: c.error),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.error_outline, color: c.error),
                                const SizedBox(width: Space.sm),
                                Expanded(
                                  child: Text(
                                    banner,
                                    style: context.text.bodyMedium?.copyWith(
                                      color: c.error,
                                    ),
                                  ),
                                ),
                              ],
                            ),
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
                          tooltip: _obscure
                              ? l10n.showPassword
                              : l10n.hidePassword,
                          icon: Icon(
                            _obscure ? Icons.visibility : Icons.visibility_off,
                          ),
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
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
