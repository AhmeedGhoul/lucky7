import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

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
          appBar: AppBar(
            title: AppBarTitle(l10n.tabPeople),
            bottom: TabBar(
              tabs: [
                Tab(
                  key: const Key('people-tab-members'),
                  child: OneLineLabel(l10n.peopleTabMembers),
                ),
                Tab(
                  key: const Key('people-tab-others'),
                  child: OneLineLabel(l10n.peopleTabOthers),
                ),
              ],
            ),
          ),
          floatingActionButton: FloatingActionButton.extended(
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
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    Space.md,
                    Space.sm,
                    Space.md,
                    Space.xs,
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
    return PaginatedListView<Person>(
      key: PageStorageKey('people-${type.name}'),
      provider: provider,
      separator: false,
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

class _SectionLetter extends StatelessWidget {
  const _SectionLetter(this.letter);
  final String letter;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(
        Space.md,
        Space.md,
        Space.md,
        Space.xxs,
      ),
      child: Text(
        letter,
        style: context.text.labelLarge?.copyWith(color: context.colors.primary),
      ),
    ),
  );
}

String personTypeLabel(AppLocalizations l10n, PersonType t) =>
    t == PersonType.member ? l10n.personTypeMember : l10n.personTypeOther;

/// A row: initials, name, type, and a badge only when there is an open balance.
class PersonRow extends StatelessWidget {
  const PersonRow({super.key, required this.person});
  final Person person;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final badge = person.badge;
    return InkWell(
      key: Key('person-${person.id}'),
      onTap: () => context.push(Routes.person(person.id)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: Sizes.touchTarget + Space.xs,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: Space.md,
            vertical: Space.sm,
          ),
          child: Row(
            children: [
              InitialsAvatar(name: person.fullName),
              const SizedBox(width: Space.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(person.fullName, style: context.text.bodyLarge),
                    Text(
                      personTypeLabel(l10n, person.type),
                      style: context.text.bodySmall?.copyWith(
                        color: context.colors.textSecondary,
                      ),
                    ),
                    if (badge != null) ...[
                      const SizedBox(height: Space.xxs),
                      BalanceBadge(badge),
                    ],
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}

/// Compact, icon + text (never color alone).
class BalanceBadge extends StatelessWidget {
  const BalanceBadge(this.badge, {super.key});
  final PersonBadge badge;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final (label, icon, color) = switch (badge) {
      PersonBadge.holdsLcMoney => (
        l10n.badgeHolds,
        Icons.account_balance_wallet_outlined,
        c.warning,
      ),
      PersonBadge.hasAdvance => (l10n.badgeAdvance, Icons.schedule, c.info),
      PersonBadge.lcOwesThem => (
        l10n.badgeLcOwes,
        Icons.call_received,
        c.expense,
      ),
    };
    return Container(
      key: Key('badge-${badge.name}'),
      padding: const EdgeInsets.symmetric(horizontal: Space.xs, vertical: 2),
      decoration: BoxDecoration(
        color: c.tintOf(color),
        borderRadius: BorderRadius.circular(Radii.sm),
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
              style: context.text.labelSmall?.copyWith(color: c.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}
