import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus_track/app/theme/app_theme.dart';
import 'package:focus_track/features/habits/data/sample_habits.dart';
import 'package:focus_track/features/progress/domain/weekly_progress.dart';
import 'package:focus_track/features/progress/presentation/widgets/week_bars.dart';

void main() {
  final DateTime now = DateTime(2026, 11, 10);
  final WeeklyProgress progress = WeeklyProgress.fromHabits(
    buildSampleHabits(now: now),
    weekStart: DateTime(2026, 11, 9),
  );

  Future<void> pumpBars(WidgetTester tester, {required ThemeData theme}) async {
    await tester.binding.setSurfaceSize(const Size(390, 280));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: WeekBars(progress: progress, today: now),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('week bars golden — light', (WidgetTester tester) async {
    await pumpBars(tester, theme: AppTheme.light());
    await expectLater(
      find.byType(WeekBars),
      matchesGoldenFile('goldens/week_bars_light.png'),
    );
  });

  testWidgets('week bars golden — dark', (WidgetTester tester) async {
    await pumpBars(tester, theme: AppTheme.dark());
    await expectLater(
      find.byType(WeekBars),
      matchesGoldenFile('goldens/week_bars_dark.png'),
    );
  });
}
