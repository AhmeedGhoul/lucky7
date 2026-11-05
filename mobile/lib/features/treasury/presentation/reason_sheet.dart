import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/theme_context.dart';
import '../../../core/theme/tokens/dimens.dart';
import '../../../core/widgets/app_button.dart';

/// Asks for a required reason / resolution. Returns it trimmed, or null if cancelled.
Future<String?> showReasonSheet(
  BuildContext context, {
  required String title,
  required String body,
  required String label,
  required String confirm,
  bool destructive = false,
  Widget? extra,
}) => showModalBottomSheet<String>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => ReasonSheet(
    title: title,
    body: body,
    label: label,
    confirm: confirm,
    destructive: destructive,
    extra: extra,
  ),
);

class ReasonSheet extends StatefulWidget {
  const ReasonSheet({
    super.key,
    required this.title,
    required this.body,
    required this.label,
    required this.confirm,
    this.destructive = false,
    this.extra,
  });
  final String title;
  final String body;
  final String label;
  final String confirm;
  final bool destructive;
  final Widget? extra;

  @override
  State<ReasonSheet> createState() => _ReasonSheetState();
}

class _ReasonSheetState extends State<ReasonSheet> {
  final _text = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState!.validate()) {
      Navigator.pop(context, _text.text.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        Space.lg,
        0,
        Space.lg,
        Space.lg + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.title, style: context.text.headlineSmall),
            const SizedBox(height: Space.sm),
            Text(widget.body, style: context.text.bodyLarge),
            if (widget.extra != null) ...[
              const SizedBox(height: Space.sm),
              widget.extra!,
            ],
            const SizedBox(height: Space.md),
            TextFormField(
              key: const Key('reason-field'),
              controller: _text,
              autofocus: true,
              maxLength: 500,
              decoration: InputDecoration(labelText: widget.label),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? l10n.reasonRequired : null,
            ),
            const SizedBox(height: Space.md),
            widget.destructive
                ? AppButton.destructive(
                    key: const Key('reason-confirm'),
                    label: widget.confirm,
                    expand: true,
                    onPressed: _submit,
                  )
                : AppButton(
                    key: const Key('reason-confirm'),
                    label: widget.confirm,
                    expand: true,
                    onPressed: _submit,
                  ),
            AppButton.text(
              label: l10n.cancel,
              expand: true,
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }
}
