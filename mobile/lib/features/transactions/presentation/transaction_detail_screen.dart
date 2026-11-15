import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../treasury/presentation/reason_sheet.dart';
import '../../../core/offline/outbox.dart';
import '../../../core/offline/outbox_controller.dart';
import '../../../core/offline/sync_ui.dart';
import '../../../core/router/routes.dart';
import '../data/transaction_actions.dart';
import '../../approvals/presentation/approvals_screen.dart';

import 'package:go_router/go_router.dart';

import '../../auth/presentation/session_controller.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/widgets/surfaces.dart';
import '../../../core/widgets/one_line_label.dart';
import '../domain/done_rules.dart';
import '../../../core/money/money.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/theme_context.dart';
import '../../../core/theme/tokens/dimens.dart';
import '../../../core/theme/tokens/typography.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/expandable_section.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/flow_diagram.dart';
import '../../../core/widgets/initials_avatar.dart';
import '../../../core/widgets/sections.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/status_chip.dart';
import '../../../core/widgets/timeline.dart';
import '../data/transactions_api.dart';
import '../domain/money_flow.dart';
import '../domain/money_impact.dart';
import '../domain/transaction.dart';
import '../../attachments/domain/attachment.dart';
import '../../attachments/presentation/attachments_section.dart';
import 'transaction_providers.dart';
import 'tx_labels.dart';
import 'tx_visuals.dart';

/// One transaction (spec §4.5, §9.2): a hero header, the reversal (if any), the money flow
/// in plain words, the details that have a value, the history as a timeline, and the
/// journal tucked away for advanced users. Actions sit in a bar pinned to the bottom.
class TransactionDetailScreen extends ConsumerWidget {
  const TransactionDetailScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final async = ref.watch(transactionDetailProvider(id));
    final tx = async.value;
    return Scaffold(
      appBar: AppBar(
        title: AppBarTitle(
          tx == null ? l10n.transactionTitle : l10n.txScreenTitle(tx),
        ),
      ),
      bottomNavigationBar: tx == null ? null : _ActionBar(tx),
      body: SafeArea(
        bottom: false,
        child: async.when(
          loading: () => const SkeletonList(count: 6),
          error: (e, _) => ErrorState(
            error: e,
            onRetry: () => ref.invalidate(transactionDetailProvider(id)),
          ),
          data: (tx) => RefreshIndicator(
            onRefresh: () => ref.refresh(transactionDetailProvider(id).future),
            child: _Body(tx),
          ),
        ),
      ),
    );
  }
}

Future<void> _markDone(
  BuildContext context,
  WidgetRef ref,
  Transaction tx,
) async {
  final l10n = context.l10n;
  final ok = await showConfirmSheet(
    context,
    title: l10n.txMarkDoneTitle,
    message: l10n.txMarkDoneBody(l10n.impactText(impactOf(tx))),
    confirmLabel: l10n.txMarkDone,
  );
  if (!ok || !context.mounted) return;
  try {
    final result = await ref.read(transactionActionsProvider).markDone(tx);
    if (!context.mounted) return;
    refreshTransactions(ref, tx.id);
    showSubmitResult(
      context,
      result,
      result is SentNow &&
              Transaction.fromJson(result.json!).approvals.isNotEmpty
          ? l10n.apprSent
          : l10n.txMarkedDone,
    );
  } catch (e) {
    if (context.mounted) AppSnackbar.error(context, e);
  }
}

Future<void> _reverse(
  BuildContext context,
  WidgetRef ref,
  Transaction tx,
) async {
  final l10n = context.l10n;
  final reason = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => const _ReverseSheet(),
  );
  if (reason == null || !context.mounted) return;
  try {
    final result = await ref
        .read(transactionActionsProvider)
        .reverse(tx, reason);
    if (!context.mounted) return;
    refreshTransactions(ref, tx.id);
    showSubmitResult(
      context,
      result,
      result is SentNow &&
              Transaction.fromJson(result.json!).approvals.isNotEmpty
          ? l10n.apprSent
          : l10n.txReversedDone,
    );
  } catch (e) {
    if (context.mounted) AppSnackbar.error(context, e);
  }
}

