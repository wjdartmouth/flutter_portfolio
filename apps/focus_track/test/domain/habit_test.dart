import 'package:flutter_test/flutter_test.dart';
import 'package:focus_track/features/habits/domain/habit.dart';
import 'package:focus_track/features/habits/domain/habit_accent.dart';
import 'package:focus_track/features/habits/domain/habit_icon_kind.dart';
import 'package:focus_track/shared/utils/calendar_date.dart';

void main() {
  final Habit habit = Habit(
    id: 'h1',
    name: 'Morning reading',
    note: 'Twenty minutes.',
    icon: HabitIconKind.book,
    accent: HabitAccent.teal,
    createdAt: DateTime(2026, 10, 1),
    completionDays: <DateTime>{DateTime(2026, 11, 9), DateTime(2026, 11, 10)},
  );

  test('toggleDay adds and then removes a calendar date', () {
    final Habit added = habit.toggleDay(DateTime(2026, 11, 11, 8));
    expect(added.isCompletedOn(DateTime(2026, 11, 11)), isTrue);
    expect(added.isCompletedOn(DateTime(2026, 11, 10)), isTrue);

    final Habit removed = added.toggleDay(DateTime(2026, 11, 11, 21));
    expect(removed.isCompletedOn(DateTime(2026, 11, 11)), isFalse);
  });

  test('isEligibleOn is false before the created date', () {
    expect(habit.isEligibleOn(DateTime(2026, 9, 30)), isFalse);
    expect(habit.isEligibleOn(DateTime(2026, 10, 1)), isTrue);
  });

  test('canToggleOn ignores future days and days before creation', () {
    final DateTime today = DateTime(2026, 11, 10);
    expect(habit.canToggleOn(DateTime(2026, 11, 11), today: today), isFalse);
    expect(habit.canToggleOn(DateTime(2026, 9, 30), today: today), isFalse);
    expect(habit.canToggleOn(DateTime(2026, 10, 1), today: today), isTrue);
    expect(habit.canToggleOn(today, today: today), isTrue);
  });

  test('json round-trips date keys and enums', () {
    final Habit restored = Habit.fromJson(habit.toJson());
    expect(restored, habit);
    expect(restored.completionDays.map(CalendarDate.toKey).toSet(), <String>{
      '2026-11-09',
      '2026-11-10',
    });
  });
}
