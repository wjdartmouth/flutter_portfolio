import 'package:flutter_test/flutter_test.dart';
import 'package:focus_track/features/habits/domain/habit.dart';
import 'package:focus_track/features/progress/domain/weekly_progress.dart';
import 'package:focus_track/shared/utils/calendar_date.dart';

void main() {
  // Week of Monday 9 November 2026.
  final DateTime weekStart = DateTime(2026, 11, 9);
  final DateTime today = DateTime(2026, 11, 10); // Tuesday

  final Habit older = Habit(
    id: 'older',
    name: 'Reading',
    createdAt: DateTime(2026, 10, 1),
    completionDays: <DateTime>{DateTime(2026, 11, 9), DateTime(2026, 11, 10)},
  );

  final Habit newer = Habit(
    id: 'newer',
    name: 'Reflection',
    createdAt: DateTime(2026, 11, 10),
    completionDays: const <DateTime>{},
  );

  test('counts a habit only on or after its created date', () {
    final WeeklyProgress week = WeeklyProgress.fromHabits(
      <Habit>[older, newer],
      weekStart: weekStart,
    );

    final DayProgress monday = week.days.first;
    expect(monday.date, DateTime(2026, 11, 9));
    expect(monday.eligible, 1);
    expect(monday.completed, 1);

    final DayProgress tuesday = week.days[1];
    expect(tuesday.eligible, 2);
    expect(tuesday.completed, 1);
  });

  test('rateThrough ignores future days in the same week', () {
    final Habit habit = Habit(
      id: 'h',
      name: 'Reading',
      createdAt: DateTime(2026, 10, 1),
      completionDays: <DateTime>{
        DateTime(2026, 11, 9),
        DateTime(2026, 11, 10),
      },
    );
    final WeeklyProgress week = WeeklyProgress.fromHabits(
      <Habit>[habit],
      weekStart: weekStart,
    );

    // Through Tuesday: 2 of 2 days.
    expect(week.rateThrough(today), 1);
    // If we included the rest of the week the rate would drop.
    expect(week.totalEligible, 7);
  });

  test('mondayOf alignment is used even if weekStart is mid-week', () {
    final WeeklyProgress week = WeeklyProgress.fromHabits(
      const <Habit>[],
      weekStart: DateTime(2026, 11, 11),
    );
    expect(week.weekStart, CalendarDate.mondayOf(DateTime(2026, 11, 11)));
    expect(week.days.length, 7);
  });
}
