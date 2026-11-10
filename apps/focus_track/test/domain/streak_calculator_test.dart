import 'package:flutter_test/flutter_test.dart';
import 'package:focus_track/features/habits/domain/streak_calculator.dart';
import 'package:focus_track/shared/utils/calendar_date.dart';

void main() {
  final DateTime today = DateTime(2026, 11, 10);

  Set<DateTime> days(List<int> offsets) {
    return offsets.map((int ago) => CalendarDate.addDays(today, -ago)).toSet();
  }

  group('StreakCalculator.current', () {
    test('is zero when there are no completions', () {
      expect(StreakCalculator.current(const <DateTime>{}, now: today), 0);
    });

    test('counts back from today when today is complete', () {
      expect(StreakCalculator.current(days(const <int>[0, 1, 2, 3]), now: today), 4);
    });

    test('stays alive when today is still open but yesterday is complete', () {
      expect(StreakCalculator.current(days(const <int>[1, 2, 3]), now: today), 3);
    });

    test('resets when yesterday was missed', () {
      expect(StreakCalculator.current(days(const <int>[0, 2, 3]), now: today), 1);
      expect(StreakCalculator.current(days(const <int>[2, 3, 4]), now: today), 0);
    });

    test('ignores the time of day on a completion', () {
      final Set<DateTime> completions = <DateTime>{
        DateTime(2026, 11, 10, 23, 50),
        DateTime(2026, 11, 9, 0, 5),
      };
      expect(StreakCalculator.current(completions, now: today), 2);
    });
  });

  group('StreakCalculator.longest', () {
    test('is zero when empty', () {
      expect(StreakCalculator.longest(const <DateTime>{}), 0);
    });

    test('finds the longest consecutive run, not just the current one', () {
      final Set<DateTime> completions = <DateTime>{
        ...days(const <int>[0, 1]), // current 2
        ...days(const <int>[10, 11, 12, 13, 14]), // older 5
      };
      expect(StreakCalculator.longest(completions), 5);
    });

    test('treats a single day as a streak of one', () {
      expect(StreakCalculator.longest(days(const <int>[4])), 1);
    });
  });

  group('StreakCalculator.completedInRange', () {
    test('counts inclusive bounds and ignores dates outside', () {
      final Set<DateTime> completions = days(const <int>[0, 1, 2, 8]);
      expect(
        StreakCalculator.completedInRange(
          completions,
          start: DateTime(2026, 11, 9),
          endInclusive: today,
        ),
        2,
      );
    });
  });
}
