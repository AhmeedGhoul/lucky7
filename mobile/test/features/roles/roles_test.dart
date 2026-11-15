import 'package:finbardo/core/offline/network_health.dart';
import 'package:finbardo/core/widgets/app_button.dart';
import 'package:finbardo/features/approvals/data/approvals_api.dart';
import 'package:finbardo/features/approvals/presentation/approvals_screen.dart';
import 'package:finbardo/features/auth/domain/user.dart';
import 'package:finbardo/features/auth/presentation/session_controller.dart';
import 'package:finbardo/features/profile/data/users_api.dart';
import 'package:finbardo/features/profile/presentation/users_screen.dart';
import 'package:finbardo/features/transactions/data/transactions_api.dart';
import 'package:finbardo/features/transactions/presentation/transaction_providers.dart';
import 'package:finbardo/features/transactions/presentation/transactions_screen.dart';
import 'package:finbardo/features/treasury/data/treasury_api.dart';
import 'package:finbardo/features/treasury/presentation/treasury_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';
import '../transactions/fixtures.dart';
import '../treasury/fixtures.dart';
import 'fixtures.dart';

Future<void> pumpAs(
  WidgetTester t,
  Widget child,
  User user, {
  List<Override> more = const [],
}) async {
  t.view.physicalSize = const Size(900, 4000);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        currentUserProvider.overrideWithValue(user),
        isVpProvider.overrideWithValue(user.isVp),
        clockProvider.overrideWithValue(() => DateTime(2026, 11, 5, 10)),
        transactionsApiProvider.overrideWithValue(FakeTransactionsApi()),
        treasuryApiProvider.overrideWithValue(FakeTreasuryApi()),
        ...more,
      ],
      child: wrap(child),
    ),
  );
  await t.pumpAndSettle();
}

