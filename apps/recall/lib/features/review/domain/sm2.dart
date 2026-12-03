import '../../../shared/utils/calendar_date.dart';
import '../../library/domain/rating.dart';
import '../../library/domain/schedule.dart';

/// A small SM-2 scheduler (SuperMemo 2, P. A. Wozniak, 1987).
///
/// Intervals are whole days, which is easy to explain and easy to test.
/// Each card stores an ease factor, a success streak, an interval, a due day,
/// and a lapse count.
///
/// Buttons map to SM-2 quality:
/// - Again = 1, a miss
/// - Hard = 3
/// - Good = 4
/// - Easy = 5
///
/// Ease, stored to two decimal places and never below 1.3:
/// ```
/// ease' = ease + (0.1 - (5 - q) * (0.08 + (5 - q) * 0.02))
/// ```
/// Good (q = 4) leaves ease unchanged. Easy raises it by 0.10.
/// Hard lowers it by 0.14. Again lowers it by 0.54.
///
/// The interval uses the ease from before that update:
/// - a miss (q < 3) resets the success streak and sets the interval to 1 day
/// - the first success is 1 day
/// - the second success is 6 days
/// - later successes are round(interval * ease), at least 1 day
///
/// The due day is today plus that interval. A miss is still due tomorrow in
/// storage. [ReviewSession] may show the card once more in the same sitting;
/// the last rating of the sitting is the schedule that is saved.
abstract final class Sm2 {
  static Schedule apply({
    required Schedule schedule,
    required Rating rating,
    required DateTime today,
  }) {
    final int quality = rating.quality;
    final int interval = _interval(
      intervalDays: schedule.intervalDays,
      repetitions: schedule.repetitions,
      ease: schedule.ease,
      quality: quality,
    );
    return Schedule(
      ease: nextEase(schedule.ease, quality),
      intervalDays: interval,
      repetitions: quality < 3 ? 0 : schedule.repetitions + 1,
      due: CalendarDate.addDays(today, interval),
      lapses: quality < 3 ? schedule.lapses + 1 : schedule.lapses,
    );
  }

  /// Ease after one rating, clamped to [Schedule.minimumEase] and rounded
  /// to two decimal places so saved JSON does not drift.
  static double nextEase(double ease, int quality) {
    final int gap = 5 - quality;
    final int hundredths = (ease * 100).round() + 10 - (gap * 8) - (gap * gap * 2);
    final int clamped = hundredths < 130 ? 130 : hundredths;
    return clamped / 100;
  }

  static int _interval({
    required int intervalDays,
    required int repetitions,
    required double ease,
    required int quality,
  }) {
    if (quality < 3) {
      return 1;
    }
    if (repetitions <= 0) {
      return 1;
    }
    if (repetitions == 1) {
      return 6;
    }
    final int next = (intervalDays * ease).round();
    return next < 1 ? 1 : next;
  }
}
