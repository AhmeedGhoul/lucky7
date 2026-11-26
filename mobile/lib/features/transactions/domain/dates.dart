/// Date-only helpers. A "day" is a local DateTime at midnight; the API uses "yyyy-MM-dd".
DateTime dayOf(DateTime t) => DateTime(t.year, t.month, t.day);

DateTime parseApiDate(String s) {
  final p = s.split('-');
  return DateTime(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
}

String toApiDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Adds whole days (safe across daylight-saving changes).
DateTime addDays(DateTime d, int days) =>
    DateTime(d.year, d.month, d.day + days);

enum DatePreset { today, yesterday, thisWeek, thisMonth, thisTerm, lastTerm, custom }

/// An inclusive range of days.
class DayRange {
  const DayRange(this.from, this.to);
  final DateTime from;
  final DateTime to;

  bool get isSingleDay => from == to;

  @override
  bool operator ==(Object other) =>
      other is DayRange && other.from == from && other.to == to;
  @override
  int get hashCode => Object.hash(from, to);
  @override
  String toString() => 'DayRange(${toApiDate(from)}..${toApiDate(to)})';
}

/// The range of a preset on [today]. Weeks start on Monday. Custom has no range of its own.
DayRange? rangeFor(DatePreset preset, DateTime today) {
  final t = dayOf(today);
  return switch (preset) {
    DatePreset.today => DayRange(t, t),
    DatePreset.yesterday => DayRange(addDays(t, -1), addDays(t, -1)),
    DatePreset.thisWeek => DayRange(
      addDays(t, -(t.weekday - DateTime.monday)),
      addDays(t, DateTime.sunday - t.weekday),
    ),
    DatePreset.thisMonth => DayRange(
      DateTime(t.year, t.month, 1),
      DateTime(t.year, t.month + 1, 0),
    ),
    // V42: an AIESEC term runs 1 February → 31 January.
    DatePreset.thisTerm => termOf(t),
    DatePreset.lastTerm => termOf(DateTime(termStartYear(t) - 1, 6)),
    DatePreset.custom => null,
  };
}

/// V42: the year the term containing [d] started in (a term starts on 1 February).
int termStartYear(DateTime d) => d.month >= 2 ? d.year : d.year - 1;

/// V42: "2026.27".
String termLabel(int startYear) =>
    '$startYear.${(startYear + 1).toString().substring(2)}';

/// V42: the whole term containing [d].
DayRange termOf(DateTime d) {
  final y = termStartYear(d);
  return DayRange(DateTime(y, 2, 1), DateTime(y + 1, 1, 31));
}

/// The preset that names a single [day] (Today / Yesterday), or custom.
DatePreset presetForDay(DateTime day, DateTime today) {
  final t = dayOf(today);
  if (day == t) return DatePreset.today;
  if (day == addDays(t, -1)) return DatePreset.yesterday;
  return DatePreset.custom;
}
