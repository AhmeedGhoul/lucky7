import 'package:decimal/decimal.dart';
import 'package:finbardo/features/transactions/domain/account_node.dart';
import 'package:finbardo/features/transactions/domain/daily_groups.dart';
import 'package:finbardo/features/transactions/domain/money_impact.dart';
import 'package:finbardo/features/transactions/domain/transaction.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

void main() {
  final dec = Decimal.parse;

  group('daily totals mapping', () {
    final totals = parseDailyTotals([
      {
        'date': '2026-11-05',
        'income': '100.000',
        'expense': '30.500',
        'net': '69.500',
      },
      {
        'date': '2026-11-04',
        'income': '0.000',
        'expense': '10.000',
        'net': '-10.000',
      },
    ]);

    test('parses exact decimals by day', () {
      final day = totals[DateTime(2026, 11, 5)]!;
      expect(day.income, dec('100'));
      expect(day.expense, dec('30.5'));
      expect(day.net, dec('69.5'));
      expect(totals[DateTime(2026, 11, 4)]!.net, dec('-10'));
    });

    test('one header per day, above that day\'s rows, with the day totals', () {
      final items = [
        tx(id: 'a', date: '2026-11-05'),
        tx(id: 'b', date: '2026-11-05'),
        tx(id: 'c', date: '2026-11-04'),
        tx(id: 'd', date: '2026-11-03'),
      ];
      final e = groupByDay(items, totals);
      expect(
        e.map(
          (x) => x is DayHeaderEntry ? 'H${x.day.day}' : (x as TxEntry).tx.id,
        ),
        ['H5', 'a', 'b', 'H4', 'c', 'H3', 'd'],
      );
      expect((e[0] as DayHeaderEntry).totals!.net, dec('69.5'));
      // A day without Done records has no totals (the header hides them).
      expect((e[5] as DayHeaderEntry).totals, isNull);
    });

    test('sorted by amount the list is flat', () {
      final e = groupByDay([tx(id: 'a'), tx(id: 'b')], totals, byDate: false);
      expect(e.every((x) => x is TxEntry), isTrue);
    });

    test('a missing dailyTotals field gives an empty map', () {
      expect(parseDailyTotals(null), isEmpty);
    });
  });

  group('signed amount', () {
    test('income is money in, expense and refund are money out', () {
      expect(tx(type: 'INCOME', account: igtaFee).signedAmount, dec('50'));
      expect(tx(type: 'EXPENSE').signedAmount, dec('-50'));
      final refund = tx(type: 'INCOME', account: igvRefund);
      expect(refund.isRefund, isTrue);
      expect(refund.signedAmount, dec('-50'));
    });

    test('only Draft and Pending are editable', () {
      expect(tx(status: 'DRAFT').isEditable, isTrue);
      expect(tx(status: 'PENDING').isEditable, isTrue);
      expect(tx(status: 'DONE').isEditable, isFalse);
      expect(tx(status: 'VOIDED').isEditable, isFalse);
    });
  });

  group('money impact (balanced, never double)', () {
    const officeRef = AccountRef(
      id: 'o',
      name: 'LC | Overhead Costs: (Office)',
      classification: 'OVERHEAD',
    );
    const refundRef = AccountRef(
      id: 'r',
      name: 'LC | Direct Revenue: iGV Refunds & Returns',
      classification: 'CONTRA_REVENUE',
    );
    const feeRef = AccountRef(
      id: 'f',
      name: 'LC | Direct Revenue: iGTa Partner Fee',
      classification: 'REVENUE',
    );

    List<ImpactLine> impact(TxType t, AccountRef a, PaymentSource? s) =>
        moneyImpact(
          type: t,
          amount: dec('50'),
          account: a,
          source: s,
          memberName: 'Amira',
        );

    test('expense from Bank 1: Bank 1 −50, Office +50', () {
      final l = impact(TxType.expense, officeRef, PaymentSource.bank1);
      expect(l.map((x) => (x.target, x.delta)), [
        (ImpactTarget.location, dec('-50')),
        (ImpactTarget.account, dec('50')),
      ]);
      expect(l[1].name, 'Office');
    });

    test('income to Petty Cash adds to both', () {
      final l = impact(TxType.income, feeRef, PaymentSource.pettyCash);
      expect(l.map((x) => x.delta), [dec('50'), dec('50')]);
    });

    test('refund takes money out (D1)', () {
      final l = impact(TxType.income, refundRef, PaymentSource.bank2);
      expect(l.first.delta, dec('-50'));
    });

    test('member sources (D2): held funds, advance, personal funds', () {
      expect(
        impact(TxType.income, feeRef, PaymentSource.memberHeld).first.target,
        ImpactTarget.memberHeld,
      );
      expect(
        impact(TxType.income, feeRef, PaymentSource.memberHeld).first.delta,
        dec('50'),
      );
      expect(
        impact(TxType.expense, officeRef, PaymentSource.memberHeld).first.delta,
        dec('-50'),
      );
      final adv = impact(
        TxType.expense,
        officeRef,
        PaymentSource.memberAdvance,
      ).first;
      expect(
        (adv.target, adv.delta, adv.name),
        (ImpactTarget.memberAdvance, dec('-50'), 'Amira'),
      );
      final own = impact(
        TxType.expense,
        officeRef,
        PaymentSource.personalFunds,
      ).first;
      expect((own.target, own.delta), (ImpactTarget.owedToMember, dec('50')));
    });

    test('nothing to show before a source is chosen', () {
      expect(impact(TxType.expense, officeRef, null), isEmpty);
    });
  });

  group('account picker search', () {
    final tree = [
      AccountNode.fromJson({
        'id': 'g',
        'name': 'LC | Overhead Costs',
        'classification': 'OVERHEAD',
        'isPostable': false,
        'isRefund': false,
        'children': [
          {
            'id': 'o',
            'name': 'LC | Overhead Costs: (Office)',
            'classification': 'OVERHEAD',
            'isPostable': true,
            'isRefund': false,
          },
          {
            'id': 't',
            'name': 'LC | Overhead Costs: (Transport)',
            'classification': 'OVERHEAD',
            'isPostable': true,
            'isRefund': false,
          },
        ],
      }),
    ];

    test('keeps groups and filters by name', () {
      expect(searchAccounts(tree, '').single.accounts.length, 2);
      expect(searchAccounts(tree, 'office').single.accounts.single.id, 'o');
      expect(searchAccounts(tree, 'nothing'), isEmpty);
    });

    test('short names drop the group and brackets', () {
      expect(tx().account.shortName, 'Office');
    });
  });
}
