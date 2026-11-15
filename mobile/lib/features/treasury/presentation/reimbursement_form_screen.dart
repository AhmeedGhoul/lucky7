import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/offline/outbox_controller.dart';
import '../data/treasury_actions.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/money/money.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/theme_context.dart';
import '../../../core/theme/tokens/dimens.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/error_text.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/money_input.dart';
import '../../../core/widgets/money_text.dart';
import '../../../core/widgets/one_line_label.dart';
import '../../../core/widgets/sections.dart';
import '../../transactions/domain/dates.dart';
import '../../transactions/domain/transaction.dart';
import '../../transactions/presentation/transaction_providers.dart';
import '../../transactions/presentation/tx_labels.dart';
import '../data/treasury_api.dart';
import '../domain/operation.dart';
import '../domain/treasury.dart';
import 'movement_confirm_sheet.dart';
import 'treasury_labels.dart';
import 'treasury_providers.dart';
import 'treasury_widgets.dart';

/// Reimburse a member for expenses they paid personally (spec §5.2 step 5): pick the member,
/// tick the expense(s), choose where the money comes from. No new expense is recorded.
class ReimbursementFormScreen extends ConsumerStatefulWidget {
  const ReimbursementFormScreen({super.key, this.member});

  /// Preselected member (from a person profile).
  final PersonRef? member;

  @override
  ConsumerState<ReimbursementFormScreen> createState() =>
      _ReimbursementFormState();
}