/// V33: Draft / Pending: both finance roles, after a confirmation. Done or reversed: VP Finance,
/// with a reason (the server reverses a Done one first, so the books are as before).
Future<void> _delete(
  BuildContext context,
  WidgetRef ref,
  Transaction tx,
) async {
  final l10n = context.l10n;
  final posted = tx.status == RecordStatus.done || tx.isReversed;
  String? reason;
  if (posted) {
    reason = await showReasonSheet(
      context,
      title: l10n.txDeleteDoneTitle,
      body: l10n.txDeleteDoneBody,
      label: l10n.txDeleteReason,
      confirm: l10n.txDelete,
      destructive: true,
    );
    if (reason == null) return;
  } else {
    final ok = await showConfirmSheet(
      context,
      title: l10n.txDeleteTitle,
      message: l10n.txDeleteBody,
      confirmLabel: l10n.txDelete,
      destructive: true,
    );
    if (!ok) return;
  }
  if (!context.mounted) return;
  try {
    final result = await ref
        .read(transactionActionsProvider)
        .delete(tx, reason: reason);
    if (!context.mounted) return;
    refreshTransactions(ref, tx.id);
    showSubmitResult(context, result, l10n.txDeleted);
    if (context.canPop()) context.pop();
  } catch (e) {
    if (context.mounted) AppSnackbar.error(context, e);
  }
}

/// Draft / Pending: Edit + Mark as Done. Done: Reverse. Reversed: nothing.
/// Both roles may do all three (the backend enforces it; see transactions.controller.ts).
class _ActionBar extends ConsumerWidget {
  const _ActionBar(this.tx);
  final Transaction tx;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Viewers change nothing; while a request waits for VP Finance, it can't be asked again.
    // V33: VP Finance keeps every action, even while a manager's request waits (acting directly
    // settles that request on the server).
    final isVp = ref.watch(isVpProvider);
    if (!ref.watch(canEditProvider) || (tx.approvals.isNotEmpty && !isVp)) {
      return const SizedBox.shrink();
    }
    final l10n = context.l10n;
    // V29: a change the server refused (or that clashed) is decided on the sync page.
    if (tx.syncState == OutboxState.refused ||
        tx.syncState == OutboxState.conflict) {
      return StickyActionBar(
        children: [
          AppButton(
            key: const Key('tx-review-sync'),
            label: l10n.syncBarOpen,
            onPressed: () => context.push(Routes.outbox),
          ),
        ],
      );
    }
    // Tight width or big font: labels only, so they never wrap.
    final icons = !context.isCompact && !context.largeText;
    final missing = tx.isEditable
        ? tx.missingForDoneFields
        : const <DoneField>[];
    void edit() => context.push(Routes.transactionEdit(tx.id));
    final actions = <Widget>[
      if (tx.isEditable) ...[
        AppButton.secondary(
          key: const Key('tx-edit'),
          label: l10n.txEditShort,
          icon: icons ? Icons.edit_outlined : null,
          onPressed: edit,
        ),
        AppButton(
          key: const Key('tx-mark-done'),
          label: l10n.txMarkDone,
          icon: icons ? Icons.check_circle_outline : null,
          // Same rules as the backend: disabled until every Done field is set.
          onPressed: missing.isEmpty ? () => _markDone(context, ref, tx) : null,
        ),
      ],
      // V33: VP Finance changes a Done record the accounting way (reverse + re-post).
      if (tx.status == RecordStatus.done && tx.syncState == null && isVp)
        AppButton.secondary(
          key: const Key('tx-correct'),
          label: l10n.txCorrect,
          icon: icons ? Icons.edit_note : null,
          onPressed: () => context.push(Routes.transactionEdit(tx.id)),
        ),
      // Only a record the server has posted can be reversed.
      if (tx.status == RecordStatus.done && tx.syncState == null)
        AppButton.destructive(
          key: const Key('tx-reverse'),
          label: l10n.txReverse,
          icon: icons ? Icons.undo : null,
          onPressed: () => _reverse(context, ref, tx),
        ),
    ];
    // V33: delete. Draft / Pending: both finance roles; Done or reversed: VP Finance only.
    final posted = tx.status == RecordStatus.done || tx.isReversed;
    if (tx.syncState == null && (!posted || isVp)) {
      actions.add(
        AppButton.text(
          key: const Key('tx-delete'),
          label: l10n.txDelete,
          icon: icons ? Icons.delete_outline : null,
          onPressed: () => _delete(context, ref, tx),
        ),
      );
    }
    if (actions.isEmpty) return const SizedBox.shrink();
    return StickyActionBar(
      header: missing.isEmpty
          ? null
          : _DoneHint(text: l10n.doneHint(tx, missing), onComplete: edit),
      children: actions,
    );
  }
}

