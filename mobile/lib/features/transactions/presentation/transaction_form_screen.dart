import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../treasury/domain/treasury.dart';
import '../../treasury/presentation/reason_sheet.dart';
import '../../treasury/presentation/treasury_providers.dart';
import '../../../core/offline/outbox_controller.dart';
import '../../auth/domain/user.dart';
import '../data/transaction_actions.dart';
import '../../attachments/data/attachments_api.dart';
import '../../attachments/domain/attachment.dart';
import '../../attachments/presentation/attachments_section.dart';
import '../../attachments/presentation/queued_receipts_field.dart';
import '../../attachments/presentation/receipt_picker_sheet.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/widgets/app_segmented.dart';
import '../../../core/widgets/one_line_label.dart';
import '../domain/done_rules.dart';
import '../../../core/money/money.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/theme_context.dart';
import '../../../core/theme/tokens/dimens.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/error_text.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/money_input.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/status_chip.dart';
import '../../auth/presentation/session_controller.dart';
import '../data/transactions_api.dart';
import '../domain/dates.dart';
import '../domain/money_impact.dart';
import '../domain/transaction.dart';
import 'pickers.dart';
import 'transaction_providers.dart';
import 'tx_labels.dart';

/// Create (no [id]) or edit (Draft/Pending only) a transaction (spec §4.1–4.4).
class TransactionFormScreen extends ConsumerWidget {
  const TransactionFormScreen({super.key, this.id, this.person});
  final String? id;

  /// A new transaction with this person prefilled (from a person profile).
  final PersonRef? person;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    if (id == null) return TransactionForm(person: person);
    final async = ref.watch(transactionDetailProvider(id!));
    return async.when(
      loading: () => Scaffold(
        appBar: AppBar(title: Text(l10n.txEdit)),
        body: const SkeletonList(count: 6),
      ),
      error: (e, _) => Scaffold(
        appBar: AppBar(title: Text(l10n.txEdit)),
        body: ErrorState(
          error: e,
          onRetry: () => ref.invalidate(transactionDetailProvider(id!)),
        ),
      ),
      data: (tx) => tx.isEditable
          ? TransactionForm(initial: tx)
          // V33: VP Finance corrects a Done transaction (reversed and re-posted in one step).
          : tx.status == RecordStatus.done &&
                tx.syncState == null &&
                ref.watch(isVpProvider)
          ? TransactionForm(initial: tx, correction: true)
          : Scaffold(
              appBar: AppBar(title: Text(l10n.txEdit)),
              body: EmptyState(
                icon: Icons.lock_outline,
                title: l10n.txNotEditable,
                message: l10n.txNotEditableBody,
              ),
            ),
    );
  }
}

class TransactionForm extends ConsumerStatefulWidget {
  const TransactionForm({
    super.key,
    this.initial,
    this.person,
    this.correction = false,
  });
  final Transaction? initial;

  /// V33: VP Finance corrects the Done [initial]: every field editable, the status stays Done,
  /// and saving asks why.
  final bool correction;

  /// Prefill for a new transaction: the person is the payer / payee; an LC member is
  /// also filled in as the member when the payment source needs one. All stay editable.
  final PersonRef? person;

  @override
  ConsumerState<TransactionForm> createState() => _TransactionFormState();
}

class _TransactionFormState extends ConsumerState<TransactionForm> {
  final _formKey = GlobalKey<FormState>();
  late final _amount = TextEditingController(
    text: widget.initial == null ? '' : Money.toApi(widget.initial!.amount),
  );
  late final _description = TextEditingController(
    text: widget.initial?.description ?? '',
  );

  late TxType _type = widget.initial?.type ?? TxType.income;
  late DateTime _date =
      widget.initial?.date ?? dayOf(ref.read(clockProvider)());
  late AccountRef? _account = widget.initial?.account;
  late PaymentMethod? _method = PaymentMethod.fromSource(
    widget.initial?.paymentSource,
  );
  late PersonRef? _counterparty = widget.initial?.counterparty ?? widget.person;
  late PersonRef? _member = widget.initial?.member;

  /// V39: an expense paid in cash by a member out of LC money given to them (an advance).
  late bool _fromGiven =
      widget.initial?.paymentSource == PaymentSource.memberAdvance;

  /// True once the user changes the method or the member. Until then an old record keeps
  /// its stored source (see [_keepsLegacySource]).
  bool _paymentTouched = false;

  /// The prefilled LC member, filled in when the user picks Cash.
  PersonRef? get _prefillMember =>
      widget.person?.isMember == true ? widget.person : null;
  late RecordStatus _status = widget.initial?.status ?? RecordStatus.draft;
  late UserRef? _responsible = widget.initial?.responsibleUser;

