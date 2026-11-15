import 'dart:async';

import 'package:finbardo/core/api/app_exception.dart';
import 'package:finbardo/core/api/providers.dart';
import 'package:finbardo/core/offline/offline_providers.dart';
import 'package:finbardo/core/offline/response_cache.dart';
import 'package:finbardo/features/auth/data/auth_api.dart';

import 'package:finbardo/features/auth/data/device_lock.dart';
import 'package:finbardo/features/auth/data/session_user_store.dart';
import 'package:finbardo/features/auth/data/token_store.dart';
import 'package:finbardo/features/auth/domain/session.dart';
import 'package:finbardo/features/auth/domain/user.dart';
import 'package:finbardo/features/auth/presentation/session_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockAuthApi extends Mock implements AuthApi {}

const fm = User(
  id: 'u2',
  email: 'fm.demo@finbardo.local',
  fullName: 'Youssef Trabelsi',
  role: Role.financeManager,
);

void main() {
  late MockAuthApi api;
  late MemoryTokenStore store;
  late ProviderContainer c;
  late MemoryDeviceLock lock;
  late MemoryResponseCache saved;
  late MemorySessionUserStore users;

  setUp(() {
    saved = MemoryResponseCache();
    users = MemorySessionUserStore();
    api = MockAuthApi();
    store = MemoryTokenStore(const Tokens(accessToken: 'a', refreshToken: 'r'));
    lock = MemoryDeviceLock();
    c = ProviderContainer(
      overrides: [
        authApiProvider.overrideWithValue(api),
        tokenStoreProvider.overrideWithValue(store),
        deviceLockProvider.overrideWithValue(lock),
        responseCacheProvider.overrideWithValue(saved),
        sessionUserStoreProvider.overrideWithValue(users),
      ],
    );
    addTearDown(c.dispose);
  });

  group('V30 open at once', () {
    test('signed in before on this phone: opens as that user without waiting for the server', () async {
      users.user = fm;
      final answer = Completer<User>();
      when(() => api.me())
          .thenAnswer((_) => answer.future); // the server is asleep
      final opened = await c.read(sessionProvider.notifier).restore();
      expect(opened, isTrue);
      expect(c.read(currentUserProvider)?.id, fm.id);

      // The server's answer replaces the stored user (e.g. a new role).
      const promoted = User(
        id: 'u2',
        email: 'fm.demo@finbardo.local',
        fullName: 'Youssef Trabelsi',
        role: Role.vpFinance,
      );
      answer.complete(promoted);
      await Future<void>.delayed(Duration.zero);
      expect(c.read(isVpProvider), isTrue);
      expect(users.user?.role, Role.vpFinance);
    });

    test(
      'the server says the session is over: signed out, nothing kept',
      () async {
        users.user = fm;
        when(() => api.me())
            .thenThrow(const AppException(AppErrorKind.unauthorized));
        await c.read(sessionProvider.notifier).restore();
        await Future<void>.delayed(Duration.zero);
        expect(c.read(sessionProvider), isA<SignedOut>());
        expect(store.cached, isNull);
        expect(users.user, isNull);
      },
    );

    test('offline: stays signed in from the phone', () async {
      users.user = fm;
      when(() => api.me()).thenThrow(const AppException(AppErrorKind.network));
      await c.read(sessionProvider.notifier).restore();
      await Future<void>.delayed(Duration.zero);
      expect(c.read(sessionProvider), isA<SignedIn>());
      expect(store.cached, isNotNull);
    });

    test('a password login stores the user; sign-out removes it', () async {
      when(() => api.login(any(), any())).thenAnswer(
        (_) async =>
            const LoginResult(Tokens(accessToken: 'a', refreshToken: 'r'), fm),
      );
      when(() => api.logout(any())).thenAnswer((_) async {});
      await c.read(sessionProvider.notifier).login('fm@x.org', 'pw');
      expect(users.user?.id, fm.id);
      await c.read(sessionProvider.notifier).logout();
      expect(users.user, isNull);
    });
  });

  group('V29 offline', () {
    final copy = CachedResponse(
      status: 200,
      body: '{}',
      savedAt: DateTime(2026, 11, 15),
    );

    test('server out of reach and nothing saved: stays unknown, tokens kept, so the splash waits', () async {
      when(() => api.me()).thenThrow(const AppException(AppErrorKind.network));
      final opened = await c.read(sessionProvider.notifier).restore();
      expect(opened, isFalse);
      expect(c.read(sessionProvider), isA<SessionUnknown>());
      expect(store.cached, isNotNull);
    });

    test('"Continue anyway": goes to the login but keeps the tokens', () async {
      when(() => api.me()).thenThrow(const AppException(AppErrorKind.timeout));
      final opened = await c
          .read(sessionProvider.notifier)
          .restore(waitForServer: false);
      expect(opened, isTrue);
      expect(c.read(sessionProvider), isA<SignedOut>());
      expect(store.cached, isNotNull);
    });

    test('sign-out deletes the saved copy', () async {
      when(() => api.me()).thenAnswer((_) async => fm);
      when(() => api.logout(any())).thenAnswer((_) async {});
      await saved.write('k', copy);
      await c.read(sessionProvider.notifier).restore();
      await c.read(sessionProvider.notifier).logout();
      expect(saved.entries, isEmpty);
    });

    test("a new login never shows the previous session's saved copy", () async {
      await saved.write('k', copy);
      when(() => api.login(any(), any())).thenAnswer(
        (_) async => const LoginResult(
          Tokens(accessToken: 'a2', refreshToken: 'r2'),
          fm,
        ),
      );
      await c.read(sessionProvider.notifier).login('fm@x.org', 'pw');
      expect(saved.entries, isEmpty);
      expect(c.read(sessionProvider), isA<SignedIn>());
    });
  });

  test('restore with a stored token calls /me and signs in', () async {
    when(() => api.me()).thenAnswer((_) async => fm);
    await c.read(sessionProvider.notifier).restore();
    expect(c.read(currentUserProvider)?.email, 'fm.demo@finbardo.local');
    expect(c.read(isVpProvider), isFalse);
  });

  test('restore without a token → signed out, no network call', () async {
    await store.clear();
    await c.read(sessionProvider.notifier).restore();
    expect(c.read(sessionProvider), isA<SignedOut>());
    verifyNever(() => api.me());
  });

  test('restore rejected by the server clears the tokens', () async {
    when(() => api.me())
        .thenThrow(const AppException(AppErrorKind.unauthorized));
    await c.read(sessionProvider.notifier).restore();
    expect(c.read(sessionProvider), isA<SignedOut>());
    expect(store.cached, isNull);
  });

  test('logout clears tokens even when the server is unreachable', () async {
    when(() => api.me()).thenAnswer((_) async => fm);
    when(() => api.logout(any()))
        .thenThrow(const AppException(AppErrorKind.network));
    await c.read(sessionProvider.notifier).restore();
    await c.read(sessionProvider.notifier).logout();
    expect(c.read(sessionProvider), isA<SignedOut>());
    expect(store.cached, isNull);
  });

  test('sessionExpired moves a signed-in user to SignedOut(expired)', () async {
    when(() => api.me()).thenAnswer((_) async => fm);
    await c.read(sessionProvider.notifier).restore();
    c.read(sessionProvider.notifier).sessionExpired();
    final s = c.read(sessionProvider);
    expect(s, isA<SignedOut>().having((s) => s.expired, 'expired', isTrue));
  });

  group('V26 quick unlock', () {
    test('quick unlock on + stored token → Locked, no network call', () async {
      lock.enabled = true;
      await c.read(sessionProvider.notifier).restore();
      expect(c.read(sessionProvider), isA<Locked>());
      expect(c.read(currentUserProvider), isNull);
      verifyNever(() => api.me());
    });

    test(
      'quick unlock on but no stored token → SignedOut (password login)',
      () async {
        lock.enabled = true;
        await store.clear();
        await c.read(sessionProvider.notifier).restore();
        expect(c.read(sessionProvider), isA<SignedOut>());
        expect(lock.prompts, 0);
      },
    );

    test('unlock: a passed check resumes the stored session', () async {
      lock.enabled = true;
      when(() => api.me()).thenAnswer((_) async => fm);
      await c.read(sessionProvider.notifier).restore();
      final ok =
          await c.read(sessionProvider.notifier).unlock('Unlock') ==
          UnlockResult.unlocked;
      expect(ok, isTrue);
      expect(lock.prompts, 1);
      expect(c.read(currentUserProvider)?.email, fm.email);
    });

    test(
      'unlock: a failed or cancelled check stays Locked, keeps the tokens',
      () async {
        lock
          ..enabled = true
          ..succeeds = false;
        await c.read(sessionProvider.notifier).restore();
        final ok =
            await c.read(sessionProvider.notifier).unlock('Unlock') ==
            UnlockResult.unlocked;
        expect(ok, isFalse);
        expect(c.read(sessionProvider), isA<Locked>());
        expect(store.cached, isNotNull);
        verifyNever(() => api.me());
      },
    );

    test('unlock when not Locked does nothing (no prompt)', () async {
      when(() => api.me()).thenAnswer((_) async => fm);
      await c.read(sessionProvider.notifier).restore();
      expect(
        await c.read(sessionProvider.notifier).unlock('Unlock'),
        UnlockResult.notUnlocked,
      );
      expect(lock.prompts, 0);
    });

    test('quick unlock off → restore signs in directly, no prompt', () async {
      when(() => api.me()).thenAnswer((_) async => fm);
      await c.read(sessionProvider.notifier).restore();
      expect(c.read(sessionProvider), isA<SignedIn>());
      expect(lock.prompts, 0);
    });

    test(
      'login runs beforeEnter after saving tokens, before SignedIn',
      () async {
        await store.clear();
        when(() => api.login(any(), any())).thenAnswer(
          (_) async => const LoginResult(
            Tokens(accessToken: 'a2', refreshToken: 'r2'),
            fm,
          ),
        );
        SessionState? during;
        Tokens? tokensDuring;
        await c
            .read(sessionProvider.notifier)
            .login(
              'fm@x.org',
              'pw',
              beforeEnter: () async {
                during = c.read(sessionProvider);
                tokensDuring = store.cached;
              },
            );
        expect(during, isNot(isA<SignedIn>()));
        expect(tokensDuring?.refreshToken, 'r2');
        expect(c.read(sessionProvider), isA<SignedIn>());
      },
    );
  });
}
