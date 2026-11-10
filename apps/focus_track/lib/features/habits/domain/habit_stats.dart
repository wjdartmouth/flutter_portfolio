import 'package:flutter/foundation.dart';

import '../../../shared/utils/calendar_date.dart';
import 'habit.dart';
import 'streak_calculator.dart';

@immutable
class HabitStats {
  const HabitStats({
    required this.currentStreak,
    required this.longestStreak,
    required this.completedToday,
    required this.completedThisWeek,
  });

  final int currentStreak;
  final int longestStreak;
  final bool completedToday;
  final int completedThisWeek;

  factory HabitStats.from(Habit habit, {DateTime? now}) {
    final DateTime today = CalendarDate.today(now);
    final DateTime weekStart = CalendarDate.mondayOf(today);
    return HabitStats(
      currentStreak: habit.currentStreak(now: today),
      longestStreak: habit.longestStreak(),
      completedToday: habit.isCompletedOn(today),
      completedThisWeek: StreakCalculator.completedInRange(
        habit.completionDays,
        start: weekStart,
        endInclusive: today,
      ),
    );
  }
}
