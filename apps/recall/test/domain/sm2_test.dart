import 'package:flutter_test/flutter_test.dart';
import 'package:recall/features/library/domain/schedule.dart';
import 'package:recall/features/library/domain/rating.dart';
import 'package:recall/features/review/domain/sm2.dart';
import 'package:recall/shared/utils/calendar_date.dart';

void main() {
  final DateTime today = DateTime(2026, 12, 3);

  Schedule pass(Schedule schedule, Rating rating, DateTime day) {
    return Sm2.apply(schedule: schedule, rating: rating, today: day);
  }

  test('first Good is a 1 day interval and leaves ease at 2.5', () {
    final Schedule next = pass(Schedule.fresh(today), Rating.good, today);

    expect(next.intervalDays, 1);
    expect(next.repetitions, 1);
    expect(next.ease, 2.5);
    expect(next.lapses, 0);
    expect(CalendarDate.isSameDay(next.due, DateTime(2026, 12, 4)), isTrue);
  });

  test('second Good is 6 days and the third multiplies by ease', () {
    final Schedule first = pass(Schedule.fresh(today), Rating.good, today);
    final Schedule second = pass(first, Rating.good, first.due);
    final Schedule third = pass(second, Rating.good, second.due);

    expect(second.intervalDays, 6);
    expect(second.repetitions, 2);
    expect(CalendarDate.isSameDay(second.due, DateTime(2026, 12, 10)), isTrue);
    expect(third.intervalDays, 15);
    expect(third.repetitions, 3);
    expect(third.ease, 2.5);
    expect(CalendarDate.isSameDay(third.due, DateTime(2026, 12, 25)), isTrue);
  });

  test('Again resets the streak, schedules 1 day, and lowers ease', () {
    final Schedule next = pass(Schedule.fresh(today), Rating.again, today);

    expect(next.repetitions, 0);
    expect(next.intervalDays, 1);
    expect(next.lapses, 1);
    expect(next.ease, 1.96);
    expect(CalendarDate.isSameDay(next.due, DateTime(2026, 12, 4)), isTrue);
  });

  test('Easy raises ease by 0.10 and Hard lowers it by 0.14', () {
    expect(Sm2.nextEase(Schedule.initialEase, Rating.easy.quality), 2.6);
    expect(Sm2.nextEase(Schedule.initialEase, Rating.hard.quality), 2.36);
    expect(Sm2.nextEase(Schedule.initialEase, Rating.good.quality), 2.5);
  });

  test('ease never drops below 1.3', () {
    var ease = Schedule.initialEase;
    for (var i = 0; i < 12; i++) {
      ease = Sm2.nextEase(ease, Rating.again.quality);
    }
    expect(ease, Schedule.minimumEase);
  });

  test('a later interval uses ease from before the update', () {
    final Schedule learned = Schedule(
      ease: 2.5,
      intervalDays: 6,
      repetitions: 2,
      due: today,
      lapses: 0,
    );
    final Schedule next = pass(learned, Rating.hard, today);

    expect(next.intervalDays, 15);
    expect(next.ease, 2.36);
    expect(next.repetitions, 3);
  });
}
