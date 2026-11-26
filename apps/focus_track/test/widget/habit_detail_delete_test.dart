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
  final Habit language = samples[1];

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

  Future<void> settle(WidgetTester tester) async {
    await tester.pumpAndSettle(
      const Duration(milliseconds: 50),
      EnginePhase.sendSemanticsUpdate,
      const Duration(seconds: 8),
    );
    await tester.pump(const Duration(milliseconds: 1000));
  }

  Future<void> openLanguageDetail(WidgetTester tester) async {
    await tester.tap(find.text('Language practice'));
    await settle(tester);
    await tester.ensureVisible(find.text('Delete habit'));
    await tester.pump();
  }

  List<String> visibleNames(WidgetTester tester) {
    return tester
        .widgetList<HabitCard>(find.byType(HabitCard))
        .map((HabitCard card) => card.habit.name)
        .toList();
  }

  testWidgets('canceling detail delete leaves the habit and its history', (
    WidgetTester tester,
  ) async {
    await setPhoneFrame(tester);
    final InMemoryHabitRepository repository = InMemoryHabitRepository(samples);
    await tester.pumpWidget(testApp(overrides: overridesFor(repository)));
    await settle(tester);
    await openLanguageDetail(tester);

    await tester.tap(find.text('Delete habit'));
    await settle(tester);
    expect(find.text('Delete this habit?'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await settle(tester);

    expect(find.text('Delete this habit?'), findsNothing);
    expect(find.text('Language practice deleted.'), findsNothing);
    expect(find.text('Four weeks'), findsOneWidget);
    final List<Habit> saved = await repository.load();
    expect(saved, hasLength(5));
    expect(saved[1].id, language.id);
    expect(saved[1].completionDays, language.completionDays);
  });

  testWidgets(
    'confirming detail delete pops and undo restores history at the same index',
    (WidgetTester tester) async {
      await setPhoneFrame(tester);
      final InMemoryHabitRepository repository = InMemoryHabitRepository(
        samples,
      );
      await tester.pumpWidget(testApp(overrides: overridesFor(repository)));
      await settle(tester);
      expect(visibleNames(tester)[1], 'Language practice');

      await openLanguageDetail(tester);
      await tester.tap(find.text('Delete habit'));
      await settle(tester);
      await tester.tap(find.text('Delete'));
      await settle(tester);

      expect(find.text('Four weeks'), findsNothing);
      expect(find.text('FocusTrack'), findsOneWidget);
      expect(find.text('Language practice'), findsNothing);
      expect(find.text('Language practice deleted.'), findsOneWidget);
      expect(find.text('Undo'), findsOneWidget);
      expect(visibleNames(tester), isNot(contains('Language practice')));
      expect(
        (await repository.load()).map((Habit habit) => habit.id),
        isNot(contains(language.id)),
      );

      await tester.tap(find.text('Undo'));
      await settle(tester);

      expect(visibleNames(tester)[1], 'Language practice');
      expect(find.text('1 of 5 complete today'), findsOneWidget);
      final Habit restored = (await repository.load())[1];
      expect(restored.id, language.id);
      expect(restored.name, language.name);
      expect(restored.completionDays, language.completionDays);
    },
  );

  testWidgets(
    'Reduce Motion still shows undo after a confirmed detail delete',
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
      await openLanguageDetail(tester);

      await tester.tap(find.text('Delete habit'));
      await settle(tester);
      await tester.tap(find.text('Delete'));
      await settle(tester);

      expect(find.text('Language practice deleted.'), findsOneWidget);
      expect(find.text('Undo'), findsOneWidget);
      expect(find.text('Language practice'), findsNothing);

      await tester.tap(find.text('Undo'));
      await settle(tester);

      expect(visibleNames(tester)[1], 'Language practice');
      expect(
        (await repository.load())[1].completionDays,
        language.completionDays,
      );
    },
  );
}