/// Why Mark as Done is disabled, with a shortcut to the edit form.
/// Text and button sit side by side, or stack when the space is tight.
class _DoneHint extends StatelessWidget {
  const _DoneHint({required this.text, required this.onComplete});
  final String text;
  final VoidCallback onComplete;

  @override
  Widget build(BuildContext context) {
    final message = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          Icons.info_outline,
          size: Sizes.iconSm,
          color: context.colors.textSecondary,
        ),
        const SizedBox(width: Space.xs),
        Expanded(child: Text(text, style: context.text.bodySmall)),
      ],
    );
    final button = AppButton.text(
      key: const Key('tx-complete'),
      label: context.l10n.txComplete,
      onPressed: onComplete,
    );
    return LayoutBuilder(
      key: const Key('tx-done-hint'),
      builder: (context, box) =>
          shouldStack(context, box.maxWidth, minWidth: 340)
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [message, button],
            )
          : Row(
              children: [
                Expanded(child: message),
                button,
              ],
            ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body(this.tx);
  final Transaction tx;

  @override
  Widget build(BuildContext context) {
    final reversal = tx.reversal;
    const gap = SizedBox(height: Space.md);
    return ListView(
      padding: EdgeInsets.all(context.gutter),
      children: [
        _HeroHeader(tx),
        if (tx.syncState != null) ...[gap, _SyncBanner(tx.syncState!)],
        if (reversal != null) ...[gap, _ReversalBanner(reversal)],
        if (tx.approvals.isNotEmpty) ...[
          gap,
          WaitingApprovalBanner(tx.approvals),
        ],
        gap,
        _FlowCard(tx),
        gap,
        _DetailsCard(tx),
        gap,
        // Receipts: removable on Draft / Pending; on Done (and reversed) records add-only.
        // V29: on a record only on this phone, receipts wait on the phone and are sent after it.
        AttachmentsSection(
          parent: TransactionParent(tx.id),
          addOnlyNote: !tx.isEditable,
        ),
        gap,
        _HistoryCard(tx),
        if (tx.journalEntries.isNotEmpty) ...[gap, _AccountingSection(tx)],
        gap,
      ],
    );
  }
}

/// V29: the record (or a change to it) is only on this phone so far.
class _SyncBanner extends StatelessWidget {
  const _SyncBanner(this.state);
  final OutboxState state;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final (icon, color, title, body) = switch (state) {
      OutboxState.pending => (
        Icons.cloud_upload_outlined,
        c.info,
        l10n.syncWaiting,
        l10n.syncTxWaitingBody,
      ),
      OutboxState.refused => (
        Icons.error_outline,
        c.error,
        l10n.syncRefused,
        l10n.syncTxReviewBody,
      ),
      OutboxState.conflict => (
        Icons.sync_problem_outlined,
        c.warning,
        l10n.syncConflict,
        l10n.syncTxReviewBody,
      ),
    };
    return NoticeBanner(
      key: const Key('tx-sync-banner'),
      icon: icon,
      title: title,
      color: color,
      lines: [Text(body, style: context.text.bodyMedium)],
    );
  }
}

class _HeroHeader extends StatelessWidget {
  const _HeroHeader(this.tx);
  final Transaction tx;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    // Only Done has a financial effect: Draft, Pending and reversed stay neutral (spec §4.4).
    final accent = tx.typeColorIfPosted(c);
    final group = tx.account.groupName;
    return Container(
      key: const Key('tx-hero'),
      padding: const EdgeInsets.all(Space.lg),
      decoration: BoxDecoration(
        color: tx.isPosted ? c.tintOf(accent) : c.surfaceContainer,
        borderRadius: BorderRadius.circular(Radii.lg),
        border: Border.all(color: accent.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Type badge + label, status on the right (wraps under when tight).
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: Space.sm,
            runSpacing: Space.xs,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconBadge(tx.typeIcon, color: accent, size: 36),
                  const SizedBox(width: Space.sm),
                  Text(
                    l10n.typeLabel(tx),
                    style: context.text.titleSmall?.copyWith(color: accent),
                  ),
                ],
              ),
              StatusChip(tx.status),
            ],
          ),
          const SizedBox(height: Space.md),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: TxAmount(
              tx,
              key: const Key('tx-hero-amount'),
              style: context.amounts.hero,
            ),
          ),
          const SizedBox(height: Space.sm),
          Text(tx.account.shortName, style: context.text.titleMedium),
          if (group != null)
            Text(
              group,
              style: context.text.bodyMedium?.copyWith(color: c.textSecondary),
            ),
          const SizedBox(height: Space.sm),
          TonalChip(
            label: formatDay(tx.date),
            icon: Icons.event_outlined,
            color: c.textSecondary,
          ),
        ],
      ),
    );
  }
}

