import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus_track/app/providers.dart';
import 'package:focus_track/app/theme/app_theme.dart';
import 'package:focus_track/features/habits/data/habit_repository.dart';
import 'package:focus_track/features/habits/data/sample_habits.dart';
import 'package:focus_track/features/habits/presentation/widgets/habit_card.dart';
import 'package:focus_track/features/settings/data/theme_preferences.dart';
import 'package:focus_track/shared/widgets/focus_skeleton.dart';

import '../helpers.dart';

void main() {
  Future<void> setPhoneFrame(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1200));
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.binding.setSurfaceSize(null));
  }

  testWidgets('today list shows a themed skeleton while habits load', (
    WidgetTester tester,
  ) async {
    await setPhoneFrame(tester);
    await tester.pumpWidget(
      testApp(
        overrides: <Override>[
          habitRepositoryProvider.overrideWithValue(
            DelayedHabitRepository(
              InMemoryHabitRepository(buildSampleHabits(now: testNow)),
              delay: const Duration(milliseconds: 400),
            ),
          ),
          themePreferencesProvider.overrideWithValue(
            InMemoryThemePreferences(ThemeMode.system),
          ),
          clockProvider.overrideWithValue(() => testNow),
        ],
      ),
    );

    await tester.pump();
    expect(find.byKey(todayListSkeletonKey), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byType(HabitCard), findsNothing);

    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(find.byKey(todayListSkeletonKey), findsNothing);
    expect(find.byType(HabitCard), findsWidgets);
  });

  testWidgets('skeleton stays still when Reduce Motion is on', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(390, 800),
          disableAnimations: true,
        ),
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(body: TodayListSkeleton()),
        ),
      ),
    );

    expect(find.byKey(todayListSkeletonKey), findsOneWidget);
    expect(find.byType(FocusSkeleton), findsWidgets);
    // No repeating shimmer ticker, so this should settle immediately.
    await tester.pumpAndSettle();
    expect(find.byKey(todayListSkeletonKey), findsOneWidget);
  });
}
