import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/app_exception.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/theme/theme_context.dart';
import '../../../core/theme/tokens/dimens.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/sections.dart';
import '../../operations/presentation/operations_widgets.dart'
    show formatShortDate;
import '../../transactions/presentation/pickers.dart';
import '../../transactions/presentation/transaction_providers.dart';
import '../data/export_api.dart';
import '../domain/export_request.dart';

/// Profile → Export data: choose a period, what to export and filters; the Excel file is
/// built by the server and opened in the phone's share sheet, ready to mail.
class ExportScreen extends ConsumerStatefulWidget {
  const ExportScreen({super.key});

  @override
  ConsumerState<ExportScreen> createState() => _ExportScreenState();
}

class _ExportScreenState extends ConsumerState<ExportScreen> {
  late ExportRequest _r = ExportRequest.initial(ref.read(clockProvider)());
  bool _busy = false;

  void _set(ExportRequest r) => setState(() => _r = r);

  Future<void> _pickDate({required bool start}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: start ? _r.from : _r.to,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    var from = start ? picked : _r.from;
    var to = start ? _r.to : picked;
    if (from.isAfter(to)) (from, to) = (to, from);
    _set(_r.copyWith(from: from, to: to, period: ExportPeriod.custom));
  }

  Future<void> _export() async {
    final l10n = context.l10n;
    setState(() => _busy = true);
    try {
      final api = ref.read(exportApiProvider);
      final (bytes, name) = await api.download(_r);
      await api.share(
        bytes,
        name,
        l10n.exportMailSubject(
          formatShortDate(_r.from),
          formatShortDate(_r.to),
        ),
      );
      if (mounted) AppSnackbar.success(context, l10n.exportReady);
    } on AppException catch (e) {
      if (mounted) AppSnackbar.error(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final today = ref.watch(clockProvider)();
    const gap = SizedBox(height: Space.md);

    String sectionName(ExportSection s) => switch (s) {
      ExportSection.summary => l10n.exportSecSummary,
      ExportSection.transactions => l10n.exportSecTransactions,
      ExportSection.journal => l10n.exportSecJournal,
      ExportSection.pnl => l10n.exportSecPnl,
      ExportSection.treasury => l10n.exportSecTreasury,
      ExportSection.people => l10n.exportSecPeople,
      ExportSection.exchange => l10n.exportSecExchange,
      ExportSection.dm => l10n.exportSecDm,
      ExportSection.todos => l10n.exportSecTodos,
      ExportSection.accounts => l10n.exportSecAccounts,
    };
    String periodName(ExportPeriod p) => switch (p) {
      ExportPeriod.thisMonth => l10n.exportThisMonth,
      ExportPeriod.lastMonth => l10n.exportLastMonth,
      ExportPeriod.thisTerm => l10n.exportThisTerm,
      ExportPeriod.thisYear => l10n.exportThisYear,
      ExportPeriod.lastYear => l10n.exportLastYear,
      ExportPeriod.custom => l10n.exportCustom,
    };

    Widget choice<T>(
      String key,
      String label,
      T? value,
      List<(T?, String)> options,
      void Function(T?) onChanged,
    ) => Padding(
      padding: const EdgeInsets.only(bottom: Space.sm),
      child: DropdownButtonFormField<T?>(
        key: Key('export-$key'),
        initialValue: value,
        isExpanded: true,
        decoration: InputDecoration(labelText: label),
        items: [
          for (final (v, text) in options)
            DropdownMenuItem(
              value: v,
              child: Text(text, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: onChanged,
      ),
    );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.exportTitle)),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          context.gutter,
          Space.md,
          context.gutter,
          Space.xl + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          Text(
            l10n.exportIntro,
            style: context.text.bodyMedium?.copyWith(color: c.textSecondary),
          ),
          gap,
          // ── Period ──
          SectionCard(
            key: const Key('export-period'),
            title: l10n.exportPeriod,
            icon: Icons.date_range_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: Space.xs,
                  runSpacing: Space.xs,
                  children: [
                    for (final p in ExportPeriod.values)
                      ChoiceChip(
                        key: Key('export-period-${p.name}'),
                        label: Text(periodName(p)),
                        selected: _r.period == p,
                        onSelected: (_) {
                          if (p == ExportPeriod.custom) {
                            _set(_r.copyWith(period: p));
                            return;
                          }
                          final (from, to) = ExportRequest.rangeOf(p, today);
                          _set(_r.copyWith(from: from, to: to, period: p));
                        },
                      ),
                  ],
                ),
                const SizedBox(height: Space.sm),
                Wrap(
                  spacing: Space.xs,
                  runSpacing: Space.xs,
                  children: [
                    ActionChip(
                      key: const Key('export-from'),
                      avatar: const Icon(Icons.event, size: Sizes.iconSm),
                      label: Text(l10n.exportFrom(formatShortDate(_r.from))),
                      onPressed: () => _pickDate(start: true),
                    ),
                    ActionChip(
                      key: const Key('export-to'),
                      avatar: const Icon(Icons.event, size: Sizes.iconSm),
                      label: Text(l10n.exportTo(formatShortDate(_r.to))),
                      onPressed: () => _pickDate(start: false),
                    ),
                  ],
                ),
              ],
            ),
          ),
          gap,
          // ── What ──
          SectionCard(
            key: const Key('export-what'),
            title: l10n.exportWhat,
            icon: Icons.table_chart_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SwitchListTile(
                  key: const Key('export-everything'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.exportEverything),
                  subtitle: Text(l10n.exportEverythingHelp),
                  value: _r.everything,
                  onChanged: (v) => _set(
                    _r.copyWith(
                      sections: v
                          ? {}
                          : {ExportSection.summary, ExportSection.transactions},
                    ),
                  ),
                ),
                if (!_r.everything)
                  Wrap(
                    spacing: Space.xs,
                    runSpacing: Space.xs,
                    children: [
                      for (final s in ExportSection.values)
                        FilterChip(
                          key: Key('export-sec-${s.apiValue}'),
                          label: Text(sectionName(s)),
                          selected: _r.sections.contains(s),
                          onSelected: (on) {
                            final next = {..._r.sections};
                            on ? next.add(s) : next.remove(s);
                            // Unticking the last one means everything again.
                            _set(_r.copyWith(sections: next));
                          },
                        ),
                    ],
                  ),
              ],
            ),
          ),
          gap,
          // ── Filters ──
          SectionCard(
            key: const Key('export-filters'),
            title: _r.filterCount == 0
                ? l10n.exportFilters
                : l10n.exportFiltersOn(_r.filterCount),
            icon: Icons.filter_list,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                choice<String>('type', l10n.exportType, _r.type, [
                  (null, l10n.exportAll),
                  ('INCOME', l10n.exportIncome),
                  ('EXPENSE', l10n.exportExpense),
                ], (v) => _set(_r.copyWith(type: () => v))),
                choice<String>('status', l10n.exportStatus, _r.status, [
                  (null, l10n.exportAll),
                  ('DONE', l10n.exportDone),
                  ('PENDING', l10n.exportPending),
                  ('DRAFT', l10n.exportDraft),
                  ('VOIDED', l10n.exportReversed),
                ], (v) => _set(_r.copyWith(status: () => v))),
                choice<String>('location', l10n.exportPlace, _r.location, [
                  (null, l10n.exportAll),
                  ('BANK_1', l10n.exportBank1),
                  ('BANK_2', l10n.exportBank2),
                  ('PETTY_CASH', l10n.exportPettyCash),
                ], (v) => _set(_r.copyWith(location: () => v))),
                choice<String>(
                  'direction',
                  l10n.exportDirection,
                  _r.direction,
                  [(null, l10n.exportAll), ('OGX', 'OGX'), ('ICX', 'ICX')],
                  (v) => _set(_r.copyWith(direction: () => v)),
                ),
                _PickRow(
                  key: const Key('export-account'),
                  label: l10n.exportAccount,
                  value: _r.accountName,
                  emptyText: l10n.exportAllAccounts,
                  onPick: () async {
                    final a = await pickAccount(context, null);
                    if (a != null) {
                      _set(_r.copyWith(account: () => (a.id, a.name)));
                    }
                  },
                  onClear: () => _set(_r.copyWith(account: () => null)),
                ),
                const SizedBox(height: Space.sm),
                _PickRow(
                  key: const Key('export-person'),
                  label: l10n.exportPerson,
                  value: _r.personName,
                  emptyText: l10n.exportAllPeople,
                  onPick: () async {
                    final p = await pickPerson(
                      context,
                      title: l10n.exportPerson,
                    );
                    if (p != null) {
                      _set(_r.copyWith(person: () => (p.id, p.fullName)));
                    }
                  },
                  onClear: () => _set(_r.copyWith(person: () => null)),
                ),
              ],
            ),
          ),
          const SizedBox(height: Space.lg),
          AppButton(
            key: const Key('export-send'),
            label: l10n.exportSend,
            icon: Icons.forward_to_inbox_outlined,
            expand: true,
            loading: _busy,
            onPressed: () => unawaited(_export()),
          ),
          const SizedBox(height: Space.xs),
          Text(
            l10n.exportSendHelp,
            textAlign: TextAlign.center,
            style: context.text.bodySmall?.copyWith(color: c.textSecondary),
          ),
        ],
      ),
    );
  }
}

/// "Account: All accounts ›" with a clear button once something is picked.
class _PickRow extends StatelessWidget {
  const _PickRow({
    super.key,
    required this.label,
    required this.value,
    required this.emptyText,
    required this.onPick,
    required this.onClear,
  });
  final String label;
  final String? value;
  final String emptyText;
  final VoidCallback onPick;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onPick,
    child: InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        suffixIcon: value == null
            ? const Icon(Icons.chevron_right)
            : IconButton(
                tooltip: MaterialLocalizations.of(context).deleteButtonTooltip,
                icon: const Icon(Icons.close),
                onPressed: onClear,
              ),
      ),
      child: Text(value ?? emptyText),
    ),
  );
}
