import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/theme_context.dart';
import '../../../core/theme/tokens/dimens.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_list_tile.dart';
import '../../../core/widgets/one_line_label.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/offline/conflicts_api.dart';
import '../../../core/offline/outbox_controller.dart';
import '../../auth/data/device_lock.dart';
import '../../auth/domain/user.dart';
import '../../auth/presentation/session_controller.dart';
import '../../operations/presentation/operations_providers.dart';
import '../../operations/presentation/operations_widgets.dart';

/// Keep equal to `version:` in pubspec.yaml (without the build number).
const appVersion = '1.5.0';

String roleLabel(AppLocalizations l10n, Role role) => switch (role) {
  Role.vpFinance => l10n.roleVpFinance,
  Role.financeManager => l10n.roleFinanceManager,
  Role.viewer => l10n.roleViewer,
};

/// Account, P&L, Users (VP), GIS sync status (VP), design system (debug) and sign out.
/// Replaces the old "More" tab; opened from the avatar in Home's app bar.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final user = ref.watch(currentUserProvider);
    final isVp = ref.watch(isVpProvider);

    return Scaffold(
      appBar: AppBar(
        // Opened from a notification (e.g. Approvals → back), Profile is the first page: it
        // still has a way back, to Home.
        leading: Navigator.of(context).canPop()
            ? null
            : BackButton(
                key: const Key('profile-back-home'),
                onPressed: () => context.go(Routes.dashboard),
              ),
        title: AppBarTitle(l10n.profileTitle),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(Space.md),
          children: [
            if (user != null)
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(user.fullName, style: context.text.titleLarge),
                    const SizedBox(height: Space.xxs),
                    Text(
                      user.email,
                      style: context.text.bodyMedium?.copyWith(
                        color: context.colors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: Space.xs),
                    Text(
                      roleLabel(l10n, user.role),
                      style: context.text.labelLarge?.copyWith(
                        color: context.colors.primary,
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: Space.md),
            AppListTile(
              key: const Key('more-pnl'),
              title: l10n.morePnl,
              leading: const Icon(Icons.query_stats_outlined),
              trailing: const Icon(Icons.chevron_right),
              // go, not push: the P&L lives in the Home tab's stack. Pushing it over the
              // Profile page (root navigator) put the Home page in twice and crashed.
              onTap: () => context.go(Routes.pnl),
            ),
            AppListTile(
              key: const Key('profile-budget'),
              title: l10n.budgetSemesterTitle,
              subtitle: l10n.budgetMenuHint,
              leading: const Icon(Icons.savings_outlined),
              trailing: const Icon(Icons.chevron_right),
              // go, not push: the budget lives in the Home tab's stack (like the P&L).
              onTap: () => context.go(Routes.budget),
            ),
            if (isVp)
              AppListTile(
                title: l10n.moreUsers,
                leading: const Icon(Icons.manage_accounts_outlined),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push(Routes.users),
              ),
            AppListTile(
              key: const Key('profile-approvals'),
              title: ref.watch(currentUserProvider)?.role == Role.financeManager
                  ? l10n.apprMine
                  : l10n.apprTitle,
              leading: const Icon(Icons.fact_check_outlined),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push(Routes.approvals),
            ),
            AppListTile(
              key: const Key('profile-export'),
              title: l10n.exportTitle,
              subtitle: l10n.exportMenuHint,
              leading: const Icon(Icons.ios_share),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push(Routes.export),
            ),
            if (isVp) const _SyncTile(),
            const _OutboxTile(),
            if (ref.watch(canEditProvider)) const _ConflictsTile(),
            const _QuickUnlockTile(),
            AppListTile(
              key: const Key('profile-credits'),
              title: 'Credits',
              subtitle: 'The Lucky7 team, term 2026/27',
              leading: const Icon(Icons.auto_awesome_outlined),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push(Routes.credits),
            ),
            const SizedBox(height: Space.lg),
            AppButton.secondary(
              label: l10n.signOut,
              icon: Icons.logout,
              expand: true,
              onPressed: () async {
                // V29: say so when changes on this phone would be lost.
                final unsent = ref.read(outboxProvider).entries.length;
                final ok = await showConfirmSheet(
                  context,
                  title: unsent > 0
                      ? l10n.signOutPendingTitle
                      : l10n.signOutConfirmTitle,
                  message: unsent > 0
                      ? l10n.signOutPendingBody(unsent)
                      : l10n.signOutConfirmBody,
                  confirmLabel: l10n.signOut,
                  destructive: true,
                );
                if (ok) await ref.read(sessionProvider.notifier).logout();
              },
            ),
            const SizedBox(height: Space.lg),
            Padding(
              padding: const EdgeInsets.all(Space.sm),
              child: Text(
                l10n.moreVersion(appVersion),
                textAlign: TextAlign.center,
                style: context.text.bodySmall,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// V26: quick unlock on/off for this phone. Hidden when the phone has no Face ID,
/// fingerprint or passcode. Turning it on needs one successful check.
class _QuickUnlockTile extends ConsumerStatefulWidget {
  const _QuickUnlockTile();

  @override
  ConsumerState<_QuickUnlockTile> createState() => _QuickUnlockTileState();
}

class _QuickUnlockTileState extends ConsumerState<_QuickUnlockTile> {
  bool? _available;
  bool _enabled = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final lock = ref.read(deviceLockProvider);
    final available = await lock.isAvailable();
    final enabled = await lock.isEnabled();
    if (mounted) {
      setState(() {
        _available = available;
        _enabled = enabled;
      });
    }
  }

  Future<void> _toggle(bool on) async {
    if (_busy) return;
    setState(() => _busy = true);
    final lock = ref.read(deviceLockProvider);
    final reason = context.l10n.quickUnlockEnableReason;
    if (!on || await lock.authenticate(reason)) await lock.setEnabled(on);
    final enabled = await lock.isEnabled();
    if (mounted) {
      setState(() {
        _enabled = enabled;
        _busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_available != true) return const SizedBox.shrink();
    final l10n = context.l10n;
    return AppListTile(
      key: const Key('profile-quick-unlock'),
      title: l10n.quickUnlockTitle,
      subtitle: l10n.quickUnlockSubtitle,
      leading: const Icon(Icons.face_unlock_outlined),
      semanticLabel: l10n.quickUnlockTitle,
      trailing: Switch(value: _enabled, onChanged: _busy ? null : _toggle),
      onTap: _busy ? null : () => _toggle(!_enabled),
    );
  }
}

/// V29: the changes kept on this phone. Always shown (V31): "Everything is saved" when empty.
class _OutboxTile extends ConsumerWidget {
  const _OutboxTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final outbox = ref.watch(outboxProvider);
    final l10n = context.l10n;
    return AppListTile(
      key: const Key('profile-outbox'),
      title: l10n.syncScreenTitle,
      subtitle: outbox.isEmpty
          ? l10n.syncAllSaved
          : outbox.needAttention > 0
          ? l10n.syncBarAttention(outbox.needAttention)
          : l10n.syncBarWaiting(outbox.waiting),
      leading: Icon(
        outbox.needAttention > 0
            ? Icons.error_outline
            : outbox.isEmpty
            ? Icons.cloud_done_outlined
            : Icons.cloud_upload_outlined,
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => context.push(Routes.outbox),
    );
  }
}

/// V31: conflicts waiting for a decision (VP Finance: everyone's; others: their own).
class _ConflictsTile extends ConsumerWidget {
  const _ConflictsTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final open = ref.watch(openConflictCountProvider);
    final l10n = context.l10n;
    return AppListTile(
      key: const Key('profile-conflicts'),
      title: l10n.conflictsTitle,
      subtitle: l10n.conflictsMenuOpen(open),
      leading: Icon(
        Icons.sync_problem_outlined,
        color: open > 0 ? context.colors.warning : null,
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => context.push(Routes.conflicts),
    );
  }
}

/// VP Finance: when the GIS sync last ran and whether the server has it on.
class _SyncTile extends ConsumerWidget {
  const _SyncTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final status = ref.watch(syncStatusProvider).value;
    final last = status?.latest;
    final subtitle = status == null
        ? null
        : !status.enabled
        ? l10n.opsSyncDisabled
        : last == null
        ? l10n.opsSyncNever
        : l10n.opsSyncLast(formatSyncTime(last.startedAt));
    return AppListTile(
      key: const Key('profile-sync'),
      title: l10n.profileSync,
      subtitle: subtitle,
      leading: const Icon(Icons.sync),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => context.go(Routes.operations),
    );
  }
}
