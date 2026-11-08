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
  OperationsFilters current,
) => showModalBottomSheet<OperationsFilters>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => OperationsFiltersSheet(initial: current),
);

class OperationsFiltersSheet extends StatefulWidget {
  const OperationsFiltersSheet({super.key, required this.initial});
  final OperationsFilters initial;

  @override
  State<OperationsFiltersSheet> createState() => _OperationsFiltersSheetState();
}

class _OperationsFiltersSheetState extends State<OperationsFiltersSheet> {
  late ExchangeCategory? _category = widget.initial.category;
  late ExchangeDuration? _duration = widget.initial.duration;
  late PaymentStatus? _status = widget.initial.status;
  late bool _review = widget.initial.needsReview;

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
            widget.initial.withSheet(
              category: _category,
              duration: _duration,
              status: _status,
              needsReview: _review,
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
