import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/money/money.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/theme_context.dart';
import '../../../core/theme/tokens/dimens.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/money_input.dart';
import '../../../core/widgets/money_text.dart';
import '../../../core/widgets/one_line_label.dart';
import '../../../core/widgets/paginated_list_view.dart';
import '../../../core/widgets/sections.dart';
import '../../../core/widgets/states.dart';
import '../../auth/presentation/session_controller.dart';
import '../../transactions/domain/dates.dart';
import '../../transactions/presentation/transaction_providers.dart';
import '../../transactions/presentation/tx_labels.dart';
import '../data/treasury_api.dart';
import '../domain/treasury.dart';
import 'reason_sheet.dart';
import 'treasury_labels.dart';
import 'treasury_providers.dart';
import 'treasury_widgets.dart';

// ───────────────────────── List ─────────────────────────

/// All balance checks, newest first, with status, reviewer and resolution (spec §6.3).
class ReconciliationsScreen extends StatelessWidget {
  const ReconciliationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: AppBarTitle(l10n.recListTitle)),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('rec-new'),
        onPressed: () => context.push(Routes.reconciliationNew),
        icon: context.largeText ? null : const Icon(Icons.add),
        label: OneLineLabel(l10n.recNew),
      ),
      body: SafeArea(
        bottom: false,
        child: PaginatedListView<Reconciliation>(
          provider: reconciliationListProvider,
          padding: EdgeInsets.only(
            bottom: 88 + MediaQuery.paddingOf(context).bottom,
          ),
          empty: EmptyState(
            icon: Icons.fact_check_outlined,
            title: l10n.recEmptyTitle,
            message: l10n.recEmptyBody,
          ),
          itemBuilder: (context, r) => _RecRow(r),
        ),
      ),
    );
  }
}

class _RecRow extends StatelessWidget {
  const _RecRow(this.r);
  final Reconciliation r;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final secondary = context.text.bodySmall?.copyWith(color: c.textSecondary);
    return InkWell(
      key: Key('rec-${r.id}'),
      onTap: () => context.push(Routes.reconciliation(r.id)),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: context.gutter,
          vertical: Space.sm,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: Space.sm,
              runSpacing: Space.xxs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  l10n.locationName(r.location),
                  style: context.text.titleSmall,
                ),
                ReconciliationChip(r.status),
              ],
            ),
            const SizedBox(height: Space.xxs),
            Text(formatDay(r.date), style: secondary),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Row(
                children: [
                  Text(
                    '${l10n.recDifference} ',
                    style: context.text.bodyMedium,
                  ),
                  MoneyText(
                    r.difference,
                    signed: true,
                    style: context.text.bodyMedium,
                  ),
                ],
              ),
            ),
            if (r.reviewer != null)
              Text(l10n.recReviewedBy(r.reviewer!), style: secondary),
            if (r.resolution != null)
              Text(r.resolution!, style: context.text.bodyMedium),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────── New check ─────────────────────────

/// Compare the book with a statement or a cash count. The difference updates while typing;
/// nothing is written off: a difference stays under investigation until VP Finance decides.
class ReconciliationFormScreen extends ConsumerStatefulWidget {
  const ReconciliationFormScreen({super.key, this.location});
  final Location? location;

  @override
  ConsumerState<ReconciliationFormScreen> createState() =>
      _ReconciliationFormState();
}

