// V29: To-Dos work offline. A change shows at once, marked "Waiting to sync", and is sent when
// the server answers; refused changes and conflicts are decided on the "Changes on this phone" page.
import 'package:finbardo/core/offline/network_health.dart';
import 'package:finbardo/core/offline/outbox.dart';
import 'package:finbardo/core/offline/outbox_controller.dart';
import 'package:finbardo/core/offline/sync_screen.dart';
import 'package:finbardo/core/widgets/app_button.dart';
import 'package:finbardo/features/auth/presentation/session_controller.dart';
import 'package:finbardo/features/auth/data/device_lock.dart';
import 'package:finbardo/features/profile/presentation/profile_screen.dart';
import 'package:finbardo/features/todos/data/todos_api.dart';
import 'package:finbardo/features/todos/presentation/todos_screen.dart';
import 'package:finbardo/features/transactions/presentation/transaction_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';
import '../responsive/layout_checks.dart' show settle;
import 'planner/fixtures.dart';
import 'transactions/fixtures.dart' show vp;

class FixedHealth extends NetworkHealthMonitor {
  FixedHealth(this.initial);
  final Reachability initial;
  @override
  NetworkHealth build() => NetworkHealth(initial);
  void set(Reachability r) => state = NetworkHealth(r);
}

void main() {
  late FakeTodosApi api;
  late ProviderContainer c;

  Future<void> pump(
    WidgetTester t,
    Widget child, {
    Reachability start = Reachability.offline,
    MemoryOutboxStore? store,
  }) async {
    t.view.physicalSize = const Size(900, 3000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    api = FakeTodosApi();
    c = ProviderContainer(
      overrides: [
        currentUserProvider.overrideWithValue(vp),
        isVpProvider.overrideWithValue(true),
        canEditProvider.overrideWithValue(true),
        clockProvider.overrideWithValue(() => DateTime(2026, 11, 5, 10)),
        ...plannerOverrides(todos: api, outbox: store),
        networkHealthProvider.overrideWith(() => FixedHealth(start)),
        deviceLockProvider.overrideWithValue(
          MemoryDeviceLock(available: false),
        ),
      ],
    );
    addTearDown(c.dispose);
    await t.pumpWidget(
      UncontrolledProviderScope(container: c, child: wrap(child)),
    );
    await t.pumpAndSettle();
  }

  void goOnline() => (c.read(networkHealthProvider.notifier) as FixedHealth)
      .set(Reachability.online);

  testWidgets(
    'added offline: shown at once as waiting, sent when the server answers',
    (t) async {
      await pump(t, const TodosScreen());
      await t.tap(find.byKey(const Key('todo-add')));
      await t.pump(const Duration(milliseconds: 500));
      await t.enterText(find.byKey(const Key('todo-title')), 'Call the bank');
      t.widget<AppButton>(find.byKey(const Key('todo-save'))).onPressed!();
      await t.pumpAndSettle();

      expect(
        find.text(
          'Saved on this phone. It will be sent when the server answers.',
        ),
        findsOneWidget,
      );
      expect(find.text('Call the bank'), findsOneWidget);
      expect(find.byKey(const Key('sync-chip-pending')), findsOneWidget);
      expect(api.created, isEmpty);

      goOnline();
      await t.pumpAndSettle();
      expect(api.created.single['title'], 'Call the bank');
      expect(c.read(outboxProvider).isEmpty, isTrue);
    },
  );

  testWidgets(
    'ticked offline: done at once (it leaves the open list), sent later',
    (t) async {
      await pump(t, const TodosScreen());
      expect(find.text('Buy printer paper'), findsOneWidget);
      await t.tap(find.byKey(const Key('todo-check-t-2')));
      await t.pumpAndSettle();
      expect(
        find.text('Buy printer paper'),
        findsNothing,
      ); // done items are hidden
      expect(api.statuses, isEmpty);
      expect(c.read(outboxProvider).waiting, 1);
      goOnline();
      await t.pumpAndSettle();
      expect(api.statuses.single, ('t-2', TodoStatus.done));
    },
  );

  testWidgets('online: saved straight away, nothing waits', (t) async {
    await pump(t, const TodosScreen(), start: Reachability.online);
    await t.tap(find.byKey(const Key('todo-check-t-2')));
    await t.pumpAndSettle();
    expect(api.statuses.single, ('t-2', TodoStatus.done));
    expect(find.byKey(const Key('sync-chip-pending')), findsNothing);
  });

  group('Changes on this phone', () {
    OutboxEntry entry(String id, OutboxState s, {String? error}) => OutboxEntry(
      id: id,
      userId: vp.id,
      method: 'PATCH',
      path: '/todos/t-$id',
      entity: 'todo',
      entityId: 't-$id',
      label: 'Edit To-Do: Buy printer paper',
      createdAt: DateTime(2026, 11, 5, 9, 30),
      state: s,
      error: error,
    );

    testWidgets('lists each change with its state and choices', (t) async {
      final store = MemoryOutboxStore();
      await store.add(entry('a', OutboxState.pending));
      await store.add(
        entry('b', OutboxState.refused, error: 'Only VP Finance can reassign'),
      );
      await store.add(entry('c', OutboxState.conflict));
      await pump(
        t,
        SyncScreen(now: () => DateTime(2026, 11, 5, 10)),
        store: store,
      );

      expect(find.byKey(const Key('sync-chip-pending')), findsOneWidget);
      expect(
        find.text("The server didn't accept it: Only VP Finance can reassign"),
        findsOneWidget,
      );
      expect(find.byKey(const Key('sync-retry-b')), findsOneWidget);
      expect(find.byKey(const Key('sync-mine-c')), findsOneWidget);
      expect(find.byKey(const Key('sync-theirs-c')), findsOneWidget);
      expect(find.text('Saved 09:30'), findsNWidgets(3));
    });

    testWidgets('discard asks first, then the change is gone', (t) async {
      final store = MemoryOutboxStore();
      await store.add(entry('a', OutboxState.refused));
      await pump(t, const SyncScreen(), store: store);
      await t.tap(find.byKey(const Key('sync-discard-a')));
      await settle(t); // the confirm sheet keeps a small animation running
      expect(find.text('Discard this change?'), findsOneWidget);
      await t.tap(find.text('Discard').last);
      await settle(t);
      expect(c.read(outboxProvider).isEmpty, isTrue);
      expect(find.text('Everything is saved on the server.'), findsOneWidget);
    });

    testWidgets(
      'the bar above the tabs counts what waits and what needs a decision',
      (t) async {
        final store = MemoryOutboxStore();
        await store.add(entry('a', OutboxState.pending));
        await store.add(entry('b', OutboxState.pending));
        await pump(
          t,
          const Scaffold(
            body: Column(
              children: [
                Expanded(child: SizedBox()),
                OutboxBar(),
              ],
            ),
          ),
          store: store,
        );
        expect(find.text('2 changes waiting to sync'), findsOneWidget);

        await store.add(entry('c', OutboxState.refused));
        await c.read(outboxProvider.notifier).retry('none'); // no-op
        c.invalidate(outboxProvider);
        await t.pumpAndSettle();
        expect(find.text('1 change needs your attention'), findsOneWidget);
      },
    );
  });

  testWidgets('sign-out warns when changes on this phone would be lost', (
    t,
  ) async {
    final store = MemoryOutboxStore();
    await store.add(
      OutboxEntry(
        id: 'a',
        userId: vp.id,
        method: 'PATCH',
        path: '/todos/t-1',
        entity: 'todo',
        entityId: 't-1',
        label: 'Edit To-Do',
        createdAt: DateTime(2026, 11, 5),
      ),
    );
    await pump(t, const ProfileScreen(), store: store);
    expect(find.byKey(const Key('profile-outbox')), findsOneWidget);
    await t.ensureVisible(find.text('Sign out'));
    await t.tap(find.text('Sign out'));
    await settle(t);
    expect(find.text('Changes not sent yet'), findsOneWidget);
    expect(
      find.text(
        '1 change on this phone has not reached the server yet. Signing out deletes it.',
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'Profile opened as the first page (e.g. from a notification) still has a way back',
    (t) async {
      await pump(t, const ProfileScreen());
      expect(find.byKey(const Key('profile-back-home')), findsOneWidget);
    },
  );
}
