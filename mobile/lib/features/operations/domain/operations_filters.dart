import '../../transactions/domain/dates.dart';
import 'participant.dart';

/// The Operations list filters. The segment (OGX/ICX) and the programme tab are always set.
class OperationsFilters {
  const OperationsFilters({
    this.direction = ExchangeDirection.ogx,
    this.programme = ProgrammeGroup.gv,
    this.month,
    this.range,
    this.category,
    this.duration,
    this.status,
    this.needsReview = false,
    this.q = '',
  });

  /// The usual start (V11): this month, GV tab.
  factory OperationsFilters.thisMonth(DateTime today) =>
      OperationsFilters(month: monthOf(today));

  final ExchangeDirection direction;

  /// GV / GT tab (V11).
  final ProgrammeGroup programme;

  /// The first day of the month shown (V11: work by month), or null for all months.
  /// A participant belongs to its approval month (OGX) or realization month (ICX).
  final DateTime? month;

  /// V41: a custom range of days (the same idea as the Transactions custom range). When set,
  /// [month] is null; the range uses the same stream date (approved / realized).
  final DayRange? range;
  final ExchangeCategory? category;
  final ExchangeDuration? duration;
  final PaymentStatus? status;

  /// Only participants that need a review.
  final bool needsReview;
  final String q;

  /// Filters of the sheet that are on (not the segment, the tab, the month or the search).
  int get activeCount => [
    category,
    duration,
    status,
    needsReview ? true : null,
  ].where((v) => v != null).length;

  /// Query parameters for GET /exchange/participants.
  Map<String, Object> query() => {
    'direction': direction.apiValue,
    'programme': programme.apiValue,
    if (month != null) 'month': monthKey(month!),
    if (range != null) 'dateFrom': toApiDate(range!.from),
    if (range != null) 'dateTo': toApiDate(range!.to),
    if (category != null) 'category': category!.apiValue,
    if (duration != null) 'duration': duration!.apiValue,
    if (status != null) 'paymentStatus': status!.apiValue,
    if (needsReview) 'needsReview': 'true',
    if (q.trim().isNotEmpty) 'search': q.trim(),
  };

  OperationsFilters copyWith({
    ExchangeDirection? direction,
    ProgrammeGroup? programme,
    String? q,
  }) {
    final dirChanged = direction != null && direction != this.direction;
    final tabChanged = programme != null && programme != this.programme;
    return _with(
      direction: direction ?? this.direction,
      programme: programme ?? this.programme,
      // A category belongs to one segment and one tab: drop it when either changes.
      category: dirChanged || tabChanged ? null : category,
      q: q ?? this.q,
    );
  }

  /// Another month, or null for all months (drops a custom range).
  OperationsFilters withMonth(DateTime? month) => _with(
    month: month == null ? null : monthOf(month),
    allMonths: month == null,
    range: null,
    keepRange: false,
  );

  /// V41: a custom range of days (drops the month).
  OperationsFilters withRange(DayRange range) =>
      _with(allMonths: true, range: range, keepRange: false);

  /// The months a filter covers (to load past ones from GIS), oldest first, at most 24.
  List<DateTime> get months {
    if (month != null) return [month!];
    final r = range;
    if (r == null) return const [];
    final out = <DateTime>[];
    for (
      var m = monthOf(r.from);
      !m.isAfter(monthOf(r.to)) && out.length < 24;
      m = DateTime(m.year, m.month + 1)
    ) {
      out.add(m);
    }
    return out;
  }

  /// From the filters sheet: replaces the sheet filters. A category also picks its tab.
  OperationsFilters withSheet({
    ExchangeCategory? category,
    ExchangeDuration? duration,
    PaymentStatus? status,
    bool needsReview = false,
  }) => OperationsFilters(
    direction: direction,
    programme: category?.group ?? programme,
    month: month,
    range: range,
    category: category,
    duration: duration,
    status: status,
    needsReview: needsReview,
    q: q,
  );

  OperationsFilters _with({
    ExchangeDirection? direction,
    ProgrammeGroup? programme,
    DateTime? month,
    bool allMonths = false,
    DayRange? range,
    bool keepRange = true,
    ExchangeCategory? category,
    String? q,
  }) => OperationsFilters(
    direction: direction ?? this.direction,
    programme: programme ?? this.programme,
    month: allMonths ? null : (month ?? this.month),
    range: keepRange ? this.range : range,
    category: category,
    duration: duration,
    status: status,
    needsReview: needsReview,
    q: q ?? this.q,
  );
}

/// The first day of [d]'s month.
DateTime monthOf(DateTime d) => DateTime(d.year, d.month);

/// "YYYY-MM", as the API expects it.
String monthKey(DateTime month) =>
    '${month.year}-${month.month.toString().padLeft(2, '0')}';
