import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus_track/app/providers.dart';
import 'package:focus_track/features/habits/data/habit_repository.dart';
import 'package:focus_track/features/habits/data/sample_habits.dart';
import 'package:focus_track/features/habits/domain/habit.dart';
import 'package:focus_track/features/habits/presentation/widgets/habit_card.dart';
import 'package:focus_track/features/settings/data/theme_preferences.dart';

import '../helpers.dart';

void main() {
  final List<Habit> samples = buildSampleHabits(now: testNow);

  Future<void> setPhoneFrame(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1400));
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.binding.setSurfaceSize(null));
  }

  List<Override> overridesFor(InMemoryHabitRepository repository) {
    return <Override>[
      habitRepositoryProvider.overrideWithValue(repository),
      themePreferencesProvider.overrideWithValue(InMemoryThemePreferences()),
      clockProvider.overrideWithValue(() => testNow),
    ];
  }

  List<String> visibleNames(WidgetTester tester) {
    return tester
        .widgetList<HabitCard>(find.byType(HabitCard))
        .map((HabitCard card) => card.habit.name)
        .toList();
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pumpAndSettle(
      const Duration(milliseconds: 50),
      EnginePhase.sendSemanticsUpdate,
      const Duration(seconds: 8),
    );
    await tester.pump(const Duration(milliseconds: 1000));
  }

  Future<void> dragReorderHandle(WidgetTester tester, Finder handle) async {
    final TestGesture drag = await tester.startGesture(
      tester.getCenter(handle),
    );
    await tester.pump(kPressTimeout);
    // A short move wins the gesture from the scroll view. The second move
    // crosses into the next row. Flutter treats a slightly longer drag as a
    // drop back into the original slot, so this distance stays inside one row.
    await drag.moveBy(const Offset(0, 15));
    await tester.pump();
    await drag.moveBy(const Offset(0, 55));
    await tester.pump();
    await drag.up();
    await settle(tester);
  }

  testWidgets(
    'reordering a habit changes the visible order and survives a rebuild',
    (WidgetTester tester) async {
      await setPhoneFrame(tester);
      final InMemoryHabitRepository repository = InMemoryHabitRepository(
        samples,
      );
      final List<Override> overrides = overridesFor(repository);

      await tester.pumpWidget(testApp(overrides: overrides));
      await settle(tester);

      expect(visibleNames(tester).first, 'Morning reading');
      expect(visibleNames(tester)[1], 'Language practice');

      final Finder handle = find.descendant(
        of: find.ancestor(
          of: find.text('Morning reading'),
          matching: find.byType(HabitCard),
        ),
        matching: find.byTooltip('Reorder habit'),
      );
      await dragReorderHandle(tester, handle);
      expect(visibleNames(tester).first, 'Language practice');
      expect(visibleNames(tester)[1], 'Morning reading');
      expect(
        (await repository.load()).map((Habit habit) => habit.name).take(2),
        <String>['Language practice', 'Morning reading'],
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(testApp(overrides: overrides));
      await settle(tester);

      expect(visibleNames(tester).take(2), <String>[
        'Language practice',
        'Morning reading',
      ]);
    },
  );

  testWidgets(
    'swiping a habit deletes it and undo restores history at the same index',
    (WidgetTester tester) async {
      await setPhoneFrame(tester);
      final InMemoryHabitRepository repository = InMemoryHabitRepository(
        samples,
      );
      final Habit language = samples[1];

      await tester.pumpWidget(testApp(overrides: overridesFor(repository)));
      await settle(tester);

      expect(find.text('1 of 5 complete today'), findsOneWidget);
      expect(visibleNames(tester)[1], 'Language practice');

      await tester.drag(find.text('Language practice'), const Offset(-500, 0));
      await settle(tester);

      expect(find.text('Language practice'), findsNothing);
      expect(find.text('Language practice deleted.'), findsOneWidget);
      expect(find.text('1 of 4 complete today'), findsOneWidget);
      expect(visibleNames(tester), isNot(contains('Language practice')));

      await tester.tap(find.text('Undo'));
      await settle(tester);

      expect(find.text('Language practice'), findsOneWidget);
      expect(find.text('1 of 5 complete today'), findsOneWidget);
      expect(visibleNames(tester)[1], 'Language practice');
      final Habit restored = (await repository.load())[1];
      expect(restored.name, language.name);
      expect(restored.completionDays, language.completionDays);
      expect(find.text('5'), findsWidgets);
    },
  );

  testWidgets(
    'Reduce Motion still reorders and restores a swipe without hanging',
    (WidgetTester tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );

      await setPhoneFrame(tester);
      final InMemoryHabitRepository repository = InMemoryHabitRepository(
        samples,
      );
      await tester.pumpWidget(testApp(overrides: overridesFor(repository)));
      await settle(tester);

      final Finder handle = find.descendant(
        of: find.ancestor(
          of: find.text('Morning reading'),
          matching: find.byType(HabitCard),
        ),
        matching: find.byTooltip('Reorder habit'),
      );
      await dragReorderHandle(tester, handle);
      expect(visibleNames(tester).first, 'Language practice');

      await tester.drag(find.text('Evening reflection'), const Offset(-500, 0));
      await settle(tester);
      expect(find.text('Evening reflection'), findsNothing);
      expect(find.text('Evening reflection deleted.'), findsOneWidget);

      await tester.tap(find.text('Undo'));
      await settle(tester);
      expect(find.text('Evening reflection'), findsOneWidget);
      expect(
        (await repository.load()).map((Habit habit) => habit.name),
        contains('Evening reflection'),
      );
    },
  );
}
