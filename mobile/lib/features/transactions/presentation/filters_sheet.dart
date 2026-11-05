import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/theme_context.dart';
import '../../../core/theme/tokens/dimens.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/status_chip.dart';
import '../../auth/presentation/session_controller.dart';
import '../domain/transaction.dart';
import '../domain/transaction_filters.dart';
import 'pickers.dart';
import 'tx_labels.dart';

/// Filters of spec §4.5: type, account, payer/payee, responsible user, status, source, proof.
/// Returns the new filters, or null if dismissed.
Future<TransactionFilters?> showFiltersSheet(
  BuildContext context,
  TransactionFilters current,
) => showModalBottomSheet<TransactionFilters>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) =>
      FractionallySizedBox(heightFactor: 0.9, child: _FiltersSheet(current)),
);

class _FiltersSheet extends ConsumerStatefulWidget {
  const _FiltersSheet(this.initial);
  final TransactionFilters initial;
  @override
  ConsumerState<_FiltersSheet> createState() => _FiltersSheetState();
}

class _FiltersSheetState extends ConsumerState<_FiltersSheet> {
  late TxType? _type = widget.initial.type;
  late String? _accountId = widget.initial.accountId;
  late String? _accountLabel = widget.initial.accountLabel;
  late String? _personId = widget.initial.personId;
  late String? _personLabel = widget.initial.personLabel;
  late String? _userId = widget.initial.responsibleUserId;
  late String? _userLabel = widget.initial.responsibleLabel;
  late Set<RecordStatus> _statuses = {...widget.initial.statuses};
  late PaymentSource? _source = widget.initial.paymentSource;
  late bool? _proof = widget.initial.hasProof;

  void _reset() => setState(() {
    _type = null;
    _accountId = _accountLabel = null;
    _personId = _personLabel = null;
    _userId = _userLabel = null;
    _statuses = {};
    _source = null;
    _proof = null;
  });

  Widget _choice<T>(
    String label,
    T? selected,
    List<(T?, String)> options,
    ValueChanged<T?> onSelected,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: Space.md),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: context.text.labelLarge),
        const SizedBox(height: Space.xs),
        Wrap(
          spacing: Space.xs,
          runSpacing: Space.xs,
          children: [
            for (final (value, text) in options)
              ChoiceChip(
                label: Text(text),
                selected: selected == value,
                onSelected: (_) => onSelected(value),
              ),
          ],
        ),
      ],
    ),
  );

  Widget _pickerTile(
    String label,
    String? value,
    VoidCallback onTap,
    VoidCallback onClear,
  ) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(label),
    subtitle: Text(value ?? context.l10n.filterAny),
    trailing: value == null
        ? const Icon(Icons.chevron_right)
        : IconButton(
            icon: const Icon(Icons.clear),
            tooltip: context.l10n.personClear,
            onPressed: onClear,
          ),
    onTap: onTap,
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isVp = ref.watch(isVpProvider);
    final me = ref.watch(currentUserProvider);
    final anyType = _type ?? TxType.expense; // all sources appear under Expense

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(Space.md),
          child: Row(
            children: [
              Expanded(
                child: Text(l10n.filters, style: context.text.titleLarge),
              ),
              AppButton.text(label: l10n.filtersReset, onPressed: _reset),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: Space.md),
            children: [
              _choice<TxType>(
                l10n.txTypeLabel,
                _type,
                [
                  (null, l10n.filterAny),
                  (TxType.income, l10n.txTypeIncome),
                  (TxType.expense, l10n.txTypeExpense),
                ],
                (v) => setState(() {
                  _type = v;
                  if (v != null &&
                      _source != null &&
                      !PaymentSource.allowedFor(v).contains(_source)) {
                    _source = null;
                  }
                }),
              ),
              _pickerTile(l10n.txAccount, _accountLabel, () async {
                final a = await pickAccount(context, _type);
                if (a != null) {
                  setState(() {
                    _accountId = a.id;
                    _accountLabel = a.shortName;
                  });
                }
              }, () => setState(() => _accountId = _accountLabel = null)),
              _pickerTile(l10n.filterPerson, _personLabel, () async {
                final p = await pickPerson(context, title: l10n.filterPerson);
                if (p != null) {
                  setState(() {
                    _personId = p.id;
                    _personLabel = p.fullName;
                  });
                }
              }, () => setState(() => _personId = _personLabel = null)),
              // The user list is VP Finance only; a Finance Manager can filter on "Me".
              if (isVp)
                _pickerTile(l10n.txResponsible, _userLabel, () async {
                  final u = await pickUser(context, title: l10n.txResponsible);
                  if (u != null) {
                    setState(() {
                      _userId = u.id;
                      _userLabel = u.fullName;
                    });
                  }
                }, () => setState(() => _userId = _userLabel = null))
              else
                _choice<String>(
                  l10n.txResponsible,
                  _userId,
                  [
                    (null, l10n.filterAny),
                    if (me != null) (me.id, l10n.filterResponsibleMe),
                  ],
                  (v) => setState(() {
                    _userId = v;
                    _userLabel = v == null ? null : me?.fullName;
                  }),
                ),
              const SizedBox(height: Space.xs),
              Text(l10n.txStatus, style: context.text.labelLarge),
              const SizedBox(height: Space.xs),
              Wrap(
                spacing: Space.xs,
                children: [
                  for (final (s, label) in [
                    (RecordStatus.draft, l10n.statusDraft),
                    (RecordStatus.pending, l10n.statusPending),
                    (RecordStatus.done, l10n.statusDone),
                    (RecordStatus.voided, l10n.txStatusReversed),
                  ])
                    FilterChip(
                      label: Text(label),
                      selected: _statuses.contains(s),
                      onSelected: (on) => setState(
                        () => on ? _statuses.add(s) : _statuses.remove(s),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: Space.md),
              _choice<PaymentSource>(l10n.txPaymentSource, _source, [
                (null, l10n.filterAny),
                for (final s in PaymentSource.allowedFor(anyType))
                  (s, l10n.sourceLabel(s, anyType)),
              ], (v) => setState(() => _source = v)),
              _choice<bool>(l10n.filterProof, _proof, [
                (null, l10n.filterAny),
                (true, l10n.filterProofYes),
                (false, l10n.filterProofNo),
              ], (v) => setState(() => _proof = v)),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(Space.md),
          child: AppButton(
            key: const Key('filters-apply'),
            label: l10n.filtersApply,
            expand: true,
            onPressed: () => Navigator.pop(
              context,
              widget.initial.withSheet(
                type: _type,
                accountId: _accountId,
                accountLabel: _accountLabel,
                personId: _personId,
                personLabel: _personLabel,
                responsibleUserId: _userId,
                responsibleLabel: _userLabel,
                statuses: _statuses,
                paymentSource: _source,
                hasProof: _proof,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
