import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/feedback.dart';

import '../../../core/api/app_exception.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/money/money.dart';
import '../../../core/theme/theme_context.dart';
import '../../../core/theme/tokens/dimens.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_segmented.dart';
import '../../../core/widgets/error_text.dart';
import '../../../core/widgets/flow_diagram.dart';
import '../../../core/widgets/money_input.dart';
import '../../../core/widgets/surfaces.dart';
import '../../transactions/domain/dates.dart';
import '../../transactions/domain/transaction.dart';
import '../../transactions/presentation/pickers.dart';
import '../../transactions/presentation/transaction_providers.dart';
import '../../transactions/presentation/tx_labels.dart';
import '../../treasury/presentation/treasury_labels.dart';
import '../../treasury/presentation/treasury_widgets.dart';
import '../data/operations_api.dart';
import '../domain/participant.dart';
import 'operations_widgets.dart';

/// "Record payment" (VP §8). Returns the updated participant, or null if cancelled.
Future<ParticipantDetail?> showRecordPaymentSheet(
  BuildContext context,
  ParticipantDetail p,
) => showModalBottomSheet<ParticipantDetail>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => RecordPaymentSheet(participant: p),
);

class RecordPaymentSheet extends ConsumerStatefulWidget {
  const RecordPaymentSheet({super.key, required this.participant});
  final ParticipantDetail participant;

  @override
  ConsumerState<RecordPaymentSheet> createState() => _RecordPaymentSheetState();
}