class _ReconciliationFormState extends ConsumerState<ReconciliationFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _counted = TextEditingController();
  final _explanation = TextEditingController();
  late Location? _location = widget.location;
  late final DateTime _date = dayOf(ref.read(clockProvider)());
  Decimal? _countedValue;
  bool _submitted = false;
  bool _sending = false;
  Object? _error;

  @override
  void dispose() {
    _counted.dispose();
    _explanation.dispose();
    super.dispose();
  }

  Future<void> _save(Decimal expected) async {
    // [expected] is shown for reference; the backend recomputes it as of the count date.
    setState(() {
      _submitted = true;
      _error = null;
    });
    if (!_formKey.currentState!.validate() || _location == null) return;
    setState(() => _sending = true);
    try {
      final r = await ref
          .read(treasuryApiProvider)
          .createReconciliation(
            location: _location!,
            countedBalance: Money.toApi(_countedValue!),
            date: toApiDate(_date),
            explanation: _explanation.text,
          );
      if (!mounted) return;
      refreshTreasury(ref);
      AppSnackbar.success(context, context.l10n.recSaved);
      context.pushReplacement(Routes.reconciliation(r.id));
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = e;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    const gap = SizedBox(height: Space.md);
    final location = _location;
    final expected = location == null
        ? null
        : ref.watch(treasuryBalancesProvider).value?.locations[location];
    final diff = expected == null
        ? null
        : reconciliationDifference(expected, _countedValue);
    return Scaffold(
      appBar: AppBar(title: AppBarTitle(l10n.recNew)),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: EdgeInsets.all(context.gutter),
            children: [
              if (_error != null) ...[SubmitErrorBanner(_error!), gap],
              Text(
                l10n.recIntro,
                style: context.text.bodyMedium?.copyWith(
                  color: c.textSecondary,
                ),
              ),
              gap,
              PickerField(
                key: const Key('rec-location'),
                label: l10n.recLocation,
                value: location == null ? null : l10n.locationName(location),
                icon: location?.icon ?? Icons.account_balance_wallet_outlined,
                error: _submitted && location == null
                    ? l10n.opLocationRequired
                    : null,
                onTap: () async {
                  final l = await pickLocation(
                    context,
                    title: l10n.recLocation,
                  );
                  if (l != null) setState(() => _location = l);
                },
              ),
              gap,
              if (location != null) ...[
                InfoRow(
                  key: const Key('rec-expected'),
                  label: l10n.recExpected,
                  value: expected == null
                      ? const SkeletonBox(width: 100)
                      : MoneyText(expected, style: context.text.titleMedium),
                ),
                gap,
              ],
              MoneyInput(
                key: const Key('rec-counted'),
                controller: _counted,
                allowZero: true,
                label: location?.isBank == false
                    ? l10n.recCountedCash
                    : l10n.recCountedStatement,
                onChanged: (v) => setState(() => _countedValue = v),
              ),
              gap,
              if (diff != null) ...[
                _DifferenceCard(location: location!, difference: diff),
                gap,
              ],
              AppTextField(
                key: const Key('rec-explanation'),
                label: l10n.recExplanation,
                controller: _explanation,
                textInputAction: TextInputAction.done,
              ),
              gap,
              PickerField(
                key: const Key('rec-evidence'),
                label: l10n.recEvidence,
                value: l10n.txProofComingSoon,
                icon: Icons.attach_file,
                onTap: null,
              ),
              const SizedBox(height: Space.lg),
              AppButton(
                key: const Key('rec-save'),
                label: l10n.recSave,
                expand: true,
                loading: _sending,
                onPressed: _sending
                    ? null
                    : () => expected == null
                          ? setState(() => _submitted = true)
                          : _save(expected),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The live difference, and what happens next, in plain words.
class _DifferenceCard extends StatelessWidget {
  const _DifferenceCard({required this.location, required this.difference});
  final Location location;
  final Decimal difference;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final abs = Money.format(difference.abs());
    final (color, title, body) = difference == Decimal.zero
        ? (c.success, l10n.recMatch, l10n.recMatchBody)
        : difference < Decimal.zero
        ? (
            c.error,
            l10n.recShortage(abs),
            location.isBank
                ? l10n.recShortageBankBody
                : l10n.recShortageCashBody(abs),
          )
        : (c.warning, l10n.recSurplus(abs), l10n.recSurplusBody);
    return NoticeBanner(
      key: const Key('rec-difference'),
      icon: difference == Decimal.zero
          ? Icons.check_circle_outline
          : Icons.report_outlined,
      color: color,
      title: title,
      lines: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: MoneyText(
            difference,
            key: const Key('rec-difference-amount'),
            signed: true,
            style: context.text.titleLarge,
          ),
        ),
        Text(
          body,
          key: const Key('rec-difference-body'),
          style: context.text.bodyMedium,
        ),
      ],
    );
  }
}

// ───────────────────────── Detail ─────────────────────────

class ReconciliationDetailScreen extends ConsumerWidget {
  const ReconciliationDetailScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final async = ref.watch(reconciliationProvider(id));
    final r = async.value;
    final isVp = ref.watch(isVpProvider);
    return Scaffold(
      appBar: AppBar(title: AppBarTitle(l10n.recTitle)),
      bottomNavigationBar: r == null || !r.isOpen || !isVp
          ? null
          : _DecisionBar(r),
      body: SafeArea(
        bottom: false,
        child: async.when(
          loading: () => const SkeletonList(count: 6),
          error: (e, _) => ErrorState(
            error: e,
            onRetry: () => ref.invalidate(reconciliationProvider(id)),
          ),
          data: (r) => RefreshIndicator(
            onRefresh: () => ref.refresh(reconciliationProvider(id).future),
            child: _RecBody(r, isVp: isVp),
          ),
        ),
      ),
    );
  }
}

class _RecBody extends StatelessWidget {
  const _RecBody(this.r, {required this.isVp});
  final Reconciliation r;
  final bool isVp;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    const gap = SizedBox(height: Space.md);
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.all(context.gutter),
      children: [
        Container(
          key: const Key('rec-hero'),
          padding: const EdgeInsets.all(Space.lg),
          decoration: BoxDecoration(
            color: r.isShortage ? c.tintOf(c.error) : c.surfaceContainer,
            borderRadius: BorderRadius.circular(Radii.lg),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: Space.sm,
                runSpacing: Space.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    l10n.locationName(r.location),
                    style: context.text.labelLarge,
                  ),
                  ReconciliationChip(r.status),
                ],
              ),
              const SizedBox(height: Space.sm),
              Text(l10n.recDifference, style: context.text.bodyMedium),
              HeroAmount(r.difference, signed: true),
              Text(
                formatDay(r.date),
                style: context.text.bodyMedium?.copyWith(
                  color: c.textSecondary,
                ),
              ),
            ],
          ),
        ),
        gap,
        SectionCard(
          title: l10n.txDetails,
          icon: Icons.info_outline,
          child: Column(
            children: [
              InfoRow(label: l10n.recExpected, value: MoneyText(r.expected)),
              InfoRow(label: l10n.recCounted, value: MoneyText(r.counted)),
              InfoRow(
                label: l10n.recDifference,
                value: MoneyText(r.difference, signed: true),
              ),
              if (r.explanation != null)
                InfoRow(
                  label: l10n.recExplanation,
                  value: Text(r.explanation!),
                ),
              if (r.createdBy != null)
                InfoRow(label: l10n.mvRecordedBy, value: Text(r.createdBy!)),
              if (r.reviewer != null)
                InfoRow(label: l10n.recReviewer, value: Text(r.reviewer!)),
              if (r.resolution != null)
                InfoRow(label: l10n.recResolution, value: Text(r.resolution!)),
              if (r.resolvedAt != null)
                InfoRow(
                  label: l10n.recResolvedAt,
                  value: Text(formatDateTime(r.resolvedAt!)),
                ),
            ],
          ),
        ),
        if (r.isOpen && !isVp) ...[
          gap,
          NoticeBanner(
            key: const Key('rec-fm-note'),
            icon: Icons.lock_outline,
            color: c.info,
            title: l10n.recFmNoteTitle,
            lines: [Text(l10n.recFmNoteBody, style: context.text.bodyMedium)],
          ),
        ],
        gap,
      ],
    );
  }
}

