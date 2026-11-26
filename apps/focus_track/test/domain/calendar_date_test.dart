import 'package:flutter_test/flutter_test.dart';
import 'package:focus_track/shared/utils/calendar_date.dart';

void main() {
  group('CalendarDate', () {
    test('strips the time component', () {
      expect(
        CalendarDate.of(DateTime(2026, 11, 10, 23, 59, 30)),
        DateTime(2026, 11, 10),
      );
    });

    test('addDays crosses month and year boundaries without DST issues', () {
      expect(
        CalendarDate.addDays(DateTime(2026, 11, 30), 1),
        DateTime(2026, 12, 1),
      );
      expect(
        CalendarDate.addDays(DateTime(2026, 12, 31), 1),
        DateTime(2027, 1, 1),
      );
      expect(
        CalendarDate.addDays(DateTime(2026, 11, 10), -10),
        DateTime(2026, 10, 31),
      );
    });

    test('mondayOf starts the week on Monday', () {
      // Tuesday 10 November 2026
      expect(
        CalendarDate.mondayOf(DateTime(2026, 11, 10)),
        DateTime(2026, 11, 9),
      );
      // Monday stays itself
      expect(
        CalendarDate.mondayOf(DateTime(2026, 11, 9)),
        DateTime(2026, 11, 9),
      );
      // Sunday belongs to the week that started the previous Monday
      expect(
        CalendarDate.mondayOf(DateTime(2026, 11, 15)),
        DateTime(2026, 11, 9),
      );
    });

    test('fourWeekGridStart ends on the Sunday of the current week', () {
      // Tuesday 10 November 2026 → Monday 19 October through Sunday 15 November.
      expect(
        CalendarDate.fourWeekGridStart(DateTime(2026, 11, 10)),
        DateTime(2026, 10, 19),
      );
      expect(
        CalendarDate.sundayOf(DateTime(2026, 11, 10)),
        DateTime(2026, 11, 15),
      );
      expect(
        CalendarDate.addDays(
          CalendarDate.fourWeekGridStart(DateTime(2026, 11, 10)),
          27,
        ),
        DateTime(2026, 11, 15),
      );
      // Monday and Sunday of that week share the same window.
      expect(
        CalendarDate.fourWeekGridStart(DateTime(2026, 11, 9)),
        DateTime(2026, 10, 19),
      );
      expect(
        CalendarDate.sundayOf(DateTime(2026, 11, 9)),
        DateTime(2026, 11, 15),
      );
      expect(
        CalendarDate.fourWeekGridStart(DateTime(2026, 11, 15)),
        DateTime(2026, 10, 19),
      );
      expect(
        CalendarDate.sundayOf(DateTime(2026, 11, 15)),
        DateTime(2026, 11, 15),
      );
    });

    test('round-trips a date key', () {
      const String key = '2026-11-10';
      expect(CalendarDate.toKey(DateTime(2026, 11, 10, 18, 8)), key);
      expect(CalendarDate.fromKey(key), DateTime(2026, 11, 10));
    });
  });
}
