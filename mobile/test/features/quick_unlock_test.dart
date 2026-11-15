import 'dart:async';

// V26 quick unlock: the unlock screen, the one-time offer after a password login,
// and the on/off switch in Profile.
import 'package:finbardo/features/auth/data/session_user_store.dart';
import 'package:finbardo/core/api/app_exception.dart';
import 'package:finbardo/core/api/providers.dart';
import 'package:finbardo/core/config/server_address.dart';
import 'package:finbardo/features/auth/data/auth_api.dart';
import 'package:finbardo/features/auth/data/device_lock.dart';
import 'package:finbardo/features/auth/data/token_store.dart';
import 'package:finbardo/features/auth/domain/session.dart';
import 'package:finbardo/features/auth/domain/user.dart';
import 'package:finbardo/features/auth/presentation/login_screen.dart';
import 'package:finbardo/features/auth/presentation/session_controller.dart';
import 'package:finbardo/features/auth/presentation/unlock_screen.dart';
import 'package:finbardo/features/profile/presentation/profile_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../helpers.dart';
import '../responsive/layout_checks.dart' show settle;

class MockAuthApi extends Mock implements AuthApi {}

const fm = User(
  id: 'u2',
  email: 'fm@x.org',
  fullName: 'Finance Manager',
  role: Role.financeManager,
);

const tokens = Tokens(accessToken: 'a', refreshToken: 'r');

