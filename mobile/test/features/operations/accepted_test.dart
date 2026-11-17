// V35: OGX participants accepted in GIS, not yet approved: the forecast. GIS is asked when the
// page opens; a row opens the usual participant page, where a payment or contract stays with
// them once GIS approves them.
import 'package:finbardo/features/operations/domain/participant.dart';
import 'package:finbardo/features/operations/presentation/accepted_screen.dart';
import 'package:finbardo/features/operations/presentation/operations_screen.dart';
import 'package:finbardo/features/operations/presentation/participant_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

void main() {
  final today = DateTime(2026, 11, 5);
  final rows = [
    for (final j in defaultAccepted) ParticipantListItem.fromJson(j),
  ];

  test('this month only, by programme (V37)', () {
    List<String> ids(ExchangeCategory? p) =>
        acceptedIn(rows, p, today).map((r) => r.id).toList();
    expect(ids(null), ['a1', 'a2', 'a3']); // a4: October
    expect(ids(ExchangeCategory.ogv), ['a1', 'a2']);
    expect(ids(ExchangeCategory.ogta), ['a3']);
    expect(ids(ExchangeCategory.ogte), isEmpty);
  });

  testWidgets(
    'opens on this month after asking GIS, with each GIS step; the programme filter narrows it',
    (t) async {
      final api = await pumpOps(t, const AcceptedScreen());
      expect(api.acceptedRefreshes, 1);
      expect(find.text('November 2026'), findsOneWidget);
      expect(find.text('Yasmine Ben Romdhane'), findsOneWidget);
      expect(find.text('Ines Gharbi'), findsOneWidget);
      expect(find.text('Skander Mejri'), findsNothing); // October
      expect(find.byKey(const Key('acc-summary')), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      expect(find.textContaining('Checked with GIS'), findsOneWidget);
      expect(find.textContaining('Accepted by host ·'), findsOneWidget);
      expect(find.textContaining('EP accepted the offer ·'), findsOneWidget);
      expect(find.textContaining('Accepted by home ·'), findsOneWidget);

      await t.tap(find.text('oGTa · 1'));
      await t.pumpAndSettle();
      expect(find.text('Ines Gharbi'), findsOneWidget);
      expect(find.text('Yasmine Ben Romdhane'), findsNothing);
      expect(find.text('1'), findsOneWidget);

      await t.tap(find.text('oGTe · 0'));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('acc-empty')), findsOneWidget);
    },
  );

  testWidgets('GIS out of reach: the last known list, said plainly', (t) async {
    await pumpOps(
      t,
      const AcceptedScreen(),
      api: FakeOperationsApi(gisReachable: false),
    );
    expect(find.text('Yasmine Ben Romdhane'), findsOneWidget);
    expect(
      find.text("Couldn't reach GIS: showing the last known list."),
      findsOneWidget,
    );
  });

  testWidgets('those who left after paying are kept aside, to check a refund', (
    t,
  ) async {
    await pumpOps(
      t,
      const AcceptedScreen(),
      api: FakeOperationsApi(
        leftRows: [
          {
            ...acceptedJson(
              'l1',
              'Left After Paying',
              '2026-10-02T09:00:00.000Z',
            ),
            'leftAcceptedAt': '2026-11-04T09:00:00.000Z',
            'paid': '100.000',
            'needsReview': true,
            'reviewReasons': ['LEFT_ACCEPTED'],
          },
        ],
      ),
    );
    expect(find.byKey(const Key('acc-left')), findsOneWidget);
    expect(find.text('Left After Paying'), findsOneWidget);
  });

  testWidgets('Operations shows the forecast card on OGX only', (t) async {
    await pumpOps(t, const OperationsScreen());
    // The list opens on OGX by default? Pick it to be sure.
    await t.tap(find.textContaining('OGX').first);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('ops-accepted')), findsOneWidget);
    expect(find.textContaining('4 accepted'), findsOneWidget);
    expect(find.text('Accepted this month · forecast'), findsOneWidget);
    await t.tap(find.textContaining('ICX').first);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('ops-accepted')), findsNothing);
  });

  testWidgets(
    'an accepted participant’s page says what is recorded stays at approval',
    (t) async {
      final api = FakeOperationsApi(
        participants: [...defaultParticipants, defaultAccepted.first],
      );
      await pumpOps(t, const ParticipantScreen(id: 'a1'), api: api);
      expect(find.byKey(const Key('participant-accepted')), findsOneWidget);
    },
  );
}
