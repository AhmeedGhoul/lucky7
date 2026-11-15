import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/offline/outbox_controller.dart';
import '../data/treasury_actions.dart';
import '../../../core/config/features.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/money/money.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/theme_context.dart';
import '../../../core/theme/tokens/dimens.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/money_input.dart';
import '../../../core/widgets/one_line_label.dart';
import '../../../core/widgets/sections.dart';
import '../../transactions/domain/dates.dart';
import '../../transactions/domain/transaction.dart';
import '../../transactions/presentation/pickers.dart';
import '../../transactions/presentation/transaction_providers.dart';
import '../../transactions/presentation/tx_labels.dart';
import '../data/treasury_api.dart';
import '../domain/operation.dart';
import '../domain/treasury.dart';
import 'movement_confirm_sheet.dart';
import 'treasury_labels.dart';
import 'treasury_providers.dart';
import 'treasury_widgets.dart';

/// Transfer, deposit, withdrawal, handover, advance, advance settlement and opening balance
/// (spec §5.3–5.4, §6.1–6.2). Reimbursements have their own form (they link expenses).
class MovementFormScreen extends ConsumerStatefulWidget {
  const MovementFormScreen({
    super.key,
    required this.kind,
    this.location,
    this.person,
    this.personLimit,
  });
  final OperationKind kind;

  /// Preselected member (from a person profile), and what they hold / have open.
  final PersonRef? person;
  final Decimal? personLimit;

  /// Prefilled location (e.g. opening balance from a location screen).
  final Location? location;

  @override
  ConsumerState<MovementFormScreen> createState() => _MovementFormState();
}

