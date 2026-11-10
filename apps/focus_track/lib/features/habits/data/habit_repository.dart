import '../domain/habit.dart';

/// Persistence boundary for habits. The UI talks only to Riverpod notifiers.
abstract class HabitRepository {
  Future<List<Habit>> load({DateTime? now});

  Future<void> save(List<Habit> habits);
}

/// In-memory store used in widget tests and as a simple fake.
class InMemoryHabitRepository implements HabitRepository {
  InMemoryHabitRepository([List<Habit>? habits]) : _habits = List<Habit>.of(habits ?? const <Habit>[]);

  List<Habit> _habits;

  @override
  Future<List<Habit>> load({DateTime? now}) async => List<Habit>.of(_habits);

  @override
  Future<void> save(List<Habit> habits) async {
    _habits = List<Habit>.of(habits);
  }
}