Future<void> tapKey(WidgetTester t, String key) async {
  await t.ensureVisible(find.byKey(Key(key)));
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

void main() {
  group('V15: Viewer is read-only', () {
    testWidgets(
      'no "New transaction" button for a viewer; there for a manager',
      (t) async {
        await pumpAs(t, const TransactionsScreen(), viewer);
        expect(find.byKey(const Key('tx-new')), findsNothing);
        await pumpAs(t, const TransactionsScreen(), fm);
        expect(find.byKey(const Key('tx-new')), findsOneWidget);
      },
    );

    testWidgets(
      'no treasury operations for a viewer; the activity stays open',
      (t) async {
        await pumpAs(t, const TreasuryScreen(), fm);
        expect(find.byKey(const Key('action-transfer')), findsOneWidget);
        await pumpAs(t, const TreasuryScreen(), viewer);
        expect(find.byKey(const Key('action-transfer')), findsNothing);
        expect(find.byKey(const Key('open-activity')), findsOneWidget);
      },
    );
  });

  group('Users (VP Finance)', () {
    testWidgets('lists accounts with their role and access', (t) async {
      await pumpAs(
        t,
        const UsersScreen(),
        vp,
        more: [usersApiProvider.overrideWithValue(FakeUsersApi())],
      );
      expect(find.text('Vera VP'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('user-role-u-old')),
          matching: find.text('Viewer'),
        ),
        findsOneWidget,
      );
      expect(find.text('No access'), findsOneWidget);
    });

    testWidgets('add a viewer: name, email, first password, role', (t) async {
      final api = FakeUsersApi();
      await pumpAs(
        t,
        const UsersScreen(),
        vp,
        more: [usersApiProvider.overrideWithValue(api)],
      );
      await tapKey(t, 'users-add');
      await t.enterText(find.byKey(const Key('user-name')), 'Nour Viewer');
      await t.enterText(find.byKey(const Key('user-email')), 'nour@test.org');
      await t.enterText(find.byKey(const Key('user-password')), 'short');
      await tap(t, find.text('Viewer').last);
      await tapKey(t, 'user-save');
      expect(api.created, isEmpty); // password too short
      await t.enterText(
        find.byKey(const Key('user-password')),
        'a-long-first-password',
      );
      await tapKey(t, 'user-save');
      expect(api.created.single, {
        'email': 'nour@test.org',
        'name': 'Nour Viewer',
        'role': Role.viewer,
      });
    });

    testWidgets('your own account: role and access cannot be changed', (
      t,
    ) async {
      final api = FakeUsersApi();
      await pumpAs(
        t,
        const UsersScreen(),
        vp,
        more: [usersApiProvider.overrideWithValue(api)],
      );
      await tapKey(t, 'user-u-vp');
      expect(find.byKey(const Key('user-active')), findsNothing);
      expect(find.textContaining('your own account'), findsOneWidget);
      await tapKey(t, 'user-save');
      expect(api.updated.single, ('u-vp', null, null));
    });
  });

  group('V17: Approvals', () {
    Future<FakeApprovalsApi> pumpApprovals(WidgetTester t, User user) async {
      final api = FakeApprovalsApi();
      await pumpAs(t, const ApprovalsScreen(), user, more: api.overrides());
      return api;
    }

    testWidgets('VP Finance approves', (t) async {
      final api = await pumpApprovals(t, vp);
      expect(
        find.text('Transfer 25.000 TND Bank Account 1 → Bank Account 2'),
        findsOneWidget,
      );
      await tapKey(t, 'approve-ap-1');
      expect(api.approved, ['ap-1']);
    });

    testWidgets(
      'V29: approved offline: marked waiting, no buttons, sent when the server answers',
      (t) async {
        final api = FakeApprovalsApi();
        await pumpAs(
          t,
          const ApprovalsScreen(),
          vp,
          more: [
            ...api.overrides(),
            networkHealthProvider.overrideWith(
              () => _Health(Reachability.offline),
            ),
          ],
        );
        await tapKey(t, 'approve-ap-1');
        expect(api.approved, isEmpty);
        expect(
          find.text(
            'Saved on this phone. It will be sent when the server answers.',
          ),
          findsOneWidget,
        );
        expect(find.byKey(const Key('sync-chip-pending')), findsOneWidget);
        expect(find.byKey(const Key('approve-ap-1')), findsNothing);
        expect(find.byKey(const Key('reject-ap-1')), findsNothing);

        final health = ProviderScope.containerOf(
          t.element(find.byType(ApprovalsScreen)),
        ).read(networkHealthProvider.notifier) as _Health;
        health.online();
        await t.pumpAndSettle();
        expect(api.approved, ['ap-1']);
      },
    );

    testWidgets(
      'V33: an approval the server cannot apply says why; the request stays waiting',
      (t) async {
        final api = FakeApprovalsApi()
          ..approveRefusal =
              'Not enough money in Bank Account 1: the book shows 0.000 TND';
        await pumpAs(t, const ApprovalsScreen(), vp, more: api.overrides());
        await t.ensureVisible(find.byKey(const Key('approve-ap-1')));
        await t.tap(find.byKey(const Key('approve-ap-1')));
        await t.pump(const Duration(milliseconds: 500));
        expect(find.text('Not applied'), findsOneWidget);
        expect(
          find.textContaining('Not enough money in Bank Account 1'),
          findsOneWidget,
        );
        expect(
          find.textContaining('The request is still waiting'),
          findsOneWidget,
        );
        expect(api.approved, isEmpty);
      },
    );

    testWidgets('VP Finance rejects with a note', (t) async {
      final api = await pumpApprovals(t, vp);
      await t.ensureVisible(find.byKey(const Key('reject-ap-1')));
      await t.tap(find.byKey(const Key('reject-ap-1')));
      // The note field keeps a blinking cursor: pump frames instead of settling.
      await t.pump(const Duration(milliseconds: 500));
      await t.enterText(
        find.byKey(const Key('reason-field')),
        'Not this month',
      );
      await t.pump();
      // The sheet's button is below this test window: press it through its handler.
      t.widget<AppButton>(find.byKey(const Key('reason-confirm'))).onPressed!();
      await t.pump(const Duration(milliseconds: 500));
      expect(api.rejected.single, ('ap-1', 'Not this month'));
    });

    testWidgets('a Finance Manager can only cancel their own waiting request', (
      t,
    ) async {
      final api = FakeApprovalsApi();
      await pumpAs(t, const ApprovalsScreen(), fm, more: api.overrides());
      expect(find.byKey(const Key('approve-ap-1')), findsNothing);
      await tapKey(t, 'cancel-ap-1');
      expect(api.cancelled, ['ap-1']);
    });

    testWidgets('decided requests show the VP note', (t) async {
      await pumpAs(
        t,
        const ApprovalsScreen(),
        fm,
        more: [approvalsApiProvider.overrideWithValue(FakeApprovalsApi())],
      );
      await tap(t, find.text('Decided'));
      expect(
        t.widget<Text>(find.byKey(const Key('approval-note-ap-2'))).data,
        'VP Finance: No receipt',
      );
    });
  });
}

Future<void> tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.tap(f);
  await t.pumpAndSettle();
}

class _Health extends NetworkHealthMonitor {
  _Health(this.start);
  final Reachability start;
  @override
  NetworkHealth build() => NetworkHealth(start);
  void online() => state = const NetworkHealth(Reachability.online);
}
