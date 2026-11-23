import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus_track/app/providers.dart';
import 'package:focus_track/features/habits/data/habit_repository.dart';
import 'package:focus_track/features/habits/domain/habit.dart';
import 'package:focus_track/features/habits/presentation/habits_controller.dart';

import '../helpers.dart';

void main() {
  Habit habit(
    String id,
    String name, {
    Set<DateTime> days = const <DateTime>{},
    DateTime? createdAt,
  }) {
    return Habit(
      id: id,
      name: name,
      note: '$name note',
      createdAt: createdAt ?? DateTime(2026, 10, 1),
      completionDays: days,
    );
  }

  Future<({ProviderContainer container, InMemoryHabitRepository repository})>
  boot(List<Habit> habits) async {
    final InMemoryHabitRepository repository = InMemoryHabitRepository(habits);
    final ProviderContainer container = ProviderContainer(
      overrides: <Override>[
        habitRepositoryProvider.overrideWithValue(repository),
        clockProvider.overrideWithValue(() => testNow),
      ],
    );
    addTearDown(container.dispose);
    await container.read(habitsControllerProvider.future);
    return (container: container, repository: repository);
  }

  List<String> ids(ProviderContainer container) {
    return container
        .read(habitsControllerProvider)
        .requireValue
        .map((Habit habit) => habit.id)
        .toList();
  }

  test('reorder moves a habit down and persists the list order', () async {
    final result = await boot(<Habit>[
      habit('a', 'Morning reading'),
      habit('b', 'Language practice'),
      habit('c', 'Worked examples'),
    ]);
    final HabitsController controller = result.container.read(
      habitsControllerProvider.notifier,
    );

    // Flutter reports the post-removal slot when an item moves down.
    await controller.reorder(0, 3);

    expect(ids(result.container), <String>['b', 'c', 'a']);
    expect(
      (await result.repository.load()).map((Habit item) => item.id).toList(),
      <String>['b', 'c', 'a'],
    );
  });

  test('reorder moves a habit up without shifting the index', () async {
    final result = await boot(<Habit>[
      habit('a', 'Morning reading'),
      habit('b', 'Language practice'),
      habit('c', 'Worked examples'),
    ]);

    await result.container
        .read(habitsControllerProvider.notifier)
        .reorder(2, 0);

    expect(ids(result.container), <String>['c', 'a', 'b']);
  });

  test('reorder ignores a drop that lands on the same slot', () async {
    final result = await boot(<Habit>[
      habit('a', 'Morning reading'),
      habit('b', 'Language practice'),
    ]);

    await result.container
        .read(habitsControllerProvider.notifier)
        .reorder(0, 1);

    expect(ids(result.container), <String>['a', 'b']);
  });

  test(
    'restoreHabit inserts at the original index with completion history',
    () async {
      final Habit reading = habit(
        'a',
        'Morning reading',
        days: <DateTime>{
          DateTime(2026, 11, 8),
          DateTime(2026, 11, 9),
          DateTime(2026, 11, 10),
        },
      );
      final result = await boot(<Habit>[
        reading,
        habit('b', 'Language practice'),
        habit('c', 'Worked examples'),
      ]);
      final HabitsController controller = result.container.read(
        habitsControllerProvider.notifier,
      );

      await controller.deleteHabit(reading.id);
      expect(ids(result.container), <String>['b', 'c']);

      await controller.restoreHabit(reading, index: 0);

      final List<Habit> restored = result.container
          .read(habitsControllerProvider)
          .requireValue;
      expect(restored.map((Habit item) => item.id).toList(), <String>[
        'a',
        'b',
        'c',
      ]);
      expect(restored.first, reading);
      expect(
        (await result.repository.load()).first.completionDays,
        reading.completionDays,
      );
    },
  );

  test(
    'restoreHabit appends when no index is given and clamps a late index',
    () async {
      final Habit reading = habit('a', 'Morning reading');
      final result = await boot(<Habit>[
        reading,
        habit('b', 'Language practice'),
      ]);
      final HabitsController controller = result.container.read(
        habitsControllerProvider.notifier,
      );

      await controller.deleteHabit('a');
      await controller.restoreHabit(reading);
      expect(ids(result.container), <String>['b', 'a']);

      await controller.deleteHabit('a');
      await controller.restoreHabit(reading, index: 8);
      expect(ids(result.container), <String>['b', 'a']);

      await controller.deleteHabit('a');
      await controller.restoreHabit(reading, index: -3);
      expect(ids(result.container), <String>['a', 'b']);
    },
  );

  test(
    'toggleCompleted ignores future days and days before the habit existed',
    () async {
      final Habit reading = habit(
        'a',
        'Morning reading',
        createdAt: DateTime(2026, 11, 8),
        days: <DateTime>{DateTime(2026, 11, 9)},
      );
      final result = await boot(<Habit>[reading]);
      final HabitsController controller = result.container.read(
        habitsControllerProvider.notifier,
      );

      await controller.toggleCompleted(reading.id, day: DateTime(2026, 11, 11));
      await controller.toggleCompleted(reading.id, day: DateTime(2026, 11, 1));

      Habit current() =>
          result.container.read(habitsControllerProvider).requireValue.single;
      expect(current().completionDays, reading.completionDays);

      await controller.toggleCompleted(reading.id, day: DateTime(2026, 11, 8));
      expect(current().isCompletedOn(DateTime(2026, 11, 8)), isTrue);
      expect(current().isCompletedOn(DateTime(2026, 11, 9)), isTrue);
      expect(current().isCompletedOn(DateTime(2026, 11, 11)), isFalse);
    },
  );
}
