import 'dart:async';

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
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../helpers.dart';
import '../responsive/layout_checks.dart' show settle;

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

  late MemoryServerAddressStore addressStore;
  Uri? defaultAddress;
  late List<Uri> checked;
  bool healthy = true;

  Future<void> pump(WidgetTester tester) async {
    container = ProviderContainer(
      overrides: [
        authApiProvider.overrideWithValue(api),
        tokenStoreProvider.overrideWithValue(store),
        sessionUserStoreProvider.overrideWithValue(MemorySessionUserStore()),
        // V26: no Face ID / passcode here, so no quick-unlock offer after login.
        deviceLockProvider.overrideWithValue(
          MemoryDeviceLock(available: false),
        ),
        defaultServerAddressProvider.overrideWithValue(defaultAddress),
        serverAddressStoreProvider.overrideWithValue(addressStore),
        serverCheckProvider.overrideWithValue((uri) async {
          checked.add(uri);
          return healthy;
        }),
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
    addressStore = MemoryServerAddressStore();
    defaultAddress = Uri.parse('http://10.0.2.2:3000');
    checked = [];
    healthy = true;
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

  group('debug-only server address', () {
    testWidgets('shows the default address under the sign-in button', (
      tester,
    ) async {
      await pump(tester);
      expect(find.text('Server: http://10.0.2.2:3000'), findsOneWidget);
    });

    testWidgets('without any address, sign-in asks for one first', (
      tester,
    ) async {
      defaultAddress = null;
      await pump(tester);
      expect(find.text('Server: not set'), findsOneWidget);
      await tester.enterText(field('login.email'), 'vp.demo@finbardo.local');
      await tester.enterText(field('login.password'), 'demo-password-2026');
      await tester.tap(field('login.submit'));
      await settle(tester);
      expect(
        find.text('Set the server address first: tap Change below.'),
        findsOneWidget,
      );
      verifyNever(() => api.login(any(), any()));
    });

    testWidgets('rejects an invalid address', (tester) async {
      await pump(tester);
      await tester.tap(field('login.server'));
      await settle(tester);
      await tester.enterText(field('server-address-field'), 'ftp://nope');
      await tester.tap(field('server-address-save'));
      await settle(tester);
      expect(
        find.text('Enter an address like http://192.168.1.20:3000'),
        findsOneWidget,
      );
      expect(addressStore.value, isNull);
    });

    testWidgets('tests the connection and reports the result', (tester) async {
      healthy = false;
      await pump(tester);
      await tester.tap(field('login.server'));
      await settle(tester);
      await tester.enterText(
        field('server-address-field'),
        '192.168.1.20:3000',
      );
      await tester.ensureVisible(field('server-address-test'));
      await tester.tap(field('server-address-test'));
      await settle(tester);
      expect(checked, [Uri.parse('http://192.168.1.20:3000')]);
      expect(find.textContaining("Can't reach the server"), findsOneWidget);
    });

    testWidgets('saves the address, rebuilds the API base URL, then resets', (
      tester,
    ) async {
      await pump(tester);
      await tester.tap(field('login.server'));
      await settle(tester);
      await tester.enterText(
        field('server-address-field'),
        '192.168.1.20:3000',
      );
      await tester.tap(field('server-address-save'));
      await settle(tester);
      expect(addressStore.value, 'http://192.168.1.20:3000');
      expect(
        container.read(apiBaseUrlProvider),
        Uri.parse('http://192.168.1.20:3000'),
      );
      expect(find.text('Server: http://192.168.1.20:3000'), findsOneWidget);
      // The "saved" message covers the bottom of a short screen: close it first.
      tester
          .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))
          .removeCurrentSnackBar();
      await tester.pump();

      await tester.tap(field('login.server'));
      await settle(tester);
      await tester.ensureVisible(field('server-address-reset'));
      await tester.tap(field('server-address-reset'));
      await settle(tester);
      expect(addressStore.value, isNull);
      expect(container.read(apiBaseUrlProvider), defaultAddress);
    });
  });
}
