import 'dart:async';

import 'package:finbardo/core/api/app_exception.dart';
import 'package:finbardo/core/api/providers.dart';
import 'package:finbardo/features/auth/data/auth_api.dart';
import 'package:finbardo/features/auth/data/token_store.dart';
import 'package:finbardo/features/auth/domain/session.dart';
import 'package:finbardo/features/auth/domain/user.dart';
import 'package:finbardo/features/auth/presentation/login_screen.dart';
import 'package:finbardo/features/auth/presentation/session_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../helpers.dart';

class MockAuthApi extends Mock implements AuthApi {}

const user = User(
  id: 'u1',
  email: 'vp.demo@finbardo.local',
  fullName: 'Amira Ben Salah',
  role: Role.vpFinance,
);

void main() {
  late MockAuthApi api;
  late MemoryTokenStore store;
  late ProviderContainer container;

  Future<void> pump(WidgetTester tester) async {
    container = ProviderContainer(
      overrides: [
        authApiProvider.overrideWithValue(api),
        tokenStoreProvider.overrideWithValue(store),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: wrap(const LoginScreen()),
      ),
    );
  }

  Finder field(String key) => find.byKey(Key(key));

  setUp(() {
    api = MockAuthApi();
    store = MemoryTokenStore();
  });

  testWidgets('shows validation messages under the fields', (tester) async {
    await pump(tester);
    await tester.tap(field('login.submit'));
    await tester.pump();
    expect(find.text('Enter your email'), findsOneWidget);
    expect(find.text('Enter your password'), findsOneWidget);

    await tester.enterText(field('login.email'), 'not-an-email');
    await tester.tap(field('login.submit'));
    await tester.pump();
    expect(find.text('Enter a valid email address'), findsOneWidget);
    verifyNever(() => api.login(any(), any()));
  });

  testWidgets(
    'loading state disables the button, then signs in and stores tokens',
    (tester) async {
      final pending = Completer<LoginResult>();
      when(() => api.login(any(), any())).thenAnswer((_) => pending.future);
      await pump(tester);

      await tester.enterText(field('login.email'), 'vp.demo@finbardo.local');
      await tester.enterText(field('login.password'), 'demo-password-2026');
      await tester.tap(field('login.submit'));
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.tap(field('login.submit'));
      await tester.pump();
      verify(() => api.login('vp.demo@finbardo.local', 'demo-password-2026'))
          .called(1);

      pending.complete(
        const LoginResult(Tokens(accessToken: 'a', refreshToken: 'r'), user),
      );
      await tester.pumpAndSettle();
      expect(container.read(sessionProvider), isA<SignedIn>());
      expect(store.cached?.refreshToken, 'r');
    },
  );

  testWidgets('wrong password shows a readable error and stays signed out', (
    tester,
  ) async {
    when(() => api.login(any(), any())).thenThrow(
      const AppException(
        AppErrorKind.unauthorized,
        serverMessage: 'Invalid email or password',
      ),
    );
    await pump(tester);
    await tester.enterText(field('login.email'), 'vp.demo@finbardo.local');
    await tester.enterText(field('login.password'), 'wrong');
    await tester.tap(field('login.submit'));
    await tester.pumpAndSettle();
    expect(find.text('Invalid email or password.'), findsOneWidget);
    expect(container.read(sessionProvider), isNot(isA<SignedIn>()));
    expect(store.cached, isNull);
  });
}
