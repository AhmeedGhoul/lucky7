// V41: Operations can show a custom range of days, like Transactions, on the same stream date.
import 'package:finbardo/features/operations/domain/operations_filters.dart';
import 'package:finbardo/features/transactions/domain/dates.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final today = DateTime(2026, 11, 25);

  test('a custom range is sent as dateFrom/dateTo and replaces the month', () {
    final f = OperationsFilters.thisMonth(today)
        .withRange(DayRange(DateTime(2026, 9, 15), DateTime(2026, 11, 5)));
    expect(f.month, isNull);
    expect(f.query()['dateFrom'], '2026-09-15');
    expect(f.query()['dateTo'], '2026-11-05');
    expect(f.query().containsKey('month'), isFalse);
    // Each month it touches is loaded from GIS when it is in the past.
    expect(f.months, [
      DateTime(2026, 9),
      DateTime(2026, 10),
      DateTime(2026, 11),
    ]);
  });

  test('picking a month drops the range; the sheet filters keep it', () {
    final ranged = OperationsFilters.thisMonth(today)
        .withRange(DayRange(DateTime(2026, 10, 1), DateTime(2026, 10, 9)));
    expect(ranged.withSheet(needsReview: true).range, isNotNull);
    final month = ranged.withMonth(DateTime(2026, 8));
    expect(month.range, isNull);
    expect(month.query()['month'], '2026-08');
    expect(OperationsFilters.thisMonth(today).months, [DateTime(2026, 11)]);
  });
}