class _ReversalBanner extends StatelessWidget {
  const _ReversalBanner(this.r);
  final Reversal r;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final secondary = context.text.bodyMedium?.copyWith(color: c.textSecondary);
    return NoticeBanner(
      key: const Key('tx-reversed-banner'),
      icon: Icons.undo,
      color: c.error,
      title: r.by != null && r.at != null
          ? l10n.txReversedBy(r.by!.fullName, formatDateTime(r.at!))
          : l10n.txReversedNoActor,
      lines: [
        const SizedBox(height: Space.xs),
        Text(
          r.reason ?? l10n.txReasonMissing,
          key: const Key('tx-reversal-reason'),
          style: context.text.bodyLarge,
        ),
        const SizedBox(height: Space.xxs),
        Text(l10n.txReversedHint, style: secondary),
      ],
    );
  }
}

class _FlowCard extends StatelessWidget {
  const _FlowCard(this.tx);
  final Transaction tx;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final flow = moneyFlowOf(tx);
    final small = context.text.bodySmall?.copyWith(color: c.textSecondary);
    FlowEnd end(FlowParty p) => FlowEnd(
      label: l10n.flowPartyLabel(p),
      isPerson: !p.isLocation,
      icon: p.isLocation
          ? (p.location == PaymentSource.pettyCash
                ? Icons.payments_outlined
                : Icons.account_balance_outlined)
          : (p.name == null ? Icons.person_outline : null),
    );
    return SectionCard(
      key: const Key('tx-flow'),
      title: l10n.txFlowTitle,
      icon: Icons.swap_horiz,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (flow == null)
            Text(l10n.txMoneyImpactNone)
          else ...[
            FlowDiagram(
              from: end(flow.from),
              to: end(flow.to),
              note: l10n.flowNote(flow),
              noteIcon: switch (flow.kind) {
                FlowKind.expensePaidPersonally => Icons.handshake_outlined,
                FlowKind.incomeHeldByMember => Icons.back_hand_outlined,
                FlowKind.refundFromLocation ||
                FlowKind.refundFromHeld => Icons.replay,
                _ => Icons.info_outline,
              },
              semanticLabel: l10n.flowSemantics(flow, Money.format(tx.amount)),
            ),
            const SizedBox(height: Space.sm),
            Text(
              tx.isEditable
                  ? l10n.txIfDone(l10n.impactText(impactOf(tx)))
                  : l10n.txBalanceEffect(l10n.impactText(impactOf(tx))),
              key: const Key('tx-impact'),
              style: small,
            ),
          ],
        ],
      ),
    );
  }
}

