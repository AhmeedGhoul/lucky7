import 'package:finbardo/features/treasury/presentation/treasury_screen.dart';
import 'package:finbardo/core/l10n/l10n.dart';
import 'package:finbardo/core/router/app_router.dart';
import 'package:finbardo/core/router/routes.dart';
import 'package:finbardo/core/theme/app_theme.dart';
import 'package:finbardo/features/auth/domain/session.dart';
import 'package:finbardo/features/auth/presentation/session_controller.dart';
import 'package:finbardo/features/people/data/people_api.dart';
import 'package:finbardo/features/people/domain/person.dart';
import 'package:finbardo/features/people/presentation/people_screen.dart';
import 'package:finbardo/features/people/presentation/person_profile_screen.dart';
import 'package:finbardo/features/transactions/data/transactions_api.dart';
import 'package:finbardo/features/transactions/presentation/transaction_form_screen.dart';
import 'package:finbardo/features/transactions/presentation/transaction_providers.dart';
import 'package:finbardo/features/treasury/data/treasury_api.dart';
import 'package:finbardo/features/treasury/presentation/movement_form_screen.dart';
import 'package:finbardo/features/treasury/presentation/reimbursement_form_screen.dart';
import 'package:finbardo/core/widgets/initials_avatar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';
import '../transactions/fixtures.dart' show fm, FakeTransactionsApi;
import '../treasury/fixtures.dart';
import 'fixtures.dart';

List<Override> _overrides(FakePeopleApi api) => [
  peopleApiProvider.overrideWithValue(api),
  treasuryApiProvider.overrideWithValue(FakeTreasuryApi()),
  transactionsApiProvider.overrideWithValue(FakeTransactionsApi()),
  currentUserProvider.overrideWithValue(fm),
  isVpProvider.overrideWithValue(false),
  clockProvider.overrideWithValue(() => DateTime(2026, 11, 5, 10)),
];

