import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/money/money.dart';
import '../../../core/refresh/refresh_all.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/theme_context.dart';
import '../../../core/theme/tokens/dimens.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/money_text.dart';
import '../../../core/widgets/one_line_label.dart';
import '../../../core/widgets/sections.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/surfaces.dart';
import '../../approvals/presentation/approvals_screen.dart';
import '../../auth/presentation/session_controller.dart';
import '../../transactions/presentation/transaction_providers.dart';
import '../../transactions/presentation/tx_labels.dart';
import '../../treasury/presentation/reason_sheet.dart';
import '../../treasury/presentation/treasury_labels.dart';
import '../data/nc_api.dart';
import 'nc_payment_sheet.dart';

String ncMonthName(NcMonth m) => DateFormat('MMMM yyyy').format(m.firstDay);

/// Status chip text and color, shared by the table and the month screen.
(String, Color) ncStatusLook(BuildContext context, NcMonth m) {
  final l10n = context.l10n;
  final c = context.colors;
  if (m.overdue) return (l10n.ncLate, c.error);
  return switch (m.status) {
    NcStatus.notCalculated => (l10n.ncStatusNotCalculated, c.textSecondary),
    NcStatus.unpaid => (l10n.ncStatusUnpaid, c.warning),
    NcStatus.partial => (l10n.ncStatusPartial, c.warning),
    NcStatus.paid => (l10n.ncStatusPaid, c.success),
  };
}

/// "oGTa Short", "Fixed payment"…
String ncLineName(BuildContext context, NcLine l) {
  if (l.component == 'FIXED') return context.l10n.ncLineFixed;
  const names = {
    'OGV': 'oGV',
    'OGTA': 'oGTa',
    'OGTE': 'oGTe',
    'IGV': 'iGV',
    'IGTA': 'iGTa',
    'IGTE': 'iGTe',
  };
  const durations = {'SHORT': 'Short', 'MID': 'Mid', 'LONG': 'Long'};
  final name = names[l.component] ?? l.component;
  return l.duration == null ? name : '$name ${durations[l.duration]}';
}

/// Spec §8 in Operations: one row per month, what is owed, paid and left, and when it was paid.
class NationalCommitteeScreen extends ConsumerStatefulWidget {
  const NationalCommitteeScreen({super.key});

  @override
  ConsumerState<NationalCommitteeScreen> createState() =>
      _NationalCommitteeScreenState();
}

class _NationalCommitteeScreenState
    extends ConsumerState<NationalCommitteeScreen> {
  late int _year = ref.read(clockProvider)().year;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final thisYear = ref.watch(clockProvider)().year;
    final async = ref.watch(ncYearProvider(_year));
    return Scaffold(
      appBar: AppBar(title: AppBarTitle(l10n.ncTitle)),
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(ncYearProvider);
            await ref.read(ncYearProvider(_year).future);
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              context.gutter,
              Space.sm,
              context.gutter,
              Space.xl + MediaQuery.paddingOf(context).bottom,
            ),
            children: [
              Row(
                children: [
                  IconButton(
                    key: const Key('nc-year-prev'),
                    tooltip: l10n.ncYearPrevious,
                    icon: const Icon(Icons.chevron_left),
                    onPressed: () => setState(() => _year--),
                  ),
                  Expanded(
                    child: Text(
                      '$_year',
                      key: const Key('nc-year'),
                      textAlign: TextAlign.center,
                      style: context.text.titleMedium,
                    ),
                  ),
                  IconButton(
                    key: const Key('nc-year-next'),
                    tooltip: l10n.ncYearNext,
                    icon: const Icon(Icons.chevron_right),
                    onPressed: _year >= thisYear
                        ? null
                        : () => setState(() => _year++),
                  ),
                ],
              ),
              Text(
                l10n.ncHelp,
                style: context.text.bodySmall?.copyWith(
                  color: context.colors.textSecondary,
                ),
              ),
              const SizedBox(height: Space.md),
              ...async.when(
                loading: () => [
                  const SizedBox(height: 300, child: SkeletonList(count: 4)),
                ],
                error: (e, _) => [
                  SizedBox(
                    height: 320,
                    child: ErrorState(
                      error: e,
                      onRetry: () => ref.invalidate(ncYearProvider),
                    ),
                  ),
                ],
                data: (y) => y.months.isEmpty
                    ? [
                        SizedBox(
                          height: 280,
                          child: EmptyState(
                            icon: Icons.event_busy_outlined,
                            title: l10n.ncNoMonths('$_year'),
                          ),
                        ),
                      ]
                    : [
                        _YearTotals(y),
                        const SizedBox(height: Space.md),
                        for (final m in y.months) ...[
                          NcMonthRow(m),
                          const SizedBox(height: Space.sm),
                        ],
                      ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _YearTotals extends StatelessWidget {
  const _YearTotals(this.y);
  final NcYear y;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AppCard(
      key: const Key('nc-year-totals'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InfoRow(label: l10n.ncOwedIn('${y.year}'), value: MoneyText(y.total)),
          InfoRow(label: l10n.ncPaid, value: MoneyText(y.paid)),
          InfoRow(
            label: l10n.ncLeft,
            value: MoneyText(y.outstanding, style: context.text.titleMedium),
          ),
        ],
      ),
    );
  }
}

/// One month in the table.
class NcMonthRow extends StatelessWidget {
  const NcMonthRow(this.m, {super.key});
  final NcMonth m;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final (status, color) = ncStatusLook(context, m);
    final dates = m.paymentDates.map(formatDay).join(', ');
    return AppCard(
      key: Key('nc-month-${m.month}'),
      onTap: () => context.push(Routes.nationalCommitteeMonth(m.month)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: Space.xs,
            runSpacing: Space.xxs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(ncMonthName(m), style: context.text.titleMedium),
              TonalChip(label: status, color: color, compact: true),
            ],
          ),
          const SizedBox(height: Space.xs),
          InfoRow(label: l10n.ncDue, value: MoneyText(m.total)),
          if (m.status != NcStatus.notCalculated)
            InfoRow(label: l10n.ncPaid, value: MoneyText(m.paid)),
          if (m.status != NcStatus.paid)
            InfoRow(label: l10n.ncLeft, value: MoneyText(m.outstanding)),
          Text(
            m.paymentDates.isEmpty
                ? l10n.ncPayBy(formatDay(m.dueDate))
                : l10n.ncPaidOn(dates),
            style: context.text.bodySmall?.copyWith(
              color: m.overdue ? context.colors.error : null,
            ),
          ),
        ],
      ),
    );
  }
}