class _DetailsCard extends StatelessWidget {
  const _DetailsCard(this.tx);
  final Transaction tx;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final refund = tx.isRefund;
    final inFlow = moneyFlowOf(tx) != null;
    final note = tx.description?.trim();
    final group = tx.account.groupName;
    return SectionCard(
      key: const Key('tx-details'),
      title: l10n.txDetails,
      icon: Icons.notes,
      child: Column(
        children: [
          InfoRow(
            label: l10n.txAccount,
            value: Text(
              group == null
                  ? tx.account.shortName
                  : '${tx.account.shortName} · $group',
            ),
          ),
          InfoRow(label: l10n.txDate, value: Text(formatDay(tx.date))),
          // Without a source there is no flow card picture: show the people here instead.
          if (!inFlow && tx.counterparty != null)
            InfoRow(
              label: l10n.counterpartyLabel(tx.type, refund: refund),
              value: PersonLabel(tx.counterparty!.fullName),
            ),
          if (!inFlow && tx.member != null)
            InfoRow(
              label: l10n.memberLabel(tx.type, refund: refund),
              value: PersonLabel(tx.member!.fullName),
            ),
          InfoRow(
            label: l10n.txResponsible,
            value: PersonLabel(tx.responsibleUser.fullName),
          ),
          if (note != null && note.isNotEmpty)
            InfoRow(
              label: l10n.txNote,
              value: Text(note, key: const Key('tx-note')),
            ),
        ],
      ),
    );
  }
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard(this.tx);
  final Transaction tx;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    (IconData, Color?) visual(AuditItem a) => switch (a.action) {
      'transaction.created' => (Icons.add_circle_outline, c.info),
      'transaction.reversed' => (Icons.undo, c.error),
      'transaction.status_changed' =>
        a.toStatus == RecordStatus.done
            ? (Icons.check_circle_outline, c.success)
            : (Icons.swap_horiz, c.warning),
      'transaction.updated' => (Icons.edit_outlined, null),
      _ => (Icons.history, null),
    };
    return SectionCard(
      key: const Key('tx-history'),
      title: l10n.txHistory,
      icon: Icons.history,
      child: Timeline([
        for (final a in tx.auditHistory)
          TimelineItem(
            icon: visual(a).$1,
            color: visual(a).$2,
            title: l10n.auditEvent(a),
            subtitle: l10n.auditMeta(
              a.actor?.fullName ?? '—',
              formatDateTime(a.at),
            ),
          ),
      ]),
    );
  }
}

class _AccountingSection extends StatelessWidget {
  const _AccountingSection(this.tx);
  final Transaction tx;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final small = context.text.bodySmall;
    final num = small?.copyWith(fontFeatures: AppTypography.tabular);
    final secondary = small?.copyWith(color: c.textSecondary);
    // Account on its own row, then the labeled amount right-aligned below:
    // readable at any width and text size.
    return ExpandableSection(
      key: const Key('tx-accounting'),
      title: l10n.txAccounting,
      subtitle: l10n.txAccountingHint,
      icon: Icons.account_tree_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final e in tx.journalEntries) ...[
            Text(
              e.isReversal
                  ? '${l10n.txReversalEntry} · ${e.reversalReason ?? ''}'
                  : displayAccountName(e.description),
              style: context.text.titleSmall,
            ),
            for (final l in e.lines)
              Padding(
                padding: const EdgeInsets.only(top: Space.xs),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      [displayAccountName(l.account), ?l.person].join(' · '),
                      style: small,
                    ),
                    Text(
                      l.debit > Money.zero
                          ? '${l10n.txDebit} ${Money.format(l.debit, withCurrency: false)}'
                          : '${l10n.txCredit} ${Money.format(l.credit, withCurrency: false)}',
                      textAlign: TextAlign.end,
                      style: num?.copyWith(color: secondary?.color),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: Space.md),
          ],
        ],
      ),
    );
  }
}

/// Asks for the required reason, then confirms. Returns the reason, or null if cancelled.
class _ReverseSheet extends StatefulWidget {
  const _ReverseSheet();
  @override
  State<_ReverseSheet> createState() => _ReverseSheetState();
}

class _ReverseSheetState extends State<_ReverseSheet> {
  final _reason = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    // Scrolls when it doesn't fit above the keyboard (large text, landscape).
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        Space.lg,
        0,
        Space.lg,
        Space.lg + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetTitle(l10n.txReverseTitle),
            const SizedBox(height: Space.sm),
            Text(l10n.txReverseBody, style: context.text.bodyLarge),
            const SizedBox(height: Space.md),
            TextFormField(
              key: const Key('tx-reverse-reason'),
              controller: _reason,
              autofocus: true,
              maxLength: 500,
              decoration: InputDecoration(labelText: l10n.txReverseReason),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? l10n.txReverseReasonRequired
                  : null,
            ),
            const SizedBox(height: Space.md),
            AppButton.destructive(
              key: const Key('tx-reverse-confirm'),
              label: l10n.txReverse,
              expand: true,
              onPressed: () {
                if (_formKey.currentState!.validate()) {
                  Navigator.pop(context, _reason.text.trim());
                }
              },
            ),
            AppButton.text(
              label: l10n.cancel,
              expand: true,
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }
}
