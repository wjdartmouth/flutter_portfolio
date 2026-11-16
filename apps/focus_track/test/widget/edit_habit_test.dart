import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus_track/features/habits/data/sample_habits.dart';
import 'package:focus_track/features/habits/domain/habit.dart';
import 'package:focus_track/features/habits/presentation/widgets/habit_preview.dart';
import 'package:focus_track/shared/widgets/habit_visuals.dart';
import 'package:focus_track/features/habits/domain/habit_icon_kind.dart';

import '../helpers.dart';

void main() {
  Future<void> setPhoneFrame(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1400));
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.binding.setSurfaceSize(null));
  }

  testWidgets('new habit form shows a live preview that follows the name', (
    WidgetTester tester,
  ) async {
    await setPhoneFrame(tester);
    await tester.pumpWidget(
      testApp(
        overrides: testOverrides(habits: buildSampleHabits(now: testNow)),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Add a habit'));
    await tester.pumpAndSettle();

    expect(find.text('New habit'), findsOneWidget);
    expect(find.byKey(habitPreviewKey), findsOneWidget);
    expect(find.text('Preview'), findsOneWidget);
    expect(find.text(HabitPreview.placeholderName), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Name'),
      'Morning kata',
    );
    await tester.pumpAndSettle();

    expect(find.text(HabitPreview.placeholderName), findsNothing);
    expect(find.text('Morning kata'), findsWidgets);
  });

  testWidgets('choosing an icon and color updates the preview', (
    WidgetTester tester,
  ) async {
    await setPhoneFrame(tester);
    await tester.pumpWidget(
      testApp(
        overrides: testOverrides(habits: buildSampleHabits(now: testNow)),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Add a habit'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Name'),
      'Teach one concept',
    );
    await tester.pump();

    await tester.tap(find.bySemanticsLabel('Teaching'));
    await tester.pumpAndSettle();

    expect(find.byIcon(HabitVisuals.icon(HabitIconKind.teach)), findsWidgets);

    await tester.tap(find.bySemanticsLabel('terracotta color'));
    await tester.pumpAndSettle();

    final Finder preview = find.byKey(habitPreviewKey);
    expect(preview, findsOneWidget);
    expect(
      find.descendant(of: preview, matching: find.text('Teach one concept')),
      findsOneWidget,
    );
  });

  testWidgets('editing an existing habit previews the current name', (
    WidgetTester tester,
  ) async {
    await setPhoneFrame(tester);
    final List<Habit> samples = buildSampleHabits(now: testNow);
    await tester.pumpWidget(testApp(overrides: testOverrides(habits: samples)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Morning reading'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit habit'));
    await tester.pumpAndSettle();

    expect(find.text('Edit habit'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(habitPreviewKey),
        matching: find.text('Morning reading'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('saving a new habit requires a name', (
    WidgetTester tester,
  ) async {
    await setPhoneFrame(tester);
    await tester.pumpWidget(testApp(overrides: testOverrides()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add a habit'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add habit'));
    await tester.pumpAndSettle();

    expect(find.text('Give this habit a name.'), findsOneWidget);
    expect(find.text('New habit'), findsOneWidget);
  });
}
