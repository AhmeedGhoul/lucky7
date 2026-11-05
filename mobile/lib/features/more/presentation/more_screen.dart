import 'package:flutter/foundation.dart';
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

const appVersion = '0.1.0';

String roleLabel(AppLocalizations l10n, Role role) => switch (role) {
  Role.vpFinance => l10n.roleVpFinance,
  Role.financeManager => l10n.roleFinanceManager,
};

class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final user = ref.watch(currentUserProvider);
    final isVp = ref.watch(isVpProvider);

    return Scaffold(
      appBar: AppBar(title: AppBarTitle(l10n.tabMore)),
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
              onTap: () => context.push(Routes.pnl),
            ),
            if (isVp)
              AppListTile(
                title: l10n.moreUsers,
                leading: const Icon(Icons.manage_accounts_outlined),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push(Routes.users),
              ),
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
            // Hidden entry to the design system screen: long-press the version (debug builds only).
            GestureDetector(
              onLongPress: kDebugMode
                  ? () => context.push(Routes.designSystem)
                  : null,
              child: Padding(
                padding: const EdgeInsets.all(Space.sm),
                child: Text(
                  l10n.moreVersion(appVersion),
                  textAlign: TextAlign.center,
                  style: context.text.bodySmall,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