/// One month: counts × rates, payments, and the actions.
class NcMonthScreen extends ConsumerWidget {
  const NcMonthScreen({super.key, required this.month});
  final String month;

  Future<void> _run(
    BuildContext context,
    WidgetRef ref,
    Future<String?> Function() call,
  ) async {
    try {
      final done = await call();
      refreshAll(ref);
      if (done != null && context.mounted) AppSnackbar.success(context, done);
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, e);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final async = ref.watch(ncMonthProvider(month));
    final canEdit = ref.watch(canEditProvider);
    final api = ref.read(ncApiProvider);
    return Scaffold(
      appBar: AppBar(
        title: AppBarTitle(
          async.value == null
              ? l10n.ncTitle
              : ncMonthName(async.value!.summary),
        ),
      ),
      body: async.when(
        loading: () => const SkeletonList(count: 4),
        error: (e, _) => ErrorState(
          error: e,
          onRetry: () => ref.invalidate(ncMonthProvider(month)),
        ),
        data: (d) {
          final m = d.summary;
          final (status, color) = ncStatusLook(context, m);
          final waiting = d.approvals.isNotEmpty;
          return SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(
                      context.gutter,
                      Space.sm,
                      context.gutter,
                      Space.xl,
                    ),
                    children: [
                      AppCard(
                        key: const Key('nc-summary'),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: TonalChip(label: status, color: color),
                            ),
                            const SizedBox(height: Space.sm),
                            InfoRow(
                              label: l10n.ncDue,
                              value: MoneyText(
                                m.total,
                                style: context.text.titleMedium,
                              ),
                            ),
                            InfoRow(
                              label: l10n.ncPaid,
                              value: MoneyText(m.paid),
                            ),
                            InfoRow(
                              label: l10n.ncLeft,
                              value: MoneyText(m.outstanding),
                            ),
                            InfoRow(
                              label: l10n.ncPayByLabel,
                              value: Text(
                                formatDay(m.dueDate),
                                key: const Key('nc-due-date'),
                              ),
                            ),
                            if (canEdit && m.status != NcStatus.paid) ...[
                              const SizedBox(height: Space.xs),
                              AppButton.text(
                                key: const Key('nc-change-due'),
                                label: l10n.ncChangePayBy,
                                expand: true,
                                onPressed: () async {
                                  final picked = await showDatePicker(
                                    context: context,
                                    initialDate: m.dueDate,
                                    firstDate: m.firstDay,
                                    lastDate: DateTime(m.firstDay.year + 2),
                                    helpText: l10n.ncChangePayBy,
                                  );
                                  if (picked == null || !context.mounted) {
                                    return;
                                  }
                                  await _run(context, ref, () async {
                                    await api.setDueDate(month, picked);
                                    return l10n.ncPayByChanged;
                                  });
                                },
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (waiting) ...[
                        const SizedBox(height: Space.sm),
                        WaitingApprovalBanner(d.approvals),
                      ],
                      if (m.changedSinceCalculation) ...[
                        const SizedBox(height: Space.sm),
                        NoticeBanner(
                          key: const Key('nc-changed'),
                          icon: Icons.sync_problem_outlined,
                          title: l10n.ncChanged,
                          color: context.colors.warning,
                        ),
                      ],
                      if (m.unpriced > 0) ...[
                        const SizedBox(height: Space.sm),
                        NoticeBanner(
                          key: const Key('nc-unpriced'),
                          icon: Icons.help_outline,
                          title: l10n.ncUnpriced(m.unpriced),
                          color: context.colors.warning,
                        ),
                      ],
                      const SizedBox(height: Space.sm),
                      SectionCard(
                        key: const Key('nc-lines'),
                        title: m.calculated
                            ? l10n.ncHowTitle
                            : l10n.ncHowTitleLive,
                        icon: Icons.calculate_outlined,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final l in d.lines)
                              InfoRow(
                                label:
                                    '${ncLineName(context, l)} · ${l.count} × ${Money.format(l.rate, withCurrency: false)}',
                                value: MoneyText(l.amount),
                              ),
                            if (d.calculatedBy != null)
                              Text(
                                l10n.ncCalculatedBy(d.calculatedBy!),
                                style: context.text.bodySmall?.copyWith(
                                  color: context.colors.textSecondary,
                                ),
                              ),
                            if (canEdit) ...[
                              const SizedBox(height: Space.xs),
                              AppButton.secondary(
                                key: const Key('nc-calculate'),
                                label: m.calculated
                                    ? l10n.ncRecalculate
                                    : l10n.ncCalculate,
                                expand: true,
                                onPressed: () => _run(context, ref, () async {
                                  await api.calculate(month);
                                  return l10n.ncCalculated;
                                }),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: Space.sm),
                      SectionCard(
                        key: const Key('nc-payments'),
                        title: l10n.ncPaymentsTitle,
                        icon: Icons.payments_outlined,
                        child: d.payments.isEmpty
                            ? Text(l10n.ncNoPayments)
                            : Column(
                                children: [
                                  for (final p in d.payments)
                                    _PaymentRow(
                                      p,
                                      canReverse:
                                          canEdit && !p.reversed && !waiting,
                                      onReverse: () async {
                                        final reason = await showReasonSheet(
                                          context,
                                          title: l10n.ncReverseTitle,
                                          body: l10n.ncReverseBody,
                                          label: l10n.txReverseReason,
                                          confirm: l10n.ncReverse,
                                          destructive: true,
                                        );
                                        if (reason == null ||
                                            !context.mounted) {
                                          return;
                                        }
                                        await _run(context, ref, () async {
                                          final now = await api.reverse(
                                            p.id,
                                            reason,
                                          );
                                          return now
                                              ? l10n.ncReversed
                                              : l10n.apprSent;
                                        });
                                      },
                                    ),
                                ],
                              ),
                      ),
                    ],
                  ),
                ),
                if (canEdit && m.status != NcStatus.paid && !waiting)
                  StickyActionBar(
                    children: [
                      AppButton(
                        key: const Key('nc-pay'),
                        label: l10n.ncRecordPayment,
                        icon: context.largeText ? null : Icons.add,
                        expand: true,
                        onPressed: () async {
                          final saved = await showNcPaymentSheet(context, m);
                          if (saved == null || !context.mounted) return;
                          refreshAll(ref);
                          AppSnackbar.success(
                            context,
                            saved.approvals.isNotEmpty
                                ? l10n.apprSent
                                : l10n.ncPaymentSaved,
                          );
                        },
                      ),
                    ],
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _PaymentRow extends StatelessWidget {
  const _PaymentRow(
    this.p, {
    required this.canReverse,
    required this.onReverse,
  });
  final NcPayment p;
  final bool canReverse;
  final VoidCallback onReverse;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final sub = [
      l10n.locationName(p.location),
      p.createdBy,
      if (p.description != null && p.description!.isNotEmpty) p.description!,
      if (p.reversed) l10n.ncReversedLabel(p.reversalReason ?? ''),
    ].join(' · ');
    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(formatDay(p.date), style: context.text.bodyLarge),
        Text(
          sub,
          style: context.text.bodySmall?.copyWith(
            color: context.colors.textSecondary,
          ),
        ),
      ],
    );
    final reverse = canReverse
        ? IconButton(
            key: Key('nc-reverse-${p.id}'),
            tooltip: l10n.ncReverse,
            icon: const Icon(Icons.undo),
            onPressed: onReverse,
          )
        : null;
    return Padding(
      key: Key('nc-payment-${p.id}'),
      padding: const EdgeInsets.symmetric(vertical: Space.xxs),
      // Narrow screen or large text: the amount goes under the date, so no word is squeezed.
      child: LayoutBuilder(
        builder: (context, box) => shouldStack(context, box.maxWidth)
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  details,
                  Row(
                    children: [
                      Expanded(
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: MoneyText(p.amount, reversed: p.reversed),
                        ),
                      ),
                      ?reverse,
                    ],
                  ),
                ],
              )
            : Row(
                children: [
                  Expanded(child: details),
                  MoneyText(p.amount, reversed: p.reversed),
                  ?reverse,
                ],
              ),
      ),
    );
  }
}
