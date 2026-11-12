import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus_track/features/habits/data/sample_habits.dart';
import 'package:focus_track/features/habits/domain/habit.dart';
import 'package:focus_track/features/habits/domain/habit_accent.dart';
import 'package:focus_track/features/habits/domain/habit_icon_kind.dart';
import 'package:focus_track/features/habits/presentation/widgets/completion_toggle.dart';
import 'package:focus_track/features/habits/presentation/widgets/habit_card.dart';

import '../helpers.dart';

void main() {
  final List<Habit> samples = buildSampleHabits(now: testNow);

  Future<void> setPhoneFrame(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1200));
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.binding.setSurfaceSize(null));
  }

  testWidgets('lists seeded habits and their names', (
    WidgetTester tester,
  ) async {
    await setPhoneFrame(tester);
    await tester.pumpWidget(testApp(overrides: testOverrides(habits: samples)));
    await tester.pumpAndSettle();

    expect(find.byType(HabitCard), findsNWidgets(samples.length));
    expect(find.text('Morning reading'), findsOneWidget);
    expect(find.text('Language practice'), findsOneWidget);
    expect(find.text('Teach one concept'), findsOneWidget);
    expect(find.text('Evening reflection'), findsOneWidget);
    expect(find.textContaining('complete today'), findsOneWidget);
  });

  testWidgets('checking off a habit updates the today summary', (
    WidgetTester tester,
  ) async {
    await setPhoneFrame(tester);
    await tester.pumpWidget(testApp(overrides: testOverrides(habits: samples)));
    await tester.pumpAndSettle();

    // Morning reading is already complete in the sample set; language practice is not.
    expect(find.text('1 of 5 complete today'), findsOneWidget);

    final Finder languageCard = find.ancestor(
      of: find.text('Language practice'),
      matching: find.byType(HabitCard),
    );
    await tester.tap(
      find.descendant(
        of: languageCard,
        matching: find.byType(CompletionToggle),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('2 of 5 complete today'), findsOneWidget);
  });

  testWidgets('opening a habit shows the detail screen', (
    WidgetTester tester,
  ) async {
    await setPhoneFrame(tester);
    await tester.pumpWidget(testApp(overrides: testOverrides(habits: samples)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Morning reading'));
    await tester.pumpAndSettle();

    expect(find.text('Last 28 days'), findsOneWidget);
    expect(find.text('Current streak'), findsOneWidget);
    expect(find.text('Best streak'), findsOneWidget);
  });

  testWidgets('completing the last habit celebrates a full day', (
    WidgetTester tester,
  ) async {
    await setPhoneFrame(tester);
    final List<Habit> habits = <Habit>[
      Habit(
        id: 'a',
        name: 'Morning reading',
        createdAt: DateTime(2026, 10, 1),
        icon: HabitIconKind.book,
        accent: HabitAccent.teal,
        completionDays: <DateTime>{DateTime(2026, 11, 10)},
      ),
      Habit(
        id: 'b',
        name: 'Language practice',
        createdAt: DateTime(2026, 10, 1),
        icon: HabitIconKind.language,
        accent: HabitAccent.terracotta,
        completionDays: const <DateTime>{},
      ),
    ];

    await tester.pumpWidget(testApp(overrides: testOverrides(habits: habits)));
    await tester.pumpAndSettle();
    expect(find.text('1 of 2 complete today'), findsOneWidget);

    final Finder languageCard = find.ancestor(
      of: find.text('Language practice'),
      matching: find.byType(HabitCard),
    );
    await tester.tap(
      find.descendant(
        of: languageCard,
        matching: find.byType(CompletionToggle),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Every habit is checked off today.'), findsOneWidget);
  });
}
