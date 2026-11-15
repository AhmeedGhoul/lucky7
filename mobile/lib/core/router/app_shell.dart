import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../l10n/l10n.dart';
import '../layout/breakpoints.dart';
import '../offline/connection_banner.dart';
import '../offline/sync_screen.dart';
import '../refresh/refresh_all.dart';
import '../widgets/app_navigation_bar.dart';

/// Navigation with 5 tabs (Home, Transactions, Operations, Treasury, People): a bottom bar on phones, a side rail on wide screens (≥ 600 dp).
/// Each tab keeps its own stack and scroll position.
/// Back: pops inside the tab first (handled by go_router); on another tab's root it goes
/// to Dashboard; on Dashboard's root it leaves the app.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  void _select(BuildContext context, int index) {
    // A light tick when the tab actually changes.
    if (index != shell.currentIndex) {
      HapticFeedback.selectionClick();
      // Fresh numbers on every tab, without pulling to refresh.
      refreshAllWith(ProviderScope.containerOf(context).invalidate);
    }
    shell.goBranch(index, initialLocation: index == shell.currentIndex);
  }

  static List<AppDestination> destinations(AppLocalizations l10n) => [
    AppDestination(
      icon: Icons.space_dashboard_outlined,
      selectedIcon: Icons.space_dashboard,
      label: l10n.tabDashboard,
    ),
    AppDestination(
      icon: Icons.receipt_long_outlined,
      selectedIcon: Icons.receipt_long,
      label: l10n.tabTransactions,
    ),
    AppDestination(
      icon: Icons.flight_takeoff_outlined,
      selectedIcon: Icons.flight_takeoff,
      label: l10n.tabOperations,
    ),
    AppDestination(
      icon: Icons.account_balance_outlined,
      selectedIcon: Icons.account_balance,
      label: l10n.tabTreasury,
    ),
    AppDestination(
      icon: Icons.people_outline,
      selectedIcon: Icons.people,
      label: l10n.tabPeople,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final items = destinations(context.l10n);
    final rail = context.isMedium;
    return PopScope(
      canPop: shell.currentIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) shell.goBranch(0);
      },
      child: Scaffold(
        body: rail
            ? SafeArea(
                right: false,
                child: Row(
                  children: [
                    NavigationRail(
                      selectedIndex: shell.currentIndex,
                      onDestinationSelected: (i) => _select(context, i),
                      labelType: NavigationRailLabelType.all,
                      destinations: [
                        for (final d in items)
                          NavigationRailDestination(
                            icon: Icon(d.icon),
                            selectedIcon: Icon(d.selectedIcon),
                            label: Text(d.label, maxLines: 1),
                          ),
                      ],
                    ),
                    const VerticalDivider(width: 1),
                    Expanded(
                      child: Column(
                        children: [
                          Expanded(child: shell),
                          const ConnectionBanner(),
                          const OutboxBar(),
                        ],
                      ),
                    ),
                  ],
                ),
              )
            // V29: the offline / waking-up bar sits just above the tabs.
            : Column(
                children: [
                  Expanded(child: shell),
                  const ConnectionBanner(),
                  const OutboxBar(),
                ],
              ),
        bottomNavigationBar: rail
            ? null
            : AppNavigationBar(
                destinations: items,
                selectedIndex: shell.currentIndex,
                onSelected: (i) => _select(context, i),
              ),
      ),
    );
  }
}
