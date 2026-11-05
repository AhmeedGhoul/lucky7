import 'package:decimal/decimal.dart';

import '../../../core/money/money.dart';
import 'dates.dart';
import 'transaction.dart';

/// Actual income, expenses and net of one day, counting only Done records (computed by the backend).
class DayTotals {
  const DayTotals({
    required this.income,
    required this.expense,
    required this.net,
  });
  factory DayTotals.fromJson(Map<String, dynamic> j) => DayTotals(
    income: Money.parse(j['income']),
    expense: Money.parse(j['expense']),
    net: Money.parse(j['net']),
  );
  static final zero = DayTotals(
    income: Decimal.zero,
    expense: Decimal.zero,
    net: Decimal.zero,
  );
  final Decimal income;
  final Decimal expense;
  final Decimal net;
}

/// `dailyTotals` of GET /transactions -> day -> totals.
Map<DateTime, DayTotals> parseDailyTotals(List<dynamic>? json) => {
  for (final e in json ?? const <dynamic>[])
    parseApiDate((e as Map<String, dynamic>)['date'] as String):
        DayTotals.fromJson(e),
};

/// A row of the list: a day header or a transaction.
sealed class TxListEntry {
  const TxListEntry();
}

class DayHeaderEntry extends TxListEntry {
  const DayHeaderEntry(this.day, this.totals);
  final DateTime day;

  /// Null when the day has no Done record (the backend sends no totals for it).
  final DayTotals? totals;
}

class TxEntry extends TxListEntry {
  const TxEntry(this.tx);
  final Transaction tx;
}

/// Inserts a day header before each new day (items are already sorted by date).
/// Sorted by amount, days are mixed, so the list stays flat without headers.
List<TxListEntry> groupByDay(
  List<Transaction> items,
  Map<DateTime, DayTotals> totals, {
  bool byDate = true,
}) {
  if (!byDate) return [for (final t in items) TxEntry(t)];
  final out = <TxListEntry>[];
  DateTime? current;
  for (final t in items) {
    if (t.date != current) {
      current = t.date;
      out.add(DayHeaderEntry(t.date, totals[t.date]));
    }
    out.add(TxEntry(t));
  }
  return out;
}
