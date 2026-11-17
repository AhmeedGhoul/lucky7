import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/theme_context.dart';
import '../../../core/theme/tokens/dimens.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_segmented.dart';
import '../../../core/widgets/money_text.dart';
import '../../../core/widgets/one_line_label.dart';
import '../../../core/widgets/sections.dart';
import '../../../core/widgets/states.dart';
import '../../transactions/presentation/transaction_providers.dart';
import '../domain/participant.dart';
import 'operations_providers.dart';
import 'operations_screen.dart' show ParticipantRow;
import 'operations_widgets.dart';

/// Which acceptances the page shows (V35). This month first: the team works month by month.
enum AcceptedPeriod { thisMonth, lastMonth, earlier, all }

/// Pure: the rows of [period], [today] in local time.
List<ParticipantListItem> acceptedIn(
  List<ParticipantListItem> rows,
  AcceptedPeriod period,
  DateTime today,
) {
  final thisMonth = DateTime(today.year, today.month);
  final lastMonth = DateTime(today.year, today.month - 1);
  bool keep(ParticipantListItem p) {
    final d = p.dateAccepted;
    if (period == AcceptedPeriod.all) return true;
    if (d == null) return period == AcceptedPeriod.earlier;
    final m = DateTime(d.year, d.month);
    return switch (period) {
      AcceptedPeriod.thisMonth => m == thisMonth,
      AcceptedPeriod.lastMonth => m == lastMonth,
      AcceptedPeriod.earlier => m.isBefore(lastMonth),
      AcceptedPeriod.all => true,
    };
  }

  return rows.where(keep).toList();
}

/// V35: OGX participants accepted in GIS, not yet approved: the forecast. GIS is asked each
/// time the page opens (and on pull to refresh), so promotions and drop-outs show at once. A
/// row opens the usual participant page: a payment or contract recorded there stays with them
/// when GIS approves them.
class AcceptedScreen extends ConsumerStatefulWidget {
  const AcceptedScreen({super.key});

  @override
  ConsumerState<AcceptedScreen> createState() => _AcceptedScreenState();
}

