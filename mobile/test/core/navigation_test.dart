import 'package:finbardo/core/l10n/l10n.dart';
import 'package:finbardo/core/router/app_router.dart';
import 'package:finbardo/core/router/routes.dart';
import 'package:finbardo/core/theme/app_theme.dart';
import 'package:finbardo/core/widgets/app_navigation_bar.dart';
import 'package:finbardo/features/auth/domain/session.dart';
import 'package:finbardo/features/auth/domain/user.dart';
import 'package:finbardo/features/auth/presentation/session_controller.dart';
import 'package:finbardo/features/dashboard/presentation/dashboard_screen.dart';
import 'package:finbardo/features/operations/presentation/operations_screen.dart';
import 'package:finbardo/features/operations/presentation/participant_screen.dart';
import 'package:finbardo/features/profile/presentation/profile_screen.dart';
import 'package:finbardo/features/reports/presentation/pnl_screen.dart';
import 'package:finbardo/features/reports/data/reports_api.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../features/operations/fixtures.dart';
import '../features/reports/fixtures.dart';
import '../features/transactions/fixtures.dart';

class _Session extends SessionController {
  _Session(this.user);
  final User user;
  @override
  SessionState build() => SignedIn(user);
  @override
  Future<bool> restore({bool waitForServer = true}) async => true;
}

Future<GoRouter> pumpApp(WidgetTester t, {User user = fm}) async {
  t.view.physicalSize = const Size(400, 900);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final container = ProviderContainer(
    overrides: [
      ...operationsOverrides(FakeOperationsApi(), user: user),
      reportsApiProvider.overrideWithValue(FakeReportsApi()),
      sessionProvider.overrideWith(() => _Session(user)),
    ],
  );
  addTearDown(container.dispose);
  final router = container.read(routerProvider);
  await t.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        theme: AppTheme.light(),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      ),
    ),
  );
  await t.pumpAndSettle();
  return router;
}

String location(GoRouter r) =>
    r.routerDelegate.currentConfiguration.uri.toString();

void main() {
  group('Navigation (analysis §6)', () {
    testWidgets('5 tabs: Home, Transactions, Operations, Treasury, People', (
      t,
    ) async {
      await pumpApp(t);
      final bar = t.widget<AppNavigationBar>(find.byType(AppNavigationBar));
      expect(bar.destinations.map((d) => d.label), [
        'Home',
        'Transactions',
        'Operations',
        'Treasury',
        'People',
      ]);
      expect(find.text('More'), findsNothing);
      await t.tap(find.text('Operations'));
      await t.pumpAndSettle();
      expect(find.byType(OperationsScreen), findsOneWidget);
    });

    testWidgets('a row opens the participant inside the Operations tab', (
      t,
    ) async {
      final router = await pumpApp(t);
      router.go(Routes.operations);
      await t.pumpAndSettle();
      // The oGTe participant is under the oGT tab (V11: the list opens on GV).
      await t.tap(find.textContaining('oGT'));
      await t.pumpAndSettle();
      await t.tap(find.text('Test Participant Three'));
      await t.pumpAndSettle();
      expect(find.byType(ParticipantScreen), findsOneWidget);
    });

    testWidgets('Profile → P&L report opens without a navigator crash', (
      t,
    ) async {
      // The real path: Home → avatar → Profile → P&L report.
      await pumpApp(t);
      await t.tap(find.byKey(const Key('open-profile')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('more-pnl')));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(find.byType(PnlScreen), findsOneWidget);
    });

    testWidgets('the avatar on Home opens the profile', (t) async {
      await pumpApp(t);
      expect(find.byType(DashboardScreen), findsOneWidget);
      await t.tap(find.byKey(const Key('open-profile')));
      await t.pumpAndSettle();
      expect(find.byType(ProfileScreen), findsOneWidget);
      // VP-only entries are hidden for a Finance Manager.
      expect(find.text('Users'), findsNothing);
      expect(find.byKey(const Key('profile-sync')), findsNothing);
    });

    testWidgets('VP sees Users and the sync status on the profile', (t) async {
      final router = await pumpApp(t, user: vp);
      router.go(Routes.profile);
      await t.pumpAndSettle();
      expect(find.text('Users'), findsOneWidget);
      expect(find.byKey(const Key('profile-sync')), findsOneWidget);
    });

    testWidgets('old /more links land on the profile', (t) async {
      final router = await pumpApp(t);
      router.go('/more');
      await t.pumpAndSettle();
      expect(find.byType(ProfileScreen), findsOneWidget);
      expect(location(router), Routes.profile);
    });
  });
}
