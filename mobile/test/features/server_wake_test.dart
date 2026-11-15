// V28: wait for the sleeping online server before using the session.
import 'dart:async';

import 'package:finbardo/features/auth/data/session_user_store.dart';
import 'package:finbardo/core/api/providers.dart';
import 'package:finbardo/core/api/server_wake.dart';
import 'package:finbardo/core/config/server_address.dart';
import 'package:finbardo/features/auth/data/token_store.dart';
import 'package:finbardo/features/auth/domain/session.dart';
import 'package:finbardo/features/auth/presentation/session_controller.dart';
import 'package:finbardo/features/auth/presentation/splash_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

/// Counts restore() calls instead of reading tokens.
class CountingSession extends SessionController {
  CountingSession({this.opensAtOnce = true});

  /// What restore() answers while waiting is allowed: false = nothing saved to open with.
  final bool opensAtOnce;
  int restores = 0;
  final waits = <bool>[];
  @override
  SessionState build() => const SessionUnknown();
  @override
  Future<bool> restore({bool waitForServer = true}) async {
    restores++;
    waits.add(waitForServer);
    return !waitForServer || opensAtOnce;
  }
}

final base = Uri.parse('https://lucky7.example.com');

void main() {
  group('wakeServer', () {
    test('server already up: one check, true', () async {
      var checks = 0;
      final up = await wakeServer(
        check: (_) async => ++checks > 0,
        base: base,
        config: const ServerWakeConfig(pause: Duration.zero),
      );
      expect(up, isTrue);
      expect(checks, 1);
    });

    test('sleeping server: keeps asking until it answers', () async {
      var checks = 0;
      final up = await wakeServer(
        check: (_) async => ++checks >= 4,
        base: base,
        config: const ServerWakeConfig(pause: Duration.zero),
      );
      expect(up, isTrue);
      expect(checks, 4);
    });

    test('gives up after maxWait and returns false', () async {
      var t = DateTime(2026, 11, 14, 12);
      var checks = 0;
      final up = await wakeServer(
        check: (_) async {
          checks++;
          t = t.add(const Duration(seconds: 30)); // each check "takes" 30 s
          return false;
        },
        base: base,
        config: const ServerWakeConfig(
          maxWait: Duration(seconds: 90),
          pause: Duration.zero,
        ),
        now: () => t,
      );
      expect(up, isFalse);
      expect(checks, 3);
    });

    test('checks the given server address', () async {
      Uri? asked;
      await wakeServer(
        check: (u) async {
          asked = u;
          return true;
        },
        base: base,
        config: const ServerWakeConfig(),
      );
      expect(asked, base);
    });
  });

  group('splash screen', () {
    late CountingSession session;

    Future<void> pump(
      WidgetTester tester, {
      required ServerCheck check,
      ServerWakeConfig config = const ServerWakeConfig(
        maxWait: Duration.zero,
        pause: Duration.zero,
        messageDelay: Duration.zero,
      ),
      Tokens? stored,
      bool opensAtOnce = true,
    }) async {
      session = CountingSession(opensAtOnce: opensAtOnce);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionProvider.overrideWith(() => session),
            tokenStoreProvider.overrideWithValue(MemoryTokenStore(stored)),
            sessionUserStoreProvider.overrideWithValue(
              MemorySessionUserStore(),
            ),
            defaultServerAddressProvider.overrideWithValue(base),
            serverAddressStoreProvider.overrideWithValue(
              MemoryServerAddressStore(),
            ),
            serverCheckProvider.overrideWithValue(check),
            serverWakeConfigProvider.overrideWithValue(config),
          ],
          child: wrap(const SplashScreen()),
        ),
      );
    }

    testWidgets('server up: restores the session, no message', (tester) async {
      await pump(tester, check: (_) async => true);
      await tester.pump();
      await tester.pump();
      expect(session.restores, 1);
      expect(find.text('Waking up the server…'), findsNothing);
    });

    testWidgets('slow server: shows the waking message, then restores', (
      tester,
    ) async {
      final answer = Completer<bool>();
      await pump(tester, check: (_) => answer.future);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1)); // message timer
      expect(find.text('Waking up the server…'), findsOneWidget);
      expect(session.restores, 0);

      answer.complete(true);
      await tester.pump();
      await tester.pump();
      expect(session.restores, 1);
    });

    testWidgets('unreachable: message, retry asks again, continue restores', (
      tester,
    ) async {
      var checks = 0;
      await pump(
        tester,
        check: (_) async {
          checks++;
          return false;
        },
      );
      await tester.pump();
      await tester.pump();
      expect(find.text("Can't reach the server"), findsOneWidget);
      expect(session.restores, 0);
      expect(checks, 1);

      await tester.tap(find.byKey(const Key('splash.retry')));
      await tester.pump();
      await tester.pump();
      expect(checks, 2);
      expect(session.restores, 0);

      await tester.tap(find.byKey(const Key('splash.continue')));
      await tester.pump();
      expect(session.restores, 1);
    });

    group('V29 signed in on this phone', () {
      const tokens = Tokens(accessToken: 'a', refreshToken: 'r');

      testWidgets(
        'opens at once from the saved copy: no server check, no wait',
        (tester) async {
          var checks = 0;
          await pump(
            tester,
            stored: tokens,
            check: (_) async {
              checks++;
              return false;
            },
          );
          await tester.pump();
          await tester.pump();
          expect(session.restores, 1);
          expect(checks, 0);
          expect(find.text('Waking up the server…'), findsNothing);
          expect(find.text("Can't reach the server"), findsNothing);
        },
      );

      testWidgets(
        'nothing saved yet and no answer: waits for the server, then tries again',
        (tester) async {
          final answer = Completer<bool>();
          await pump(
            tester,
            stored: tokens,
            opensAtOnce: false,
            check: (_) => answer.future,
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 1));
          expect(find.text('Waking up the server…'), findsOneWidget);
          expect(session.waits, [true]);

          answer.complete(true);
          await tester.pump();
          await tester.pump();
          expect(session.waits, [true, false]);
        },
      );
    });
  });
}
