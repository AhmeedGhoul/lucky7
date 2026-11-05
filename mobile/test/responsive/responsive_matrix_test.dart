import 'package:finbardo/core/api/providers.dart';
import 'package:finbardo/core/l10n/l10n.dart';
import 'package:finbardo/core/router/app_shell.dart';
import 'package:finbardo/core/widgets/app_navigation_bar.dart';
import 'package:finbardo/features/auth/presentation/session_controller.dart';
import 'package:finbardo/features/more/presentation/more_screen.dart';
import 'package:finbardo/features/people/presentation/people_screen.dart';
import 'package:finbardo/features/transactions/data/transactions_api.dart';
import 'package:finbardo/features/transactions/domain/transaction.dart';
import 'package:finbardo/features/transactions/presentation/transaction_detail_screen.dart';
import 'package:finbardo/features/transactions/presentation/transaction_form_screen.dart';
import 'package:finbardo/features/transactions/presentation/transaction_providers.dart';
import 'package:finbardo/features/transactions/presentation/transactions_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../features/transactions/fixtures.dart';
import 'layout_checks.dart';

/// Realistic data from the demo (long names, member-held funds, reversal).
final draft = Transaction.fromJson(
  txJson(
    id: 'draft',
    status: 'DRAFT',
    amount: '90.000',
    paymentSource: 'BANK_2',
    description: 'Reminder: annual association filing fee',
    account: const {
      'id': 'a-leg',
      'name': 'LC | Overhead Costs: (Legality)',
      'classification': 'OVERHEAD',
    },
  )..['payee'] = null,
);

final done = Transaction.fromJson(
  txJson(
    id: 'done',
    type: 'INCOME',
    status: 'DONE',
    amount: '200.000',
    account: igtaFee,
    paymentSource: 'MEMBER_HELD',
    counterparty: 'AIESEC in Tunisia (National Committee)',
    member: 'Aziz Hammami',
    description: 'iGTa partner fee — software intern placement',
    journal: const [
      {
        'id': 'j1',
        'description': 'Income: LC | Direct Revenue: iGTa Partner Fee',
        'reversesEntryId': null,
        'reversalReason': null,
        'lines': [
          {
            'account': 'Internal | Member-held LC funds',
            'person': 'Aziz Hammami',
            'debit': '200.000',
            'credit': '0.000',
          },
          {
            'account': 'LC | Direct Revenue: iGTa Partner Fee',
            'person': null,
            'debit': '0.000',
            'credit': '200.000',
          },
        ],
      },
    ],
  ),
);

final reversed = Transaction.fromJson(
  txJson(
    id: 'rev',
    type: 'INCOME',
    status: 'VOIDED',
    amount: '1200.000',
    account: igtaFee,
    counterparty: 'Dar Zitouna Guesthouse',
    audit: [
      auditJson('transaction.created', to: 'DRAFT', actor: 'Youssef Trabelsi'),
      auditJson(
        'transaction.status_changed',
        from: 'DRAFT',
        to: 'PENDING',
        actor: 'Youssef Trabelsi',
      ),
      auditJson(
        'transaction.status_changed',
        from: 'PENDING',
        to: 'DONE',
        actor: 'Youssef Trabelsi',
      ),
      auditJson(
        'transaction.reversed',
        from: 'DONE',
        to: 'VOIDED',
        reason: 'Entered twice by mistake',
        actor: 'Youssef Trabelsi',
      ),
    ],
  ),
);

final pending = Transaction.fromJson(
  txJson(
    id: 'pend',
    status: 'PENDING',
    amount: '250.000',
    description: 'Reminder: oGV royalty due end of month',
  ),
);

List<Override> get overrides => [
  transactionsApiProvider.overrideWithValue(
    FakeTransactionsApi(
      byId: {
        for (final t in [draft, done, reversed, pending]) t.id: t,
      },
      listItems: [reversed, draft, pending, done],
    ),
  ),
  currentUserProvider.overrideWithValue(vp),
  isVpProvider.overrideWithValue(true),
  clockProvider.overrideWithValue(() => DateTime(2026, 11, 5, 10)),
  dioProvider.overrideWithValue(
    fakeDio({
      '/people': {
        'items': [
          {
            'id': 'p1',
            'fullName': 'AIESEC in Tunisia (National Committee)',
            'type': 'OTHER',
          },
          {'id': 'p2', 'fullName': 'Amira Ben Salah', 'type': 'LC_MEMBER'},
        ],
        'nextCursor': null,
      },
    }),
  ),
];

void main() {
  setUpAll(loadAppFonts);

  final screens = <String, Widget>{
    'transaction list': const TransactionsScreen(),
    'detail Draft': const TransactionDetailScreen(id: 'draft'),
    'detail Done': const TransactionDetailScreen(id: 'done'),
    'detail Reversed': const TransactionDetailScreen(id: 'rev'),
    'transaction form': const TransactionForm(),
    'People': const PeopleScreen(),
    'More': const MoreScreen(),
  };

  for (final MapEntry(key: name, value: screen) in screens.entries) {
    testWidgets('$name: no overflow, no mid-word wrap (all sizes)', (
      tester,
    ) async {
      for (final v in [...variants, ...landscape]) {
        await pumpVariant(tester, v, screen, overrides: overrides);
        expectCleanLayout(tester, v, name);
        // The bottom of the page is reachable (scrollable at any size).
        final scrollables = find.byType(Scrollable);
        if (scrollables.evaluate().isNotEmpty) {
          await tester.drag(scrollables.first, const Offset(0, -3000));
          await tester.pumpAndSettle();
          expectCleanLayout(tester, v, '$name (scrolled)');
        }
      }
    });
  }

  testWidgets('bottom bar: one-line labels, icons on one line, equal widths', (
    tester,
  ) async {
    for (final v in variants) {
      await pumpVariant(
        tester,
        v,
        Scaffold(
          bottomNavigationBar: Builder(
            builder: (context) => AppNavigationBar(
              destinations: AppShell.destinations(context.l10n),
              selectedIndex: 1,
              onSelected: (_) {},
            ),
          ),
        ),
      );
      expectCleanLayout(tester, v, 'bottom bar');
      final icons = find.byKey(const Key('nav-icon'));
      expect(icons, findsNWidgets(5));
      final ys = {
        for (final e in icons.evaluate())
          tester.getCenter(find.byWidget(e.widget)).dy,
      };
      expect(ys, hasLength(1), reason: 'nav icons misaligned at $v: $ys');
      final widths = {
        for (var i = 0; i < 5; i++)
          tester.getSize(find.byKey(Key('nav-$i'))).width.round(),
      };
      expect(widths, hasLength(1), reason: 'unequal nav items at $v');
      // Short labels; at very large text only the selected one shows.
      expect(find.text('Home'), v.scale >= 1.6 ? findsNothing : findsOneWidget);
      expect(find.text('Transactions'), findsOneWidget);
    }
  });
}
