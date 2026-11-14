import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/theme_context.dart';
import '../../../core/theme/tokens/dimens.dart';
import '../../../core/widgets/surfaces.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_list_tile.dart';
import '../../../core/widgets/app_segmented.dart';
import '../../../core/widgets/one_line_label.dart';
import '../../../core/widgets/states.dart';
import '../../transactions/domain/dates.dart';
import '../../transactions/presentation/transaction_providers.dart';
import '../domain/pnl.dart';
import 'pnl_widgets.dart';
import 'reports_providers.dart';

/// Month / semester / year / custom range (spec §9.1). Returns null when dismissed.
Future<PnlPeriod?> showPnlPeriodSheet(
  BuildContext context,
  PnlPeriod current,
) => showModalBottomSheet<PnlPeriod>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => PnlPeriodSheet(current: current),
);

class PnlPeriodSheet extends ConsumerStatefulWidget {
  const PnlPeriodSheet({super.key, required this.current});
  final PnlPeriod current;

  @override
  ConsumerState<PnlPeriodSheet> createState() => _PnlPeriodSheetState();
}

class _PnlPeriodSheetState extends ConsumerState<PnlPeriodSheet> {
  late final DateTime _today = ref.read(clockProvider)();
  late PnlPeriodKind _kind = widget.current.kind;
  late PnlPeriod _month = widget.current.kind == PnlPeriodKind.month
      ? widget.current
      : PnlPeriod.month(_today);
  late PnlPeriod _year = widget.current.kind == PnlPeriodKind.year
      ? widget.current
      : PnlPeriod.year(_today.year);
  late PnlPeriod _term = widget.current.kind == PnlPeriodKind.term
      ? widget.current
      : PnlPeriod.termOf(_today);
  late Semester? _semester = widget.current.semester;
  late DayRange _range =
      widget.current.range ??
      DayRange(DateTime(_today.year, _today.month), dayOf(_today));

  PnlPeriod? get _selected => switch (_kind) {
    PnlPeriodKind.month => _month,
    PnlPeriodKind.year => _year,
    PnlPeriodKind.term => _term,
    PnlPeriodKind.semester =>
      _semester == null ? null : PnlPeriod.semester(_semester!),
    PnlPeriodKind.custom => PnlPeriod.custom(_range),
  };

  Future<void> _pickRange() async {
    final r = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      initialDateRange: DateTimeRange(start: _range.from, end: _range.to),
    );
    if (r != null) {
      setState(() => _range = DayRange(dayOf(r.start), dayOf(r.end)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final selected = _selected;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        Space.md,
        Space.md,
        Space.md,
        Space.md + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          SheetTitle(l10n.pnlPeriodSheetTitle),
          const SizedBox(height: Space.md),
          AppSegmented<PnlPeriodKind>(
            key: const Key('pnl-period-kind'),
            showIcons: false,
            segments: [
              // The AIESEC year is the term (February to January), so it replaces "Year".
              for (final k in const [
                PnlPeriodKind.month,
                PnlPeriodKind.semester,
                PnlPeriodKind.term,
                PnlPeriodKind.custom,
              ])
                AppSegment(k, l10n.pnlPeriodKind(k)),
            ],
            selected: _kind,
            onChanged: (k) => setState(() => _kind = k),
          ),
          const SizedBox(height: Space.md),
          switch (_kind) {
            PnlPeriodKind.month => _Stepper(
              label: pnlPeriodLabel(_month),
              onStep: (d) => setState(() => _month = _month.step(d)!),
            ),
            PnlPeriodKind.year => _Stepper(
              label: pnlPeriodLabel(_year),
              onStep: (d) => setState(() => _year = _year.step(d)!),
            ),
            PnlPeriodKind.term => _Stepper(
              label: pnlPeriodLabel(_term),
              onStep: (d) => setState(() => _term = _term.step(d)!),
            ),
            PnlPeriodKind.semester => _SemesterList(
              selectedId: _semester?.id,
              today: _today,
              onSelect: (s) => setState(() => _semester = s),
            ),
            PnlPeriodKind.custom => AppButton.secondary(
              key: const Key('pnl-pick-range'),
              label: formatRangeLabel(_range),
              icon: Icons.date_range,
              expand: true,
              onPressed: _pickRange,
            ),
          },
          const SizedBox(height: Space.lg),
          AppButton(
            key: const Key('pnl-period-apply'),
            label: l10n.pnlPeriodApply,
            expand: true,
            onPressed: selected == null
                ? null
                : () => Navigator.of(context).pop(selected),
          ),
        ],
      ),
    );
  }
}

String formatRangeLabel(DayRange r) => pnlPeriodLabel(PnlPeriod.custom(r));

class _Stepper extends StatelessWidget {
  const _Stepper({required this.label, required this.onStep});
  final String label;
  final ValueChanged<int> onStep;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Row(
      children: [
        IconButton(
          key: const Key('pnl-sheet-prev'),
          tooltip: l10n.pnlPrevious,
          icon: const Icon(Icons.chevron_left),
          onPressed: () => onStep(-1),
        ),
        Expanded(child: OneLineLabel(label, style: context.text.titleMedium)),
        IconButton(
          key: const Key('pnl-sheet-next'),
          tooltip: l10n.pnlNext,
          icon: const Icon(Icons.chevron_right),
          onPressed: () => onStep(1),
        ),
      ],
    );
  }
}

class _SemesterList extends ConsumerWidget {
  const _SemesterList({
    required this.selectedId,
    required this.today,
    required this.onSelect,
  });
  final String? selectedId;
  final DateTime today;
  final ValueChanged<Semester> onSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return ref
        .watch(semestersProvider)
        .when(
          loading: () => const SkeletonBox(height: Sizes.touchTarget),
          error: (e, _) => ErrorState(
            error: e,
            onRetry: () => ref.invalidate(semestersProvider),
          ),
          data: (list) => list.isEmpty
              ? Text(l10n.pnlNoSemesters, style: context.text.bodyMedium)
              : Column(
                  children: [
                    // Newest first.
                    for (final s in list.reversed)
                      AppListTile(
                        key: Key('pnl-semester-${s.id}'),
                        title: s.label,
                        subtitle: formatRangeLabel(DayRange(s.start, s.end)),
                        leading: Icon(
                          s.id == selectedId
                              ? Icons.radio_button_checked
                              : Icons.radio_button_unchecked,
                          color: s.id == selectedId
                              ? context.colors.primary
                              : null,
                        ),
                        onTap: () => onSelect(s),
                      ),
                  ],
                ),
        );
  }
}
