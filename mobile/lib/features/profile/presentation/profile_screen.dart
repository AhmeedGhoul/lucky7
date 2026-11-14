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
import '../../auth/domain/user.dart';
import '../../auth/presentation/session_controller.dart';
import '../../operations/presentation/operations_providers.dart';
import '../../operations/presentation/operations_widgets.dart';

const appVersion = '0.1.0';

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
      appBar: AppBar(title: AppBarTitle(l10n.profileTitle)),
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
            const SizedBox(height: Space.lg),
            AppButton.secondary(
              label: l10n.signOut,
              icon: Icons.logout,
              expand: true,
              onPressed: () async {
                final ok = await showConfirmSheet(
                  context,
                  title: l10n.signOutConfirmTitle,
                  message: l10n.signOutConfirmBody,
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
