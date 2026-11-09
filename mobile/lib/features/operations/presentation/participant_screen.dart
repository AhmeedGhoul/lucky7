import 'dart:async';

import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../attachments/presentation/payment_proof_sheet.dart';
import '../../../core/api/app_exception.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/money/money.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/theme_context.dart';
import '../../../core/theme/tokens/dimens.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_segmented.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/initials_avatar.dart';
import '../../../core/widgets/money_text.dart';
import '../../../core/widgets/one_line_label.dart';
import '../../../core/widgets/sections.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/surfaces.dart';
import '../../auth/presentation/session_controller.dart';
import '../../people/presentation/people_providers.dart';
import '../../people/presentation/person_profile_screen.dart';
import '../../treasury/domain/insufficient_balance.dart';
import '../../treasury/domain/operation.dart';
import '../../treasury/presentation/reason_sheet.dart';
import '../data/operations_api.dart';
import '../domain/participant.dart';
import 'amount_due_sheet.dart';
import 'operations_providers.dart';
import 'operations_widgets.dart';
import 'record_payment_sheet.dart';

/// One exchange participant: GIS data (read-only), what they owe, and their payments.
class ParticipantScreen extends ConsumerWidget {
  const ParticipantScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final async = ref.watch(participantProvider(id));
    return Scaffold(
      appBar: AppBar(title: AppBarTitle(l10n.opsParticipant)),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(participantProvider(id));
            await ref.read(participantProvider(id).future);
          },
          child: async.when(
            loading: () => const SkeletonList(),
            error: (e, _) => ErrorState(
              error: e,
              onRetry: () => ref.invalidate(participantProvider(id)),
            ),
            data: (p) => _Body(p),
          ),
        ),
      ),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body(this.p);
  final ParticipantDetail p;

  Future<void> _record(BuildContext context, WidgetRef ref) async {
    final updated = await showRecordPaymentSheet(context, p);
    if (updated == null || !context.mounted) return;
    refreshOperations(ref, p.item.id);
    AppSnackbar.success(context, context.l10n.opsPaymentRecorded);
  }

  Future<void> _setDue(BuildContext context, WidgetRef ref) async {
    if (!await showAmountDueSheet(context, p) || !context.mounted) return;
    refreshOperations(ref, p.item.id);
    AppSnackbar.success(context, context.l10n.opsAmountDueSaved);
  }

  Future<void> _contract(BuildContext context, WidgetRef ref, bool v) async {
    try {
      await ref.read(operationsApiProvider).setContractSigned(p.item.id, v);
      refreshOperations(ref, p.item.id);
    } on AppException catch (e) {
      if (context.mounted) AppSnackbar.error(context, e);
    }
  }

  Future<void> _proof(
    BuildContext context,
    WidgetRef ref,
    ExchangePayment pay,
  ) async {
    await showPaymentProofSheet(context, pay.id);
    // The proof count on the row may have changed.
    if (context.mounted) refreshOperations(ref, p.item.id);
  }

  Future<void> _reverse(
    BuildContext context,
    WidgetRef ref,
    ExchangePayment pay,
  ) async {
    final l10n = context.l10n;
    final reason = await showReasonSheet(
      context,
      title: l10n.opsReverseTitle,
      body: l10n.opsReverseBody(Money.format(pay.amount)),
      label: l10n.opsReason,
      confirm: l10n.opsReverse,
      destructive: true,
    );
    if (reason == null || !context.mounted) return;
    try {
      await ref.read(operationsApiProvider).reversePayment(pay.id, reason);
      refreshOperations(ref, p.item.id);
      if (context.mounted) AppSnackbar.success(context, l10n.opsReversed);
    } on AppException catch (e) {
      if (!context.mounted) return;
      // The cash was already handed over or spent: say it in plain words.
      final d3 = InsufficientBalance.from(e);
      if (d3 != null) {
        await showModalBottomSheet<void>(
          context: context,
          useSafeArea: true,
          isScrollControlled: true,
          builder: (sheet) => SheetScaffold(
            key: const Key('reverse-refused'),
            title: l10n.opsReverseRefusedTitle,
            message: l10n.opsReverseRefusedBody(
              pay.collectedBy?.fullName ?? l10n.opsPettyCash,
              d3.book,
            ),
            actions: [
              AppButton(
                label: l10n.opsOk,
                expand: true,
                onPressed: () => Navigator.pop(sheet),
              ),
            ],
          ),
        );
      } else {
        AppSnackbar.error(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final c = context.colors;
    final isVp = ref.watch(isVpProvider);
    final item = p.item;
    final a = p.amounts;
    const gap = SizedBox(height: Space.md);
    String text(String? v) => v == null || v.isEmpty ? '—' : v;
    String date(DateTime? d) => d == null ? '—' : formatShortDate(d);
    Widget value(String v) => Text(v, style: context.text.bodyLarge);

    final cashHolders = {
      for (final pay in p.payments)
        if (!pay.isReversed && pay.collectedBy != null)
          pay.collectedBy!.id: pay.collectedBy!,
    };

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        context.gutter,
        Space.md,
        context.gutter,
        Space.xl + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        Row(
          children: [
            if (!context.largeText) ...[
              InitialsAvatar(name: item.fullName, size: 56),
              const SizedBox(width: Space.md),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.fullName,
                    key: const Key('participant-name'),
                    style: context.text.titleLarge,
                  ),
                  const SizedBox(height: Space.xxs),
                  Wrap(
                    spacing: Space.xs,
                    runSpacing: Space.xxs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      CategoryChip(item.category),
                      PaymentStatusChip(a.status),
                      if (item.needsReview) const NeedsReviewMarker(),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        if (item.needsReview && item.reviewReasons.isNotEmpty) ...[
          gap,
          NoticeBanner(
            key: const Key('review-banner'),
            icon: Icons.flag_outlined,
            title: l10n.opsNeedsReview,
            color: c.warning,
            lines: [
              for (final r in item.reviewReasons) Text(l10n.reviewReason(r)),
            ],
          ),
        ],
        gap,
        SectionCard(
          key: const Key('participant-amounts'),
          title: l10n.opsAmounts,
          icon: Icons.request_quote_outlined,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InfoRow(
                key: const Key('row-due'),
                label: l10n.opsAmountDue,
                value: a.expected == null
                    ? value(l10n.opsStatusToBeSet)
                    : MoneyText(a.expected!),
              ),
              InfoRow(label: l10n.opsSumPaid, value: MoneyText(a.paid)),
              InfoRow(
                label: l10n.opsSumOutstanding,
                value: a.outstanding == null
                    ? value('—')
                    : MoneyText(a.outstanding!),
              ),
              const SizedBox(height: Space.xs),
              Text(l10n.opsContract, style: context.text.bodyMedium),
              const SizedBox(height: Space.xxs),
              AppSegmented<bool>(
                key: const Key('contract-signed'),
                segments: [
                  AppSegment(true, l10n.opsYes),
                  AppSegment(false, l10n.opsNo),
                ],
                selected: p.contractSigned ?? false,
                onChanged: (v) => _contract(context, ref, v),
              ),
              if (p.contractSigned == null) ...[
                const SizedBox(height: Space.xxs),
                Text(
                  l10n.opsContractUnknown,
                  style: context.text.bodySmall?.copyWith(
                    color: c.textSecondary,
                  ),
                ),
              ],
              if (isVp) ...[
                const SizedBox(height: Space.sm),
                AppButton.secondary(
                  key: const Key('set-amount-due'),
                  label: a.expected == null
                      ? l10n.opsSetAmountDue
                      : l10n.opsCorrectAmountDue,
                  icon: Icons.edit_outlined,
                  expand: true,
                  onPressed: () => unawaited(_setDue(context, ref)),
                ),
              ],
            ],
          ),
        ),
        gap,
        AppButton(
          key: const Key('record-payment'),
          label: l10n.opsRecordPayment,
          icon: Icons.add,
          expand: true,
          onPressed: p.canRecordPayment
              ? () => unawaited(_record(context, ref))
              : null,
        ),
        if (!p.canRecordPayment) ...[
          const SizedBox(height: Space.xs),
          Text(
            a.status == PaymentStatus.toBeSet
                ? (isVp ? l10n.opsRecordDisabledVp : l10n.opsRecordDisabledFm)
                : l10n.opsRecordDisabledPaid,
            key: const Key('record-disabled-reason'),
            style: context.text.bodySmall?.copyWith(color: c.textSecondary),
          ),
        ],
        for (final m in cashHolders.values) ...[
          const SizedBox(height: Space.sm),
          _HandoverShortcut(memberId: m.id),
        ],
        gap,
        SectionHeader(l10n.opsPayments),
        if (p.payments.isEmpty)
          Padding(
            padding: const EdgeInsets.all(Space.md),
            child: Text(
              l10n.opsNoPayments,
              key: const Key('no-payments'),
              textAlign: TextAlign.center,
              style: context.text.bodyMedium?.copyWith(color: c.textSecondary),
            ),
          )
        else
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final (i, pay) in p.payments.reversed.indexed) ...[
                  if (i > 0) const Divider(height: 1),
                  _PaymentRow(
                    pay,
                    onProof: () => unawaited(_proof(context, ref, pay)),
                    onReverse: pay.isReversed
                        ? null
                        : () => unawaited(_reverse(context, ref, pay)),
                  ),
                ],
              ],
            ),
          ),
        gap,
        SectionCard(
          key: const Key('gis-info'),
          title: l10n.opsFromGis,
          icon: Icons.public,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InfoRow(
                label: l10n.opsOpportunity,
                value: value(text(p.opportunityTitle)),
              ),
              InfoRow(
                label: l10n.opsProgramme,
                value: value(text(p.programme)),
              ),
              InfoRow(
                label: l10n.opsDuration,
                value: value(l10n.durationName(item.duration)),
              ),
              InfoRow(label: l10n.opsGisStatus, value: value(item.gisStatus)),
              InfoRow(label: l10n.opsHostLc, value: value(text(p.hostLc))),
              InfoRow(
                label: l10n.opsHomeLc,
                value: value(
                  [p.homeLc, p.homeMc].whereType<String>().join(', ').ifEmpty,
                ),
              ),
              InfoRow(
                label: l10n.opsApproved,
                value: value(date(p.dateApproved)),
              ),
              InfoRow(
                label: l10n.opsRealized,
                value: value(date(p.dateRealized)),
              ),
              InfoRow(
                label: l10n.opsSlot,
                value: value(
                  p.slotStart == null
                      ? '—'
                      : '${date(p.slotStart)} → ${date(p.slotEnd)}',
                ),
              ),
              InfoRow(
                label: l10n.opsApplicationId,
                value: value(item.applicationId),
              ),
              const SizedBox(height: Space.xs),
              Text(
                l10n.opsFromGisNote,
                style: context.text.bodySmall?.copyWith(color: c.textSecondary),
              ),
            ],
          ),
        ),
        if (item.personId != null) ...[
          gap,
          AppButton.text(
            key: const Key('open-person'),
            label: l10n.opsOpenPerson,
            icon: Icons.person_outline,
            expand: true,
            onPressed: () => context.push(Routes.person(item.personId!)),
          ),
        ],
      ],
    );
  }
}

