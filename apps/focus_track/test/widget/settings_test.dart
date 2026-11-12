import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus_track/features/habits/data/sample_habits.dart';
import 'package:focus_track/features/habits/presentation/widgets/empty_habits.dart';
import 'package:focus_track/features/habits/presentation/widgets/habit_card.dart';

import '../helpers.dart';

void main() {
  testWidgets('theme options include system, light, and dark', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(testApp(overrides: testOverrides()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();

    expect(find.text('Appearance'), findsOneWidget);
    expect(find.text('Motion'), findsOneWidget);
    expect(find.text('System'), findsOneWidget);
    expect(find.text('Light'), findsOneWidget);
    expect(find.text('Dark'), findsOneWidget);

    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();

    final MaterialApp app = tester.widget<MaterialApp>(
      find.byType(MaterialApp),
    );
    expect(app.themeMode, ThemeMode.dark);
  });

  testWidgets('removing all habits reveals the empty state', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      testApp(
        overrides: testOverrides(habits: buildSampleHabits(now: testNow)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(HabitCard), findsWidgets);

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Remove all habits'), 300);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove all habits'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove all'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Today'));
    await tester.pumpAndSettle();
    expect(find.byType(EmptyHabits), findsOneWidget);
  });
}
