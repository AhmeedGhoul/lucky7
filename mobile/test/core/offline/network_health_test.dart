// V29: the phone notices when the server can't be reached, asks again, and says when it is back.
import 'package:finbardo/core/config/server_address.dart';
import 'package:finbardo/core/offline/connection_banner.dart';
import 'package:finbardo/core/offline/network_health.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fake_async/fake_async.dart';

import '../../helpers.dart';

ProviderContainer container({required Future<bool> Function() up}) {
  final c = ProviderContainer(
    overrides: [
      networkHealthConfigProvider.overrideWithValue(
        const NetworkHealthConfig(
          firstRetry: Duration(seconds: 3),
          maxRetry: Duration(seconds: 12),
          watchConnectivity: false,
          liveCheckEvery: null,
        ),
      ),
      defaultServerAddressProvider.overrideWithValue(
        Uri.parse('https://lucky7.example.com'),
      ),
      serverAddressStoreProvider.overrideWithValue(MemoryServerAddressStore()),
      serverCheckProvider.overrideWithValue((_) => up()),
    ],
  );
  addTearDown(c.dispose);
  return c;
}

void main() {
  test('starts online; a failed request makes it unreachable', () {
    final c = container(up: () async => false);
    expect(c.read(networkHealthProvider).isOnline, isTrue);
    c.read(networkHealthProvider.notifier).reportUnreachable();
    expect(
      c.read(networkHealthProvider).reachability,
      Reachability.serverUnreachable,
    );
  });

  test('asks the server again with a growing pause until it answers', () {
    fakeAsync((async) {
      var checks = 0;
      var serverUp = false;
      final c = container(
        up: () async {
          checks++;
          return serverUp;
        },
      );
      c.read(networkHealthProvider.notifier).reportUnreachable();

      async.elapse(const Duration(seconds: 3));
      expect(checks, 1);
      async.elapse(const Duration(seconds: 6));
      expect(checks, 2);
      async.elapse(const Duration(seconds: 12));
      expect(checks, 3);
      async.elapse(const Duration(seconds: 12)); // capped at maxRetry
      expect(checks, 4);

      serverUp = true;
      async.elapse(const Duration(seconds: 12));
      expect(checks, 5);
      expect(c.read(networkHealthProvider).isOnline, isTrue);

      // Online again: no more checks.
      async.elapse(const Duration(minutes: 5));
      expect(checks, 5);
    });
  });

  test(
    'a live answer turns it online at once and forgets the saved-data time',
    () {
      final c = container(up: () async => false);
      final m = c.read(networkHealthProvider.notifier);
      m.reportUnreachable();
      m.reportServedSaved(DateTime(2026, 11, 15, 9));
      m.reportServedSaved(
        DateTime(2026, 11, 15, 10),
      ); // newer: the oldest stays
      expect(
        c.read(networkHealthProvider).showingSavedSince,
        DateTime(2026, 11, 15, 9),
      );
      m.reportReachable();
      expect(c.read(networkHealthProvider).isOnline, isTrue);
      expect(c.read(networkHealthProvider).showingSavedSince, isNull);
    },
  );

  test('saved time reads "HH:mm" today, with the date otherwise', () {
    final now = DateTime(2026, 11, 15, 18);
    expect(formatSavedAt(DateTime(2026, 11, 15, 14, 5), now), '14:05');
    expect(formatSavedAt(DateTime(2026, 11, 12, 9, 30), now), '12 Nov, 09:30');
  });

  group('banner', () {
    Future<ProviderContainer> pump(WidgetTester tester) async {
      final c = container(up: () async => false);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: wrap(
            Scaffold(
              body: Column(
                children: [
                  const Expanded(child: SizedBox()),
                  ConnectionBanner(now: () => DateTime(2026, 11, 15, 18)),
                ],
              ),
            ),
          ),
        ),
      );
      return c;
    }

    testWidgets('online: nothing shown', (tester) async {
      await pump(tester);
      expect(find.text('Server is waking up'), findsNothing);
      expect(find.text("You're offline"), findsNothing);
    });

    testWidgets('server out of reach: says so, with the saved time and Retry', (
      tester,
    ) async {
      final c = await pump(tester);
      c.read(networkHealthProvider.notifier)
        ..reportUnreachable()
        ..reportServedSaved(DateTime(2026, 11, 15, 14, 5));
      await tester.pump();
      expect(find.textContaining('Server is waking up'), findsOneWidget);
      expect(
        find.textContaining('Showing data saved on this phone. Saved 14:05.'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('net.retry')), findsOneWidget);
    });

    testWidgets('back online: a short confirmation, then it folds away', (
      tester,
    ) async {
      final c = await pump(tester);
      c.read(networkHealthProvider.notifier).reportUnreachable();
      await tester.pump();
      c.read(networkHealthProvider.notifier).reportReachable();
      await tester.pump();
      expect(find.textContaining('Back online'), findsOneWidget);
      await tester.pump(ConnectionBanner.backOnlineFor);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('Back online'), findsNothing);
    });
  });
  group('V30 badge next to Home', () {
    Future<ProviderContainer> pumpBadge(WidgetTester tester) async {
      final checks = <int>[];
      final c = container(
        up: () async {
          checks.add(1);
          return true;
        },
      );
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: wrap(const Scaffold(body: Center(child: ConnectionBadge()))),
        ),
      );
      return c;
    }

    testWidgets('says Live, Waking up or Offline, and follows every change', (
      tester,
    ) async {
      final c = await pumpBadge(tester);
      expect(find.text('Live'), findsOneWidget);
      c.read(networkHealthProvider.notifier).reportUnreachable();
      await tester.pump();
      expect(find.text('Waking up'), findsOneWidget);
      c.read(networkHealthProvider.notifier).reportReachable();
      await tester.pump();
      expect(find.text('Live'), findsOneWidget);
    });

    testWidgets('tap asks the server again', (tester) async {
      final c = await pumpBadge(tester);
      c.read(networkHealthProvider.notifier).reportUnreachable();
      await tester.pump();
      await tester.tap(find.byType(ConnectionBadge));
      await tester.pump();
      await tester.pump();
      expect(find.text('Live'), findsOneWidget);
    });
  });

  test('V30: while online it checks every minute, so Live is never stale', () {
    fakeAsync((async) {
      var checks = 0;
      final c = ProviderContainer(
        overrides: [
          networkHealthConfigProvider.overrideWithValue(
            const NetworkHealthConfig(
              watchConnectivity: false,
              liveCheckEvery: Duration(minutes: 1),
            ),
          ),
          defaultServerAddressProvider.overrideWithValue(
            Uri.parse('https://lucky7.example.com'),
          ),
          serverAddressStoreProvider.overrideWithValue(
            MemoryServerAddressStore(),
          ),
          serverCheckProvider.overrideWithValue((_) async {
            checks++;
            return checks < 3; // the server falls asleep at the third check
          }),
        ],
      );
      c.listen(networkHealthProvider, (_, _) {});
      async.elapse(const Duration(minutes: 2));
      expect(checks, 2);
      expect(c.read(networkHealthProvider).isOnline, isTrue);
      async.elapse(const Duration(minutes: 1));
      expect(c.read(networkHealthProvider).isOnline, isFalse);
      c.dispose();
    });
  });
}
