import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus_track/app/theme/app_theme.dart';
import 'package:focus_track/features/habits/presentation/widgets/empty_habits.dart';

void main() {
  testWidgets('empty state golden — light', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const Scaffold(
          body: Center(child: EmptyHabits(onAdd: _noop)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(EmptyHabits),
      matchesGoldenFile('goldens/empty_habits_light.png'),
    );
  });

  testWidgets('empty state golden — dark', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: const Scaffold(
          body: Center(child: EmptyHabits(onAdd: _noop)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(EmptyHabits),
      matchesGoldenFile('goldens/empty_habits_dark.png'),
    );
  });
}

void _noop() {}
