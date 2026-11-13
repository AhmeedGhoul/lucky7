import 'package:decimal/decimal.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../auth/presentation/session_controller.dart';

import '../../../core/layout/breakpoints.dart';
import '../../../core/money/money.dart';
import '../../../core/theme/tokens/typography.dart';
import '../../../core/widgets/app_icons.dart';
import '../../../core/widgets/pressable.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/theme_context.dart';
import '../../../core/theme/tokens/dimens.dart';
import '../../../core/widgets/initials_avatar.dart';
import '../../../core/widgets/one_line_label.dart';
import '../../../core/widgets/paginated_list_view.dart';
import '../../../core/widgets/states.dart';
import '../domain/person.dart';
import 'people_providers.dart';
import 'person_form_sheet.dart';

/// Spec §5: two tabs, LC Members and Other Persons. Alphabetical, searchable.
class PeopleScreen extends ConsumerStatefulWidget {
  const PeopleScreen({super.key});

  @override
  ConsumerState<PeopleScreen> createState() => _PeopleScreenState();
}

class _PeopleScreenState extends ConsumerState<PeopleScreen> {
  final _search = TextEditingController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _search.text = ref.read(peopleQueryProvider);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onSearch(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      ref.read(peopleQueryProvider.notifier).set(v.trim());
      refreshPeople(ref);
    });
  }

  Future<void> _add(PersonType type) async {
    final created = await showPersonForm(context, initialType: type);
    if (!mounted || created == null) return;
    refreshPeople(ref);
    unawaited(context.push(Routes.person(created.id)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return DefaultTabController(
      length: 2,
      child: Builder(
        builder: (context) => Scaffold(
          appBar: AppBar(title: AppBarTitle(l10n.tabPeople)),
          floatingActionButton: !ref.watch(canEditProvider)
              ? null
              : FloatingActionButton.extended(
                  key: const Key('people-add'),
                  onPressed: () => _add(
                    DefaultTabController.of(context).index == 0
                        ? PersonType.member
                        : PersonType.other,
                  ),
                  icon: const Icon(Icons.person_add_alt_1_outlined),
                  label: Text(l10n.peopleAdd),
                ),
          body: SafeArea(
            child: Column(
              children: [
                // Search and tabs stay put while the list scrolls under them.
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    context.gutter,
                    Space.xs,
                    context.gutter,
                    Space.sm,
                  ),
                  child: TextField(
                    key: const Key('people-search'),
                    controller: _search,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: l10n.personSearch,
                      prefixIcon: const Icon(Icons.search),
                    ),
                    onChanged: _onSearch,
                  ),
                ),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: context.gutter),
                  child: const _PeopleTabs(),
                ),
                const Expanded(
                  child: TabBarView(
                    children: [
                      _PeopleList(type: PersonType.member),
                      _PeopleList(type: PersonType.other),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// LC Members / Other Persons as a pill segmented control, with counts.
class _PeopleTabs extends ConsumerWidget {
  const _PeopleTabs();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final c = context.colors;
    Widget tab(String key, String label, PersonType type) {
      final total = ref.watch(
        peopleListProviders[type]!.select((s) => s.total),
      );
      return Tab(
        key: Key(key),
        height: Sizes.touchTarget - Space.xxs,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(child: OneLineLabel(label)),
            if (total != null) ...[
              const SizedBox(width: Space.xs),
              Container(
                key: Key('$key-count'),
                padding: const EdgeInsets.symmetric(
                  horizontal: Space.xs,
                  vertical: 1,
                ),
                decoration: BoxDecoration(
                  color: c.surfaceContainer,
                  borderRadius: BorderRadius.circular(Radii.pill),
                ),
                child: Text(
                  '$total',
                  style: context.text.labelSmall?.copyWith(
                    color: c.textSecondary,
                    fontFeatures: AppTypography.tabular,
                  ),
                ),
              ),
            ],
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(Space.xxs),
      decoration: BoxDecoration(
        color: c.surfaceContainer,
        borderRadius: BorderRadius.circular(Radii.md),
      ),
      child: TabBar(
        dividerHeight: 0,
        indicatorSize: TabBarIndicatorSize.tab,
        splashBorderRadius: BorderRadius.circular(Radii.sm),
        indicator: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(Radii.sm),
          boxShadow: [BoxShadow(color: c.shadow, blurRadius: Space.xs)],
        ),
        labelColor: c.textPrimary,
        unselectedLabelColor: c.textSecondary,
        labelStyle: context.text.labelLarge,
        unselectedLabelStyle: context.text.labelLarge,
        tabs: [
          tab('people-tab-members', l10n.peopleTabMembers, PersonType.member),
          tab('people-tab-others', l10n.peopleTabOthers, PersonType.other),
        ],
      ),
    );
  }
}

class _PeopleList extends ConsumerWidget {
  const _PeopleList({required this.type});
  final PersonType type;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final provider = peopleListProviders[type]!;
    final items = ref.watch(provider.select((s) => s.items));
    final searching = ref.watch(peopleQueryProvider).isNotEmpty;
    // The first person of each letter shows the section letter.
    final firstOfSection = <String>{};
    String? last;
    for (final p in items) {
      if (p.sectionLetter != last) firstOfSection.add(p.id);
      last = p.sectionLetter;
    }
    final complete = !ref.watch(provider.select((s) => s.hasMore));
    final open = items.where((p) => p.badge != null).length;
    return PaginatedListView<Person>(
      key: PageStorageKey('people-${type.name}'),
      provider: provider,
      separator: false,
      // Counted on the loaded list, so only shown once every page is loaded.
      header: complete && items.isNotEmpty && !searching
          ? _OpenSummary(open)
          : null,
      padding: EdgeInsets.only(
        bottom: Sizes.touchTarget * 2 + MediaQuery.paddingOf(context).bottom,
      ),
      empty: EmptyState(
        icon: Icons.people_outline,
        title: searching ? l10n.peopleNoMatch : l10n.peopleEmptyTitle,
        message: searching ? l10n.personNone : l10n.peopleEmptyBody,
      ),
      itemBuilder: (context, p) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (firstOfSection.contains(p.id)) _SectionLetter(p.sectionLetter),
          PersonRow(person: p),
        ],
      ),
    );
  }
}

/// "3 people with open balances" above the list.
class _OpenSummary extends StatelessWidget {
  const _OpenSummary(this.count);
  final int count;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = count == 0 ? c.success : c.warning;
    return Padding(
      key: const Key('people-open-summary'),
      padding: EdgeInsets.fromLTRB(context.gutter, Space.sm, context.gutter, 0),
      child: Row(
        children: [
          Icon(
            count == 0 ? AppIcons.allClear : Icons.pending_outlined,
            size: Sizes.iconSm,
            color: color,
          ),
          const SizedBox(width: Space.xs),
          Expanded(
            child: Text(
              context.l10n.peopleOpenCount(count),
              style: context.text.bodyMedium?.copyWith(color: c.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLetter extends StatelessWidget {
  const _SectionLetter(this.letter);
  final String letter;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Padding(
      padding: EdgeInsets.fromLTRB(
        context.gutter,
        Space.md,
        context.gutter,
        Space.xxs,
      ),
      child: Text(letter, style: context.overline),
    ),
  );
}

String personTypeLabel(AppLocalizations l10n, PersonType t) =>
    t == PersonType.member ? l10n.personTypeMember : l10n.personTypeOther;

/// A row: colored initials, name, type, and on the right a compact balance summary
/// ("Holds 120.000 TND") in its tone, or a muted "Settled".
class PersonRow extends StatelessWidget {
  const PersonRow({super.key, required this.person});
  final Person person;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final badge = person.badge;
    final names = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(person.fullName, style: context.text.titleSmall),
        Text(
          personTypeLabel(l10n, person.type),
          style: context.text.bodySmall?.copyWith(color: c.textSecondary),
        ),
      ],
    );
    final summary = badge != null
        ? BalanceBadge(badge, balances: person.balances)
        : Text(
            l10n.peopleRowSettled,
            style: context.text.bodySmall?.copyWith(color: c.textSecondary),
          );
    return Pressable(
      child: InkWell(
        key: Key('person-${person.id}'),
        onTap: () => context.push(Routes.person(person.id)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: Sizes.touchTarget + Space.md,
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: context.gutter,
              vertical: Space.sm,
            ),
            child: LayoutBuilder(
              builder: (context, box) {
                final stack = shouldStack(context, box.maxWidth, minWidth: 320);
                return Row(
                  children: [
                    InitialsAvatar(name: person.fullName, colorful: true),
                    const SizedBox(width: Space.md),
                    Expanded(
                      child: stack
                          ? Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                names,
                                const SizedBox(height: Space.xxs),
                                summary,
                              ],
                            )
                          : names,
                    ),
                    if (!stack) ...[
                      const SizedBox(width: Space.sm),
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: box.maxWidth * 0.45,
                        ),
                        child: summary,
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Compact, icon + text (never color alone).
class BalanceBadge extends StatelessWidget {
  const BalanceBadge(this.badge, {super.key, this.balances});
  final PersonBadge badge;

  /// When given, the amount is part of the label ("Holds 120.000 TND").
  final ListBalances? balances;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final b = balances;
    String amount(Decimal v) => Money.format(v);
    final (label, icon, color) = switch (badge) {
      PersonBadge.holdsLcMoney => (
        b == null
            ? l10n.badgeHolds
            : l10n.peopleRowHolds(amount(b.memberHeldFunds)),
        Icons.account_balance_wallet_outlined,
        c.warning,
      ),
      PersonBadge.hasAdvance => (
        b == null
            ? l10n.badgeAdvance
            : l10n.peopleRowAdvance(amount(b.advancesOutstanding)),
        Icons.schedule,
        c.info,
      ),
      PersonBadge.lcOwesThem => (
        b == null ? l10n.badgeLcOwes : l10n.peopleRowLcOwes(amount(b.owedByLc)),
        Icons.call_received,
        c.expense,
      ),
    };
    return Container(
      key: Key('badge-${badge.name}'),
      padding: const EdgeInsets.symmetric(horizontal: Space.xs, vertical: 2),
      decoration: BoxDecoration(
        color: c.tintOf(color),
        borderRadius: BorderRadius.circular(Radii.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: Space.xxs),
          Flexible(
            child: OneLineLabel(
              label,
              textAlign: TextAlign.start,
              style: context.text.labelMedium?.copyWith(
                color: color,
                fontFeatures: AppTypography.tabular,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
