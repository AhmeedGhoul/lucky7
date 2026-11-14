import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/theme_context.dart';
import '../../../core/theme/tokens/dimens.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_segmented.dart';

/// The term a date belongs to: a term starts on 1 February ("2026.27" = Feb 2026 – Jan 2027).
int termStartOf(DateTime d) => d.month >= 2 ? d.year : d.year - 1;

/// "2026.27".
String termName(int start) =>
    '$start.${((start + 1) % 100).toString().padLeft(2, '0')}';

/// The semester a date falls in: February–July = 1, August–January = 2.
int semesterOf(DateTime d) => d.month >= 2 && d.month <= 7 ? 1 : 2;

/// "‹  Term 2026.27  ›": any term, one step at a time, no limit.
class TermStepper extends StatelessWidget {
  const TermStepper({super.key, required this.term, required this.onChanged});
  final int term;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Row(
      children: [
        IconButton(
          key: const Key('term-prev'),
          tooltip: l10n.budgetTermPrevious,
          icon: const Icon(Icons.chevron_left),
          onPressed: () => onChanged(term - 1),
        ),
        Expanded(
          child: Column(
            children: [
              Text(
                l10n.budgetTerm(termName(term)),
                key: const Key('term-label'),
                textAlign: TextAlign.center,
                style: context.text.titleMedium,
              ),
              Text(
                l10n.budgetTermDates(term, term + 1),
                textAlign: TextAlign.center,
                style: context.text.bodySmall?.copyWith(
                  color: context.colors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          key: const Key('term-next'),
          tooltip: l10n.budgetTermNext,
          icon: const Icon(Icons.chevron_right),
          onPressed: () => onChanged(term + 1),
        ),
      ],
    );
  }
}

/// Semester 1 / Semester 2.
class SemesterSwitch extends StatelessWidget {
  const SemesterSwitch({
    super.key,
    required this.semester,
    required this.onChanged,
  });
  final int semester;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AppSegmented<int>(
      key: const Key('semester-switch'),
      showIcons: false,
      segments: [
        AppSegment(1, l10n.budgetSemesterN(1)),
        AppSegment(2, l10n.budgetSemesterN(2)),
      ],
      selected: semester,
      onChanged: onChanged,
    );
  }
}

/// The term stepper and the semester switch in one card (Budget and Import).
class TermSemesterPicker extends StatelessWidget {
  const TermSemesterPicker({
    super.key,
    required this.term,
    required this.semester,
    required this.onTerm,
    required this.onSemester,
  });
  final int term;
  final int semester;
  final ValueChanged<int> onTerm;
  final ValueChanged<int> onSemester;

  @override
  Widget build(BuildContext context) => AppCard(
    key: const Key('term-semester'),
    padding: const EdgeInsets.fromLTRB(Space.xs, Space.xs, Space.xs, Space.md),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TermStepper(term: term, onChanged: onTerm),
        const SizedBox(height: Space.xs),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.xs),
          child: SemesterSwitch(semester: semester, onChanged: onSemester),
        ),
      ],
    ),
  );
}
