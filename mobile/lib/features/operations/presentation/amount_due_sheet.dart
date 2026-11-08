import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/app_exception.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/money/money.dart';
import '../../../core/theme/theme_context.dart';
import '../../../core/theme/tokens/dimens.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/error_text.dart';
import '../../../core/widgets/money_input.dart';
import '../../../core/widgets/surfaces.dart';
import '../data/operations_api.dart';
import '../domain/participant.dart';

/// VP Finance only: set or correct the amount due, with a required reason. True = saved.
Future<bool> showAmountDueSheet(
  BuildContext context,
  ParticipantDetail p,
) async =>
    await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => AmountDueSheet(participant: p),
    ) ??
    false;

class AmountDueSheet extends ConsumerStatefulWidget {
  const AmountDueSheet({super.key, required this.participant});
  final ParticipantDetail participant;

  @override
  ConsumerState<AmountDueSheet> createState() => _AmountDueSheetState();
}

class _AmountDueSheetState extends ConsumerState<AmountDueSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _amount = TextEditingController(
    text: widget.participant.amounts.expected == null
        ? ''
        : Money.toApi(widget.participant.amounts.expected!),
  );
  final _reason = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(operationsApiProvider)
          .setAmountDue(
            widget.participant.item.id,
            Money.toApi(Money.tryParseInput(_amount.text)!),
            _reason.text.trim(),
          );
      if (mounted) Navigator.pop(context, true);
    } on AppException catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = appExceptionMessage(context.l10n, e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final paid = widget.participant.amounts.paid;
    return Form(
      key: _formKey,
      child: SheetScaffold(
        key: const Key('amount-due-sheet'),
        title: l10n.opsSetAmountDue,
        message: l10n.opsSetAmountDueBody,
        body: [
          if (_error != null) ...[
            Text(
              _error!,
              key: const Key('due-error'),
              style: context.text.bodyMedium?.copyWith(
                color: context.colors.error,
              ),
            ),
            const SizedBox(height: Space.sm),
          ],
          MoneyInput(
            key: const Key('due-amount'),
            controller: _amount,
            label: l10n.opsAmountDue,
            // The amount due can never be less than what was already paid (A11).
            extraValidator: (v) =>
                v < paid ? l10n.opsAmountBelowPaid(Money.format(paid)) : null,
          ),
          const SizedBox(height: Space.md),
          TextFormField(
            key: const Key('due-reason'),
            controller: _reason,
            maxLength: 500,
            decoration: InputDecoration(labelText: l10n.opsReason),
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? l10n.reasonRequired : null,
          ),
        ],
        actions: [
          AppButton(
            key: const Key('due-save'),
            label: l10n.opsSave,
            loading: _saving,
            expand: true,
            onPressed: _saving ? null : _submit,
          ),
          AppButton.text(
            label: l10n.cancel,
            expand: true,
            onPressed: () => Navigator.pop(context, false),
          ),
        ],
      ),
    );
  }
}
