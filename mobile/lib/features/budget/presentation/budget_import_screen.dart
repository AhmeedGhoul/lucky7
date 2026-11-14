import 'dart:async';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/money/money.dart';
import '../../../core/refresh/refresh_all.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/theme_context.dart';
import '../../../core/theme/tokens/dimens.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/board.dart';
import '../../../core/widgets/error_text.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/money_text.dart';
import '../../../core/widgets/sections.dart';
import '../../../core/widgets/surfaces.dart';
import '../../reports/presentation/pnl_widgets.dart' show pnlAccountLabel;
import '../../transactions/presentation/transaction_providers.dart';
import '../data/budget_api.dart';
import '../domain/budget.dart';
import 'budget_screen.dart' show budgetMonthLabel;
import 'budget_widgets.dart';

export 'budget_widgets.dart' show termName, termStartOf;

/// Picks the budget file. Tests replace it.
typedef BudgetFilePicker = Future<(Uint8List, String)?> Function();

final budgetFilePickerProvider = Provider<BudgetFilePicker>(
  (ref) => () async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['xlsx', 'pdf'],
    );
    if (files.isEmpty) return null;
    final f = files.first;
    return (await f.readAsBytes(), f.name);
  },
);

/// Budget → Import, in three steps: 1. which term and semester, 2. the file (Excel or PDF),
/// 3. check what was read, then save. Problems are shown on the page, in plain words.
class BudgetImportScreen extends ConsumerStatefulWidget {
  const BudgetImportScreen({super.key, this.initialTerm, this.initialSemester});
  final int? initialTerm;
  final int? initialSemester;

  @override
  ConsumerState<BudgetImportScreen> createState() => _BudgetImportScreenState();
}

class _BudgetImportScreenState extends ConsumerState<BudgetImportScreen> {
  late final DateTime _today = ref.read(clockProvider)();
  late int _term = widget.initialTerm ?? termStartOf(_today);
  late int _semester = widget.initialSemester ?? semesterOf(_today);
  BudgetPreview? _preview;
  String? _error;
  bool _reading = false;
  bool _saving = false;

  void _choose({int? term, int? semester}) => setState(() {
    _term = term ?? _term;
    _semester = semester ?? _semester;
    // A different term or semester means reading the file again.
    _preview = null;
    _error = null;
  });

  Future<void> _pick() async {
    setState(() => _error = null);
    final picked = await ref.read(budgetFilePickerProvider)();
    if (picked == null || !mounted) return;
    setState(() => _reading = true);
    try {
      final p = await ref
          .read(budgetApiProvider)
          .preview(picked.$1, picked.$2, term: _term, semester: _semester);
      if (mounted) setState(() => _preview = p);
    } catch (e) {
      if (mounted) {
        setState(() {
          _preview = null;
          _error = appExceptionMessage(context.l10n, e);
        });
      }
    } finally {
      if (mounted) setState(() => _reading = false);
    }
  }