class _AcceptedScreenState extends ConsumerState<AcceptedScreen> {
  AcceptedPeriod _period = AcceptedPeriod.thisMonth;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final async = ref.watch(acceptedForecastProvider);
    final today = ref.watch(clockProvider)();
    return Scaffold(
      appBar: AppBar(title: AppBarTitle(l10n.accTitle)),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => ref.refresh(acceptedForecastProvider.future),
          child: async.when(
            loading: () => const SkeletonList(count: 6),
            error: (e, _) => ErrorState(
              error: e,
              onRetry: () => ref.invalidate(acceptedForecastProvider),
            ),
            data: (f) {
              final rows = acceptedIn(f.accepted, _period, today);
              return ListView(
                padding: EdgeInsets.only(
                  bottom: Space.lg + MediaQuery.paddingOf(context).bottom,
                ),
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      context.gutter,
                      Space.sm,
                      context.gutter,
                      Space.sm,
                    ),
                    child: Text(
                      l10n.accIntro,
                      style: context.text.bodyMedium?.copyWith(
                        color: c.textSecondary,
                      ),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: context.gutter),
                    child: _Summary(f),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      context.gutter,
                      Space.xs,
                      context.gutter,
                      0,
                    ),
                    child: Text(
                      f.refreshedAt == null
                          ? l10n.accNotRefreshed
                          : l10n.accRefreshed(formatSyncTime(f.refreshedAt!)),
                      key: const Key('acc-refreshed'),
                      style: context.text.bodySmall?.copyWith(
                        color: c.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(height: Space.md),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: context.gutter),
                    child: SizedBox(
                      width: double.infinity,
                      child: AppSegmented<AcceptedPeriod>(
                        key: const Key('acc-period'),
                        segments: [
                          AppSegment(
                            AcceptedPeriod.thisMonth,
                            l10n.accThisMonth,
                          ),
                          AppSegment(
                            AcceptedPeriod.lastMonth,
                            l10n.accLastMonth,
                          ),
                          AppSegment(AcceptedPeriod.earlier, l10n.accEarlier),
                          AppSegment(AcceptedPeriod.all, l10n.accAll),
                        ],
                        selected: _period,
                        onChanged: (p) => setState(() => _period = p),
                      ),
                    ),
                  ),
                  const SizedBox(height: Space.sm),
                  if (rows.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(Space.lg),
                      child: Column(
                        children: [
                          Text(
                            l10n.accEmpty,
                            key: const Key('acc-empty'),
                            textAlign: TextAlign.center,
                            style: context.text.bodyMedium,
                          ),
                          if (_period != AcceptedPeriod.all &&
                              f.accepted.isNotEmpty) ...[
                            const SizedBox(height: Space.sm),
                            AppButton.text(
                              key: const Key('acc-show-all'),
                              label: l10n.accShowAll,
                              onPressed: () =>
                                  setState(() => _period = AcceptedPeriod.all),
                            ),
                          ],
                        ],
                      ),
                    )
                  else
                    for (final (i, p) in rows.indexed) ...[
                      if (i > 0) const Divider(height: 1),
                      _AcceptedRow(p),
                    ],
                  if (f.left.isNotEmpty) ...[
                    const SizedBox(height: Space.lg),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: context.gutter),
                      child: NoticeBanner(
                        key: const Key('acc-left'),
                        icon: Icons.undo,
                        title: l10n.accLeftTitle,
                        color: c.warning,
                        lines: [
                          Text(
                            l10n.accLeftBody,
                            style: context.text.bodyMedium,
                          ),
                        ],
                      ),
                    ),
                    for (final p in f.left) ParticipantRow(p),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary(this.f);
  final AcceptedForecast f;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    Widget tile(String label, Widget value) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: context.text.bodySmall?.copyWith(color: c.textSecondary),
        ),
        const SizedBox(height: Space.xxs),
        value,
      ],
    );
    return AppCard(
      key: const Key('acc-summary'),
      child: Wrap(
        spacing: Space.lg,
        runSpacing: Space.sm,
        children: [
          tile(
            l10n.accCount,
            Text('${f.count}', style: context.text.titleLarge),
          ),
          tile(
            l10n.accThisMonth,
            Text('${f.thisMonth}', style: context.text.titleLarge),
          ),
          tile(
            l10n.accExpected,
            MoneyText(f.expected, style: context.text.titleMedium),
          ),
          tile(
            l10n.accPaid,
            MoneyText(f.paid, style: context.text.titleMedium),
          ),
        ],
      ),
    );
  }
}

/// The usual participant row, with when GIS accepted them underneath.
class _AcceptedRow extends StatelessWidget {
  const _AcceptedRow(this.p);
  final ParticipantListItem p;

  @override
  Widget build(BuildContext context) {
    final d = p.dateAccepted;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ParticipantRow(p),
        if (d != null)
          Padding(
            padding: EdgeInsets.fromLTRB(
              context.gutter,
              0,
              context.gutter,
              Space.xs,
            ),
            child: Text(
              context.l10n.accAcceptedOn(formatShortDate(d)),
              style: context.text.bodySmall?.copyWith(
                color: context.colors.textSecondary,
              ),
            ),
          ),
      ],
    );
  }
}

/// V35: the entry to the forecast at the top of the OGX list in Operations.
class AcceptedCard extends ConsumerWidget {
  const AcceptedCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final f = ref.watch(acceptedSummaryProvider).value;
    return Padding(
      padding: EdgeInsets.fromLTRB(context.gutter, Space.sm, context.gutter, 0),
      child: AppCard(
        key: const Key('ops-accepted'),
        onTap: () => context.push(Routes.operationsAccepted),
        child: Row(
          children: [
            Icon(Icons.hourglass_top_outlined, color: context.colors.info),
            const SizedBox(width: Space.sm),
            // The amount sits under the text, so a small screen or big text never squeezes words.
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.accCardTitle, style: context.text.titleSmall),
                  if (f != null)
                    Text(
                      l10n.accCardBody(f.count, f.thisMonth),
                      style: context.text.bodySmall?.copyWith(
                        color: context.colors.textSecondary,
                      ),
                    ),
                  if (f != null && f.count > 0)
                    MoneyText(f.expected, style: context.text.titleSmall),
                ],
              ),
            ),
            const Icon(Icons.chevron_right),
          ],
        ),
      ),
    );
  }
}