class _RecordPaymentSheetState extends ConsumerState<RecordPaymentSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _amount = TextEditingController(
    text: widget.participant.amounts.outstanding == null
        ? ''
        : Money.toApi(widget.participant.amounts.outstanding!),
  );
  late DateTime _date = dayOf(ref.read(clockProvider)());
  final _description = TextEditingController();
  ExchangePaymentMethod _method = ExchangePaymentMethod.bank1;
  PersonRef? _collector;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (d != null) setState(() => _date = dayOf(d));
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final amount = Money.tryParseInput(_amount.text)!;
    final input = PaymentInput(
      amount: Money.toApi(amount),
      date: _date,
      method: _method,
      collectedByMemberId: _method == ExchangePaymentMethod.cash
          ? _collector?.id
          : null,
      description: _description.text,
    );
    final ok = await showPaymentConfirm(
      context,
      participant: widget.participant.item.fullName,
      amount: amount,
      method: _method,
      collector: _method == ExchangePaymentMethod.cash ? _collector : null,
    );
    if (!ok || !mounted) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final updated = await ref
          .read(operationsApiProvider)
          .recordPayment(widget.participant.item.id, input);
      if (!mounted) return;
      // V17: a Finance Manager's payment waits for VP Finance.
      if (updated.approvals.isNotEmpty) {
        AppSnackbar.success(context, context.l10n.apprSent);
      }
      Navigator.pop(context, updated);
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
    final outstanding = widget.participant.amounts.outstanding;
    return Form(
      key: _formKey,
      child: SheetScaffold(
        key: const Key('record-payment-sheet'),
        title: l10n.opsRecordPayment,
        message: outstanding == null
            ? null
            : l10n.opsRecordOutstanding(Money.format(outstanding)),
        body: [
          if (_error != null) ...[
            Text(
              _error!,
              key: const Key('pay-error'),
              style: context.text.bodyMedium?.copyWith(
                color: context.colors.error,
              ),
            ),
            const SizedBox(height: Space.sm),
          ],
          MoneyInput(
            key: const Key('pay-amount'),
            controller: _amount,
            // V41: 0 is allowed (they paid nothing: recorded, nothing posts).
            allowZero: true,
            extraValidator: (v) => outstanding != null && v > outstanding
                ? l10n.opsAmountTooHigh(Money.format(outstanding))
                : null,
          ),
          const SizedBox(height: Space.md),
          InkWell(
            key: const Key('pay-date'),
            onTap: _pickDate,
            child: InputDecorator(
              decoration: InputDecoration(
                labelText: l10n.txDate,
                suffixIcon: const Icon(Icons.calendar_today_outlined),
              ),
              child: Text(formatDay(_date)),
            ),
          ),
          const SizedBox(height: Space.md),
          Text(l10n.opsMethod, style: context.text.titleSmall),
          const SizedBox(height: Space.xs),
          AppSegmented<ExchangePaymentMethod>(
            key: const Key('pay-method'),
            showIcons: !context.isCompact && !context.largeText,
            segments: [
              for (final m in ExchangePaymentMethod.values)
                AppSegment(m, l10n.methodName(m), icon: m.location.icon),
            ],
            selected: _method,
            onChanged: (m) => setState(() => _method = m),
          ),
          const SizedBox(height: Space.xxs),
          Text(
            l10n.opsMethodHelp,
            key: const Key('pay-method-help'),
            style: context.text.bodySmall?.copyWith(
              color: context.colors.textSecondary,
            ),
          ),
          // VP §8.2: who holds the cash. Optional; banks never have one.
          if (_method == ExchangePaymentMethod.cash) ...[
            const SizedBox(height: Space.md),
            InkWell(
              key: const Key('pay-collector'),
              onTap: () async {
                final p = await pickPerson(
                  context,
                  title: l10n.opsCollectedBy,
                  membersOnly: true,
                );
                if (p != null) setState(() => _collector = p);
              },
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: l10n.opsCollectedBy,
                  helperText: l10n.opsCollectedByHelp,
                  helperMaxLines: 3,
                  suffixIcon: _collector == null
                      ? const Icon(Icons.person_search_outlined)
                      : IconButton(
                          key: const Key('pay-collector-clear'),
                          tooltip: l10n.opsCollectedByClear,
                          icon: const Icon(Icons.close),
                          onPressed: () => setState(() => _collector = null),
                        ),
                ),
                child: Text(_collector?.fullName ?? l10n.opsCollectedByNone),
              ),
            ),
          ],
          const SizedBox(height: Space.md),
          // V9: optional free text, nothing else is asked.
          TextFormField(
            key: const Key('pay-description'),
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
            key: const Key('pay-submit'),
            label: l10n.opsRecordPayment,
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

/// Where the money goes, in plain words, before anything is sent. True = confirmed.
Future<bool> showPaymentConfirm(
  BuildContext context, {
  required String participant,
  required Decimal amount,
  required ExchangePaymentMethod method,
  PersonRef? collector,
}) async =>
    await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => PaymentConfirmSheet(
        participant: participant,
        amount: amount,
        method: method,
        collector: collector,
      ),
    ) ??
    false;

class PaymentConfirmSheet extends StatelessWidget {
  const PaymentConfirmSheet({
    super.key,
    required this.participant,
    required this.amount,
    required this.method,
    this.collector,
  });
  final String participant;
  final Decimal amount;
  final ExchangePaymentMethod method;
  final PersonRef? collector;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final money = Money.format(amount);
    final place = l10n.locationName(method.location);
    final sentence = collector == null
        ? l10n.opsConfirmSentence(money, participant, place)
        : l10n.opsConfirmSentenceMember(
            money,
            participant,
            collector!.fullName,
          );
    final to = collector == null
        ? FlowEnd(label: place, icon: method.location.icon, isPerson: false)
        : FlowEnd(label: collector!.fullName);
    return SheetScaffold(
      key: const Key('payment-confirm'),
      title: l10n.confirmTitle(l10n.opsRecordPayment),
      body: [
        HeroAmount(amount),
        const SizedBox(height: Space.md),
        FlowDiagram(
          from: FlowEnd(label: participant),
          to: to,
          semanticLabel: sentence,
        ),
        const SizedBox(height: Space.md),
        Text(
          sentence,
          key: const Key('pay-confirm-sentence'),
          style: context.text.bodyLarge,
        ),
        if (collector != null) ...[
          const SizedBox(height: Space.xs),
          Text(
            l10n.opsConfirmMemberEffect(collector!.fullName),
            key: const Key('pay-confirm-effect'),
            style: context.text.bodyMedium?.copyWith(color: c.textSecondary),
          ),
        ],
        const SizedBox(height: Space.sm),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.info_outline, size: Sizes.iconSm, color: c.info),
            const SizedBox(width: Space.xs),
            Expanded(
              child: Text(
                l10n.opsConfirmRevenue,
                style: context.text.bodyMedium?.copyWith(
                  color: c.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ],
      actions: [
        AppButton(
          key: const Key('pay-confirm'),
          label: l10n.confirmSend,
          expand: true,
          haptic: true,
          onPressed: () => Navigator.pop(context, true),
        ),
        AppButton.text(
          label: l10n.cancel,
          expand: true,
          onPressed: () => Navigator.pop(context, false),
        ),
      ],
    );
  }
}
