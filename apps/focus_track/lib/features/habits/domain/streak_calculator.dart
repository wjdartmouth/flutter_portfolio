import '../../../shared/utils/calendar_date.dart';

/// Streak rules used across the app.
///
/// A current streak is alive if the habit was completed today, or yesterday
/// (today is still in progress). It then counts consecutive calendar days
/// backward. A missed day before yesterday resets the current streak to zero.
/// The longest streak is the longest consecutive run in the whole history.
abstract final class StreakCalculator {
  static int current(Set<DateTime> completions, {DateTime? now}) {
    if (completions.isEmpty) {
      return 0;
    }
    final Set<DateTime> days = completions.map(CalendarDate.of).toSet();
    DateTime cursor = CalendarDate.today(now);
    if (!days.contains(cursor)) {
      cursor = CalendarDate.addDays(cursor, -1);
      if (!days.contains(cursor)) {
        return 0;
      }
    }
    var streak = 0;
    while (days.contains(cursor)) {
      streak++;
      cursor = CalendarDate.addDays(cursor, -1);
    }
    return streak;
  }

  static int longest(Set<DateTime> completions) {
    if (completions.isEmpty) {
      return 0;
    }
    final List<DateTime> sorted = completions.map(CalendarDate.of).toSet().toList()
      ..sort();
    var best = 1;
    var run = 1;
    for (var i = 1; i < sorted.length; i++) {
      if (CalendarDate.addDays(sorted[i - 1], 1) == sorted[i]) {
        run++;
        if (run > best) {
          best = run;
        }
      } else {
        run = 1;
      }
    }
    return best;
  }

  static int completedInRange(
    Set<DateTime> completions, {
    required DateTime start,
    required DateTime endInclusive,
  }) {
    final DateTime from = CalendarDate.of(start);
    final DateTime to = CalendarDate.of(endInclusive);
    return completions.map(CalendarDate.of).where((DateTime day) {
      return !day.isBefore(from) && !day.isAfter(to);
    }).length;
  }
}
