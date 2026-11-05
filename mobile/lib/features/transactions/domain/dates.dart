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

enum DatePreset { today, yesterday, thisWeek, thisMonth, custom }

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
    DatePreset.custom => null,
  };
}

/// The preset that names a single [day] (Today / Yesterday), or custom.
DatePreset presetForDay(DateTime day, DateTime today) {
  final t = dayOf(today);
  if (day == t) return DatePreset.today;
  if (day == addDays(t, -1)) return DatePreset.yesterday;
  return DatePreset.custom;
}