  Future<void> _save() async {
    final p = _preview!;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final saved = await ref.read(budgetApiProvider).save(p);
      refreshAll(ref);
      if (!mounted) return;
      AppSnackbar.success(context, context.l10n.budgetSaved);
      // Back to the budget it came from; opened on its own, go to the new budget.
      if (context.canPop()) {
        context.pop(saved.semesterId);
      } else {
        context.go('${Routes.budget}?semester=${saved.semesterId}');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = appExceptionMessage(context.l10n, e));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final p = _preview;
    const gap = SizedBox(height: Space.md);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.budgetImport)),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          context.gutter,
          Space.md,
          context.gutter,
          Space.xl + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          Text(
            l10n.budgetImportIntro,
            style: context.text.bodyMedium?.copyWith(color: c.textSecondary),
          ),
          gap,
          _Step(number: 1, title: l10n.budgetStepWhich, done: true),
          const SizedBox(height: Space.xs),
          TermSemesterPicker(
            term: _term,
            semester: _semester,
            onTerm: (t) => _choose(term: t),
            onSemester: (s) => _choose(semester: s),
          ),
          gap,
          _Step(number: 2, title: l10n.budgetStepFile, done: p != null),
          const SizedBox(height: Space.xs),
          if (_reading)
            Padding(
              padding: const EdgeInsets.all(Space.lg),
              child: Column(
                children: [
                  DiceLoader(semanticLabel: l10n.loading),
                  const SizedBox(height: Space.sm),
                  Text(l10n.budgetReading, style: context.text.bodyMedium),
                ],
              ),
            )
          else
            AppButton.secondary(
              key: const Key('budget-pick'),
              label: p == null ? l10n.budgetPickFile : l10n.budgetPickAnother,
              icon: Icons.upload_file_outlined,
              expand: true,
              onPressed: () => unawaited(_pick()),
            ),
          if (_error != null) ...[
            const SizedBox(height: Space.sm),
            NoticeBanner(
              key: const Key('budget-import-error'),
              icon: Icons.error_outline,
              color: c.error,
              title: p == null ? l10n.budgetReadFailed : l10n.budgetSaveFailed,
              lines: [Text(_error!)],
            ),
          ],
          if (p != null) ...[
            gap,
            _Step(number: 3, title: l10n.budgetStepCheck, done: false),
            const SizedBox(height: Space.xs),
            _PreviewSummary(p),
            for (final (i, w) in p.warnings.indexed) ...[
              const SizedBox(height: Space.sm),
              NoticeBanner(
                key: Key('budget-warning-$i'),
                icon: Icons.info_outline,
                color: c.warning,
                title: w,
              ),
            ],
            if (p.unmatched.isNotEmpty) ...[
              const SizedBox(height: Space.sm),
              NoticeBanner(
                key: const Key('budget-unmatched'),
                icon: Icons.help_outline,
                color: c.warning,
                title: l10n.budgetUnmatched(p.unmatched.length),
                lines: [for (final n in p.unmatched.take(8)) Text('• $n')],
              ),
            ],
            if (p.existing?.hasBudget ?? false) ...[
              const SizedBox(height: Space.sm),
              NoticeBanner(
                key: const Key('budget-replaces'),
                icon: Icons.swap_horiz,
                color: c.info,
                title: l10n.budgetReplaces(p.existing!.label),
                lines: [Text(l10n.budgetReplacesBody)],
              ),
            ],
            gap,
            SectionHeader(l10n.budgetByMonth),
            for (final t in p.totals)
              InfoRow(
                key: Key('budget-preview-${t.month}'),
                label: budgetMonthLabel(t.month),
                value: Wrap(
                  alignment: WrapAlignment.end,
                  spacing: Space.xs,
                  children: [
                    Text(
                      l10n.budgetPreviewMonth(
                        Money.format(t.revenue),
                        Money.format(t.costs),
                      ),
                      style: context.text.bodySmall,
                    ),
                    MoneyText(
                      t.net,
                      signed: true,
                      style: context.amounts.small,
                    ),
                  ],
                ),
              ),
            gap,
            ExpansionTile(
              key: const Key('budget-preview-lines'),
              tilePadding: EdgeInsets.zero,
              title: Text(l10n.budgetPreviewLines(p.lines.length)),
              children: [
                for (final l in p.lines)
                  InfoRow(
                    label: pnlAccountLabel(l.name),
                    value: MoneyText(l.total, style: context.amounts.small),
                  ),
              ],
            ),
            const SizedBox(height: Space.lg),
            AppButton(
              key: const Key('budget-save'),
              label: l10n.budgetSaveFor(p.existing?.label ?? p.suggested.label),
              icon: Icons.check,
              expand: true,
              loading: _saving,
              onPressed: () => unawaited(_save()),
            ),
          ],
        ],
      ),
    );
  }
}

/// "1  Which term and semester?" with a tick once done.
class _Step extends StatelessWidget {
  const _Step({required this.number, required this.title, required this.done});
  final int number;
  final String title;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      children: [
        Container(
          width: 28,
          height: 28,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: done ? c.success : c.primary,
            shape: BoxShape.circle,
            border: Border.all(color: c.tileBorder, width: 1.5),
          ),
          child: done
              ? Icon(Icons.check, size: 16, color: c.onPrimary)
              : Text(
                  '$number',
                  style: context.text.labelLarge?.copyWith(color: c.onPrimary),
                ),
        ),
        const SizedBox(width: Space.sm),
        Expanded(child: Text(title, style: context.text.titleMedium)),
      ],
    );
  }
}

class _PreviewSummary extends StatelessWidget {
  const _PreviewSummary(this.p);
  final BudgetPreview p;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final s = p.existing ?? p.suggested;
    return HeroCard(
      key: const Key('budget-preview'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            p.fileName,
            style: context.overline.copyWith(color: context.hero.muted),
          ),
          const SizedBox(height: Space.xs),
          Text(
            s.label,
            style: context.text.titleLarge?.copyWith(color: context.hero.fg),
          ),
          Text(
            l10n.budgetPreviewMonths(
              budgetMonthLabel(p.months.first),
              budgetMonthLabel(p.months.last),
            ),
            style: context.text.bodyMedium?.copyWith(color: context.hero.muted),
          ),
          const SizedBox(height: Space.sm),
          HeroChip(
            icon: Icons.check_circle_outline,
            label: l10n.budgetPreviewMatched(p.lines.length),
          ),
        ],
      ),
    );
  }
}
