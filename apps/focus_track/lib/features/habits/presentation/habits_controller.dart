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

  /// Habits already in memory. Null only before the first load resolves.
  List<Habit>? get _loaded => state.asData?.value;

  Future<void> _commit(List<Habit> next) async {
    state = AsyncData<List<Habit>>(next);
    await _repository.save(next);
  }

  /// Runs [apply] against the in-memory list without awaiting first, so a
  /// dismiss handler can drop the row before the next frame. Falls back to
  /// the load future only when nothing is in memory yet. A null result skips
  /// the save.
  Future<void> _edit(List<Habit>? Function(List<Habit> current) apply) {
    final List<Habit>? loaded = _loaded;
    if (loaded == null) {
      return future.then((List<Habit> habits) {
        final List<Habit>? next = apply(List<Habit>.of(habits));
        if (next == null) {
          return Future<void>.value();
        }
        return _commit(next);
      });
    }
    final List<Habit>? next = apply(List<Habit>.of(loaded));
    if (next == null) {
      return Future<void>.value();
    }
    return _commit(next);
  }

  Future<void> toggleCompleted(String id, {DateTime? day}) {
    final DateTime date = CalendarDate.of(day ?? _now);
    final DateTime today = CalendarDate.today(_now);
    return _edit((List<Habit> current) {
      var changed = false;
      final List<Habit> next = <Habit>[];
      for (final Habit habit in current) {
        if (habit.id == id && habit.canToggleOn(date, today: today)) {
          next.add(habit.toggleDay(date));
          changed = true;
        } else {
          next.add(habit);
        }
      }
      return changed ? next : null;
    });
  }

  /// Applies Flutter's reorder index: when an item moves down, [newIndex]
  /// points at the slot after removal, so it is shifted back by one.
  Future<void> reorder(int oldIndex, int newIndex) {
    return _edit((List<Habit> current) {
      if (oldIndex < 0 || oldIndex >= current.length) {
        return null;
      }
      var target = newIndex;
      if (oldIndex < target) {
        target -= 1;
      }
      if (target < 0 || target >= current.length || target == oldIndex) {
        return null;
      }
      final Habit moved = current.removeAt(oldIndex);
      current.insert(target, moved);
      return current;
    });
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

  Future<void> deleteHabit(String id) {
    return _edit((List<Habit> current) {
      final List<Habit> next = current
          .where((Habit habit) => habit.id != id)
          .toList();
      return next.length == current.length ? null : next;
    });
  }

  /// Puts [habit] back into the list, including its completion history.
  ///
  /// [index] is clamped to the list. Omit it to append. A habit with the same
  /// id is replaced so undo cannot create a duplicate.
  Future<void> restoreHabit(Habit habit, {int? index}) {
    return _edit((List<Habit> current) {
      current.removeWhere((Habit item) => item.id == habit.id);
      final int insertAt = (index ?? current.length).clamp(0, current.length);
      current.insert(insertAt, habit);
      return current;
    });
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
