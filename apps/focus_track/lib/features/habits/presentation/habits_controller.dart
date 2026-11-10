import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../shared/utils/calendar_date.dart';
import '../data/habit_repository.dart';
import '../data/sample_habits.dart';
import '../domain/habit.dart';
import '../domain/habit_accent.dart';
import '../domain/habit_icon_kind.dart';

final habitsControllerProvider =
    AsyncNotifierProvider<HabitsController, List<Habit>>(HabitsController.new);

class HabitsController extends AsyncNotifier<List<Habit>> {
  HabitRepository get _repository => ref.read(habitRepositoryProvider);

  DateTime get _now => ref.read(clockProvider)();

  @override
  Future<List<Habit>> build() {
    return _repository.load(now: _now);
  }

  Future<void> _commit(List<Habit> next) async {
    state = AsyncData<List<Habit>>(next);
    await _repository.save(next);
  }

  Future<void> toggleCompleted(String id, {DateTime? day}) async {
    final List<Habit> current = await future;
    final DateTime date = CalendarDate.of(day ?? _now);
    final List<Habit> next = <Habit>[
      for (final Habit habit in current)
        if (habit.id == id) habit.toggleDay(date) else habit,
    ];
    await _commit(next);
  }

  Future<Habit> addHabit({
    required String name,
    String note = '',
    HabitIconKind icon = HabitIconKind.focus,
    HabitAccent accent = HabitAccent.teal,
  }) async {
    final List<Habit> current = await future;
    final Habit habit = Habit(
      id: 'habit-${_now.microsecondsSinceEpoch}',
      name: name.trim(),
      note: note.trim(),
      icon: icon,
      accent: accent,
      createdAt: CalendarDate.today(_now),
    );
    await _commit(<Habit>[...current, habit]);
    return habit;
  }

  Future<void> updateHabit(Habit habit) async {
    final List<Habit> current = await future;
    final List<Habit> next = <Habit>[
      for (final Habit item in current)
        if (item.id == habit.id) habit else item,
    ];
    await _commit(next);
  }

  Future<void> deleteHabit(String id) async {
    final List<Habit> current = await future;
    await _commit(current.where((Habit habit) => habit.id != id).toList());
  }

  Future<void> clearAll() async {
    await _commit(const <Habit>[]);
  }

  Future<void> restoreSamples() async {
    await _commit(buildSampleHabits(now: _now));
  }
}

final habitByIdProvider = Provider.family<AsyncValue<Habit?>, String>((
  Ref ref,
  String id,
) {
  return ref.watch(habitsControllerProvider).whenData((List<Habit> habits) {
    for (final Habit habit in habits) {
      if (habit.id == id) {
        return habit;
      }
    }
    return null;
  });
});
