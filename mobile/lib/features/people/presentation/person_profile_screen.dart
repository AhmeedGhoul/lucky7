import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../auth/presentation/session_controller.dart';

import 'package:intl/intl.dart';

import '../../../core/config/features.dart';
import '../../../core/l10n/l10n.dart';
import '../../treasury/presentation/treasury_labels.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/theme_context.dart';
import '../../../core/theme/tokens/dimens.dart';
import '../../../core/widgets/app_icons.dart';
import '../../../core/widgets/surfaces.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_segmented.dart';
import '../../../core/widgets/initials_avatar.dart';
import '../../../core/widgets/money_text.dart';
import '../../../core/widgets/one_line_label.dart';
import '../../../core/widgets/sections.dart';
import '../../../core/widgets/states.dart';
import '../../transactions/domain/done_rules.dart';
import '../../treasury/domain/operation.dart';
import '../../treasury/presentation/treasury_providers.dart';
import '../../operations/presentation/operations_providers.dart';
import '../../operations/presentation/operations_screen.dart'
    show ParticipantRow;
import '../domain/person.dart';
import 'people_providers.dart';
import 'people_screen.dart' show personTypeLabel;
import 'person_form_sheet.dart';

/// What a person-profile quick action hands to the form it opens (go_router `extra`).
class PersonPrefill {
  const PersonPrefill(this.person, {this.limit});
  final Person person;

  /// What the person holds / has open, for handover and advance settlement.
  final Decimal? limit;
}

enum HistoryFilter { all, settled, unsettled }

/// Spec §5.1: profile and financial statement. Every balance is read-only and comes
/// from the backend (journal lines); owed to and owed by the LC are never netted.
class PersonProfileScreen extends ConsumerStatefulWidget {
  const PersonProfileScreen({super.key, required this.id});
  final String id;

  @override
  ConsumerState<PersonProfileScreen> createState() =>
      _PersonProfileScreenState();
}

class _PersonProfileScreenState extends ConsumerState<PersonProfileScreen> {
  HistoryFilter _filter = HistoryFilter.all;

  Future<void> _refresh() async {
    refreshPeople(ref);
    await Future.wait([
      ref.read(personProvider(widget.id).future),
      ref.read(personStatementProvider(widget.id).future),
    ]);
  }

  /// Opens a form; when it comes back, every number may have changed.
  Future<void> _open(String route, Object extra) async {
    await context.push(route, extra: extra);
    if (!mounted) return;
    refreshPeople(ref);
    refreshTreasury(ref);
  }

