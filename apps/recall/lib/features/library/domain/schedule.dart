import 'package:flutter/foundation.dart';

import '../../../shared/utils/calendar_date.dart';

/// Day-sized SM-2 memory state for one card.
@immutable
class Schedule {
  const Schedule({
    required this.ease,
    required this.intervalDays,
    required this.repetitions,
    required this.due,
    required this.lapses,
  });

  /// SM-2's starting ease factor.
  static const double initialEase = 2.5;

  /// SM-2 never lets ease fall below this.
  static const double minimumEase = 1.3;

  final double ease;

  /// Days until [due]. Zero means the card has never been passed.
  final int intervalDays;

  /// Successful reviews in a row. Again resets this to zero.
  final int repetitions;

  /// Calendar day the card should next be studied.
  final DateTime due;

  /// Times the card has been rated Again.
  final int lapses;

  /// A new card is due on [day] and has never been reviewed.
  factory Schedule.fresh(DateTime day) {
    return Schedule(
      ease: initialEase,
      intervalDays: 0,
      repetitions: 0,
      due: CalendarDate.of(day),
      lapses: 0,
    );
  }

  bool get isNew => repetitions == 0 && lapses == 0;

  /// Due today or earlier. Tomorrow is not due.
  bool isDueOn(DateTime day) => !CalendarDate.isAfterDay(due, day);

  Schedule copyWith({
    double? ease,
    int? intervalDays,
    int? repetitions,
    DateTime? due,
    int? lapses,
  }) {
    return Schedule(
      ease: ease ?? this.ease,
      intervalDays: intervalDays ?? this.intervalDays,
      repetitions: repetitions ?? this.repetitions,
      due: due ?? this.due,
      lapses: lapses ?? this.lapses,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'ease': ease,
      'intervalDays': intervalDays,
      'repetitions': repetitions,
      'due': CalendarDate.toKey(due),
      'lapses': lapses,
    };
  }

  factory Schedule.fromJson(Map<String, dynamic> json) {
    return Schedule(
      ease: (json['ease'] as num).toDouble(),
      intervalDays: json['intervalDays'] as int,
      repetitions: json['repetitions'] as int,
      due: CalendarDate.fromKey(json['due'] as String),
      lapses: json['lapses'] as int? ?? 0,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is Schedule &&
        other.ease == ease &&
        other.intervalDays == intervalDays &&
        other.repetitions == repetitions &&
        other.lapses == lapses &&
        CalendarDate.isSameDay(other.due, due);
  }

  @override
  int get hashCode => Object.hash(
    ease,
    intervalDays,
    repetitions,
    lapses,
    CalendarDate.toKey(due),
  );
}
