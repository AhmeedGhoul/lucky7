import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/l10n.dart';
import '../theme/theme_context.dart';
import '../theme/tokens/dimens.dart';
import 'app_button.dart';
import 'error_text.dart';

enum SnackKind { success, error, info }

abstract final class AppSnackbar {
  static void show(
    BuildContext context,
    String message, {
    SnackKind kind = SnackKind.info,
  }) {
    final c = context.colors;
    final l10n = context.l10n;
    final (icon, color, label) = switch (kind) {
      SnackKind.success => (Icons.check_circle, c.success, l10n.snackSuccess),
      SnackKind.error => (Icons.error, c.error, l10n.snackError),
      SnackKind.info => (Icons.info, c.info, l10n.snackInfo),
    };
    if (kind == SnackKind.success) unawaited(HapticFeedback.lightImpact());
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: c.surfaceHigh,
          content: Row(
            children: [
              Icon(icon, color: color, semanticLabel: label),
              const SizedBox(width: Space.sm),
              Expanded(child: Text(message, style: context.text.bodyMedium)),
            ],
          ),
        ),
      );
  }

  static void success(BuildContext context, String message) =>
      show(context, message, kind: SnackKind.success);
  static void error(BuildContext context, Object error) => show(
    context,
    appExceptionMessage(context.l10n, error),
    kind: SnackKind.error,
  );
}

/// Asks the user to confirm. Returns true if confirmed. [destructive] uses the red button.
Future<bool> showConfirmSheet(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool destructive = false,
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) {
      final l10n = context.l10n;
      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          Space.lg,
          0,
          Space.lg,
          Space.lg + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: context.text.headlineSmall),
            const SizedBox(height: Space.sm),
            Text(message, style: context.text.bodyLarge),
            const SizedBox(height: Space.lg),
            destructive
                ? AppButton.destructive(
                    label: confirmLabel,
                    expand: true,
                    onPressed: () => Navigator.pop(context, true),
                  )
                : AppButton(
                    label: confirmLabel,
                    expand: true,
                    haptic: true,
                    onPressed: () => Navigator.pop(context, true),
                  ),
            const SizedBox(height: Space.xs),
            AppButton.text(
              label: l10n.cancel,
              expand: true,
              onPressed: () => Navigator.pop(context, false),
            ),
          ],
        ),
      );
    },
  );
  return result ?? false;
}