  bool _submitted = false;
  bool _saving = false;
  String? _serverError;

  bool get _editing => widget.initial != null;

  /// Receipts picked before the first save (a new record has no id yet).
  final List<PickedReceipt> _queued = [];

  Future<void> _queueReceipt() async {
    final f = await pickReceipt(context, ref);
    if (f != null && mounted) setState(() => _queued.add(f));
  }

  /// Uploads the queued receipts after the record exists. Returns how many failed:
  /// the record is saved either way (proof never blocks saving, §7.3).
  Future<int> _uploadQueued(String id) async {
    final api = ref.read(attachmentsApiProvider);
    var failed = 0;
    for (final f in List.of(_queued)) {
      try {
        await api.upload(TransactionParent(id), f);
      } catch (_) {
        failed++;
      }
    }
    return failed;
  }

  bool get _refund => _type == TxType.income && (_account?.isRefund ?? false);
  bool get _done => _status == RecordStatus.done;

  @override
  void dispose() {
    _amount.dispose();
    _description.dispose();
    super.dispose();
  }

  /// An old record whose source the three methods can't express (an expense from
  /// member-held money, or a member advance). It keeps that source until the user changes
  /// the method or the member, so saving it untouched never rewrites it.
  bool get _keepsLegacySource {
    final s = widget.initial?.paymentSource;
    if (_paymentTouched || s == null) return false;
    return widget.initial!.type == TxType.expense &&
        s == PaymentSource.memberHeld;
  }

  /// V39: LC money [_member] still holds from "Give to a member" (their open advance).
  Decimal get _memberGiven {
    final m = _member;
    if (m == null) return Decimal.zero;
    final positions = ref.watch(memberPositionsProvider).value;
    return positions
            ?.of(MemberBalanceKind.advances)
            .where((p) => p.person.id == m.id)
            .firstOrNull
            ?.amount ??
        Decimal.zero;
  }

  /// V39: the "whose money?" choice shows for a cash expense paid by a member who holds LC
  /// money given to them (or a record already paid that way).
  bool get _asksWhoseMoney =>
      !_keepsLegacySource &&
      _type == TxType.expense &&
      !_refund &&
      _method == PaymentMethod.cash &&
      _member != null &&
      (_memberGiven > Decimal.zero ||
          widget.initial?.paymentSource == PaymentSource.memberAdvance);

  bool get _paysFromGiven => _asksWhoseMoney && _fromGiven;

  /// The source the backend will store (it derives it the same way).
  PaymentSource? get _source => _keepsLegacySource
      ? widget.initial!.paymentSource
      : _paysFromGiven
      ? PaymentSource.memberAdvance
      : _method?.sourceFor(_type, hasMember: _member != null);

  /// The member field shows by default and hides only for a bank.
  bool get _showMember => !(_method?.isBank ?? false);

  void _setType(TxType t) => setState(() {
    if (t == _type) return;
    _type = t;
    // The account list and the people fields depend on the type.
    _account = null;
    _counterparty = widget.person;
    _member = null;
  });

  void _setMethod(PaymentMethod? m) => setState(() {
    _method = m;
    _paymentTouched = true;
    if (m?.isBank ?? false) {
      _member = null; // a bank payment has no member
    } else if (m == PaymentMethod.cash) {
      _member ??= _prefillMember;
    }
  });

  void _setMember(PersonRef? p) => setState(() {
    _member = p;
    _paymentTouched = true;
    // V39: a member who holds LC money given to them most likely paid with it.
    _fromGiven = true;
  });

  // Picker validation (the text fields use their own validators).
  String? get _accountError =>
      _submitted && _account == null ? context.l10n.txAccountRequired : null;
  String? get _sourceError => _submitted && _done && _method == null
      ? context.l10n.txSourceRequired
      : null;
  String? get _counterpartyError => _submitted && _done && _counterparty == null
      ? context.l10n.txPersonRequired
      : null;

  bool get _pickersValid =>
      _account != null &&
      (!_done ||
          missingForDone(
            source: _source,
            hasCounterparty: _counterparty != null,
            hasMember: _member != null,
          ).isEmpty);