void main() {
  late MockAuthApi api;
  late MemoryTokenStore store;
  late MemoryDeviceLock lock;
  late ProviderContainer c;
  late MemorySessionUserStore users;

  setUp(() {
    api = MockAuthApi();
    store = MemoryTokenStore(tokens);
    lock = MemoryDeviceLock(enabled: true);
    users = MemorySessionUserStore();
    when(() => api.me()).thenAnswer((_) async => fm);
    when(() => api.logout(any())).thenAnswer((_) async {});
  });

  Future<void> pump(
    WidgetTester tester,
    Widget screen, {
    bool restore = false,
  }) async {
    c = ProviderContainer(
      overrides: [
        authApiProvider.overrideWithValue(api),
        tokenStoreProvider.overrideWithValue(store),
        sessionUserStoreProvider.overrideWithValue(users),
        deviceLockProvider.overrideWithValue(lock),
        defaultServerAddressProvider.overrideWithValue(
          Uri.parse('http://10.0.2.2:3000'),
        ),
        serverAddressStoreProvider.overrideWithValue(
          MemoryServerAddressStore(),
        ),
      ],
    );
    addTearDown(c.dispose);
    if (restore) await c.read(sessionProvider.notifier).restore();
    await tester.pumpWidget(
      UncontrolledProviderScope(container: c, child: wrap(screen)),
    );
  }

  group('unlock screen', () {
    testWidgets('asks by itself on open; success signs in', (tester) async {
      await pump(tester, const UnlockScreen(), restore: true);
      await tester.pumpAndSettle();
      expect(lock.prompts, 1);
      expect(c.read(sessionProvider), isA<SignedIn>());
    });

    testWidgets('a failed check shows the message and stays locked', (
      tester,
    ) async {
      lock.succeeds = false;
      await pump(tester, const UnlockScreen(), restore: true);
      await tester.pumpAndSettle();
      expect(lock.prompts, 1);
      expect(
        find.text(
          'Not unlocked. Try again, or sign in with your email and password.',
        ),
        findsOneWidget,
      );
      expect(c.read(sessionProvider), isA<Locked>());
      verifyNever(() => api.me());
    });

    testWidgets('"Use email and password" signs out and clears the tokens', (
      tester,
    ) async {
      lock.succeeds = false;
      await pump(tester, const UnlockScreen(), restore: true);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('unlock.password')));
      await tester.pumpAndSettle();
      expect(c.read(sessionProvider), isA<SignedOut>());
      expect(store.cached, isNull);
      // Quick unlock stays on for the next password login on this phone.
      expect(lock.enabled, isTrue);
    });
  });

  testWidgets(
    'V30: a slow server after the check says so instead of spinning silently',
    (tester) async {
      final answer = Completer<User>();
      when(() => api.me()).thenAnswer((_) => answer.future);
      await pump(tester, const UnlockScreen(), restore: true);
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const Key('unlock.waking')), findsNothing);
      await tester.pump(const Duration(seconds: 3));
      expect(find.byKey(const Key('unlock.waking')), findsOneWidget);
      answer.complete(fm);
      await tester.pumpAndSettle();
      expect(c.read(sessionProvider), isA<SignedIn>());
    },
  );

  testWidgets(
    'V30: signed in before: unlocking opens at once, the server is asked after',
    (tester) async {
      final answer = Completer<User>();
      when(() => api.me()).thenAnswer((_) => answer.future);
      users = MemorySessionUserStore(fm);
      await pump(tester, const UnlockScreen(), restore: true);
      await tester.pump();
      await tester.pump();
      expect(c.read(sessionProvider), isA<SignedIn>());
      answer.complete(fm);
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'V31: unlocked but no server and nothing saved: stays on the unlock screen',
    (tester) async {
      when(() => api.me()).thenThrow(const AppException(AppErrorKind.network));
      await pump(tester, const UnlockScreen(), restore: true);
      await tester.pumpAndSettle();
      expect(c.read(sessionProvider), isA<Locked>());
      expect(find.byKey(const Key('unlock.no-server')), findsOneWidget);
      expect(store.cached, isNotNull); // the session is kept
    },
  );

  group('offer after a password login', () {
    Future<void> logIn(WidgetTester tester) async {
      when(() => api.login(any(), any()))
          .thenAnswer((_) async => const LoginResult(tokens, fm));
      await tester.enterText(find.byKey(const Key('login.email')), 'fm@x.org');
      await tester.enterText(find.byKey(const Key('login.password')), 'pw');
      await tester.tap(find.byKey(const Key('login.submit')));
      await settle(tester);
    }

    testWidgets('accepted: one check, then quick unlock is on', (tester) async {
      store = MemoryTokenStore();
      lock = MemoryDeviceLock();
      await pump(tester, const LoginScreen());
      await logIn(tester);
      expect(find.text('Turn on quick unlock?'), findsOneWidget);
      expect(c.read(sessionProvider), isNot(isA<SignedIn>()));
      await tester.tap(find.text('Turn on'));
      await settle(tester);
      expect(lock.enabled, isTrue);
      expect(lock.prompts, 1);
      expect(c.read(sessionProvider), isA<SignedIn>());
    });

    testWidgets('asked only once per phone', (tester) async {
      store = MemoryTokenStore();
      lock = MemoryDeviceLock(offered: true);
      await pump(tester, const LoginScreen());
      await logIn(tester);
      expect(find.text('Turn on quick unlock?'), findsNothing);
      expect(c.read(sessionProvider), isA<SignedIn>());
      expect(lock.enabled, isFalse);
    });

    testWidgets('not asked when the phone has no Face ID / passcode', (
      tester,
    ) async {
      store = MemoryTokenStore();
      lock = MemoryDeviceLock(available: false);
      await pump(tester, const LoginScreen());
      await logIn(tester);
      expect(find.text('Turn on quick unlock?'), findsNothing);
      expect(c.read(sessionProvider), isA<SignedIn>());
    });

    testWidgets('a wrong password never offers quick unlock', (tester) async {
      store = MemoryTokenStore();
      lock = MemoryDeviceLock();
      when(() => api.login(any(), any()))
          .thenThrow(const AppException(AppErrorKind.unauthorized));
      await pump(tester, const LoginScreen());
      await tester.enterText(find.byKey(const Key('login.email')), 'fm@x.org');
      await tester.enterText(find.byKey(const Key('login.password')), 'bad');
      await tester.tap(find.byKey(const Key('login.submit')));
      await settle(tester);
      expect(find.text('Turn on quick unlock?'), findsNothing);
      expect(lock.offered, isFalse);
    });
  });

  group('Profile switch', () {
    Future<void> pumpProfile(WidgetTester tester) async {
      // Quick unlock off: restore signs in directly, then Profile shows the switch.
      lock.enabled = false;
      await pump(tester, const ProfileScreen(), restore: true);
      await tester.pumpAndSettle();
    }

    testWidgets('turning on needs a passed check; off needs none', (
      tester,
    ) async {
      await pumpProfile(tester);
      final tile = find.byKey(const Key('profile-quick-unlock'));
      await tester.scrollUntilVisible(tile, 200);
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(lock.enabled, isTrue);
      expect(lock.prompts, 1);

      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(lock.enabled, isFalse);
      expect(lock.prompts, 1);
    });

    testWidgets('a failed check leaves it off', (tester) async {
      lock.succeeds = false;
      await pumpProfile(tester);
      final tile = find.byKey(const Key('profile-quick-unlock'));
      await tester.scrollUntilVisible(tile, 200);
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(lock.enabled, isFalse);
    });

    testWidgets('hidden when the phone has no Face ID / passcode', (
      tester,
    ) async {
      lock.available = false;
      await pumpProfile(tester);
      expect(find.byKey(const Key('profile-quick-unlock')), findsNothing);
    });
  });
}
