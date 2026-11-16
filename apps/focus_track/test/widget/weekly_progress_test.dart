import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus_track/features/habits/data/sample_habits.dart';
import 'package:focus_track/features/progress/presentation/widgets/week_bars.dart';

import '../helpers.dart';

void main() {
  Future<void> setPhoneFrame(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1400));
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.binding.setSurfaceSize(null));
  }

  testWidgets('this week shows the current range and bars', (
    WidgetTester tester,
  ) async {
    await setPhoneFrame(tester);
    await tester.pumpWidget(
      testApp(
        overrides: testOverrides(habits: buildSampleHabits(now: testNow)),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('This week'));
    await tester.pumpAndSettle();

    // testNow is Tuesday 10 November 2026, so the week is 9–15 Nov.
    expect(find.text('9 Nov – 15 Nov'), findsOneWidget);
    expect(find.byType(WeekBars), findsOneWidget);
    expect(find.text('By habit'), findsOneWidget);
    expect(find.text('Morning reading'), findsOneWidget);
  });

  testWidgets(
    'paging to the previous week slides the chart and blocks the future',
    (WidgetTester tester) async {
      await setPhoneFrame(tester);
      await tester.pumpWidget(
        testApp(
          overrides: testOverrides(habits: buildSampleHabits(now: testNow)),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('This week'));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Previous week'));
      await tester.pumpAndSettle();

      expect(find.text('2 Nov – 8 Nov'), findsOneWidget);
      expect(find.text('9 Nov – 15 Nov'), findsNothing);

      final IconButton next = tester.widget<IconButton>(
        find.widgetWithIcon(IconButton, Icons.chevron_right_rounded),
      );
      expect(next.onPressed, isNotNull);

      await tester.tap(find.byTooltip('Next week'));
      await tester.pumpAndSettle();

      expect(find.text('9 Nov – 15 Nov'), findsOneWidget);

      final IconButton blocked = tester.widget<IconButton>(
        find.widgetWithIcon(IconButton, Icons.chevron_right_rounded),
      );
      expect(blocked.onPressed, isNull);
    },
  );
}
