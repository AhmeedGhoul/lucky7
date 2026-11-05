import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/theme_context.dart';
import '../../../core/theme/tokens/dimens.dart';
import '../../../core/widgets/error_text.dart';
import '../../../core/widgets/states.dart';
import '../data/transactions_api.dart';
import '../domain/account_node.dart';
import '../domain/transaction.dart';

Future<T?> _sheet<T>(BuildContext context, Widget child) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => FractionallySizedBox(heightFactor: 0.9, child: child),
    );

class _SearchField extends StatelessWidget {
  const _SearchField({required this.hint, required this.onChanged});
  final String hint;
  final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(Space.md),
    child: TextField(
      autofocus: true,
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: const Icon(Icons.search),
      ),
      onChanged: onChanged,
    ),
  );
}

// ───────────────────────── Accounts ─────────────────────────

/// Account picker from GET /chart-of-accounts, filtered by type, grouped and searchable.
Future<AccountRef?> pickAccount(BuildContext context, TxType? type) =>
    _sheet(context, _AccountPicker(type: type));

class _AccountPicker extends ConsumerStatefulWidget {
  const _AccountPicker({required this.type});
  final TxType? type;
  @override
  ConsumerState<_AccountPicker> createState() => _AccountPickerState();
}

class _AccountPickerState extends ConsumerState<_AccountPicker> {
  late Future<List<AccountNode>> _tree = _load();
  String _q = '';

  Future<List<AccountNode>> _load() =>
      ref.read(transactionsApiProvider).accounts(widget.type);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      children: [
        _SearchField(
          hint: l10n.txAccountSearch,
          onChanged: (v) => setState(() => _q = v),
        ),
        Expanded(
          child: FutureBuilder<List<AccountNode>>(
            future: _tree,
            builder: (context, snap) {
              if (snap.hasError) {
                return ErrorState(
                  error: snap.error!,
                  onRetry: () => setState(() => _tree = _load()),
                );
              }
              if (!snap.hasData) return const SkeletonList();
              final sections = searchAccounts(snap.data!, _q);
              if (sections.isEmpty) {
                return EmptyState(title: l10n.txAccountNone, message: '');
              }
              return ListView(
                children: [
                  for (final s in sections) ...[
                    if (s.group != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          Space.md,
                          Space.md,
                          Space.md,
                          Space.xxs,
                        ),
                        child: Text(
                          s.group!.name,
                          style: context.text.titleSmall?.copyWith(
                            color: context.colors.textSecondary,
                          ),
                        ),
                      ),
                    for (final a in s.accounts)
                      ListTile(
                        title: Text(
                          AccountRef(
                            id: a.id,
                            name: a.name,
                            classification: a.classification,
                          ).shortName,
                        ),
                        subtitle: a.isRefund ? Text(l10n.txRefund) : null,
                        onTap: () => Navigator.pop(
                          context,
                          AccountRef(
                            id: a.id,
                            name: a.name,
                            classification: a.classification,
                          ),
                        ),
                      ),
                  ],
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

// ───────────────────────── People ─────────────────────────

/// Person picker with search and quick-add. [membersOnly] for the "member" fields.
Future<PersonRef?> pickPerson(
  BuildContext context, {
  required String title,
  bool membersOnly = false,
}) => _sheet(context, _PersonPicker(title: title, membersOnly: membersOnly));

class _PersonPicker extends ConsumerStatefulWidget {
  const _PersonPicker({required this.title, required this.membersOnly});
  final String title;
  final bool membersOnly;
  @override
  ConsumerState<_PersonPicker> createState() => _PersonPickerState();
}

class _PersonPickerState extends ConsumerState<_PersonPicker> {
  String _q = '';
  Timer? _debounce;
  late Future<List<PersonRef>> _results = _search();
  String? _addError;

  Future<List<PersonRef>> _search() => ref
      .read(transactionsApiProvider)
      .searchPeople(_q, membersOnly: widget.membersOnly);

  void _onChanged(String v) {
    _q = v;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) setState(() => _results = _search());
    });
  }

  Future<void> _add(bool member) async {
    try {
      final p = await ref
          .read(transactionsApiProvider)
          .addPerson(_q, member: member);
      if (mounted) Navigator.pop(context, p);
    } catch (e) {
      if (mounted) {
        setState(() => _addError = appExceptionMessage(context.l10n, e));
      }
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final name = _q.trim();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Space.md, Space.md, Space.md, 0),
          child: Text(widget.title, style: context.text.titleLarge),
        ),
        _SearchField(hint: l10n.personSearch, onChanged: _onChanged),
        Expanded(
          child: FutureBuilder<List<PersonRef>>(
            future: _results,
            builder: (context, snap) {
              if (snap.hasError) {
                return ErrorState(
                  error: snap.error!,
                  onRetry: () => setState(() => _results = _search()),
                );
              }
              if (!snap.hasData) return const SkeletonList(count: 4);
              final people = snap.data!;
              return ListView(
                children: [
                  for (final p in people)
                    ListTile(
                      leading: Icon(
                        p.isMember ?? false
                            ? Icons.badge_outlined
                            : Icons.person_outline,
                      ),
                      title: Text(p.fullName),
                      subtitle: Text(
                        p.isMember ?? false
                            ? l10n.personTypeMember
                            : l10n.personTypeOther,
                      ),
                      onTap: () => Navigator.pop(context, p),
                    ),
                  if (people.isEmpty && name.isEmpty)
                    ListTile(title: Text(l10n.personNone)),
                  if (name.isNotEmpty) ...[
                    const Divider(),
                    ListTile(
                      leading: const Icon(Icons.person_add_alt),
                      title: Text(l10n.personQuickAdd(name)),
                      subtitle: Text(l10n.personAddAsMember),
                      onTap: () => _add(true),
                    ),
                    if (!widget.membersOnly)
                      ListTile(
                        leading: const Icon(Icons.person_add_alt),
                        title: Text(l10n.personQuickAdd(name)),
                        subtitle: Text(l10n.personAddAsOther),
                        onTap: () => _add(false),
                      ),
                    if (_addError != null)
                      Padding(
                        padding: const EdgeInsets.all(Space.md),
                        child: Text(
                          _addError!,
                          style: TextStyle(color: context.colors.error),
                        ),
                      ),
                  ],
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

// ───────────────────────── Users (VP Finance only) ─────────────────────────

Future<UserRef?> pickUser(BuildContext context, {required String title}) =>
    _sheet(context, _UserPicker(title: title));

class _UserPicker extends ConsumerStatefulWidget {
  const _UserPicker({required this.title});
  final String title;
  @override
  ConsumerState<_UserPicker> createState() => _UserPickerState();
}

class _UserPickerState extends ConsumerState<_UserPicker> {
  late Future<List<UserRef>> _users = ref.read(transactionsApiProvider).users();

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.all(Space.md),
        child: Text(widget.title, style: context.text.titleLarge),
      ),
      Expanded(
        child: FutureBuilder<List<UserRef>>(
          future: _users,
          builder: (context, snap) {
            if (snap.hasError) {
              return ErrorState(
                error: snap.error!,
                onRetry: () => setState(
                  () => _users = ref.read(transactionsApiProvider).users(),
                ),
              );
            }
            if (!snap.hasData) return const SkeletonList(count: 3);
            return ListView(
              children: [
                for (final u in snap.data!)
                  ListTile(
                    title: Text(u.fullName),
                    onTap: () => Navigator.pop(context, u),
                  ),
              ],
            );
          },
        ),
      ),
    ],
  );
}
