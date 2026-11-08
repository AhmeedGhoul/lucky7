import 'package:finbardo/core/router/guards.dart';
import 'package:finbardo/core/router/routes.dart';
import 'package:finbardo/features/auth/domain/session.dart';
import 'package:finbardo/features/auth/domain/user.dart';
import 'package:flutter_test/flutter_test.dart';

const vp = SignedIn(
  User(id: '1', email: 'vp@x.org', fullName: 'VP', role: Role.vpFinance),
);
const fm = SignedIn(
  User(id: '2', email: 'fm@x.org', fullName: 'FM', role: Role.financeManager),
);

String? r(SessionState s, String loc, {bool debug = true}) =>
    redirectFor(s, loc, debugMode: debug);

void main() {
  test('session unknown → splash', () {
    expect(r(const SessionUnknown(), Routes.dashboard), Routes.splash);
    expect(r(const SessionUnknown(), Routes.splash), isNull);
  });

  test('signed out → login, from anywhere', () {
    for (final loc in [
      Routes.splash,
      Routes.dashboard,
      Routes.transaction('x'),
      Routes.users,
    ]) {
      expect(r(const SignedOut(), loc), Routes.login, reason: loc);
    }
    expect(r(const SignedOut(), Routes.login), isNull);
  });

  test('signed in never sees login or splash', () {
    expect(r(fm, Routes.login), Routes.dashboard);
    expect(r(fm, Routes.splash), Routes.dashboard);
    expect(r(fm, Routes.transaction('abc')), isNull);
  });

  test('VP-only routes', () {
    expect(r(vp, Routes.users), isNull);
    expect(r(fm, Routes.users), Routes.dashboard);
    expect(r(fm, '${Routes.users}/123'), Routes.dashboard);
  });

  test('design system only in debug builds', () {
    expect(r(fm, Routes.designSystem), isNull);
    expect(r(fm, Routes.designSystem, debug: false), Routes.profile);
  });

  test('the old "More" tab redirects to the profile (analysis §6)', () {
    expect(r(fm, Routes.legacyMore), Routes.profile);
    expect(r(vp, '/more/users'), Routes.users);
    expect(r(fm, '/more/design-system'), Routes.designSystem);
    expect(r(fm, Routes.profile), isNull);
    // The redirect target is then checked like any other route.
    expect(r(fm, Routes.users), Routes.dashboard);
  });

  test('Operations is open to both roles', () {
    expect(r(fm, Routes.operations), isNull);
    expect(r(fm, Routes.participant('x')), isNull);
    expect(r(vp, Routes.operations), isNull);
  });
}
