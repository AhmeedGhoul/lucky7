import '../../transactions/domain/dates.dart';

/// The sheets of the Excel file (backend `EXPORT_SECTIONS`).
enum ExportSection {
  summary('summary'),
  transactions('transactions'),
  journal('journal'),
  pnl('pnl'),
  treasury('treasury'),
  people('people'),
  exchange('exchange'),
  dm('dm'),
  todos('todos'),
  accounts('accounts');

  const ExportSection(this.apiValue);
  final String apiValue;
}

/// Quick period choices; [custom] uses the two dates.
enum ExportPeriod { thisMonth, lastMonth, thisTerm, thisYear, lastYear, custom }

/// What to export: a period, the sheets and optional filters. Pure; builds the API query.
class ExportRequest {
  const ExportRequest({
    required this.from,
    required this.to,
    this.period = ExportPeriod.thisMonth,
    this.sections = const {},
    this.type,
    this.status,
    this.location,
    this.direction,
    this.accountId,
    this.accountName,
    this.personId,
    this.personName,
  });

  /// This month, from the 1st to today.
  factory ExportRequest.initial(DateTime today) => ExportRequest(
    from: DateTime(today.year, today.month),
    to: DateTime(today.year, today.month, today.day),
  );

  final DateTime from;
  final DateTime to;
  final ExportPeriod period;

  /// Empty = everything.
  final Set<ExportSection> sections;
  final String? type;
  final String? status;
  final String? location;
  final String? direction;
  final String? accountId;
  final String? accountName;
  final String? personId;
  final String? personName;

  bool get everything => sections.isEmpty;

  /// The dates of a quick period, seen from [today].
  static (DateTime, DateTime) rangeOf(ExportPeriod p, DateTime today) =>
      switch (p) {
        ExportPeriod.thisMonth => (
          DateTime(today.year, today.month),
          DateTime(today.year, today.month, today.day),
        ),
        ExportPeriod.lastMonth => (
          DateTime(today.year, today.month - 1),
          DateTime(today.year, today.month, 0),
        ),
        // The AIESEC term: 1 February to 31 January.
        ExportPeriod.thisTerm => (
          DateTime(today.month >= 2 ? today.year : today.year - 1, 2),
          DateTime(today.month >= 2 ? today.year + 1 : today.year, 1, 31),
        ),
        ExportPeriod.thisYear => (
          DateTime(today.year),
          DateTime(today.year, today.month, today.day),
        ),
        ExportPeriod.lastYear => (
          DateTime(today.year - 1),
          DateTime(today.year - 1, 12, 31),
        ),
        ExportPeriod.custom => (
          DateTime(today.year, today.month),
          DateTime(today.year, today.month, today.day),
        ),
      };

  int get filterCount => [
    type,
    status,
    location,
    direction,
    accountId,
    personId,
  ].where((v) => v != null).length;

  Map<String, String> toQuery() => {
    'dateFrom': toApiDate(from),
    'dateTo': toApiDate(to),
    if (!everything) 'sections': sections.map((s) => s.apiValue).join(','),
    'type': ?type,
    'status': ?status,
    'location': ?location,
    'direction': ?direction,
    'accountId': ?accountId,
    'personId': ?personId,
  };

  ExportRequest copyWith({
    DateTime? from,
    DateTime? to,
    ExportPeriod? period,
    Set<ExportSection>? sections,
    String? Function()? type,
    String? Function()? status,
    String? Function()? location,
    String? Function()? direction,
    (String, String)? Function()? account,
    (String, String)? Function()? person,
  }) {
    final a = account?.call();
    final p = person?.call();
    return ExportRequest(
      from: from ?? this.from,
      to: to ?? this.to,
      period: period ?? this.period,
      sections: sections ?? this.sections,
      type: type == null ? this.type : type(),
      status: status == null ? this.status : status(),
      location: location == null ? this.location : location(),
      direction: direction == null ? this.direction : direction(),
      accountId: account == null ? accountId : a?.$1,
      accountName: account == null ? accountName : a?.$2,
      personId: person == null ? personId : p?.$1,
      personName: person == null ? personName : p?.$2,
    );
  }
}
