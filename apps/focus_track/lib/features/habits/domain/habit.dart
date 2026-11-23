import 'package:flutter/foundation.dart';

import '../../../shared/utils/calendar_date.dart';
import 'habit_accent.dart';
import 'habit_icon_kind.dart';
import 'streak_calculator.dart';

/// An immutable habit with a set of completed calendar dates.
@immutable
class Habit {
  const Habit({
    required this.id,
    required this.name,
    required this.createdAt,
    this.note = '',
    this.icon = HabitIconKind.focus,
    this.accent = HabitAccent.teal,
    this.completionDays = const <DateTime>{},
  });

  final String id;
  final String name;
  final String note;
  final HabitIconKind icon;
  final HabitAccent accent;
  final DateTime createdAt;
  final Set<DateTime> completionDays;

  bool isCompletedOn(DateTime day) =>
      completionDays.contains(CalendarDate.of(day));

  bool isEligibleOn(DateTime day) =>
      !CalendarDate.of(createdAt).isAfter(CalendarDate.of(day));

  /// A completion can be edited on an eligible day that is not in the future.
  bool canToggleOn(DateTime day, {required DateTime today}) {
    final DateTime date = CalendarDate.of(day);
    if (CalendarDate.isAfterDay(date, today)) {
      return false;
    }
    return isEligibleOn(date);
  }

  int currentStreak({DateTime? now}) =>
      StreakCalculator.current(completionDays, now: now);

  int longestStreak() => StreakCalculator.longest(completionDays);

  Habit toggleDay(DateTime day) {
    final DateTime date = CalendarDate.of(day);
    final Set<DateTime> next = Set<DateTime>.of(completionDays);
    if (next.contains(date)) {
      next.remove(date);
    } else {
      next.add(date);
    }
    return copyWith(completionDays: next);
  }

  Habit copyWith({
    String? id,
    String? name,
    String? note,
    HabitIconKind? icon,
    HabitAccent? accent,
    DateTime? createdAt,
    Set<DateTime>? completionDays,
  }) {
    return Habit(
      id: id ?? this.id,
      name: name ?? this.name,
      note: note ?? this.note,
      icon: icon ?? this.icon,
      accent: accent ?? this.accent,
      createdAt: createdAt ?? this.createdAt,
      completionDays: completionDays ?? this.completionDays,
    );
  }

  Map<String, dynamic> toJson() {
    final List<String> days = completionDays.map(CalendarDate.toKey).toList()
      ..sort();
    return <String, dynamic>{
      'id': id,
      'name': name,
      'note': note,
      'icon': icon.name,
      'accent': accent.name,
      'createdAt': CalendarDate.toKey(createdAt),
      'completionDays': days,
    };
  }

  factory Habit.fromJson(Map<String, dynamic> json) {
    final List<dynamic> rawDays =
        json['completionDays'] as List<dynamic>? ?? const <dynamic>[];
    return Habit(
      id: json['id'] as String,
      name: json['name'] as String,
      note: json['note'] as String? ?? '',
      icon: HabitIconKind.fromName(json['icon'] as String? ?? 'focus'),
      accent: HabitAccent.fromName(json['accent'] as String? ?? 'teal'),
      createdAt: CalendarDate.fromKey(json['createdAt'] as String),
      completionDays: rawDays
          .map((dynamic value) => CalendarDate.fromKey(value as String))
          .toSet(),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is Habit &&
        other.id == id &&
        other.name == name &&
        other.note == note &&
        other.icon == icon &&
        other.accent == accent &&
        CalendarDate.isSameDay(other.createdAt, createdAt) &&
        setEquals(other.completionDays, completionDays);
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    note,
    icon,
    accent,
    CalendarDate.toKey(createdAt),
    Object.hashAll(completionDays.map(CalendarDate.toKey).toList()..sort()),
  );
}
