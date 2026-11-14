import 'package:finbardo/core/api/app_exception.dart';
import 'package:finbardo/core/api/providers.dart';
import 'package:finbardo/features/auth/data/auth_api.dart';
import 'package:finbardo/features/auth/data/device_lock.dart';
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

  setUp(() {
    api = MockAuthApi();
    store = MemoryTokenStore(const Tokens(accessToken: 'a', refreshToken: 'r'));
    lock = MemoryDeviceLock();
    c = ProviderContainer(
      overrides: [
        authApiProvider.overrideWithValue(api),
        tokenStoreProvider.overrideWithValue(store),
        deviceLockProvider.overrideWithValue(lock),
      ],
    );
    addTearDown(c.dispose);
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
      final ok = await c.read(sessionProvider.notifier).unlock('Unlock');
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
        final ok = await c.read(sessionProvider.notifier).unlock('Unlock');
        expect(ok, isFalse);
        expect(c.read(sessionProvider), isA<Locked>());
        expect(store.cached, isNotNull);
        verifyNever(() => api.me());
      },
    );

    test('unlock when not Locked does nothing (no prompt)', () async {
      when(() => api.me()).thenAnswer((_) async => fm);
      await c.read(sessionProvider.notifier).restore();
      expect(await c.read(sessionProvider.notifier).unlock('Unlock'), isFalse);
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
