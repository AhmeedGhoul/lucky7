// V31: conflicts between an edit made offline and a newer version. VP Finance sees everyone's and
// decides; a Finance Manager sees their own and, over someone else's change, may only keep it.
import 'package:dio/dio.dart';
import 'package:finbardo/core/offline/conflicts_api.dart';
import 'package:finbardo/core/offline/conflicts_screen.dart';
import 'package:finbardo/core/offline/outbox.dart';
import 'package:finbardo/core/offline/outbox_controller.dart';
import 'package:finbardo/features/auth/domain/user.dart';
import 'package:finbardo/features/auth/presentation/session_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';
import 'transactions/fixtures.dart' show fm, vp;

Map<String, dynamic> conflictJson({
  String id = 'sc-1',
  String ownerId = 'u-fm',
  String ownerName = 'Farid FM',
  String status = 'OPEN',
  bool canKeep = true,
  bool canApply = false,
  String? resolution,
}) => {
  'id': id,
  'clientChangeId': 'e1:1',
  'entityType': 'todo',
  'entityId': 't-1',
  'label': 'Edit To-Do: Call the bank tomorrow',
  'owner': {'id': ownerId, 'fullName': ownerName},
  'changedBy': {'id': 'u-lina', 'fullName': 'Lina FM'},
  'changedAt': '2026-11-15T09:00:00.000Z',
  'status': status,
  'resolution': resolution,
  'resolvedBy': resolution == null
      ? null
      : {'id': 'u-vp', 'fullName': 'Vera VP'},
  'resolvedAt': resolution == null ? null : '2026-11-15T10:00:00.000Z',
  'createdAt': '2026-11-15T09:05:00.000Z',
  'canKeepServer': canKeep,
  'canApplyMine': canApply,
};

class FakeConflictsApi extends ConflictsApi {
  FakeConflictsApi(this.open, [this.decided = const []]) : super(Dio());
  List<Map<String, dynamic>> open;
  final List<Map<String, dynamic>> decided;
  final resolved = <(String, bool)>[];

  @override
  Future<List<SyncConflict>> list({required bool open}) async => [
    for (final j in open ? this.open : decided) SyncConflict.fromJson(j),
  ];

  @override
  Future<SyncConflict> resolve(String id, {required bool applyMine}) async {
    resolved.add((id, applyMine));
    open = open.where((j) => j['id'] != id).toList();
    return SyncConflict.fromJson(
      conflictJson(
        id: id,
        status: 'RESOLVED',
        resolution: applyMine ? 'APPLY_MINE' : 'KEEP_SERVER',
      ),
    );
  }
}

void main() {
  Future<FakeConflictsApi> pump(
    WidgetTester t,
    User user,
    FakeConflictsApi api,
  ) async {
    t.view.physicalSize = const Size(900, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          currentUserProvider.overrideWithValue(user),
          isVpProvider.overrideWithValue(user.isVp),
          conflictsApiProvider.overrideWithValue(api),
          outboxStoreProvider.overrideWithValue(MemoryOutboxStore()),
        ],
        child: wrap(ConflictsScreen(now: () => DateTime(2026, 11, 15, 18))),
      ),
    );
    await t.pumpAndSettle();
    return api;
  }

  testWidgets('VP Finance sees whose change it was and decides either way', (
    t,
  ) async {
    final api = await pump(
      t,
      vp,
      FakeConflictsApi([conflictJson(canKeep: true, canApply: true)]),
    );
    expect(find.text('Made offline by Farid FM'), findsOneWidget);
    expect(
      find.textContaining('Clashed with the version Lina FM saved'),
      findsOneWidget,
    );
    expect(find.text("Apply Farid FM's change"), findsOneWidget);
    await t.tap(find.byKey(const Key('conflict-apply-sc-1')));
    await t.pumpAndSettle();
    expect(api.resolved, [('sc-1', true)]);
    expect(find.textContaining('No conflicts'), findsOneWidget);
  });

  testWidgets(
    'a Finance Manager over another manager’s change: VP Finance decides; they may keep it',
    (t) async {
      final api = await pump(
        t,
        fm,
        FakeConflictsApi([conflictJson(canKeep: true, canApply: false)]),
      );
      expect(find.byKey(const Key('conflict-vp-decides-sc-1')), findsOneWidget);
      expect(find.byKey(const Key('conflict-apply-sc-1')), findsNothing);
      expect(
        find.text('Made offline by Farid FM'),
        findsNothing,
      ); // it's theirs
      await t.tap(find.byKey(const Key('conflict-keep-sc-1')));
      await t.pumpAndSettle();
      expect(api.resolved, [('sc-1', false)]);
    },
  );

  testWidgets('decided ones show who decided what', (t) async {
    await pump(
      t,
      vp,
      FakeConflictsApi(const [], [
        conflictJson(
          status: 'RESOLVED',
          resolution: 'APPLY_MINE',
          canKeep: false,
        ),
      ]),
    );
    await t.tap(find.text('Decided'));
    await t.pumpAndSettle();
    expect(find.text('Offline change applied by Vera VP'), findsOneWidget);
    expect(find.byKey(const Key('conflict-apply-sc-1')), findsNothing);
  });

  test('the owner may apply over their own earlier change; over another user’s only as VP', () {
    final entry = OutboxEntry(
      id: 'e1',
      userId: fm.id,
      method: 'PATCH',
      path: '/todos/t-1',
      entity: 'todo',
      entityId: 't-1',
      label: 'x',
      createdAt: DateTime(2026),
      state: OutboxState.conflict,
      conflictWith: {
        'changedBy': {'id': 'u-lina', 'fullName': 'Lina FM'},
        'changedAt': '2026-11-15T09:00:00.000Z',
      },
    );
    ProviderContainer as(User u) {
      final c = ProviderContainer(
        overrides: [
          currentUserProvider.overrideWithValue(u),
          outboxStoreProvider.overrideWithValue(MemoryOutboxStore()),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    expect(as(fm).read(outboxProvider.notifier).canApplyMine(entry), isFalse);
    expect(as(vp).read(outboxProvider.notifier).canApplyMine(entry), isTrue);
    final own = OutboxEntry(
      id: 'e2',
      userId: fm.id,
      method: 'PATCH',
      path: '/todos/t-1',
      entity: 'todo',
      entityId: 't-1',
      label: 'x',
      createdAt: DateTime(2026),
      state: OutboxState.conflict,
      conflictWith: {
        'changedBy': {'id': fm.id, 'fullName': 'Farid FM'},
      },
    );
    expect(as(fm).read(outboxProvider.notifier).canApplyMine(own), isTrue);
  });
}