class _MovementFormState extends ConsumerState<MovementFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _reason = TextEditingController();
  final _description = TextEditingController();

  late DateTime _date = dayOf(ref.read(clockProvider)());

  /// V14: a deposit / withdrawal is cash moving between Petty Cash and a bank.
  late final bool _cashMode =
      _isDepositOrWithdrawal &&
      ref.read(featuresProvider).cashDepositWithdrawal;

  /// Locations the Transfer form offers (V14: banks only).
  late final List<Location> _transferable =
      ref.read(featuresProvider).pettyCashTransfers
      ? Location.values
      : const [Location.bank1, Location.bank2];

  late Location? _from =
      widget.kind == OperationKind.transfer &&
          _transferable.contains(widget.location)
      ? widget.location
      : null;
  Location? _to;
  late Location? _location = widget.location;
  late Location? _counter = _cashMode ? Location.pettyCash : null;
  late OperationNature? _nature = _cashMode ? OperationNature.transfer : null;
  late PersonRef? _person = widget.person;

  /// What the picked member holds / has open (handover, advance settlement).
  late Decimal? _limit = widget.personLimit;

  bool _submitted = false;
  bool _sending = false;
  Object? _error;

  OperationKind get kind => widget.kind;
  bool get _isDepositOrWithdrawal =>
      kind == OperationKind.deposit || kind == OperationKind.withdrawal;
  bool get _isLoan =>
      _nature == OperationNature.loan ||
      _nature == OperationNature.loanRepayment;

  @override
  void dispose() {
    _amount.dispose();
    _reason.dispose();
    _description.dispose();
    super.dispose();
  }

  // ── Which pickers this kind uses ──
  bool get _usesFrom =>
      kind == OperationKind.transfer || kind == OperationKind.advance;
  bool get _usesTo =>
      kind == OperationKind.transfer ||
      kind == OperationKind.handover ||
      kind == OperationKind.advanceReturn;
  bool get _usesLocation =>
      _isDepositOrWithdrawal || kind == OperationKind.openingBalance;
  bool get _usesMember =>
      kind == OperationKind.handover ||
      kind == OperationKind.advance ||
      kind == OperationKind.advanceReturn;

  String? _required(bool missing, String message) =>
      _submitted && missing ? message : null;

  bool get _pickersValid {
    if (_usesFrom && _from == null) return false;
    if (_usesTo && _to == null) return false;
    if (kind == OperationKind.transfer && _from == _to) return false;
    if (_usesLocation && _location == null) return false;
    if (_usesMember && _person == null) return false;
    if (_isDepositOrWithdrawal) {
      if (_nature == null) return false;
      if (_nature == OperationNature.transfer &&
          (_counter == null || _counter == _location)) {
        return false;
      }
      if (_isLoan && _person == null) return false;
    }
    return true;
  }

  OperationDraft _draft() => OperationDraft(
    kind: kind,
    amount: Money.tryParseInput(_amount.text)!,
    date: _date,
    from: _from,
    to: _to,
    location: _location,
    nature: _nature,
    counterLocation: _counter,
    person: _person,
    reason: _reason.text,
    description: _description.text,
  );

  Future<void> _continue() async {
    setState(() {
      _submitted = true;
      _error = null;
    });
    final ok = _formKey.currentState!.validate();
    if (!ok || !_pickersValid) return;
    final draft = _draft();
    final confirmed = await showMovementConfirm(context, draft);
    if (!confirmed || !mounted) return;
    setState(() => _sending = true);
    try {
      // V29: sent at once when the server answers; otherwise kept on this phone.
      final result = await ref.read(treasuryActionsProvider).submit(draft);
      if (!mounted) return;
      refreshTreasury(ref);
      if (result is SavedOnPhone) {
        AppSnackbar.show(context, context.l10n.syncSavedOnPhone);
        context.pop();
        return;
      }
      final json = (result as SentNow).json!;
      final m = json['approval'] != null ? null : Movement.fromJson(json);
      if (m == null) {
        // V17: a Finance Manager's operation waits for VP Finance.
        AppSnackbar.success(context, context.l10n.apprSent);
        context.pop();
        return;
      }
      AppSnackbar.success(context, context.l10n.opDone);
      context.pushReplacement(Routes.movement(m.id));
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = e;
      });
    }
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

  Map<Location, Decimal>? get _balances =>
      ref.read(treasuryBalancesProvider).value?.locations;

  Future<void> _pickMember() async {
    final l10n = context.l10n;
    if (kind == OperationKind.advance) {
      final p = await pickPerson(
        context,
        title: l10n.opMember,
        membersOnly: true,
      );
      if (p != null) setState(() => _person = p);
      return;
    }
    final which = kind == OperationKind.handover
        ? MemberBalanceKind.held
        : MemberBalanceKind.advances;
    final positions = await ref.read(memberPositionsProvider.future);
    if (!mounted) return;
    final p = await pickMemberPosition(
      context,
      title: l10n.memberKindTitle(which),
      positions: positions.of(which),
      empty: which == MemberBalanceKind.held
          ? l10n.opNobodyHolds
          : l10n.opNobodyAdvance,
    );
    if (p != null) {
      setState(() {
        _person = p.person;
        _limit = p.amount;
      });
    }
  }

  /// Where the money leaves from, when it is an LC location (to warn before sending).
  Location? get _source => switch (kind) {
    OperationKind.transfer => _from,
    OperationKind.deposit when _cashMode => Location.pettyCash,
    OperationKind.withdrawal when _cashMode => _location,
    _ => null,
  };

  String? _limitCheck(Decimal v) {
    final source = _source;
    final available = source == null ? null : _balances?[source];
    if (available != null && v > available) {
      return context.l10n.opMoreThanBalance(
        context.l10n.locationName(source!),
        Money.format(available),
      );
    }
    final limit = _limit;
    if (limit == null || v <= limit) return null;
    return kind == OperationKind.handover
        ? context.l10n.opMoreThanHeld(Money.format(limit))
        : context.l10n.opMoreThanAdvance(Money.format(limit));
  }

  String _intro(AppLocalizations l10n) => switch (kind) {
    OperationKind.transfer => l10n.introTransfer,
    OperationKind.deposit => l10n.introDeposit,
    OperationKind.withdrawal => l10n.introWithdrawal,
    OperationKind.handover => l10n.introHandover,
    OperationKind.advance => l10n.introAdvance,
    OperationKind.advanceReturn => l10n.introAdvanceReturn,
    OperationKind.openingBalance => l10n.introOpening,
    OperationKind.reimbursement => '',
  };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    const gap = SizedBox(height: Space.md);
    final features = ref.watch(featuresProvider);
    // Loaded here so the amount can be checked against the source balance before sending.
    ref.watch(treasuryBalancesProvider);
    final title = kind == OperationKind.advanceReturn
        ? advanceReturnLabel(l10n, features)
        : l10n.operationTitle(kind);
    // VP decision V4: deposits and withdrawals only touch the banks.
    final pickable =
        _isDepositOrWithdrawal && !features.pettyCashDepositWithdrawal
        ? const [Location.bank1, Location.bank2]
        : Location.values;

    Widget location({
      required Key key,
      required String label,
      required Location? value,
      required ValueChanged<Location> onPicked,
      Location? disabled,
      String? error,
      List<Location> options = Location.values,
    }) => PickerField(
      key: key,
      label: label,
      value: value == null ? null : l10n.locationName(value),
      icon: value?.icon ?? Icons.account_balance_wallet_outlined,
      error: error,
      onTap: () async {
        final l = await pickLocation(
          context,
          title: label,
          disabled: disabled,
          balances: _balances,
          options: options,
        );
        if (l != null) setState(() => onPicked(l));
      },
    );

    return Scaffold(
      appBar: AppBar(title: AppBarTitle(title)),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: EdgeInsets.all(context.gutter),
            children: [
              if (_error != null) ...[SubmitErrorBanner(_error!), gap],
              Text(
                _intro(l10n),
                style: context.text.bodyMedium?.copyWith(
                  color: c.textSecondary,
                ),
              ),
              gap,
              if (_isDepositOrWithdrawal) ...[_BookHint(), gap],
              // Spending from an advance ("Member advance" source) is hidden by VP decision V3.
              if (kind == OperationKind.advanceReturn && features.advances) ...[
                NoticeBanner(
                  key: const Key('advance-expenses-hint'),
                  icon: Icons.receipt_long_outlined,
                  color: c.info,
                  title: l10n.settleExpensesTitle,
                  lines: [
                    Text(
                      l10n.settleExpensesBody,
                      style: context.text.bodyMedium,
                    ),
                    const SizedBox(height: Space.xs),
                    AppButton.text(
                      key: const Key('settle-record-expense'),
                      label: l10n.settleRecordExpense,
                      onPressed: () => context.push(Routes.transactionNew),
                    ),
                  ],
                ),
                gap,
              ],
              if (_usesMember) ...[
                PickerField(
                  key: const Key('op-member'),
                  label: l10n.opMember,
                  value: _person?.fullName,
                  icon: Icons.badge_outlined,
                  helper: _limit == null
                      ? null
                      : (kind == OperationKind.handover
                            ? l10n.opHolds(Money.format(_limit!))
                            : l10n.opAdvanceOpen(Money.format(_limit!))),
                  error: _required(_person == null, l10n.opMemberRequired),
                  onTap: _pickMember,
                ),
                gap,
              ],
              if (_usesLocation) ...[
                location(
                  key: const Key('op-location'),
                  label: kind == OperationKind.withdrawal
                      ? l10n.opLocationOut
                      : l10n.opLocationIn,
                  value: _location,
                  options: pickable,
                  error: _required(_location == null, l10n.opLocationRequired),
                  onPicked: (l) {
                    _location = l;
                    if (_counter == l) _counter = null;
                  },
                ),
                gap,
              ],
              if (_cashMode) ...[
                Text(
                  kind == OperationKind.deposit
                      ? l10n.opCashDepositHelp
                      : l10n.opCashWithdrawalHelp,
                  key: const Key('op-cash-help'),
                  style: context.text.bodySmall?.copyWith(
                    color: c.textSecondary,
                  ),
                ),
                gap,
              ],
              if (_isDepositOrWithdrawal && !_cashMode) ...[
                Text(l10n.opNature, style: context.text.labelLarge),
                const SizedBox(height: Space.xs),
                _NatureChoice(
                  options: OperationNature.allowedFor(kind),
                  selected: _nature,
                  onChanged: (n) => setState(() {
                    _nature = n;
                    _person = null;
                  }),
                ),
                if (_submitted && _nature == null)
                  Padding(
                    padding: const EdgeInsets.only(top: Space.xxs),
                    child: Text(
                      l10n.opNatureRequired,
                      style: context.text.bodySmall?.copyWith(color: c.error),
                    ),
                  ),
                gap,
                if (_nature == OperationNature.transfer) ...[
                  location(
                    key: const Key('op-counter'),
                    label: kind == OperationKind.deposit
                        ? l10n.opCounterFrom
                        : l10n.opCounterTo,
                    value: _counter,
                    disabled: _location,
                    options: pickable,
                    error: _required(_counter == null, l10n.opLocationRequired),
                    onPicked: (l) => _counter = l,
                  ),
                  gap,
                ],
                if (_isLoan) ...[
                  PickerField(
                    key: const Key('op-lender'),
                    label: l10n.opLender,
                    value: _person?.fullName,
                    icon: Icons.person_outline,
                    error: _required(_person == null, l10n.opLenderRequired),
                    onTap: () async {
                      final p = await pickPerson(context, title: l10n.opLender);
                      if (p != null) setState(() => _person = p);
                    },
                  ),
                  gap,
                ],
                if (_nature == OperationNature.correction) ...[
                  AppTextField(
                    key: const Key('op-reason'),
                    label: l10n.opReason,
                    controller: _reason,
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? l10n.opReasonRequired
                        : null,
                  ),
                  gap,
                ],
              ],
              if (_usesFrom) ...[
                location(
                  key: const Key('op-from'),
                  label: l10n.opFrom,
                  value: _from,
                  options: kind == OperationKind.transfer
                      ? _transferable
                      : Location.values,
                  error: _required(_from == null, l10n.opLocationRequired),
                  onPicked: (l) {
                    _from = l;
                    if (_to == l) _to = null;
                  },
                ),
                gap,
              ],
              if (_usesTo) ...[
                location(
                  key: const Key('op-to'),
                  label: l10n.opTo,
                  value: _to,
                  options: kind == OperationKind.transfer
                      ? _transferable
                      : Location.values,
                  disabled: kind == OperationKind.transfer ? _from : null,
                  error: _required(_to == null, l10n.opLocationRequired),
                  onPicked: (l) => _to = l,
                ),
                gap,
              ],
              MoneyInput(
                key: const Key('op-amount'),
                controller: _amount,
                extraValidator: _limitCheck,
              ),
              gap,
              PickerField(
                key: const Key('op-date'),
                label: l10n.txDate,
                value: formatDay(_date),
                icon: Icons.calendar_today_outlined,
                onTap: _pickDate,
              ),
              gap,
              AppTextField(
                key: const Key('op-description'),
                label: l10n.txDescription,
                controller: _description,
                textInputAction: TextInputAction.done,
              ),
              const SizedBox(height: Space.lg),
              AppButton(
                key: const Key('op-continue'),
                label: l10n.opContinue,
                expand: true,
                loading: _sending,
                onPressed: _sending ? null : _continue,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Income and expense are never treasury operations (spec §6.2): point to the transaction book.
class _BookHint extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return NoticeBanner(
      key: const Key('income-expense-hint'),
      icon: Icons.receipt_long_outlined,
      color: context.colors.info,
      title: l10n.bookHintTitle,
      lines: [
        Text(l10n.bookHintBody, style: context.text.bodyMedium),
        const SizedBox(height: Space.xs),
        AppButton.text(
          key: const Key('go-transaction-book'),
          label: l10n.bookHintAction,
          onPressed: () => context.push(Routes.transactionNew),
        ),
      ],
    );
  }
}

/// One choice per nature, each with a short explanation (grows with the text size).
class _NatureChoice extends StatelessWidget {
  const _NatureChoice({
    required this.options,
    required this.selected,
    required this.onChanged,
  });
  final List<OperationNature> options;
  final OperationNature? selected;
  final ValueChanged<OperationNature> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    return Column(
      key: const Key('op-nature'),
      children: [
        for (final n in options)
          Semantics(
            selected: n == selected,
            button: true,
            child: InkWell(
              key: Key('nature-${n.name}'),
              borderRadius: BorderRadius.circular(Radii.sm),
              onTap: () => onChanged(n),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: Sizes.touchTarget),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: Space.xs),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        n == selected
                            ? Icons.radio_button_checked
                            : Icons.radio_button_unchecked,
                        color: n == selected ? c.primary : c.textSecondary,
                      ),
                      const SizedBox(width: Space.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.natureLabel(n),
                              style: context.text.bodyLarge,
                            ),
                            Text(
                              l10n.natureHelp(n),
                              style: context.text.bodySmall?.copyWith(
                                color: c.textSecondary,
                              ),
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
      ],
    );
  }
}
