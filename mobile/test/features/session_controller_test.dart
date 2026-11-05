import 'package:finbardo/core/api/app_exception.dart';
import 'package:finbardo/core/api/providers.dart';
import 'package:finbardo/features/auth/data/auth_api.dart';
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

  setUp(() {
    api = MockAuthApi();
    store = MemoryTokenStore(const Tokens(accessToken: 'a', refreshToken: 'r'));
    c = ProviderContainer(
      overrides: [
        authApiProvider.overrideWithValue(api),
        tokenStoreProvider.overrideWithValue(store),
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
}