  Future<void> _edit(Person p) async {
    final saved = await showPersonForm(context, existing: p);
    if (saved != null && mounted) refreshPeople(ref);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final person = ref.watch(personProvider(widget.id));
    final statement = ref.watch(personStatementProvider(widget.id));
    final p = person.value;

    final Widget body;
    if (person.hasError || statement.hasError) {
      body = ErrorState(
        error: (person.error ?? statement.error)!,
        onRetry: _refresh,
      );
    } else if (p == null || !statement.hasValue) {
      body = const SkeletonList(count: 6);
    } else {
      body = RefreshIndicator(
        onRefresh: _refresh,
        child: _Body(
          person: p,
          statement: statement.requireValue,
          filter: _filter,
          onFilter: (f) => setState(() => _filter = f),
          onOpen: _open,
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: AppBarTitle(p?.fullName ?? l10n.personTitle),
        actions: [
          if (p != null && ref.watch(canEditProvider))
            IconButton(
              key: const Key('person-edit'),
              tooltip: l10n.personEdit,
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => _edit(p),
            ),
        ],
      ),
      body: SafeArea(child: body),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({
    required this.person,
    required this.statement,
    required this.filter,
    required this.onFilter,
    required this.onOpen,
  });
  final Person person;
  final PersonStatement statement;
  final HistoryFilter filter;
  final ValueChanged<HistoryFilter> onFilter;
  final Future<void> Function(String route, Object extra) onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final features = ref.watch(featuresProvider);
    final s = statement;
    const gap = SizedBox(height: Space.md);
    final zero = Decimal.zero;

    final owedTo = [
      if (s.memberHeldFunds != zero)
        _BalanceCard(
          key: const Key('balance-held'),
          label: l10n.stmtHeld,
          amount: s.memberHeldFunds,
          icon: Icons.account_balance_wallet_outlined,
        ),
      if (s.advancesOutstanding != zero)
        _BalanceCard(
          key: const Key('balance-advance'),
          label: l10n.stmtAdvance,
          amount: s.advancesOutstanding,
          icon: Icons.schedule,
        ),
    ];
    final owedBy = [
      if (s.owedForPersonalExpenses != zero)
        _BalanceCard(
          key: const Key('balance-lc-owes'),
          label: l10n.stmtLcOwes,
          amount: s.owedForPersonalExpenses,
          icon: Icons.call_received,
        ),
      if (s.loanOwedByLc != zero)
        _BalanceCard(
          key: const Key('balance-loan'),
          label: l10n.stmtLoan,
          amount: s.loanOwedByLc,
          icon: Icons.handshake_outlined,
        ),
    ];

    final actions = [
      if (!ref.watch(canEditProvider))
        ...<Widget>[]
      else ...[
        if (s.memberHeldFunds != zero)
          AppButton.secondary(
            key: const Key('action-handover'),
            label: l10n.opHandover,
            icon: Icons.move_to_inbox_outlined,
            onPressed: () => onOpen(
              Routes.treasuryOperation(OperationKind.handover.name),
              PersonPrefill(person, limit: s.memberHeldFunds),
            ),
          ),
        if (s.owedForPersonalExpenses != zero)
          AppButton.secondary(
            key: const Key('action-reimburse'),
            label: l10n.opReimburse,
            icon: Icons.payments_outlined,
            onPressed: () => onOpen(
              Routes.treasuryOperation(OperationKind.reimbursement.name),
              PersonPrefill(person),
            ),
          ),
        if (s.advancesOutstanding != zero)
          AppButton.secondary(
            key: const Key('action-settle-advance'),
            label: advanceReturnLabel(l10n, features),
            icon: Icons.assignment_return_outlined,
            onPressed: () => onOpen(
              Routes.treasuryOperation(OperationKind.advanceReturn.name),
              PersonPrefill(person, limit: s.advancesOutstanding),
            ),
          ),
        AppButton.secondary(
          key: const Key('action-new-transaction'),
          label: l10n.stmtNewTransaction,
          icon: Icons.add,
          onPressed: () => onOpen(Routes.transactionNew, PersonPrefill(person)),
        ),
      ],
    ];

    final rows = s.history
        .where(
          (r) => switch (filter) {
            HistoryFilter.all => true,
            HistoryFilter.settled => !r.settlement.isOpen,
            HistoryFilter.unsettled => r.settlement.isOpen,
          },
        )
        .toList();

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        context.gutter,
        Space.md,
        context.gutter,
        Space.xl,
      ),
      children: [
        _Header(person: person),
        gap,
        _ExchangeLinks(personId: person.id),
        if (s.allSettled)
          AppCard(
            key: const Key('all-settled'),
            child: Row(
              children: [
                IconBadge(AppIcons.allClear, color: context.colors.success),
                const SizedBox(width: Space.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.stmtAllSettled,
                        style: context.text.titleMedium,
                      ),
                      Text(
                        l10n.stmtAllSettledBody,
                        style: context.text.bodySmall?.copyWith(
                          color: context.colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          )
        else ...[
          if (owedTo.isNotEmpty) ...[
            SectionHeader(l10n.stmtOwedToLc, key: const Key('group-owed-to')),
            ...owedTo,
            gap,
          ],
          if (owedBy.isNotEmpty) ...[
            SectionHeader(l10n.stmtOwedByLc, key: const Key('group-owed-by')),
            ...owedBy,
            gap,
          ],
        ],
        Text(
          l10n.stmtReadOnly,
          style: context.text.bodySmall?.copyWith(
            color: context.colors.textSecondary,
          ),
        ),
        gap,
        SectionHeader(l10n.stmtActions),
        Wrap(spacing: Space.sm, runSpacing: Space.sm, children: actions),
        gap,
        SectionCard(
          title: l10n.stmtTotals,
          icon: Icons.summarize_outlined,
          child: Column(
            children: [
              InfoRow(label: l10n.stmtPaidToLc, value: MoneyText(s.paidToLc)),
              InfoRow(
                label: l10n.stmtReceivedFromLc,
                value: MoneyText(s.receivedFromLc),
              ),
              InfoRow(
                label: l10n.stmtPaidPersonally,
                value: MoneyText(s.paidPersonally),
              ),
            ],
          ),
        ),
        gap,
        SectionHeader(l10n.stmtHistory),
        AppSegmented<HistoryFilter>(
          key: const Key('history-filter'),
          segments: [
            AppSegment(HistoryFilter.all, l10n.stmtFilterAll),
            AppSegment(HistoryFilter.settled, l10n.stmtFilterSettled),
            AppSegment(HistoryFilter.unsettled, l10n.stmtFilterUnsettled),
          ],
          selected: filter,
          onChanged: onFilter,
        ),
        const SizedBox(height: Space.sm),
        if (rows.isEmpty)
          Padding(
            padding: const EdgeInsets.all(Space.lg),
            child: Text(
              l10n.stmtNoHistory,
              textAlign: TextAlign.center,
              style: context.text.bodyMedium?.copyWith(
                color: context.colors.textSecondary,
              ),
            ),
          )
        else
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final (i, r) in rows.indexed) ...[
                  if (i > 0) const Divider(height: 1),
                  _HistoryRow(row: r),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.person});
  final Person person;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final secondary = context.text.bodyMedium?.copyWith(
      color: context.colors.textSecondary,
    );
    final contact = [?person.email, ?person.phone];
    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          person.fullName,
          // Smaller on tight screens so long words never break.
          style: context.largeText || context.isCompact
              ? context.text.titleLarge
              : context.text.headlineSmall,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: Space.xs),
        TonalChip(
          label: personTypeLabel(l10n, person.type),
          color: context.colors.info,
          compact: true,
        ),
        const SizedBox(height: Space.xs),
        if (contact.isEmpty)
          Text(
            l10n.personContactNone,
            style: secondary,
            textAlign: TextAlign.center,
          )
        else
          // An email is one long word: shrink it onto one line rather than split it.
          for (final c in contact)
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(c, style: secondary, maxLines: 1),
            ),
      ],
    );
    // A soft brand band with a large centered avatar; name and details below.
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(Space.lg),
      decoration: BoxDecoration(
        color: c.tintOf(c.brand),
        borderRadius: BorderRadius.circular(Radii.lg),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(Space.xxs),
            decoration: BoxDecoration(color: c.card, shape: BoxShape.circle),
            child: InitialsAvatar(name: person.fullName, size: 88),
          ),
          const SizedBox(height: Space.md),
          SizedBox(width: double.infinity, child: details),
        ],
      ),
    );
  }
}

