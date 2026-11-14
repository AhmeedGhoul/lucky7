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

const viewer = SignedIn(
  User(id: '3', email: 'v@x.org', fullName: 'Viewer', role: Role.viewer),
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

  test('the old "More" tab redirects to the profile (analysis §6)', () {
    expect(r(fm, Routes.legacyMore), Routes.profile);
    expect(r(vp, '/more/users'), Routes.users);
    expect(r(fm, '/more/sync'), '${Routes.profile}/sync');
    expect(r(fm, Routes.profile), isNull);
    // The redirect target is then checked like any other route.
    expect(r(fm, Routes.users), Routes.dashboard);
  });

  test('Operations is open to both roles', () {
    expect(r(fm, Routes.operations), isNull);
    expect(r(fm, Routes.participant('x')), isNull);
    expect(r(vp, Routes.operations), isNull);
  });

  test(
    'V15: a Viewer never opens a form that changes data, but reads everything',
    () {
      for (final form in [
        Routes.transactionNew,
        Routes.transactionEdit('t1'),
        Routes.treasuryOperation('transfer'),
        Routes.reconciliationNew,
      ]) {
        expect(r(viewer, form), Routes.dashboard, reason: form);
        expect(r(fm, form), isNull, reason: form);
      }
      for (final read in [
        Routes.transactions,
        Routes.transaction('t1'),
        Routes.treasury,
        Routes.treasuryActivity,
        Routes.operations,
        Routes.people,
        Routes.approvals,
      ]) {
        expect(r(viewer, read), isNull, reason: read);
      }
      expect(r(viewer, Routes.users), Routes.dashboard); // VP only
    },
  );

  test('V26 locked → unlock screen from anywhere, stays on it', () {
    for (final loc in [
      Routes.splash,
      Routes.login,
      Routes.dashboard,
      Routes.pnl,
    ]) {
      expect(r(const Locked(), loc), Routes.unlock, reason: loc);
    }
    expect(r(const Locked(), Routes.unlock), isNull);
  });

  test('V26 unlock screen is left once signed in or signed out', () {
    expect(r(vp, Routes.unlock), Routes.dashboard);
    expect(r(viewer, Routes.unlock), Routes.dashboard);
    expect(r(const SignedOut(), Routes.unlock), Routes.login);
  });
}
