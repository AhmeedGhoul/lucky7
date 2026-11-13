import 'package:decimal/decimal.dart';

import '../../../core/money/money.dart';
import 'dates.dart';
import '../../operations/domain/participant.dart';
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

  bool get isZero =>
      income == Decimal.zero && expense == Decimal.zero && net == Decimal.zero;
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

/// A read-only exchange payment (it lives in Operations). Never part of the day totals.
class ExchangeEntry extends TxListEntry {
  const ExchangeEntry(this.row);
  final ExchangeTxRow row;
}

/// The exchange rows to show next to the loaded transactions: only days already covered by
/// the loaded pages (all of them once the last page is in), so rows never jump around.
List<ExchangeTxRow> visibleExchangeRows(
  List<ExchangeTxRow> rows,
  List<Transaction> loaded, {
  required bool hasMore,
  required bool newestFirst,
}) {
  if (!hasMore) return rows;
  if (loaded.isEmpty) return const [];
  final edge = loaded.last.date;
  return [
    for (final r in rows)
      if (newestFirst ? !r.date.isBefore(edge) : !r.date.isAfter(edge)) r,
  ];
}

/// Inserts a day header before each new day (items are already sorted by date).
/// Sorted by amount, days are mixed, so the list stays flat without headers.
/// [exchange] rows are merged in by date (after the day's transactions); a day header's
/// totals still come only from [totals] (the backend's Done transactions).
List<TxListEntry> groupByDay(
  List<Transaction> items,
  Map<DateTime, DayTotals> totals, {
  bool byDate = true,
  List<ExchangeTxRow> exchange = const [],
  bool newestFirst = true,
}) {
  if (!byDate) return [for (final t in items) TxEntry(t)];
  final rows = <(DateTime, TxListEntry)>[
    for (final t in items) (t.date, TxEntry(t)),
  ];
  // Insert each exchange row after the last transaction of the same or an earlier slot.
  for (final e in exchange) {
    bool before(DateTime a, DateTime b) =>
        newestFirst ? a.isAfter(b) : a.isBefore(b);
    var i = 0;
    while (i < rows.length && !before(e.date, rows[i].$1)) {
      i++;
    }
    rows.insert(i, (e.date, ExchangeEntry(e)));
  }
  final out = <TxListEntry>[];
  DateTime? current;
  for (final (day, entry) in rows) {
    if (day != current) {
      current = day;
      out.add(DayHeaderEntry(day, totals[day]));
    }
    out.add(entry);
  }
  return out;
}