Future<FakePeopleApi> pump(
  WidgetTester tester,
  Widget child, {
  FakePeopleApi? api,
}) async {
  tester.view.physicalSize = const Size(900, 4000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final fake = api ?? FakePeopleApi();
  await tester.pumpWidget(
    ProviderScope(overrides: _overrides(fake), child: wrap(child)),
  );
  await tester.pumpAndSettle();
  return fake;
}

class _SignedInSession extends SessionController {
  @override
  SessionState build() => const SignedIn(fm);
  @override
  Future<bool> restore({bool waitForServer = true}) async => true;
}

/// The real app router, signed in, opened on a person profile.
Future<FakePeopleApi> pumpRouter(WidgetTester tester, String location) async {
  tester.view.physicalSize = const Size(900, 4000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final api = FakePeopleApi();
  final container = ProviderContainer(
    overrides: [
      ..._overrides(api),
      sessionProvider.overrideWith(_SignedInSession.new),
    ],
  );
  addTearDown(container.dispose);
  final router = container.read(routerProvider);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        theme: AppTheme.light(),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
  router.go(location);
  await tester.pumpAndSettle();
  return api;
}

Future<void> tapKey(WidgetTester t, String key) async {
  await t.ensureVisible(find.byKey(Key(key)));
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

void main() {
  group('People list (spec §5)', () {
    testWidgets('two tabs: LC Members and Other Persons filter by type', (
      t,
    ) async {
      final api = await pump(t, const PeopleScreen());
      expect(find.text('LC Members'), findsOneWidget);
      expect(find.text('Other Persons'), findsOneWidget);
      expect(find.text('Hamza Gharbi'), findsOneWidget);
      expect(find.text('Amina Trabelsi'), findsOneWidget);
      expect(find.text('Dar Zitouna Guesthouse'), findsNothing);

      await tapKey(t, 'people-tab-others');
      expect(find.text('Dar Zitouna Guesthouse'), findsOneWidget);
      expect(find.text('Hamza Gharbi'), findsNothing);
      expect(api.listCalls.map((c) => c.$1).toSet(), {
        PersonType.member,
        PersonType.other,
      });
    });

    testWidgets('alphabetical with section letters', (t) async {
      await pump(t, const PeopleScreen());
      final amina = t.getTopLeft(find.text('Amina Trabelsi')).dy;
      final hamza = t.getTopLeft(find.text('Hamza Gharbi')).dy;
      expect(amina, lessThan(hamza));
      expect(find.text('A'), findsOneWidget);
      expect(find.text('H'), findsOneWidget);
    });

    testWidgets('badge only when there is an open balance', (t) async {
      await pump(t, const PeopleScreen());
      // Hamza holds LC money: one compact badge. Amina: nothing open, no badge.
      expect(find.byKey(const Key('badge-holdsLcMoney')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('person-p-amina')),
          matching: find.byType(BalanceBadge),
        ),
        findsNothing,
      );
    });

    testWidgets('rows summarise the balance in words, or "Settled"', (t) async {
      await pump(t, const PeopleScreen());
      expect(
        find.descendant(
          of: find.byKey(const Key('person-p-hamza')),
          matching: find.textContaining('Holds 350.000'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('person-p-amina')),
          matching: find.text('Settled'),
        ),
        findsOneWidget,
      );
    });

    test('avatar color is stable per name', () {
      final a = InitialsAvatar.hueIndex('Hamza Gharbi', 6);
      expect(InitialsAvatar.hueIndex('Hamza Gharbi', 6), a);
      expect(InitialsAvatar.hueIndex('  hamza gharbi ', 6), a);
      expect(a, inInclusiveRange(0, 5));
    });

    testWidgets('search sends the text and narrows the list', (t) async {
      final api = await pump(t, const PeopleScreen());
      await t.enterText(find.byKey(const Key('people-search')), 'ham');
      await t.pump(const Duration(milliseconds: 400));
      await t.pumpAndSettle();
      expect(api.listCalls.last.$2, 'ham');
      expect(find.text('Hamza Gharbi'), findsOneWidget);
      expect(find.text('Amina Trabelsi'), findsNothing);
    });

    testWidgets('add person: name, type, optional contact; no balance field', (
      t,
    ) async {
      final api = await pumpRouter(t, Routes.people);
      await tapKey(t, 'people-tab-others');
      await tapKey(t, 'people-add');
      expect(find.byKey(const Key('person-form-sheet')), findsOneWidget);
      // Only name, email, phone are text fields.
      expect(
        find.descendant(
          of: find.byKey(const Key('person-form-sheet')),
          matching: find.byType(TextField),
        ),
        findsNWidgets(3),
      );
      await tapKey(t, 'person-save');
      expect(find.text('Enter a name'), findsOneWidget);
      expect(api.created, isEmpty);

      await t.enterText(find.byKey(const Key('person-name')), ' Sfax Print ');
      await tapKey(t, 'person-save');
      expect(api.created.single, {
        'id': 'p-new',
        'type': 'OTHER',
        'fullName': 'Sfax Print',
        'email': null,
        'phone': null,
        'isActive': true,
      });
      // Saved: the new person's profile opens.
      expect(find.byType(PersonProfileScreen), findsOneWidget);
      expect(find.text('Sfax Print'), findsWidgets);
    });
  });

  group('Person statement (spec §5.1)', () {
    testWidgets('owed to and owed by the LC are separate cards, never netted', (
      t,
    ) async {
      await pump(t, const PersonProfileScreen(id: 'p-hamza'));
      expect(find.byKey(const Key('group-owed-to')), findsOneWidget);
      expect(find.byKey(const Key('group-owed-by')), findsOneWidget);
      expect(find.byKey(const Key('balance-held')), findsOneWidget);
      expect(find.byKey(const Key('balance-advance')), findsOneWidget);
      expect(find.byKey(const Key('balance-lc-owes')), findsOneWidget);
      expect(find.text('350.000 TND'), findsWidgets);
      expect(find.text('120.000 TND'), findsWidgets);
      expect(find.text('85.500 TND'), findsWidgets);
      // No net figure anywhere: 350 + 120 − 85.5 = 384.5, nor the plain sum 470 / 555.5.
      for (final net in ['384.500 TND', '470.000 TND', '555.500 TND']) {
        expect(find.text(net), findsNothing);
      }
      expect(find.text('All settled'), findsNothing);
      // Header and contact.
      expect(find.text('hamza.gharbi@aiesec.net'), findsOneWidget);
      expect(find.text('LC member'), findsOneWidget);
    });

    testWidgets('zero cards hidden; all zero shows "All settled"', (t) async {
      await pump(t, const PersonProfileScreen(id: 'p-dar'));
      expect(find.byKey(const Key('all-settled')), findsOneWidget);
      for (final k in [
        'balance-held',
        'balance-advance',
        'balance-lc-owes',
        'balance-loan',
        'group-owed-to',
        'group-owed-by',
      ]) {
        expect(find.byKey(Key(k)), findsNothing, reason: k);
      }
    });

    testWidgets('only non-zero cards show (loan only)', (t) async {
      await pump(
        t,
        const PersonProfileScreen(id: 'p-amina'),
        api: FakePeopleApi(
          statements: {'p-amina': statementJson(loans: '500')},
        ),
      );
      expect(find.byKey(const Key('balance-loan')), findsOneWidget);
      expect(find.byKey(const Key('group-owed-to')), findsNothing);
      expect(find.byKey(const Key('balance-held')), findsNothing);
      expect(find.byKey(const Key('all-settled')), findsNothing);
    });

    test(
      'VP §10: an exchange payment in the history opens its participant',
      () {
        StatementRow row(Map<String, dynamic> j) => StatementRow.fromJson(j);
        expect(
          statementRowRoute(
            row({
              ...historyRow('pay-1', sourceType: 'EXCHANGE_PAYMENT'),
              'participantId': 'x-1',
            }),
          ),
          '/operations/x-1',
        );
        expect(
          statementRowRoute(row(historyRow('tx-1'))),
          '/transactions/tx-1',
        );
        expect(
          statementRowRoute(
            row(historyRow('mv-1', sourceType: 'PAYMENT_MOVEMENT')),
          ),
          '/treasury/movements/mv-1',
        );
        expect(
          statementRowRoute(
            row(historyRow('rec-1', sourceType: 'RECONCILIATION')),
          ),
          isNull,
        );
      },
    );

    testWidgets('totals and history without the "LC |" prefix', (t) async {
      await pump(t, const PersonProfileScreen(id: 'p-hamza'));
      expect(find.text('Paid to the LC'), findsOneWidget);
      expect(find.text('Received from the LC'), findsOneWidget);
      expect(find.text('Paid personally for the LC'), findsOneWidget);
      expect(find.text('Overhead Costs: (Office)'), findsWidgets);
      expect(find.textContaining('LC |'), findsNothing);
    });

    testWidgets('history filter settled / unsettled', (t) async {
      await pump(t, const PersonProfileScreen(id: 'p-hamza'));
      expect(find.byKey(const Key('history-e-tx-fee')), findsOneWidget);
      expect(find.byKey(const Key('history-e-tx-paper')), findsOneWidget);

      await t.tap(find.text('Unsettled').first);
      await t.pumpAndSettle();
      expect(find.byKey(const Key('history-e-tx-fee')), findsNothing);
      expect(find.byKey(const Key('history-e-tx-paper')), findsOneWidget);

      await t.tap(
        find.descendant(
          of: find.byKey(const Key('history-filter')),
          matching: find.text('Settled'),
        ),
      );
      await t.pumpAndSettle();
      expect(find.byKey(const Key('history-e-tx-fee')), findsOneWidget);
      expect(find.byKey(const Key('history-e-tx-paper')), findsNothing);
    });

    testWidgets('quick actions only when relevant', (t) async {
      await pump(t, const PersonProfileScreen(id: 'p-hamza'));
      for (final k in [
        'action-handover',
        'action-reimburse',
        'action-settle-advance',
        'action-new-transaction',
      ]) {
        expect(find.byKey(Key(k)), findsOneWidget, reason: k);
      }
    });

    testWidgets('settled person: only New transaction', (t) async {
      await pump(t, const PersonProfileScreen(id: 'p-dar'));
      expect(find.byKey(const Key('action-new-transaction')), findsOneWidget);
      for (final k in [
        'action-handover',
        'action-reimburse',
        'action-settle-advance',
      ]) {
        expect(find.byKey(Key(k)), findsNothing, reason: k);
      }
    });

    testWidgets('no way to edit a balance', (t) async {
      await pump(t, const PersonProfileScreen(id: 'p-hamza'));
      expect(find.byType(TextField), findsNothing);
      expect(find.byType(EditableText), findsNothing);
      // The edit button opens profile fields only.
      await tapKey(t, 'person-edit');
      expect(
        find.descendant(
          of: find.byKey(const Key('person-form-sheet')),
          matching: find.byType(TextField),
        ),
        findsNWidgets(3),
      );
      expect(find.text('Hamza Gharbi'), findsWidgets);
    });
  });

  group('Quick actions open the right form, person preselected', () {
    testWidgets('Handover', (t) async {
      await pumpRouter(t, Routes.person('p-hamza'));
      await tapKey(t, 'action-handover');
      final form = t.widget<MovementFormScreen>(
        find.byType(MovementFormScreen),
      );
      expect(form.kind.name, 'handover');
      expect(form.person?.id, 'p-hamza');
      expect(form.personLimit.toString(), '350');
      expect(find.text('Hamza Gharbi'), findsWidgets);
    });

    testWidgets(
      'Return advance (VP decision V3: still offered for open advances)',
      (t) async {
        await pumpRouter(t, Routes.person('p-hamza'));
        expect(
          find.descendant(
            of: find.byKey(const Key('action-settle-advance')),
            matching: find.text('Return advance'),
          ),
          findsOneWidget,
        );
        await tapKey(t, 'action-settle-advance');
        final form = t.widget<MovementFormScreen>(
          find.byType(MovementFormScreen),
        );
        expect(form.kind.name, 'advanceReturn');
        expect(form.person?.id, 'p-hamza');
      },
    );

    for (final route in [
      Routes.reconciliations,
      Routes.reconciliationNew,
      Routes.treasuryOperation('advance'),
    ]) {
      testWidgets('hidden route $route redirects to Treasury (V2/V3)', (
        t,
      ) async {
        await pumpRouter(t, route);
        expect(find.byType(TreasuryScreen), findsOneWidget);
        expect(find.byType(MovementFormScreen), findsNothing);
      });
    }

    testWidgets('Reimburse', (t) async {
      await pumpRouter(t, Routes.person('p-hamza'));
      await tapKey(t, 'action-reimburse');
      final form = t.widget<ReimbursementFormScreen>(
        find.byType(ReimbursementFormScreen),
      );
      expect(form.member?.id, 'p-hamza');
    });

    testWidgets('New transaction with an other person as payer / payee', (
      t,
    ) async {
      await pumpRouter(t, Routes.person('p-dar'));
      await tapKey(t, 'action-new-transaction');
      final form = t.widget<TransactionForm>(find.byType(TransactionForm));
      expect(form.person?.id, 'p-dar');
      expect(
        find.descendant(
          of: find.byKey(const Key('tx-counterparty')),
          matching: find.text('Dar Zitouna Guesthouse'),
        ),
        findsOneWidget,
      );
    });
  });
}