  Map<String, dynamic> _body(String? myId) {
    final income = _type == TxType.income;
    final initial = widget.initial;
    final body = <String, dynamic>{
      if (!_editing || widget.correction) 'type': _type.apiValue,
      'amount': Money.toApi(Money.tryParseInput(_amount.text)!),
      'date': toApiDate(_date),
      'accountId': _account!.id,
      'description': _description.text.trim().isEmpty
          ? null
          : _description.text.trim(),
      // The backend derives the payment source from the method and the member.
      if (_paysFromGiven) ...{
        // V39: paid out of LC money given to the member (their advance goes down).
        'paymentSource': PaymentSource.memberAdvance.apiValue,
        'paidByMemberId': _member!.id,
      } else if (!_keepsLegacySource) ...{
        'paymentMethod': _method?.apiValue,
        income ? 'receivedByMemberId' : 'paidByMemberId': _member?.id,
      },
      income ? 'payerId' : 'payeeId': _counterparty?.id,
      'status': _status.apiValue,
    };
    // Only VP Finance may change it; the backend refuses (and audits) anything else.
    final responsibleId = _responsible?.id;
    final defaultId = initial?.responsibleUser.id ?? myId;
    if (ref.read(isVpProvider) &&
        responsibleId != null &&
        responsibleId != defaultId) {
      body['responsibleUserId'] = responsibleId;
    }
    if (!_editing || widget.correction) body.removeWhere((_, v) => v == null);
    // A correction is always Done: the server ignores the status.
    if (widget.correction) body.remove('status');
    return body;
  }

