import '../../../core/config/features.dart';
import '../../../core/widgets/status_chip.dart';
import 'dates.dart';
import 'transaction.dart';

enum TxSort {
  dateDesc('date', 'desc'),
  dateAsc('date', 'asc'),
  amountDesc('amount', 'desc'),
  amountAsc('amount', 'asc');

  const TxSort(this.field, this.order);
  final String field;
  final String order;
  bool get byDate => field == 'date';
}

/// Everything the transaction list can be filtered by (spec §4.5). Immutable.
/// Labels of the chosen account/person/user are kept so the UI can show them.
class TransactionFilters {
  const TransactionFilters({
    required this.preset,
    required this.range,
    this.type,
    this.accountId,
    this.accountLabel,
    this.personId,
    this.personLabel,
    this.responsibleUserId,
    this.responsibleLabel,
    this.statuses = const {},
    this.paymentSource,
    this.hasProof,
    this.q = '',
    this.sort = TxSort.dateDesc,
  });

  /// Default view: this month, newest first.
  factory TransactionFilters.initial(DateTime today) => TransactionFilters(
    preset: DatePreset.thisMonth,
    range: rangeFor(DatePreset.thisMonth, today)!,
  );

  final DatePreset preset;
  final DayRange range;
  final TxType? type;
  final String? accountId;
  final String? accountLabel;
  final String? personId;
  final String? personLabel;
  final String? responsibleUserId;
  final String? responsibleLabel;
  final Set<RecordStatus> statuses;
  final PaymentSource? paymentSource;
  final bool? hasProof;
  final String q;
  final TxSort sort;

  /// How many filters of the sheet are active (not dates, search or sort).
  int get activeCount => [
    type,
    accountId,
    personId,
    responsibleUserId,
    statuses.isEmpty ? null : statuses,
    paymentSource,
    hasProof,
  ].where((v) => v != null).length;

  TransactionFilters withPreset(DatePreset p, DateTime today) =>
      p == DatePreset.custom
      ? this
      : _copy(preset: p, range: rangeFor(p, today));

  TransactionFilters withCustomRange(DayRange r, DateTime today) => _copy(
    preset: r.isSingleDay ? presetForDay(r.from, today) : DatePreset.custom,
    range: r,
  );

  /// Previous/next day arrows. On a single day, moves one day; on a longer range,
  /// "previous" goes to the day before it starts and "next" to the day after it ends.
  TransactionFilters shiftDay(int delta, DateTime today) {
    final base = range.isSingleDay
        ? range.from
        : (delta < 0 ? range.from : range.to);
    final day = addDays(base, delta);
    return _copy(preset: presetForDay(day, today), range: DayRange(day, day));
  }

  TransactionFilters withSearch(String text) => _copy(q: text);
  TransactionFilters withSort(TxSort s) => _copy(sort: s);

  /// Keeps dates, search and sort; replaces the sheet's filters.
  TransactionFilters withSheet({
    TxType? type,
    String? accountId,
    String? accountLabel,
    String? personId,
    String? personLabel,
    String? responsibleUserId,
    String? responsibleLabel,
    Set<RecordStatus> statuses = const {},
    PaymentSource? paymentSource,
    bool? hasProof,
  }) => TransactionFilters(
    preset: preset,
    range: range,
    q: q,
    sort: sort,
    type: type,
    accountId: accountId,
    accountLabel: accountLabel,
    personId: personId,
    personLabel: personLabel,
    responsibleUserId: responsibleUserId,
    responsibleLabel: responsibleLabel,
    statuses: statuses,
    paymentSource: paymentSource,
    hasProof: hasProof,
  );

  TransactionFilters _copy({
    DatePreset? preset,
    DayRange? range,
    String? q,
    TxSort? sort,
  }) => TransactionFilters(
    preset: preset ?? this.preset,
    range: range ?? this.range,
    q: q ?? this.q,
    sort: sort ?? this.sort,
    type: type,
    accountId: accountId,
    accountLabel: accountLabel,
    personId: personId,
    personLabel: personLabel,
    responsibleUserId: responsibleUserId,
    responsibleLabel: responsibleLabel,
    statuses: statuses,
    paymentSource: paymentSource,
    hasProof: hasProof,
  );

  /// The query string of GET /transactions (see `ListTransactionsQueryDto`).
  Map<String, dynamic> toQuery({required int page, int pageSize = 30}) => {
    'dateFrom': toApiDate(range.from),
    'dateTo': toApiDate(range.to),
    'type': ?type?.apiValue,
    'accountId': ?accountId,
    'personId': ?personId,
    'responsibleUserId': ?responsibleUserId,
    if (statuses.isNotEmpty) 'status': [for (final s in statuses) s.apiValue],
    'paymentSource': ?paymentSource?.apiValue,
    if (hasProof != null) 'hasProof': hasProof.toString(),
    if (q.trim().isNotEmpty) 'q': q.trim(),
    'sort': sort.field,
    'order': sort.order,
    'page': page,
    'pageSize': pageSize,
  };
}

/// Exchange rows only make sense for date-sorted lists that could contain income:
/// no filter except "Income" (an exchange payment is never an expense, a draft, a member
/// payment source…).
bool showsExchangeRows(Features features, TransactionFilters f) =>
    features.exchangeInTransactions &&
    f.sort.byDate &&
    (f.activeCount == 0 || (f.activeCount == 1 && f.type == TxType.income));