/// One clearly labeled balance. Read-only: no tap target, no input.
class _BalanceCard extends StatelessWidget {
  const _BalanceCard({
    super.key,
    required this.label,
    required this.amount,
    required this.icon,
  });
  final String label;
  final Decimal amount;
  final IconData icon;

  @override
  Widget build(BuildContext context) => AppCard(
    child: MergeSemantics(
      child: Row(
        children: [
          if (!context.largeText) ...[
            IconBadge(icon),
            const SizedBox(width: Space.md),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: context.overline),
                const SizedBox(height: Space.xxs),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: MoneyText(amount, style: context.amounts.large),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.row});
  final StatementRow row;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final title = row.category != null
        ? displayAccountName(row.category!)
        : displayAccountName(row.description);
    final (label, icon, color) = switch (row.settlement) {
      Settlement.settled => (l10n.stmtSettled, Icons.check_circle, c.success),
      Settlement.partial => (l10n.stmtPartial, Icons.timelapse, c.warning),
      Settlement.unsettled => (l10n.stmtUnsettled, Icons.schedule, c.warning),
    };
    final target = statementRowRoute(row);
    return InkWell(
      key: Key('history-${row.entryId}'),
      onTap: target == null ? null : () => context.push(target),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Space.md,
          vertical: Space.sm,
        ),
        child: LayoutBuilder(
          builder: (context, box) {
            final details = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: context.text.bodyLarge),
                Text(
                  [
                    DateFormat('d MMM yyyy').format(row.date),
                    if (row.isReversal) l10n.stmtReversal,
                  ].join(' · '),
                  style: context.text.bodySmall?.copyWith(
                    color: c.textSecondary,
                  ),
                ),
                const SizedBox(height: Space.xxs),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 14, color: color),
                    const SizedBox(width: Space.xxs),
                    Flexible(
                      child: OneLineLabel(
                        label,
                        textAlign: TextAlign.start,
                        style: context.text.labelSmall,
                      ),
                    ),
                  ],
                ),
              ],
            );
            final amount = MoneyText(
              row.amount,
              reversed: row.isReversal,
              style: context.text.bodyLarge,
            );
            if (shouldStack(context, box.maxWidth)) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  details,
                  const SizedBox(height: Space.xxs),
                  amount,
                ],
              );
            }
            return Row(
              children: [
                Expanded(child: details),
                const SizedBox(width: Space.sm),
                amount,
              ],
            );
          },
        ),
      ),
    );
  }
}

/// R11: exchange applications of this person (linked by the GIS sync). Opens Operations.
class _ExchangeLinks extends ConsumerWidget {
  const _ExchangeLinks({required this.personId});
  final String personId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(personParticipantsProvider(personId)).value;
    if (items == null || items.isEmpty) return const SizedBox.shrink();
    return Column(
      key: const Key('person-exchange'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(context.l10n.opsPersonSection),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (final (i, p) in items.indexed) ...[
                if (i > 0) const Divider(height: 1),
                ParticipantRow(p),
              ],
            ],
          ),
        ),
        const SizedBox(height: Space.md),
      ],
    );
  }
}

/// The screen behind a history row, or null when it has none.
/// An exchange payment opens its participant in Operations (VP §10).
String? statementRowRoute(StatementRow row) => row.isTransaction
    ? Routes.transaction(row.sourceId)
    : row.isMovement
    ? Routes.movement(row.sourceId)
    : row.participantId != null
    ? Routes.participant(row.participantId!)
    : null;