  Future<void> _save() async {
    setState(() {
      _submitted = true;
      _serverError = null;
    });
    final fieldsOk = _formKey.currentState!.validate();
    if (!fieldsOk || !_pickersValid) return;
    final l10n = context.l10n;

    String? correctionReason;
    if (widget.correction) {
      correctionReason = await showReasonSheet(
        context,
        title: l10n.txCorrectReasonTitle,
        body: l10n.txCorrectReasonBody,
        label: l10n.txCorrectReasonTitle,
        confirm: l10n.txCorrect,
      );
      if (correctionReason == null || !mounted) return;
    } else if (_done) {
      final impact = moneyImpact(
        type: _type,
        amount: Money.tryParseInput(_amount.text)!,
        account: _account!,
        source: _source,
        memberName: _member?.fullName,
      );
      final ok = await showConfirmSheet(
        context,
        title: l10n.txMarkDoneTitle,
        message: l10n.txMarkDoneBody(l10n.impactText(impact)),
        confirmLabel: l10n.txMarkDone,
      );
      if (!ok || !mounted) return;
    }

    setState(() => _saving = true);
    final actions = ref.read(transactionActionsProvider);
    final me = ref.read(currentUserProvider);
    final body = _body(me?.id);
    try {
      // V29: sent at once when the server answers; otherwise kept on this phone and shown as
      // "Waiting to sync" (a Done one posts nothing until the server accepts it).
      final preview = _preview(me);
      final result = widget.correction
          ? await actions.correct(
              widget.initial!,
              body,
              correctionReason!,
              preview,
            )
          : _editing
          ? await actions.update(widget.initial!, body, preview)
          : await actions.create(body, preview);
      if (!mounted) return;
      switch (result) {
        case SentNow(:final json):
          final saved = Transaction.fromJson(json!);
          final failedUploads = _editing ? 0 : await _uploadQueued(saved.id);
          if (!mounted) return;
          refreshTransactions(ref, saved.id);
          if (failedUploads > 0) {
            AppSnackbar.show(
              context,
              l10n.attSavedUploadFailed(failedUploads),
              kind: SnackKind.error,
            );
          } else {
            AppSnackbar.success(
              context,
              widget.correction
                  ? l10n.txCorrected
                  : saved.approvals.isNotEmpty
                  ? l10n.apprSent
                  : l10n.txSaved,
            );
          }
          if (widget.correction) {
            // The corrected record is a new one: show it (the old one is now reversed).
            context.pushReplacement(Routes.transaction(saved.id));
          } else if (_editing) {
            context.pop();
          } else {
            context.pushReplacement(Routes.transaction(saved.id));
          }
        case SavedOnPhone(:final entry):
          // Its receipts wait on the phone too, and are sent right after it.
          if (!_editing) {
            final receipts = ref.read(receiptActionsProvider);
            for (final f in _queued) {
              await receipts.queue(TransactionParent(entry.entityId!), f);
            }
          }
          if (!mounted) return;
          refreshTransactions(ref);
          AppSnackbar.show(context, l10n.syncSavedOnPhone);
          if (_editing) {
            context.pop();
          } else {
            context.pushReplacement(Routes.transaction(entry.entityId!));
          }
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _serverError = appExceptionMessage(l10n, e);
      });
    }
  }

  /// V29: the record as the lists and its page show it until the server answers.
  Transaction _preview(User? me) {
    final initial = widget.initial;
    final responsible =
        _responsible ??
        initial?.responsibleUser ??
        UserRef(id: me?.id ?? '', fullName: me?.fullName ?? '');
    final amount = Money.tryParseInput(_amount.text)!;
    final source = _source;
    return Transaction(
      id: initial?.id ?? '',
      type: _type,
      amount: amount,
      date: _date,
      account: _account!,
      // A Finance Manager's Done goes to VP Finance (V17): the server decides; the phone shows
      // what was asked.
      status: _status,
      responsibleUser: responsible,
      description: _description.text.trim().isEmpty
          ? null
          : _description.text.trim(),
      paymentSource: source,
      counterparty: _counterparty,
      member: source?.needsMember ?? false ? _member : null,
      hasProof: initial?.hasProof ?? false,
      updatedAt: initial?.updatedAt,
    );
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

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isVp = ref.watch(isVpProvider);
    final me = ref.watch(currentUserProvider);
    final responsible =
        _responsible ??
        (me == null ? null : UserRef(id: me.id, fullName: me.fullName));

    return Scaffold(
      appBar: AppBar(
        title: AppBarTitle(
          widget.correction
              ? l10n.txCorrectTitle
              : _editing
              ? l10n.txEdit
              : l10n.txNew,
        ),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: EdgeInsets.all(context.gutter),
            children: [
              if (_serverError != null) ...[
                _ErrorBanner(_serverError!),
                const SizedBox(height: Space.md),
              ],
              AppSegmented<TxType>(
                key: const Key('tx-type'),
                showIcons: !context.isCompact && !context.largeText,
                segments: [
                  AppSegment(
                    TxType.income,
                    l10n.txTypeIncome,
                    icon: Icons.south_west,
                  ),
                  AppSegment(
                    TxType.expense,
                    l10n.txTypeExpense,
                    icon: Icons.north_east,
                  ),
                ],
                selected: _type,
                onChanged: _editing ? null : _setType,
              ),
              const SizedBox(height: Space.md),
              MoneyInput(key: const Key('tx-amount'), controller: _amount),
              const SizedBox(height: Space.md),
              _PickerField(
                key: const Key('tx-date'),
                label: l10n.txDate,
                value: formatDay(_date),
                icon: Icons.calendar_today_outlined,
                onTap: _pickDate,
              ),
              const SizedBox(height: Space.md),
              _PickerField(
                key: const Key('tx-account'),
                label: l10n.txAccount,
                value: _account?.shortName,
                helper: _refund ? l10n.txRefund : null,
                error: _accountError,
                icon: Icons.account_tree_outlined,
                onTap: () async {
                  final a = await pickAccount(context, _type);
                  if (a != null) setState(() => _account = a);
                },
              ),
              const SizedBox(height: Space.md),
              AppTextField(
                key: const Key('tx-description'),
                label: l10n.txDescription,
                controller: _description,
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: Space.md),
              DropdownButtonFormField<PaymentMethod>(
                key: const Key('tx-source'),
                isExpanded: true,
                initialValue: _method,
                decoration: InputDecoration(
                  labelText: l10n.sourceFieldLabel(_type, refund: _refund),
                  errorText: _sourceError,
                ),
                items: [
                  for (final m in PaymentMethod.values)
                    DropdownMenuItem(
                      value: m,
                      child: Text(
                        l10n.methodLabel(m),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: _setMethod,
              ),
              const SizedBox(height: Space.md),
              _PickerField(
                key: const Key('tx-counterparty'),
                label: l10n.counterpartyLabel(_type, refund: _refund),
                value: _counterparty?.fullName,
                error: _counterpartyError,
                icon: Icons.person_outline,
                onClear: _counterparty == null
                    ? null
                    : () => setState(() => _counterparty = null),
                onTap: () async {
                  final p = await pickPerson(
                    context,
                    title: l10n.counterpartyLabel(_type, refund: _refund),
                  );
                  if (p != null) setState(() => _counterparty = p);
                },
              ),
              if (_showMember) ...[
                const SizedBox(height: Space.md),
                _PickerField(
                  key: const Key('tx-member'),
                  label: l10n.memberLabel(_type, refund: _refund),
                  value: _member?.fullName,
                  helper: l10n.txOptional,
                  icon: Icons.badge_outlined,
                  onClear: _member == null ? null : () => _setMember(null),
                  onTap: () async {
                    final p = await pickPerson(
                      context,
                      title: l10n.memberLabel(_type, refund: _refund),
                      membersOnly: true,
                    );
                    if (p != null) _setMember(p);
                  },
                ),
                if (_asksWhoseMoney) ...[
                  const SizedBox(height: Space.md),
                  Text(l10n.txWhoseMoney, style: context.text.labelLarge),
                  const SizedBox(height: Space.xs),
                  AppSegmented<bool>(
                    key: const Key('tx-whose-money'),
                    segments: [
                      AppSegment(true, l10n.txWhoseMoneyGiven),
                      AppSegment(false, l10n.txWhoseMoneyOwn),
                    ],
                    selected: _fromGiven,
                    onChanged: (v) => setState(() {
                      _fromGiven = v;
                      _paymentTouched = true;
                    }),
                  ),
                  const SizedBox(height: Space.xs),
                  Text(
                    _fromGiven
                        ? l10n.txWhoseMoneyGivenHelp(
                            _member!.fullName,
                            Money.format(_memberGiven),
                          )
                        : l10n.txWhoseMoneyOwnHelp(_member!.fullName),
                    key: const Key('tx-whose-money-help'),
                    style: context.text.bodySmall?.copyWith(
                      color: context.colors.textSecondary,
                    ),
                  ),
                ],
              ],
              if (!widget.correction) ...[
                const SizedBox(height: Space.md),
                Text(l10n.txStatus, style: context.text.labelLarge),
                const SizedBox(height: Space.xs),
                AppSegmented<RecordStatus>(
                  key: const Key('tx-status'),
                  segments: [
                    AppSegment(RecordStatus.draft, l10n.statusDraft),
                    AppSegment(RecordStatus.pending, l10n.statusPending),
                    AppSegment(RecordStatus.done, l10n.statusDone),
                  ],
                  selected: _status,
                  onChanged: (v) => setState(() => _status = v),
                ),
              ],
              if (_done) ...[
                const SizedBox(height: Space.xs),
                Text(
                  l10n.txDoneNeeds,
                  style: context.text.bodySmall?.copyWith(
                    color: context.colors.textSecondary,
                  ),
                ),
              ],
              const SizedBox(height: Space.md),
              _PickerField(
                key: const Key('tx-responsible'),
                label: l10n.txResponsible,
                value: responsible?.fullName,
                helper: isVp ? null : l10n.txResponsibleLocked,
                icon: isVp
                    ? Icons.manage_accounts_outlined
                    : Icons.lock_outline,
                onTap: isVp
                    ? () async {
                        final u = await pickUser(
                          context,
                          title: l10n.txResponsible,
                        );
                        if (u != null) setState(() => _responsible = u);
                      }
                    : null,
              ),
              const SizedBox(height: Space.md),
              // Receipts: on a saved record they upload at once; on a new one they are
              // queued and uploaded right after the first save (they need its id).
              if (_editing)
                AttachmentsSection(
                  parent: TransactionParent(widget.initial!.id),
                  addOnlyNote: !widget.initial!.isEditable,
                )
              else
                QueuedReceiptsField(
                  files: _queued,
                  onAdd: _queueReceipt,
                  onRemove: (f) => setState(() => _queued.remove(f)),
                ),
              const SizedBox(height: Space.lg),
              AppButton(
                key: const Key('tx-save'),
                label: l10n.txSave,
                expand: true,
                loading: _saving,
                onPressed: _saving ? null : _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A read-only field that opens a picker. With no [onTap] it is shown disabled.
class _PickerField extends StatelessWidget {
  const _PickerField({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.onTap,
    this.helper,
    this.error,
    this.onClear,
  });
  final String label;
  final String? value;
  final IconData icon;
  final VoidCallback? onTap;
  final String? helper;
  final String? error;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(Radii.sm),
    child: InputDecorator(
      isEmpty: value == null,
      decoration: InputDecoration(
        labelText: label,
        helperText: helper,
        errorText: error,
        enabled: onTap != null,
        prefixIcon: Icon(icon),
        suffixIcon: onClear != null
            ? IconButton(
                icon: const Icon(Icons.clear),
                tooltip: context.l10n.personClear,
                onPressed: onClear,
              )
            : (onTap != null ? const Icon(Icons.arrow_drop_down) : null),
      ),
      child: value == null ? null : Text(value!),
    ),
  );
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner(this.message);
  final String message;
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(Space.sm),
        decoration: BoxDecoration(
          color: c.surfaceContainer,
          border: Border.all(color: c.error),
          borderRadius: BorderRadius.circular(Radii.sm),
        ),
        child: Row(
          children: [
            Icon(Icons.error_outline, color: c.error),
            const SizedBox(width: Space.sm),
            Expanded(child: Text(message, style: context.text.bodyMedium)),
          ],
        ),
      ),
    );
  }
}
