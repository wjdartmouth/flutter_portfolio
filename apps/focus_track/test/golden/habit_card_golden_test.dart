import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus_track/app/theme/app_theme.dart';
import 'package:focus_track/features/habits/domain/habit.dart';
import 'package:focus_track/features/habits/domain/habit_accent.dart';
import 'package:focus_track/features/habits/domain/habit_icon_kind.dart';
import 'package:focus_track/features/habits/domain/habit_stats.dart';
import 'package:focus_track/features/habits/presentation/widgets/habit_card.dart';

void main() {
  final Habit habit = Habit(
    id: 'sample-reading',
    name: 'Morning reading',
    note: 'Twenty minutes.',
    icon: HabitIconKind.book,
    accent: HabitAccent.teal,
    createdAt: DateTime(2026, 10, 1),
    completionDays: <DateTime>{DateTime(2026, 11, 8), DateTime(2026, 11, 9)},
  );

  testWidgets('habit card golden — unchecked light', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 160));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: HabitCard(
              habit: habit,
              stats: HabitStats.from(habit, now: DateTime(2026, 11, 10)),
              onToggleToday: () {},
              onOpen: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(HabitCard),
      matchesGoldenFile('goldens/habit_card_light.png'),
    );
  });

  testWidgets('habit card golden — unchecked dark', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 160));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: HabitCard(
              habit: habit,
              stats: HabitStats.from(habit, now: DateTime(2026, 11, 10)),
              onToggleToday: () {},
              onOpen: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(HabitCard),
      matchesGoldenFile('goldens/habit_card_dark.png'),
    );
  });
}
