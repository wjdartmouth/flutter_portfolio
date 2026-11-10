import 'package:flutter/foundation.dart';

import '../../../shared/utils/calendar_date.dart';
import '../../habits/domain/habit.dart';

/// Completions versus eligible habits for a single calendar day.
@immutable
class DayProgress {
  const DayProgress({
    required this.date,
    required this.completed,
    required this.eligible,
  });

  final DateTime date;
  final int completed;
  final int eligible;

  double get rate => eligible == 0 ? 0 : completed / eligible;

  bool get isComplete => eligible > 0 && completed == eligible;
}

/// A Monday-aligned week of habit completions.
@immutable
class WeeklyProgress {
  const WeeklyProgress({
    required this.weekStart,
    required this.days,
  });

  final DateTime weekStart;
  final List<DayProgress> days;

  DateTime get weekEnd => CalendarDate.addDays(weekStart, 6);

  /// Includes future days, which are usually still zero.
  int get totalCompleted =>
      days.fold(0, (int sum, DayProgress day) => sum + day.completed);

  int get totalEligible =>
      days.fold(0, (int sum, DayProgress day) => sum + day.eligible);

  /// Completion rate through [through], excluding days after that date.
  double rateThrough(DateTime through) {
    final DateTime cutoff = CalendarDate.of(through);
    var completed = 0;
    var eligible = 0;
    for (final DayProgress day in days) {
      if (day.date.isAfter(cutoff)) {
        continue;
      }
      completed += day.completed;
      eligible += day.eligible;
    }
    if (eligible == 0) {
      return 0;
    }
    return completed / eligible;
  }

  static WeeklyProgress fromHabits(
    List<Habit> habits, {
    required DateTime weekStart,
  }) {
    final DateTime start = CalendarDate.mondayOf(weekStart);
    final List<DayProgress> days = List<DayProgress>.generate(7, (int index) {
      final DateTime date = CalendarDate.addDays(start, index);
      var eligible = 0;
      var completed = 0;
      for (final Habit habit in habits) {
        if (!habit.isEligibleOn(date)) {
          continue;
        }
        eligible++;
        if (habit.isCompletedOn(date)) {
          completed++;
        }
      }
      return DayProgress(date: date, completed: completed, eligible: eligible);
    });
    return WeeklyProgress(weekStart: start, days: days);
  }
}
