import 'package:finbardo/core/widgets/status_chip.dart';
import 'package:finbardo/features/transactions/domain/dates.dart';
import 'package:finbardo/features/transactions/domain/transaction.dart';
import 'package:finbardo/features/transactions/domain/transaction_filters.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Thursday 5 November 2026, mid-day.
  final now = DateTime(2026, 11, 5, 14, 30);
  final d = DateTime.new;

  group('date presets', () {
    test('today and yesterday are single days', () {
      expect(
        rangeFor(DatePreset.today, now),
        DayRange(d(2026, 11, 5), d(2026, 11, 5)),
      );
      expect(
        rangeFor(DatePreset.yesterday, now),
        DayRange(d(2026, 11, 4), d(2026, 11, 4)),
      );
    });

    test('this week runs Monday to Sunday', () {
      expect(
        rangeFor(DatePreset.thisWeek, now),
        DayRange(d(2026, 11, 2), d(2026, 11, 8)),
      );
      // On a Sunday the week still started on the Monday before.
      expect(
        rangeFor(DatePreset.thisWeek, d(2026, 11, 8)),
        DayRange(d(2026, 11, 2), d(2026, 11, 8)),
      );
    });

    test('this month covers the whole calendar month', () {
      expect(
        rangeFor(DatePreset.thisMonth, now),
        DayRange(d(2026, 11, 1), d(2026, 11, 30)),
      );
      expect(
        rangeFor(DatePreset.thisMonth, d(2028, 2, 10)),
        DayRange(d(2028, 2, 1), d(2028, 2, 29)),
      );
    });

    test('custom has no range of its own', () {
      expect(rangeFor(DatePreset.custom, now), isNull);
    });

    test('api dates round-trip', () {
      expect(toApiDate(d(2026, 1, 9)), '2026-01-09');
      expect(parseApiDate('2026-01-09'), d(2026, 1, 9));
    });
  });

  group('previous / next day', () {
    final initial = TransactionFilters.initial(now);

    test('from today, previous is yesterday then a custom day', () {
      final today = initial.withPreset(DatePreset.today, now);
      final y = today.shiftDay(-1, now);
      expect(y.preset, DatePreset.yesterday);
      expect(y.range, DayRange(d(2026, 11, 4), d(2026, 11, 4)));
      final before = y.shiftDay(-1, now);
      expect(before.preset, DatePreset.custom);
      expect(before.range.from, d(2026, 11, 3));
      expect(before.shiftDay(2, now).preset, DatePreset.today);
    });

    test(
      'on a range, previous goes before its start and next after its end',
      () {
        expect(initial.shiftDay(-1, now).range.from, d(2026, 10, 31));
        expect(initial.shiftDay(1, now).range.from, d(2026, 12, 1));
      },
    );

    test('a one-day custom range is named Today when it is today', () {
      final f = initial.withCustomRange(
        DayRange(d(2026, 11, 5), d(2026, 11, 5)),
        now,
      );
      expect(f.preset, DatePreset.today);
    });
  });

  group('query', () {
    test('initial filters: this month, newest first, nothing else', () {
      final q = TransactionFilters.initial(now).toQuery(page: 1);
      expect(q, {
        'dateFrom': '2026-11-01',
        'dateTo': '2026-11-30',
        'sort': 'date',
        'order': 'desc',
        'page': 1,
        'pageSize': 30,
      });
    });

    test('every sheet filter, search and sort map to the backend names', () {
      final f = TransactionFilters.initial(now)
          .withSheet(
            type: TxType.expense,
            accountId: 'a1',
            personId: 'p1',
            responsibleUserId: 'u1',
            statuses: {RecordStatus.draft, RecordStatus.pending},
            paymentSource: PaymentSource.memberAdvance,
            hasProof: false,
          )
          .withSearch('  paper ')
          .withSort(TxSort.amountAsc);
      final q = f.toQuery(page: 3);
      expect(q['type'], 'EXPENSE');
      expect(q['accountId'], 'a1');
      expect(q['personId'], 'p1');
      expect(q['responsibleUserId'], 'u1');
      expect(q['status'], unorderedEquals(['DRAFT', 'PENDING']));
      expect(q['paymentSource'], 'MEMBER_ADVANCE');
      expect(q['hasProof'], 'false');
      expect(q['q'], 'paper');
      expect(q['sort'], 'amount');
      expect(q['order'], 'asc');
      expect(q['page'], 3);
      expect(f.activeCount, 7);
    });

    test('changing dates keeps the sheet filters, search and sort', () {
      final f = TransactionFilters.initial(now)
          .withSheet(type: TxType.income)
          .withSearch('x')
          .withSort(TxSort.amountDesc)
          .withPreset(DatePreset.today, now);
      expect(f.type, TxType.income);
      expect(f.q, 'x');
      expect(f.sort, TxSort.amountDesc);
    });
  });

  group('payment sources (same as the backend, decision D2)', () {
    test('income: banks, petty cash, collected by a member', () {
      expect(PaymentSource.allowedFor(TxType.income), [
        PaymentSource.bank1,
        PaymentSource.bank2,
        PaymentSource.pettyCash,
        PaymentSource.memberHeld,
      ]);
    });

    test('expense adds personal funds and member advance', () {
      expect(
        PaymentSource.allowedFor(TxType.expense),
        containsAll([
          PaymentSource.personalFunds,
          PaymentSource.memberHeld,
          PaymentSource.memberAdvance,
        ]),
      );
    });

    test('only member sources need a member', () {
      expect(PaymentSource.values.where((s) => s.needsMember), [
        PaymentSource.personalFunds,
        PaymentSource.memberHeld,
        PaymentSource.memberAdvance,
      ]);
    });
  });
}
