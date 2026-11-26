/// Date-only helpers in the local calendar. Time is always midnight.
///
/// Completions and streaks are compared on calendar dates, not timestamps,
/// so a check-off at 23:59 and one at 00:01 the next day land on different days.
abstract final class CalendarDate {
  static DateTime today([DateTime? now]) {
    final DateTime value = now ?? DateTime.now();
    return of(value);
  }

  static DateTime of(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  static DateTime addDays(DateTime date, int days) {
    final DateTime day = of(date);
    return DateTime(day.year, day.month, day.day + days);
  }

  static bool isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static bool isBeforeDay(DateTime a, DateTime b) => of(a).isBefore(of(b));

  static bool isAfterDay(DateTime a, DateTime b) => of(a).isAfter(of(b));

  /// Monday as the start of the week, matching a typical planning week in Japan.
  static DateTime mondayOf(DateTime date) {
    final DateTime day = of(date);
    return DateTime(
      day.year,
      day.month,
      day.day - (day.weekday - DateTime.monday),
    );
  }

  /// Sunday that closes the Monday-start week containing [date].
  static DateTime sundayOf(DateTime date) => addDays(mondayOf(date), 6);

  /// Monday that opens a four-week grid ending on [sundayOf] for [date].
  ///
  /// The window is 28 days: four Monday–Sunday weeks. Tuesday 10 November
  /// 2026 starts on Monday 19 October and runs through Sunday 15 November.
  static DateTime fourWeekGridStart(DateTime date) =>
      addDays(mondayOf(date), -21);

  static String toKey(DateTime date) {
    final DateTime day = of(date);
    final String y = day.year.toString().padLeft(4, '0');
    final String m = day.month.toString().padLeft(2, '0');
    final String d = day.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static DateTime fromKey(String key) {
    final List<String> parts = key.split('-');
    if (parts.length != 3) {
      throw FormatException('Invalid date key: $key');
    }
    return DateTime(
      int.parse(parts[0]),
      int.parse(parts[1]),
      int.parse(parts[2]),
    );
  }
}
