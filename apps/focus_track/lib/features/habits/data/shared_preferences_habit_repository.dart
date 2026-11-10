import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/habit.dart';
import 'habit_repository.dart';
import 'sample_habits.dart';

/// JSON list in [SharedPreferences]. First launch seeds sample habits.
///
/// An explicit empty list is kept if the user has already been seeded and then
/// cleared every habit, so the empty state can be demonstrated.
class SharedPreferencesHabitRepository implements HabitRepository {
  SharedPreferencesHabitRepository(this._prefs);

  static const String habitsKey = 'focus_track.habits.v1';
  static const String seededKey = 'focus_track.habits.seeded.v1';

  final SharedPreferences _prefs;

  @override
  Future<List<Habit>> load({DateTime? now}) async {
    final String? raw = _prefs.getString(habitsKey);
    if (raw == null) {
      if (_prefs.getBool(seededKey) == true) {
        return const <Habit>[];
      }
      final List<Habit> samples = buildSampleHabits(now: now);
      await save(samples);
      await _prefs.setBool(seededKey, true);
      return samples;
    }
    final List<dynamic> decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .map((dynamic item) => Habit.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<void> save(List<Habit> habits) async {
    final String encoded = jsonEncode(
      habits.map((Habit habit) => habit.toJson()).toList(),
    );
    await _prefs.setString(habitsKey, encoded);
    await _prefs.setBool(seededKey, true);
  }
}
