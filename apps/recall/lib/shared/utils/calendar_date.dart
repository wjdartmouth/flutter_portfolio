/// Date-only helpers in the local calendar. A due day is midnight, so a
/// review at 23:59 and one at 00:01 the next morning land on different days.
abstract final class CalendarDate {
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

  /// Whole calendar days from [from] to [to]. Negative when [to] is earlier.
  static int daysFrom(DateTime from, DateTime to) {
    final DateTime start = DateTime.utc(from.year, from.month, from.day);
    final DateTime end = DateTime.utc(to.year, to.month, to.day);
    return end.difference(start).inDays;
  }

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
