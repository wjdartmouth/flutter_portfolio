import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focus_track/app/app.dart';
import 'package:focus_track/app/providers.dart';
import 'package:focus_track/features/habits/data/habit_repository.dart';
import 'package:focus_track/features/habits/domain/habit.dart';
import 'package:focus_track/features/settings/data/theme_preferences.dart';
import 'package:go_router/go_router.dart';

final DateTime testNow = DateTime(2026, 11, 10, 18, 8);

Widget testApp({required List<Override> overrides, GoRouter? router}) {
  return ProviderScope(
    overrides: overrides,
    child: FocusTrackApp(router: router),
  );
}

List<Override> testOverrides({
  List<Habit> habits = const <Habit>[],
  ThemeMode themeMode = ThemeMode.system,
  DateTime? now,
}) {
  final DateTime clock = now ?? testNow;
  return <Override>[
    habitRepositoryProvider.overrideWithValue(InMemoryHabitRepository(habits)),
    themePreferencesProvider.overrideWithValue(
      InMemoryThemePreferences(themeMode),
    ),
    clockProvider.overrideWithValue(() => clock),
  ];
}

/// Delays [load] so widget tests can assert the loading skeleton.
class DelayedHabitRepository implements HabitRepository {
  DelayedHabitRepository(
    this._inner, {
    this.delay = const Duration(milliseconds: 3000),
  });

  final HabitRepository _inner;
  final Duration delay;

  @override
  Future<List<Habit>> load({DateTime? now}) async {
    await Future<void>.delayed(delay);
    return _inner.load(now: now);
  }

  @override
  Future<void> save(List<Habit> habits) => _inner.save(habits);
}
