import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus_track/app/theme/app_colors.dart';
import 'package:focus_track/app/theme/app_theme.dart';
import 'package:focus_track/features/habits/domain/habit.dart';
import 'package:focus_track/features/habits/domain/habit_accent.dart';
import 'package:focus_track/features/habits/presentation/widgets/day_grid.dart';

void main() {
  final DateTime today = DateTime(2026, 11, 10);
  final Habit habit = Habit(
    id: 'grid',
    name: 'Morning reading',
    createdAt: DateTime(2026, 10, 26),
    accent: HabitAccent.teal,
    completionDays: <DateTime>{
      DateTime(2026, 11, 2),
      DateTime(2026, 11, 3),
      DateTime(2026, 11, 4),
      DateTime(2026, 11, 5),
      DateTime(2026, 11, 7),
      DateTime(2026, 11, 8),
      DateTime(2026, 11, 9),
    },
  );

  Future<void> pumpGrid(WidgetTester tester, {required ThemeData theme}) async {
    await tester.binding.setSurfaceSize(const Size(390, 420));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: DayGrid(
              habit: habit,
              now: today,
              color: AppColors.accent(habit.accent, theme.brightness),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('day grid golden — light', (WidgetTester tester) async {
    await pumpGrid(tester, theme: AppTheme.light());
    await expectLater(
      find.byType(DayGrid),
      matchesGoldenFile('goldens/day_grid_light.png'),
    );
  });

  testWidgets('day grid golden — dark', (WidgetTester tester) async {
    await pumpGrid(tester, theme: AppTheme.dark());
    await expectLater(
      find.byType(DayGrid),
      matchesGoldenFile('goldens/day_grid_dark.png'),
    );
  });
}
