import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/widgets/error_text.dart';
import '../../../core/api/app_exception.dart';
import '../../../core/offline/outbox_controller.dart' show SubmitResult;
import '../../../core/offline/sync_ui.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/refresh/refresh_all.dart';
import '../../../core/theme/theme_context.dart';
import '../../../core/theme/tokens/dimens.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_segmented.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/money_text.dart';
import '../../../core/widgets/one_line_label.dart';
import '../../../core/widgets/sections.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/surfaces.dart';
import '../../auth/presentation/session_controller.dart';
import '../../treasury/presentation/reason_sheet.dart';
import '../data/approvals_api.dart';

/// V17: Finance Manager changes that wait for VP Finance. VP Finance approves or rejects (with a
/// note); a Finance Manager sees their own requests and can cancel a waiting one.
class ApprovalsScreen extends ConsumerStatefulWidget {
  const ApprovalsScreen({super.key});

  @override
  ConsumerState<ApprovalsScreen> createState() => _ApprovalsScreenState();
}

class _ApprovalsScreenState extends ConsumerState<ApprovalsScreen> {
  bool _waiting = true;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final async = ref.watch(approvalsProvider(_waiting));
    return Scaffold(
      appBar: AppBar(title: AppBarTitle(l10n.apprTitle)),
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(approvalsProvider);
            await ref.read(approvalsProvider(_waiting).future);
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
              AppSegmented<bool>(
                key: const Key('appr-tabs'),
                segments: [
                  AppSegment(true, l10n.apprWaiting),
                  AppSegment(false, l10n.apprDecided),
                ],
                selected: _waiting,
                onChanged: (v) => setState(() => _waiting = v),
              ),
              const SizedBox(height: Space.md),
              ...async.when(
                // Inside a scrolling list: states get a fixed area (no list inside a list).
                loading: () => [
                  const SizedBox(height: 260, child: SkeletonList(count: 3)),
                ],
                error: (e, _) => [
                  SizedBox(
                    height: 320,
                    child: ErrorState(
                      error: e,
                      onRetry: () => ref.invalidate(approvalsProvider),
                    ),
                  ),
                ],
                data: (items) => items.isEmpty
                    ? [
                        SizedBox(
                          height: 320,
                          child: EmptyState(
                            icon: Icons.verified_outlined,
                            title: _waiting
                                ? l10n.apprNoneWaiting
                                : l10n.apprNoneDecided,
                          ),
                        ),
                      ]
                    : [
                        for (final a in items) ...[
                          ApprovalCard(a),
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

class ApprovalCard extends ConsumerWidget {
  const ApprovalCard(this.a, {super.key});
  final Approval a;

  Future<void> _run(
    BuildContext context,
    WidgetRef ref,
    Future<SubmitResult> Function() call,
    String done,
  ) async {
    try {
      final result = await call();
      refreshAll(ref);
      if (context.mounted) showSubmitResult(context, result, done);
    } on AppException catch (e) {
      refreshAll(ref);
      if (!context.mounted) return;
      // V33: the server applies the request as the manager would, money checks included; when it
      // can't (e.g. no money in that bank yet) the request stays waiting: say why, clearly.
      if (e.kind == AppErrorKind.validation ||
          e.kind == AppErrorKind.conflict) {
        final l10n = context.l10n;
        await showConfirmSheet(
          context,
          title: l10n.apprNotAppliedTitle,
          message: l10n.apprNotAppliedBody(appExceptionMessage(l10n, e)),
          confirmLabel: l10n.apprOk,
        );
      } else {
        AppSnackbar.error(context, e);
      }
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, e);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final c = context.colors;
    final isVp = ref.watch(isVpProvider);
    final me = ref.watch(currentUserProvider)?.id;
    final api = ref.read(approvalActionsProvider);
    // V29: decided on this phone, not yet sent: no buttons, the decision is shown as waiting.
    final waiting = a.status == ApprovalStatus.pending && a.syncState == null;
    final when = DateFormat('d MMM yyyy, HH:mm').format(a.createdAt);
    final status = switch (a.status) {
      ApprovalStatus.pending => l10n.apprStatusWaiting,
      ApprovalStatus.approved => l10n.apprStatusApproved,
      ApprovalStatus.rejected => l10n.apprStatusRejected,
      ApprovalStatus.cancelled => l10n.apprStatusCancelled,
    };
    final color = switch (a.status) {
      ApprovalStatus.pending => c.warning,
      ApprovalStatus.approved => c.success,
      ApprovalStatus.rejected => c.error,
      ApprovalStatus.cancelled => c.textSecondary,
    };
    return AppCard(
      key: Key('approval-${a.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: Space.xs,
            runSpacing: Space.xxs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              TonalChip(label: status, color: color, compact: true),
              if (a.syncState != null) SyncChip(a.syncState!),
              if (a.amount != null)
                MoneyText(a.amount!, style: context.text.titleMedium),
            ],
          ),
          const SizedBox(height: Space.xs),
          Text(a.summary, style: context.text.bodyLarge),
          Text(
            l10n.apprAskedBy(a.requestedBy, when),
            style: context.text.bodySmall?.copyWith(color: c.textSecondary),
          ),
          if (a.note != null && a.note!.isNotEmpty)
            Text(
              l10n.apprNote(a.note!),
              key: Key('approval-note-${a.id}'),
              style: context.text.bodySmall,
            ),
          if (waiting && isVp) ...[
            const SizedBox(height: Space.sm),
            AppButton(
              key: Key('approve-${a.id}'),
              label: l10n.apprApprove,
              icon: context.largeText ? null : Icons.check,
              expand: true,
              onPressed: () => unawaited(
                _run(context, ref, () => api.approve(a), l10n.apprDoneApproved),
              ),
            ),
            const SizedBox(height: Space.xs),
            AppButton.secondary(
              key: Key('reject-${a.id}'),
              label: l10n.apprReject,
              expand: true,
              onPressed: () async {
                final note = await showReasonSheet(
                  context,
                  title: l10n.apprRejectTitle,
                  body: l10n.apprRejectBody,
                  label: l10n.apprRejectNote,
                  confirm: l10n.apprReject,
                );
                if (note == null || !context.mounted) return;
                await _run(
                  context,
                  ref,
                  () => api.reject(a, note),
                  l10n.apprDoneRejected,
                );
              },
            ),
          ],
          if (waiting && !isVp && a.requestedById == me) ...[
            const SizedBox(height: Space.sm),
            AppButton.text(
              key: Key('cancel-${a.id}'),
              label: l10n.apprCancel,
              expand: true,
              onPressed: () => unawaited(
                _run(context, ref, () => api.cancel(a), l10n.apprDoneCancelled),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// "Waiting for VP Finance: …" on a record that has requests waiting.
class WaitingApprovalBanner extends StatelessWidget {
  const WaitingApprovalBanner(this.items, {super.key});
  final List<Approval> items;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return NoticeBanner(
      key: const Key('waiting-approval'),
      icon: Icons.hourglass_top,
      title: l10n.apprWaitingBanner,
      color: context.colors.warning,
      lines: [for (final a in items) Text(a.summary)],
    );
  }
}
