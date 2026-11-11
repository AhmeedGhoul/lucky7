import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/server_address.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/theme/theme_context.dart';
import '../../../core/theme/tokens/dimens.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/surfaces.dart';

/// Debug builds only: choose which computer the app talks to (same Wi-Fi).
Future<void> showServerAddressSheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const ServerAddressSheet(),
    );

enum _Check { none, running, ok, failed }

class ServerAddressSheet extends ConsumerStatefulWidget {
  const ServerAddressSheet({super.key});

  @override
  ConsumerState<ServerAddressSheet> createState() => _ServerAddressSheetState();
}

class _ServerAddressSheetState extends ConsumerState<ServerAddressSheet> {
  final _form = GlobalKey<FormState>();
  late final _address = TextEditingController(
    text: ref.read(serverAddressProvider).effective?.toString() ?? '',
  );
  _Check _check = _Check.none;

  @override
  void dispose() {
    _address.dispose();
    super.dispose();
  }

  Uri? _validated() =>
      _form.currentState!.validate() ? parseServerAddress(_address.text) : null;

  Future<void> _test() async {
    final uri = _validated();
    if (uri == null) return;
    setState(() => _check = _Check.running);
    final ok = await ref.read(serverCheckProvider)(uri);
    if (mounted) setState(() => _check = ok ? _Check.ok : _Check.failed);
  }

  Future<void> _save() async {
    final uri = _validated();
    if (uri == null) return;
    await ref.read(serverAddressProvider.notifier).save(uri);
    if (!mounted) return;
    AppSnackbar.success(context, context.l10n.serverAddressSaved);
    Navigator.of(context).pop();
  }

  Future<void> _reset() async {
    await ref.read(serverAddressProvider.notifier).reset();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final address = ref.watch(serverAddressProvider);
    return Form(
      key: _form,
      child: SheetScaffold(
        key: const Key('server-address-sheet'),
        title: l10n.serverAddressTitle,
        message: l10n.serverAddressHelp,
        body: [
          AppTextField(
            key: const Key('server-address-field'),
            label: l10n.serverAddressLabel,
            helperText: l10n.serverAddressHint,
            controller: _address,
            keyboardType: TextInputType.url,
            textInputAction: TextInputAction.done,
            validator: (v) => parseServerAddress(v ?? '') == null
                ? l10n.serverAddressInvalid
                : null,
            onChanged: (_) {
              if (_check != _Check.none) setState(() => _check = _Check.none);
            },
            onSubmitted: (_) => _save(),
          ),
          if (_check == _Check.ok || _check == _Check.failed) ...[
            const SizedBox(height: Space.sm),
            Semantics(
              liveRegion: true,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    _check == _Check.ok
                        ? Icons.check_circle_outline
                        : Icons.error_outline,
                    color: _check == _Check.ok ? c.success : c.error,
                  ),
                  const SizedBox(width: Space.xs),
                  Expanded(
                    child: Text(
                      _check == _Check.ok
                          ? l10n.serverAddressOk
                          : l10n.serverAddressUnreachable,
                      key: const Key('server-address-result'),
                      style: context.text.bodyMedium,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
        actions: [
          AppButton(
            key: const Key('server-address-save'),
            label: l10n.serverAddressSave,
            expand: true,
            onPressed: _save,
          ),
          AppButton.secondary(
            key: const Key('server-address-test'),
            label: l10n.serverAddressTest,
            expand: true,
            loading: _check == _Check.running,
            onPressed: _test,
          ),
          if (address.isCustom)
            AppButton.text(
              key: const Key('server-address-reset'),
              label: l10n.serverAddressReset,
              expand: true,
              onPressed: _reset,
            ),
        ],
      ),
    );
  }
}