class _ReimbursementFormState extends ConsumerState<ReimbursementFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late PersonRef? _member = widget.member;
  Location? _from;
  late final DateTime _date = dayOf(ref.read(clockProvider)());

  /// Ticked expenses and the amount typed for each (defaults to what is still owed).
  final _amounts = <String, TextEditingController>{};
  final _ticked = <String>{};

  /// V14: "Amount you pay now", split over the expenses, oldest first.
  final _pay = TextEditingController();

  bool _submitted = false;
  bool _sending = false;
  Object? _error;

  @override
  void dispose() {
    for (final c in _amounts.values) {
      c.dispose();
    }
    _pay.dispose();
    super.dispose();
  }

  TextEditingController _controllerFor(UnreimbursedExpense e) =>
      _amounts.putIfAbsent(
        e.transactionId,
        () => TextEditingController(text: Money.toApi(e.remaining)),
      );

  List<ReimbursedLine> _lines(List<UnreimbursedExpense> all) => [
    for (final e in all)
      if (_ticked.contains(e.transactionId))
        ReimbursedLine(
          e,
          Money.tryParseInput(_controllerFor(e).text) ?? Decimal.zero,
        ),
  ];

  /// Ticks and fills the oldest expenses first with [amount]; the last one may be partial.
  void _split(List<UnreimbursedExpense> all, Decimal? amount) {
    if (amount == null) return;
    final oldestFirst = [...all]..sort((a, b) => a.date.compareTo(b.date));
    var left = amount;
    setState(() {
      _ticked.clear();
      for (final e in oldestFirst) {
        if (left <= Decimal.zero) break;
        final part = left < e.remaining ? left : e.remaining;
        _controllerFor(e).text = Money.toApi(part);
        _ticked.add(e.transactionId);
        left -= part;
      }
    });
  }

  Future<void> _pickMember() async {
    final l10n = context.l10n;
    final positions = await ref.read(memberPositionsProvider.future);
    if (!mounted) return;
    final p = await pickMemberPosition(
      context,
      title: l10n.trOwedTitle,
      positions: positions.of(MemberBalanceKind.owed),
      empty: l10n.opNobodyOwed,
    );
    if (p != null && p.person.id != _member?.id) {
      setState(() {
        _member = p.person;
        _ticked.clear();
        _pay.clear();
      });
    }
  }

  Future<void> _continue(List<UnreimbursedExpense> all) async {
    setState(() {
      _submitted = true;
      _error = null;
    });
    final ok = _formKey.currentState!.validate();
    if (!ok || _member == null || _from == null || _ticked.isEmpty) return;
    final lines = _lines(all);
    final draft = OperationDraft(
      kind: OperationKind.reimbursement,
      amount: totalOf(lines),
      date: _date,
      from: _from,
      person: _member,
      lines: lines,
    );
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

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    const gap = SizedBox(height: Space.md);
    final member = _member;
    final balances = member == null
        ? null
        : ref.watch(memberBalancesProvider(member.id));
    final expenses = balances?.value?.unreimbursedExpenses ?? const [];
    final lines = _lines(expenses);
    return Scaffold(
      appBar: AppBar(title: AppBarTitle(l10n.opReimburse)),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: EdgeInsets.all(context.gutter),
            children: [
              if (_error != null) ...[SubmitErrorBanner(_error!), gap],
              Text(
                l10n.introReimburse,
                style: context.text.bodyMedium?.copyWith(
                  color: c.textSecondary,
                ),
              ),
              gap,
              PickerField(
                key: const Key('op-member'),
                label: l10n.opMember,
                value: member?.fullName,
                icon: Icons.badge_outlined,
                helper: balances?.value == null
                    ? null
                    : l10n.opOwed(Money.format(balances!.value!.owedByLc)),
                error: _submitted && member == null
                    ? l10n.opMemberRequired
                    : null,
                onTap: _pickMember,
              ),
              gap,
              if (member != null) ...[
                Text(l10n.reimbExpenses, style: context.text.titleMedium),
                const SizedBox(height: Space.xs),
                if (expenses.isNotEmpty) ...[
                  MoneyInput(
                    key: const Key('reimb-pay'),
                    controller: _pay,
                    label: l10n.reimbPayNow,
                    allowZero: true,
                    onChanged: (v) => _split(expenses, v),
                    extraValidator: (v) {
                      final owed = expenses.fold(
                        Decimal.zero,
                        (s, e) => s + e.remaining,
                      );
                      return v > owed
                          ? l10n.reimbMoreThanOwed(Money.format(owed))
                          : null;
                    },
                  ),
                  const SizedBox(height: Space.xxs),
                  Text(
                    l10n.reimbPayNowHelp,
                    style: context.text.bodySmall?.copyWith(
                      color: c.textSecondary,
                    ),
                  ),
                  const SizedBox(height: Space.sm),
                ],
                if (balances!.isLoading)
                  const Center(child: CircularProgressIndicator())
                else if (balances.hasError)
                  Text(appExceptionMessage(l10n, balances.error!))
                else if (expenses.isEmpty)
                  Text(l10n.reimbNone, style: context.text.bodyMedium)
                else
                  for (final e in expenses) _expenseTile(e),
                if (_submitted && _ticked.isEmpty)
                  Text(
                    l10n.reimbPickOne,
                    key: const Key('reimb-pick-one'),
                    style: context.text.bodySmall?.copyWith(color: c.error),
                  ),
                gap,
              ],
              PickerField(
                key: const Key('op-from'),
                label: l10n.opFrom,
                value: _from == null ? null : l10n.locationName(_from!),
                icon: _from?.icon ?? Icons.account_balance_wallet_outlined,
                error: _submitted && _from == null
                    ? l10n.opLocationRequired
                    : null,
                onTap: () async {
                  final l = await pickLocation(
                    context,
                    title: l10n.opFrom,
                    balances: ref
                        .read(treasuryBalancesProvider)
                        .value
                        ?.locations,
                  );
                  if (l != null) setState(() => _from = l);
                },
              ),
              gap,
              InfoRow(
                key: const Key('reimb-total'),
                label: l10n.reimbTotal,
                value: MoneyText(
                  totalOf(lines),
                  style: context.text.titleMedium,
                ),
              ),
              const SizedBox(height: Space.lg),
              AppButton(
                key: const Key('op-continue'),
                label: l10n.opContinue,
                expand: true,
                loading: _sending,
                onPressed: _sending ? null : () => _continue(expenses),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _expenseTile(UnreimbursedExpense e) {
    final l10n = context.l10n;
    final c = context.colors;
    final ticked = _ticked.contains(e.transactionId);
    return Card(
      key: Key('reimb-${e.transactionId}'),
      child: Padding(
        padding: const EdgeInsets.all(Space.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              onTap: () => setState(() {
                ticked
                    ? _ticked.remove(e.transactionId)
                    : _ticked.add(e.transactionId);
              }),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Checkbox(
                    value: ticked,
                    onChanged: (v) => setState(() {
                      v == true
                          ? _ticked.add(e.transactionId)
                          : _ticked.remove(e.transactionId);
                    }),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          e.description ?? e.account,
                          style: context.text.bodyLarge,
                        ),
                        Text(
                          '${formatDay(e.date)} · ${e.account}',
                          style: context.text.bodySmall?.copyWith(
                            color: c.textSecondary,
                          ),
                        ),
                        Text(
                          l10n.reimbStillOwed(Money.format(e.remaining)),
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
            if (ticked) ...[
              const SizedBox(height: Space.xs),
              MoneyInput(
                key: Key('reimb-amount-${e.transactionId}'),
                controller: _controllerFor(e),
                label: l10n.reimbAmount,
                onChanged: (_) => setState(() {}),
                extraValidator: (v) => v > e.remaining
                    ? l10n.reimbMoreThanOwed(Money.format(e.remaining))
                    : null,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
