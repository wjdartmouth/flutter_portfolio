import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus_track/app/theme/app_theme.dart';
import 'package:focus_track/features/habits/domain/habit_accent.dart';
import 'package:focus_track/features/habits/domain/habit_icon_kind.dart';
import 'package:focus_track/features/habits/presentation/widgets/habit_preview.dart';

void main() {
  Future<void> pumpPreview(
    WidgetTester tester, {
    required ThemeData theme,
  }) async {
    await tester.binding.setSurfaceSize(const Size(390, 220));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: HabitPreview(
              name: 'Morning reading',
              icon: HabitIconKind.book,
              accent: HabitAccent.teal,
              now: DateTime(2026, 11, 10),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('habit preview golden — light', (WidgetTester tester) async {
    await pumpPreview(tester, theme: AppTheme.light());
    await expectLater(
      find.byType(HabitPreview),
      matchesGoldenFile('goldens/habit_preview_light.png'),
    );
  });

  testWidgets('habit preview golden — dark', (WidgetTester tester) async {
    await pumpPreview(tester, theme: AppTheme.dark());
    await expectLater(
      find.byType(HabitPreview),
      matchesGoldenFile('goldens/habit_preview_dark.png'),
    );
  });
}
