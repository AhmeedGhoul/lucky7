import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/theme_context.dart';
import '../../../core/theme/tokens/dimens.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/surfaces.dart';
import '../domain/operations_filters.dart';
import '../domain/participant.dart';
import 'operations_widgets.dart';

/// Category, duration, payment status and "needs review". Returns the new filters, or null.
Future<OperationsFilters?> showOperationsFiltersSheet(
  BuildContext context,
  OperationsFilters current, {
  required DateTime today,
}) => showModalBottomSheet<OperationsFilters>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => OperationsFiltersSheet(initial: current, today: today),
);

/// The month choices of the sheet (V11).
enum _MonthChoice { thisMonth, lastMonth, all }

class OperationsFiltersSheet extends StatefulWidget {
  const OperationsFiltersSheet({
    super.key,
    required this.initial,
    required this.today,
  });
  final OperationsFilters initial;
  final DateTime today;

  @override
  State<OperationsFiltersSheet> createState() => _OperationsFiltersSheetState();
}

class _OperationsFiltersSheetState extends State<OperationsFiltersSheet> {
  late ExchangeCategory? _category = widget.initial.category;
  late ExchangeDuration? _duration = widget.initial.duration;
  late PaymentStatus? _status = widget.initial.status;
  late bool _review = widget.initial.needsReview;

  DateTime get _thisMonth => monthOf(widget.today);
  DateTime get _lastMonth =>
      DateTime(widget.today.year, widget.today.month - 1);

  /// Null when another month was picked with the arrows (no chip is then selected).
  late _MonthChoice? _month = switch (widget.initial.month) {
    null => _MonthChoice.all,
    final m when m == _thisMonth => _MonthChoice.thisMonth,
    final m when m == _lastMonth => _MonthChoice.lastMonth,
    _ => null,
  };

  OperationsFilters _apply(OperationsFilters f) => switch (_month) {
    _MonthChoice.thisMonth => f.withMonth(_thisMonth),
    _MonthChoice.lastMonth => f.withMonth(_lastMonth),
    _MonthChoice.all => f.withMonth(null),
    null => f,
  };

  /// Only the categories of the selected segment (OGX: oGx, ICX: iGx).
  List<ExchangeCategory> get _categories => [
    for (final c in ExchangeCategory.values)
      if (c.isOutgoing == (widget.initial.direction == ExchangeDirection.ogx))
        c,
  ];

  Widget _group<T>(
    String title,
    List<T> values,
    T? selected,
    String Function(T) label,
    ValueChanged<T?> onChanged,
    String keyPrefix,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(title, style: context.text.titleSmall),
      const SizedBox(height: Space.xs),
      Wrap(
        spacing: Space.xs,
        runSpacing: Space.xs,
        children: [
          for (final v in values)
            FilterChip(
              key: Key('$keyPrefix-$v'),
              label: Text(label(v)),
              selected: v == selected,
              onSelected: (on) => onChanged(on ? v : null),
            ),
        ],
      ),
      const SizedBox(height: Space.md),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SheetScaffold(
      key: const Key('ops-filters-sheet'),
      title: l10n.filters,
      body: [
        _group<_MonthChoice>(
          l10n.opsFilterMonth,
          _MonthChoice.values,
          _month,
          (m) => switch (m) {
            _MonthChoice.thisMonth => l10n.opsThisMonth,
            _MonthChoice.lastMonth => l10n.opsLastMonth,
            _MonthChoice.all => l10n.opsAllMonths,
          },
          (v) => setState(() => _month = v ?? _month),
          'f-month',
        ),
        _group<ExchangeCategory>(
          l10n.opsFilterCategory,
          _categories,
          _category,
          (c) => c.label,
          (v) => setState(() => _category = v),
          'f-cat',
        ),
        _group<ExchangeDuration>(
          l10n.opsFilterDuration,
          ExchangeDuration.values,
          _duration,
          l10n.durationName,
          (v) => setState(() => _duration = v),
          'f-dur',
        ),
        _group<PaymentStatus>(
          l10n.opsFilterStatus,
          PaymentStatus.values,
          _status,
          l10n.paymentStatusName,
          (v) => setState(() => _status = v),
          'f-status',
        ),
        SwitchListTile(
          key: const Key('f-review'),
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.opsFilterNeedsReview),
          value: _review,
          onChanged: (v) => setState(() => _review = v),
        ),
      ],
      actions: [
        AppButton(
          key: const Key('ops-filters-apply'),
          label: l10n.filtersApply,
          expand: true,
          onPressed: () => Navigator.pop(
            context,
            _apply(
              widget.initial.withSheet(
                category: _category,
                duration: _duration,
                status: _status,
                needsReview: _review,
              ),
            ),
          ),
        ),
        AppButton.text(
          key: const Key('ops-filters-clear'),
          label: l10n.filtersReset,
          expand: true,
          onPressed: () => Navigator.pop(context, widget.initial.withSheet()),
        ),
      ],
    );
  }
}