extension on String {
  String get ifEmpty => isEmpty ? '—' : this;
}

class _PaymentRow extends StatelessWidget {
  const _PaymentRow(this.pay, {required this.onProof, this.onReverse});
  final ExchangePayment pay;
  final VoidCallback onProof;
  final VoidCallback? onReverse;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final holder = pay.collectedBy?.fullName;
    final subtitle = [
      formatShortDate(pay.date),
      l10n.methodName(pay.method),
      if (holder != null) l10n.opsHeldBy(holder),
    ].join(' · ');
    return Padding(
      key: Key('payment-${pay.id}'),
      padding: const EdgeInsets.symmetric(
        horizontal: Space.md,
        vertical: Space.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: Space.sm,
            runSpacing: Space.xxs,
            children: [
              MoneyText(
                pay.amount,
                reversed: pay.isReversed,
                style: context.amounts.row,
              ),
              if (pay.isReversed)
                TonalChip(
                  key: const Key('payment-reversed'),
                  label: l10n.txReversed,
                  icon: Icons.undo,
                  color: c.textSecondary,
                  compact: true,
                ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: context.text.bodySmall?.copyWith(color: c.textSecondary),
          ),
          if (pay.isReversed && pay.reversalReason != null)
            Text(
              l10n.opsReversalReason(pay.reversalReason!),
              style: context.text.bodySmall?.copyWith(color: c.textSecondary),
            ),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: Space.xs,
            children: [
              AppButton.text(
                key: Key('proof-${pay.id}'),
                label: l10n.attProofCount(pay.attachmentCount),
                icon: Icons.attach_file,
                onPressed: onProof,
              ),
              if (onReverse != null)
                AppButton.text(
                  key: Key('reverse-${pay.id}'),
                  label: l10n.opsReverse,
                  icon: Icons.undo,
                  onPressed: onReverse,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// When a member still holds LC cash: open the Handover form with them preselected.
class _HandoverShortcut extends ConsumerWidget {
  const _HandoverShortcut({required this.memberId});
  final String memberId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final person = ref.watch(personProvider(memberId)).value;
    final statement = ref.watch(personStatementProvider(memberId)).value;
    if (person == null ||
        statement == null ||
        statement.memberHeldFunds <= Decimal.zero) {
      return const SizedBox.shrink();
    }
    return AppButton.secondary(
      key: Key('handover-$memberId'),
      label: context.l10n.opsHandoverFrom(person.fullName),
      icon: Icons.move_to_inbox_outlined,
      expand: true,
      onPressed: () => unawaited(
        context.push(
          Routes.treasuryOperation(OperationKind.handover.name),
          extra: PersonPrefill(person, limit: statement.memberHeldFunds),
        ),
      ),
    );
  }
}
