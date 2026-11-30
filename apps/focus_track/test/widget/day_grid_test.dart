import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus_track/app/providers.dart';
import 'package:focus_track/app/theme/app_colors.dart';
import 'package:focus_track/app/theme/app_theme.dart';
import 'package:focus_track/features/habits/data/habit_repository.dart';
import 'package:focus_track/features/habits/domain/habit.dart';
import 'package:focus_track/features/habits/domain/habit_accent.dart';
import 'package:focus_track/features/habits/domain/habit_icon_kind.dart';
import 'package:focus_track/features/habits/presentation/widgets/day_grid.dart';
import 'package:focus_track/features/settings/data/theme_preferences.dart';

import '../helpers.dart';

void main() {
  final Habit labNotes = Habit(
    id: 'lab',
    name: 'Lab notes',
    note: 'One page.',
    icon: HabitIconKind.examples,
    accent: HabitAccent.amber,
    createdAt: DateTime(2026, 11, 1),
    completionDays: <DateTime>{DateTime(2026, 11, 9)},
  );

  Future<void> setPhoneFrame(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1400));
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.binding.setSurfaceSize(null));
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pumpAndSettle(
      const Duration(milliseconds: 50),
      EnginePhase.sendSemanticsUpdate,
      const Duration(seconds: 8),
    );
    // The today list keeps a one-shot entrance timer that pumpAndSettle does
    // not drain when Reduce Motion skips the entrance animation.
    await tester.pump(const Duration(milliseconds: 1000));
  }

  testWidgets('tapping an eligible day toggles completion and the streak', (
    WidgetTester tester,
  ) async {
    await setPhoneFrame(tester);
    final InMemoryHabitRepository repository = InMemoryHabitRepository(<Habit>[
      labNotes,
    ]);
    await tester.pumpWidget(testApp(overrides: _overrides(repository)));
    await settle(tester);

    await tester.tap(find.text('Lab notes'));
    await settle(tester);

    expect(
      find.text(
        'Tap a past day or today to correct a check-off. The rest of this week is upcoming.',
      ),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(
        'Completion history for four weeks ending this Sunday',
      ),
      findsOneWidget,
    );
    expect(find.text('Done'), findsOneWidget);
    expect(find.text('Missed'), findsOneWidget);
    expect(find.text('Not started'), findsOneWidget);
    expect(find.text('Upcoming'), findsOneWidget);
    for (final String label in _weekdays) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.text('1 day streak'), findsOneWidget);
    expect(find.text('Completed 1 day so far'), findsOneWidget);
    expect(find.bySemanticsLabel('Nov 10, missed'), findsOneWidget);

    expect(
      tester
          .getSemantics(find.byKey(const ValueKey<String>('day-2026-11-10')))
          .flagsCollection
          .isButton,
      isTrue,
    );

    await tester.tap(find.byKey(const ValueKey<String>('day-2026-11-10')));
    await settle(tester);

    expect(find.text('2 day streak'), findsOneWidget);
    expect(find.text('Completed 2 days so far'), findsOneWidget);
    expect(find.bySemanticsLabel('Nov 10, completed'), findsOneWidget);
    final Habit saved = (await repository.load()).single;
    expect(saved.isCompletedOn(DateTime(2026, 11, 10)), isTrue);
    expect(saved.isCompletedOn(DateTime(2026, 11, 9)), isTrue);
  });

  testWidgets('ineligible and future day cells do not toggle', (
    WidgetTester tester,
  ) async {
    await setPhoneFrame(tester);
    final InMemoryHabitRepository repository = InMemoryHabitRepository(<Habit>[
      labNotes,
    ]);
    await tester.pumpWidget(testApp(overrides: _overrides(repository)));
    await settle(tester);
    await tester.tap(find.text('Lab notes'));
    await settle(tester);

    expect(
      tester
          .getSemantics(find.byKey(const ValueKey<String>('day-2026-10-20')))
          .flagsCollection
          .isButton,
      isFalse,
    );
    expect(
      find.byKey(const ValueKey<String>('day-2026-10-19')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey<String>('day-2026-10-14')), findsNothing);
    expect(find.bySemanticsLabel('Oct 20, not started yet'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('day-2026-10-20')));
    await settle(tester);

    expect(find.text('1 day streak'), findsOneWidget);
    expect(
      (await repository.load()).single.isCompletedOn(DateTime(2026, 10, 20)),
      isFalse,
    );

    for (var day = 11; day <= 15; day++) {
      final String key = 'day-2026-11-${day.toString().padLeft(2, '0')}';
      expect(
        tester
            .getSemantics(find.byKey(ValueKey<String>(key)))
            .flagsCollection
            .isButton,
        isFalse,
      );
      expect(find.bySemanticsLabel('Nov $day, upcoming'), findsOneWidget);
      await tester.tap(find.byKey(ValueKey<String>(key)));
    }
    await settle(tester);
    expect(find.text('1 day streak'), findsOneWidget);
    expect(
      (await repository.load()).single.completionDays,
      labNotes.completionDays,
    );
    expect(
      find.byKey(const ValueKey<String>('day-2026-11-15')),
      findsOneWidget,
    );

    var toggled = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 48,
              height: 48,
              child: DayGridCell(
                date: DateTime(2026, 11, 12),
                today: DateTime(2026, 11, 10),
                dateLabel: 'Nov 12',
                completed: false,
                eligible: true,
                color: const Color(0xFF1C5A56),
                onToggle: (_) => toggled = true,
              ),
            ),
          ),
        ),
      ),
    );
    await settle(tester);

    expect(find.bySemanticsLabel('Nov 12, upcoming'), findsOneWidget);
    expect(
      tester.getSemantics(find.byType(DayGridCell)).flagsCollection.isButton,
      isFalse,
    );
    await tester.tap(find.byType(DayGridCell));
    await settle(tester);
    expect(toggled, isFalse);
  });

  testWidgets('not started and upcoming stay distinct in light and dark', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 480));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    for (final ThemeData theme in <ThemeData>[
      AppTheme.light(),
      AppTheme.dark(),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: DayGrid(
                habit: labNotes,
                now: testNow,
                color: AppColors.accent(labNotes.accent, theme.brightness),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final ColorScheme scheme = theme.colorScheme;
      final BoxDecoration notStarted = _cellDecoration(
        tester,
        'day-2026-10-20',
      );
      final BoxDecoration missed = _cellDecoration(tester, 'day-2026-11-08');
      final BoxDecoration done = _cellDecoration(tester, 'day-2026-11-09');
      final BoxDecoration today = _cellDecoration(tester, 'day-2026-11-10');
      final BoxDecoration upcoming = _cellDecoration(tester, 'day-2026-11-12');

      expect(notStarted.color, scheme.surfaceContainerLowest);
      expect(notStarted.border, Border.all(color: scheme.outlineVariant));
      expect(missed.color, scheme.surfaceContainerHigh);
      expect(missed.border, isNull);
      expect(done.color, AppColors.accent(labNotes.accent, theme.brightness));
      expect(done.border, isNull);
      expect(upcoming.color, scheme.surfaceContainerLow);
      expect(upcoming.border, isNull);
      expect(notStarted.color, isNot(upcoming.color));
      expect(today.border, Border.all(color: scheme.onSurface, width: 1.4));
      expect(today.color, scheme.surfaceContainerHigh);

      expect(_swatchDecoration(tester, 'Not started').color, notStarted.color);
      expect(
        _swatchDecoration(tester, 'Not started').border,
        notStarted.border,
      );
      expect(_swatchDecoration(tester, 'Upcoming').color, upcoming.color);
      expect(_swatchDecoration(tester, 'Missed').color, missed.color);
      expect(_swatchDecoration(tester, 'Done').color, done.color);

      double? previous;
      for (final String label in _weekdays) {
        expect(find.text(label), findsOneWidget);
        final double x = tester.getTopLeft(find.text(label)).dx;
        if (previous != null) {
          expect(x, greaterThan(previous));
        }
        previous = x;
      }
      final Text mon = tester.widget<Text>(find.text('Mon'));
      expect(mon.style?.color, scheme.onSurfaceVariant);
      expect(
        tester
            .widget<AnimatedContainer>(
              find.descendant(
                of: find.byKey(const ValueKey<String>('day-2026-11-09')),
                matching: find.byType(AnimatedContainer),
              ),
            )
            .duration,
        const Duration(milliseconds: 220),
      );
    }
  });

  testWidgets('Reduce Motion snaps a day cell fill instead of animating', (
    WidgetTester tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: DayGridCell(
            date: DateTime(2026, 11, 9),
            today: DateTime(2026, 11, 10),
            dateLabel: 'Nov 9',
            completed: true,
            eligible: true,
            color: const Color(0xFF9A6B2F),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(
      tester.widget<AnimatedContainer>(find.byType(AnimatedContainer)).duration,
      Duration.zero,
    );
  });

  testWidgets('Reduce Motion still toggles a day cell without hanging', (
    WidgetTester tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

    await setPhoneFrame(tester);
    final InMemoryHabitRepository repository = InMemoryHabitRepository(<Habit>[
      labNotes,
    ]);
    await tester.pumpWidget(testApp(overrides: _overrides(repository)));
    await settle(tester);
    await tester.tap(find.text('Lab notes'));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey<String>('day-2026-11-10')));
    await settle(tester);

    expect(find.text('2 day streak'), findsOneWidget);
    expect(
      (await repository.load()).single.isCompletedOn(DateTime(2026, 11, 10)),
      isTrue,
    );
  });
}

const List<String> _weekdays = <String>[
  'Mon',
  'Tue',
  'Wed',
  'Thu',
  'Fri',
  'Sat',
  'Sun',
];

BoxDecoration _cellDecoration(WidgetTester tester, String key) {
  final AnimatedContainer container = tester.widget<AnimatedContainer>(
    find.descendant(
      of: find.byKey(ValueKey<String>(key)),
      matching: find.byType(AnimatedContainer),
    ),
  );
  return container.decoration! as BoxDecoration;
}

BoxDecoration _swatchDecoration(WidgetTester tester, String label) {
  final DecoratedBox box = tester.widget<DecoratedBox>(
    find.descendant(
      of: find.widgetWithText(Row, label),
      matching: find.byType(DecoratedBox),
    ),
  );
  return box.decoration as BoxDecoration;
}

List<Override> _overrides(InMemoryHabitRepository repository) {
  return <Override>[
    habitRepositoryProvider.overrideWithValue(repository),
    themePreferencesProvider.overrideWithValue(InMemoryThemePreferences()),
    clockProvider.overrideWithValue(() => testNow),
  ];
}
