import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/theme/theme_context.dart';
import '../../../core/theme/tokens/dimens.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_segmented.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/initials_avatar.dart';
import '../../../core/widgets/one_line_label.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/surfaces.dart';
import '../../auth/domain/user.dart';
import '../../auth/presentation/session_controller.dart';
import '../../treasury/presentation/treasury_widgets.dart';
import '../data/users_api.dart';
import 'profile_screen.dart';

/// VP Finance only (route guard + backend): app accounts and their role
/// (VP Finance, Finance Manager, Viewer — V15). Nothing is deleted: an account is deactivated.
class UsersScreen extends ConsumerWidget {
  const UsersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final async = ref.watch(usersListProvider);
    return Scaffold(
      appBar: AppBar(title: AppBarTitle(l10n.moreUsers)),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('users-add'),
        onPressed: () => unawaited(_open(context, ref, null)),
        icon: const Icon(Icons.person_add_alt_1_outlined),
        label: OneLineLabel(l10n.usersAdd),
      ),
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(usersListProvider);
            await ref.read(usersListProvider.future);
          },
          child: async.when(
            loading: () => const SkeletonList(),
            error: (e, _) => ErrorState(
              error: e,
              onRetry: () => ref.invalidate(usersListProvider),
            ),
            data: (users) => ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                context.gutter,
                Space.sm,
                context.gutter,
                Space.xxl + MediaQuery.paddingOf(context).bottom,
              ),
              children: [
                Text(
                  l10n.usersIntro,
                  style: context.text.bodyMedium?.copyWith(
                    color: context.colors.textSecondary,
                  ),
                ),
                const SizedBox(height: Space.sm),
                for (final u in users)
                  _UserRow(u, onTap: () => unawaited(_open(context, ref, u))),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _open(
    BuildContext context,
    WidgetRef ref,
    AccountUser? existing,
  ) async {
    final saved = await showModalBottomSheet<AccountUser>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => UserFormSheet(existing: existing),
    );
    if (saved != null) ref.invalidate(usersListProvider);
  }
}

class _UserRow extends StatelessWidget {
  const _UserRow(this.u, {required this.onTap});
  final AccountUser u;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    return InkWell(
      key: Key('user-${u.id}'),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.sm),
        child: Row(
          children: [
            if (!context.largeText) ...[
              InitialsAvatar(name: u.fullName),
              const SizedBox(width: Space.sm),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(u.fullName, style: context.text.bodyLarge),
                  Text(
                    u.email,
                    style: context.text.bodySmall?.copyWith(
                      color: c.textSecondary,
                    ),
                  ),
                  const SizedBox(height: Space.xxs),
                  Wrap(
                    spacing: Space.xs,
                    runSpacing: Space.xxs,
                    children: [
                      TonalChip(
                        key: Key('user-role-${u.id}'),
                        label: roleLabel(l10n, u.role),
                        color: c.primary,
                        compact: true,
                      ),
                      if (!u.isActive)
                        TonalChip(
                          label: l10n.usersInactive,
                          color: c.textSecondary,
                          compact: true,
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Add (no [existing]) or edit an account. Email and first password only when adding.
class UserFormSheet extends ConsumerStatefulWidget {
  const UserFormSheet({super.key, this.existing});
  final AccountUser? existing;

  @override
  ConsumerState<UserFormSheet> createState() => _UserFormSheetState();
}

class _UserFormSheetState extends ConsumerState<UserFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.existing?.fullName);
  final _email = TextEditingController();
  final _password = TextEditingController();
  late Role _role = widget.existing?.role ?? Role.financeManager;
  late bool _active = widget.existing?.isActive ?? true;
  bool _saving = false;
  Object? _error;

  bool get _editing => widget.existing != null;

  /// Your own role and access can't be changed here (the backend refuses it too).
  bool get _isSelf => widget.existing?.id == ref.read(currentUserProvider)?.id;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _error = null);
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final api = ref.read(usersApiProvider);
    try {
      final saved = _editing
          ? await api.update(
              widget.existing!.id,
              fullName: _name.text,
              role: _isSelf ? null : _role,
              isActive: _isSelf ? null : _active,
            )
          : await api.create(
              email: _email.text,
              fullName: _name.text,
              role: _role,
              password: _password.text,
            );
      if (!mounted) return;
      AppSnackbar.success(context, context.l10n.usersSaved);
      Navigator.of(context).pop(saved);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = e;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    const gap = SizedBox(height: Space.md);
    return Form(
      key: _formKey,
      child: SheetScaffold(
        key: const Key('user-form-sheet'),
        title: _editing ? l10n.usersEdit : l10n.usersAdd,
        body: [
          if (_error != null) ...[SubmitErrorBanner(_error!), gap],
          AppTextField(
            key: const Key('user-name'),
            label: l10n.personName,
            controller: _name,
            autofillHints: const [AutofillHints.name],
            validator: (v) =>
                (v?.trim() ?? '').isEmpty ? l10n.personNameRequired : null,
          ),
          gap,
          if (!_editing) ...[
            AppTextField(
              key: const Key('user-email'),
              label: l10n.usersEmail,
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              validator: (v) =>
                  RegExp(r'^\S+@\S+\.\S+$').hasMatch(v?.trim() ?? '')
                  ? null
                  : l10n.usersEmailInvalid,
            ),
            gap,
            AppTextField(
              key: const Key('user-password'),
              label: l10n.usersPassword,
              controller: _password,
              obscureText: true,
              helperText: l10n.usersPasswordHelp,
              validator: (v) =>
                  (v ?? '').length < 12 ? l10n.usersPasswordShort : null,
            ),
            gap,
          ],
          Text(l10n.usersRole, style: context.text.titleSmall),
          const SizedBox(height: Space.xs),
          IgnorePointer(
            ignoring: _isSelf,
            child: AppSegmented<Role>(
              key: const Key('user-role'),
              segments: [
                for (final r in Role.values) AppSegment(r, roleShort(l10n, r)),
              ],
              selected: _role,
              onChanged: (r) => setState(() => _role = r),
            ),
          ),
          const SizedBox(height: Space.xxs),
          Text(
            _isSelf ? l10n.usersSelfNote : roleHelp(l10n, _role),
            key: const Key('user-role-help'),
            style: context.text.bodySmall?.copyWith(
              color: context.colors.textSecondary,
            ),
          ),
          if (_editing && !_isSelf) ...[
            gap,
            SwitchListTile(
              key: const Key('user-active'),
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.usersActive),
              subtitle: Text(l10n.usersActiveHelp),
              value: _active,
              onChanged: (v) => setState(() => _active = v),
            ),
          ],
        ],
        actions: [
          AppButton(
            key: const Key('user-save'),
            label: l10n.opsSave,
            loading: _saving,
            expand: true,
            onPressed: _saving ? null : _save,
          ),
          AppButton.text(
            label: l10n.cancel,
            expand: true,
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
    );
  }
}

/// Short segment labels: "VP", "Manager", "Viewer".
String roleShort(AppLocalizations l10n, Role r) => switch (r) {
  Role.vpFinance => l10n.usersRoleVpShort,
  Role.financeManager => l10n.usersRoleFmShort,
  Role.viewer => l10n.usersRoleViewerShort,
};

/// What each role may do, in one sentence (V15, V17).
String roleHelp(AppLocalizations l10n, Role r) => switch (r) {
  Role.vpFinance => l10n.usersRoleVpHelp,
  Role.financeManager => l10n.usersRoleFmHelp,
  Role.viewer => l10n.usersRoleViewerHelp,
};
