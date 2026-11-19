import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus_track/features/habits/data/sample_habits.dart';
import 'package:focus_track/features/habits/presentation/widgets/empty_habits.dart';
import 'package:focus_track/features/habits/presentation/widgets/habit_card.dart';
import 'package:focus_track/features/settings/presentation/widgets/look_specimen.dart';
import 'package:focus_track/features/settings/presentation/widgets/theme_mode_picker.dart';

import '../helpers.dart';

void main() {
  Future<void> setPhoneFrame(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1400));
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.binding.setSurfaceSize(null));
  }

  testWidgets('theme options include system, light, and dark', (
    WidgetTester tester,
  ) async {
    await setPhoneFrame(tester);
    await tester.pumpWidget(testApp(overrides: testOverrides()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();

    expect(find.text('Appearance'), findsOneWidget);
    expect(find.byType(ThemeModePicker), findsOneWidget);
    expect(find.text('System'), findsOneWidget);
    expect(find.text('Light'), findsOneWidget);
    expect(find.text('Dark'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('theme-mode-dark')));
    await tester.pumpAndSettle();

    final MaterialApp app = tester.widget<MaterialApp>(
      find.byType(MaterialApp),
    );
    expect(app.themeMode, ThemeMode.dark);

    await tester.scrollUntilVisible(find.text('The look'), 300);
    await tester.pumpAndSettle();
    expect(find.byType(LookSpecimen), findsOneWidget);
    expect(find.text('Paper and ink'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Motion'), 300);
    await tester.pumpAndSettle();
    expect(find.text('Motion'), findsOneWidget);
  });

  testWidgets('removing all habits reveals the empty state', (
    WidgetTester tester,
  ) async {
    await setPhoneFrame(tester);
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
