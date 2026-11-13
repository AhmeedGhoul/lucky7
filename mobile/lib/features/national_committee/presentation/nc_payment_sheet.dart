import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/app_exception.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/money/money.dart';
import '../../../core/theme/theme_context.dart';
import '../../../core/theme/tokens/dimens.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_segmented.dart';
import '../../../core/widgets/error_text.dart';
import '../../../core/widgets/money_input.dart';
import '../../../core/widgets/surfaces.dart';
import '../../transactions/domain/dates.dart';
import '../../transactions/presentation/transaction_providers.dart';
import '../../transactions/presentation/tx_labels.dart';
import '../../treasury/domain/treasury.dart';
import '../../treasury/presentation/treasury_labels.dart';
import '../data/nc_api.dart';

/// "Record payment" for one National Committee month. Returns the month after saving, or null.
Future<NcMonthDetail?> showNcPaymentSheet(BuildContext context, NcMonth m) =>
    showModalBottomSheet<NcMonthDetail>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => NcPaymentSheet(month: m),
    );

class NcPaymentSheet extends ConsumerStatefulWidget {
  const NcPaymentSheet({super.key, required this.month});
  final NcMonth month;

  @override
  ConsumerState<NcPaymentSheet> createState() => _NcPaymentSheetState();
}

class _NcPaymentSheetState extends ConsumerState<NcPaymentSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _amount = TextEditingController(
    text: Money.toApi(widget.month.outstanding),
  );
  final _description = TextEditingController();
  late DateTime _date = dayOf(ref.read(clockProvider)());
  Location _location = Location.bank1;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final saved = await ref
          .read(ncApiProvider)
          .pay(
            widget.month.month,
            amount: Money.tryParseInput(_amount.text)!,
            date: _date,
            location: _location,
            description: _description.text,
          );
      if (mounted) Navigator.pop(context, saved);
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
    final left = widget.month.outstanding;
    return Form(
      key: _formKey,
      child: SheetScaffold(
        key: const Key('nc-pay-sheet'),
        title: l10n.ncRecordPayment,
        message: l10n.ncPayHelp(Money.format(left)),
        body: [
          if (_error != null) ...[
            Text(
              _error!,
              key: const Key('nc-pay-error'),
              style: context.text.bodyMedium?.copyWith(
                color: context.colors.error,
              ),
            ),
            const SizedBox(height: Space.sm),
          ],
          MoneyInput(
            key: const Key('nc-pay-amount'),
            controller: _amount,
            extraValidator: (v) =>
                v > left ? l10n.opsAmountTooHigh(Money.format(left)) : null,
          ),
          const SizedBox(height: Space.md),
          InkWell(
            key: const Key('nc-pay-date'),
            onTap: () async {
              final d = await showDatePicker(
                context: context,
                initialDate: _date,
                firstDate: DateTime(2020),
                lastDate: DateTime(2100),
              );
              if (d != null) setState(() => _date = dayOf(d));
            },
            child: InputDecorator(
              decoration: InputDecoration(
                labelText: l10n.txDate,
                suffixIcon: const Icon(Icons.calendar_today_outlined),
              ),
              child: Text(formatDay(_date)),
            ),
          ),
          const SizedBox(height: Space.md),
          Text(l10n.ncPayFrom, style: context.text.titleSmall),
          const SizedBox(height: Space.xs),
          AppSegmented<Location>(
            key: const Key('nc-pay-location'),
            showIcons: !context.isCompact && !context.largeText,
            segments: [
              for (final l in Location.values)
                AppSegment(l, l10n.locationName(l), icon: l.icon),
            ],
            selected: _location,
            onChanged: (l) => setState(() => _location = l),
          ),
          const SizedBox(height: Space.md),
          TextFormField(
            key: const Key('nc-pay-description'),
            controller: _description,
            maxLength: 500,
            minLines: 1,
            maxLines: 3,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: l10n.opsPaymentDescription,
              hintText: l10n.opsPaymentDescriptionHint,
              counterText: '',
            ),
          ),
        ],
        actions: [
          AppButton(
            key: const Key('nc-pay-submit'),
            label: l10n.ncRecordPayment,
            loading: _saving,
            expand: true,
            onPressed: _saving ? null : _submit,
          ),
          AppButton.text(
            label: l10n.cancel,
            expand: true,
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
    );
  }
}
