import 'package:finbardo/core/config/features.dart';
import 'package:finbardo/core/l10n/l10n.dart';
import 'package:finbardo/core/theme/app_theme.dart';
import 'package:finbardo/features/auth/domain/user.dart';
import 'package:finbardo/features/auth/presentation/session_controller.dart';
import 'package:finbardo/features/reports/data/reports_api.dart';
import 'package:finbardo/features/transactions/presentation/transaction_providers.dart';
import 'package:finbardo/features/treasury/data/treasury_api.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../transactions/fixtures.dart' show fm;
import '../treasury/fixtures.dart';
import 'fixtures.dart';

/// Pumps [child] at "/" in a minimal router. Any navigation lands on a page that prints
/// the location ("route: /x"), so tests can check where a tap leads.
Future<ProviderContainer> pumpRouted(
  WidgetTester tester,
  Widget child, {
  FakeReportsApi? api,
  User user = fm,
  Features features = const Features(),
}) async {
  // Tall screen: the whole page is built (ListView is lazy).
  tester.view.physicalSize = const Size(900, 4000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final container = ProviderContainer(
    overrides: [
      reportsApiProvider.overrideWithValue(api ?? FakeReportsApi()),
      treasuryApiProvider.overrideWithValue(FakeTreasuryApi()),
      currentUserProvider.overrideWithValue(user),
      isVpProvider.overrideWithValue(user.isVp),
      clockProvider.overrideWithValue(() => DateTime(2026, 11, 5, 10)),
      featuresProvider.overrideWithValue(features),
    ],
  );
  addTearDown(container.dispose);
  final router = GoRouter(
    routes: [GoRoute(path: '/', builder: (_, _) => child)],
    errorBuilder: (_, s) => Scaffold(body: Text('route: ${s.uri}')),
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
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
  await tester.pumpAndSettle();
  return container;
}

Future<void> tapKey(WidgetTester t, String key) async {
  await t.ensureVisible(find.byKey(Key(key)));
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

Finder inKey(String key, Finder f) =>
    find.descendant(of: find.byKey(Key(key)), matching: f);

Finder routeText(String location) => find.text('route: $location');