/// VP Finance decides: confirm the shortage as a loss, or close it with no loss.
class _DecisionBar extends ConsumerWidget {
  const _DecisionBar(this.r);
  final Reconciliation r;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    Future<void> decide({required bool shortage}) async {
      final abs = Money.format(r.difference.abs());
      final resolution = await showReasonSheet(
        context,
        title: shortage ? l10n.recConfirmTitle : l10n.recResolveTitle,
        body: shortage
            ? l10n.recConfirmBody(abs, l10n.locationName(r.location))
            : l10n.recResolveBody,
        label: l10n.recResolution,
        confirm: shortage ? l10n.recConfirmAction : l10n.recResolveAction,
        destructive: shortage,
      );
      if (resolution == null || !context.mounted) return;
      final api = ref.read(treasuryApiProvider);
      try {
        shortage
            ? await api.confirmShortage(r.id, resolution)
            : await api.resolve(r.id, resolution);
        if (!context.mounted) return;
        refreshTreasury(ref);
        AppSnackbar.success(context, l10n.recDecided);
      } catch (e) {
        if (context.mounted) AppSnackbar.error(context, e);
      }
    }

    return StickyActionBar(
      children: [
        AppButton.secondary(
          key: const Key('rec-resolve'),
          label: l10n.recResolveAction,
          onPressed: () => decide(shortage: false),
        ),
        if (r.isShortage)
          AppButton.destructive(
            key: const Key('rec-confirm-shortage'),
            label: l10n.recConfirmAction,
            onPressed: () => decide(shortage: true),
          ),
      ],
    );
  }
}
