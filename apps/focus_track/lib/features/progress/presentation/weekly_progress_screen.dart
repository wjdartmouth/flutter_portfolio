import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app/providers.dart';
import '../../../app/theme/app_colors.dart';
import '../../../shared/utils/calendar_date.dart';
import '../../../shared/utils/motion.dart';
import '../../../shared/widgets/focus_skeleton.dart';
import '../../habits/domain/habit.dart';
import '../../habits/presentation/habits_controller.dart';
import '../domain/weekly_progress.dart';
import 'widgets/week_bars.dart';

class WeeklyProgressScreen extends ConsumerStatefulWidget {
  const WeeklyProgressScreen({super.key});

  @override
  ConsumerState<WeeklyProgressScreen> createState() =>
      _WeeklyProgressScreenState();
}

class _WeeklyProgressScreenState extends ConsumerState<WeeklyProgressScreen> {
  late DateTime _weekStart = CalendarDate.mondayOf(DateTime.now());
  bool _didInit = false;
  int _direction = 0;

  void _ensureWeek(DateTime now) {
    if (_didInit) {
      return;
    }
    _weekStart = CalendarDate.mondayOf(now);
    _didInit = true;
  }

  void _goPrevious() {
    setState(() {
      _direction = -1;
      _weekStart = CalendarDate.addDays(_weekStart, -7);
    });
  }

  void _goNext(DateTime currentWeek) {
    if (!_weekStart.isBefore(currentWeek)) {
      return;
    }
    setState(() {
      _direction = 1;
      _weekStart = CalendarDate.addDays(_weekStart, 7);
    });
  }

  @override
  Widget build(BuildContext context) {
    final DateTime now = ref.watch(clockProvider)();
    _ensureWeek(now);
    final DateTime currentWeek = CalendarDate.mondayOf(now);
    final AsyncValue<List<Habit>> habits = ref.watch(habitsControllerProvider);

    return Scaffold(
      body: SafeArea(
        child: habits.when(
          loading: () => const WeeklyProgressSkeleton(),
          error: (Object error, StackTrace stackTrace) =>
              const Center(child: Text('Could not load weekly progress.')),
          data: (List<Habit> items) {
            final WeeklyProgress progress = WeeklyProgress.fromHabits(
              items,
              weekStart: _weekStart,
            );
            return _WeeklyBody(
              habits: items,
              progress: progress,
              now: now,
              direction: _direction,
              onPrevious: _goPrevious,
              onNext: _weekStart.isBefore(currentWeek)
                  ? () => _goNext(currentWeek)
                  : null,
            );
          },
        ),
      ),
    );
  }
}

class _WeeklyBody extends StatelessWidget {
  const _WeeklyBody({
    required this.habits,
    required this.progress,
    required this.now,
    required this.direction,
    required this.onPrevious,
    required this.onNext,
  });

  final List<Habit> habits;
  final WeeklyProgress progress;
  final DateTime now;
  final int direction;
  final VoidCallback onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final DateFormat rangeFormat = DateFormat('d MMM');
    final String range =
        '${rangeFormat.format(progress.weekStart)} – ${rangeFormat.format(progress.weekEnd)}';
    final double rate = progress.rateThrough(now);
    final int percent = (rate * 100).round();
    final bool isCurrentWeek = CalendarDate.isSameDay(
      progress.weekStart,
      CalendarDate.mondayOf(now),
    );
    final String rateLabel = habits.isEmpty
        ? 'Add a habit to see a week take shape.'
        : isCurrentWeek
        ? '$percent% complete so far this week'
        : '$percent% complete this week';

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      children: <Widget>[
        Text(
          'This week',
          style: theme.textTheme.labelLarge?.copyWith(
            color: scheme.primary,
            fontFamily: 'Fraunces',
            fontStyle: FontStyle.italic,
            fontSize: 16,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: <Widget>[
            Expanded(child: Text(range, style: theme.textTheme.headlineSmall)),
            IconButton(
              onPressed: onPrevious,
              tooltip: 'Previous week',
              icon: const Icon(Icons.chevron_left_rounded),
            ),
            IconButton(
              onPressed: onNext,
              tooltip: 'Next week',
              icon: const Icon(Icons.chevron_right_rounded),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          rateLabel,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 24),
        if (habits.isEmpty)
          DecoratedBox(
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Weekly bars will appear once you add a habit and start checking days off.',
                style: theme.textTheme.bodyLarge,
              ),
            ),
          )
        else
          _WeekSwitch(
            weekStart: progress.weekStart,
            direction: direction,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                WeekBars(progress: progress, today: now),
                const SizedBox(height: 28),
                Text('By habit', style: theme.textTheme.titleLarge),
                const SizedBox(height: 12),
                for (final Habit habit in habits) ...<Widget>[
                  _HabitWeekRow(
                    habit: habit,
                    weekStart: progress.weekStart,
                    now: now,
                  ),
                  const SizedBox(height: 10),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _WeekSwitch extends StatelessWidget {
  const _WeekSwitch({
    required this.weekStart,
    required this.direction,
    required this.child,
  });

  final DateTime weekStart;
  final int direction;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final Duration duration = AppMotion.duration(
      context,
      const Duration(milliseconds: 280),
    );
    final bool reduce = AppMotion.reduce(context) || duration == Duration.zero;
    final double slide = direction < 0 ? -0.06 : 0.06;

    return AnimatedSwitcher(
      duration: duration,
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (Widget incoming, Animation<double> animation) {
        if (reduce) {
          return incoming;
        }
        return FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: Offset(slide, 0),
              end: Offset.zero,
            ).animate(animation),
            child: incoming,
          ),
        );
      },
      child: KeyedSubtree(key: ValueKey<DateTime>(weekStart), child: child),
    );
  }
}

class _HabitWeekRow extends StatelessWidget {
  const _HabitWeekRow({
    required this.habit,
    required this.weekStart,
    required this.now,
  });

  final Habit habit;
  final DateTime weekStart;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final Color accent = AppColors.accent(habit.accent, scheme.brightness);
    final DateTime today = CalendarDate.today(now);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(habit.name, style: theme.textTheme.titleMedium),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                for (var i = 0; i < 7; i++)
                  Expanded(
                    child: _Dot(
                      date: CalendarDate.addDays(weekStart, i),
                      habit: habit,
                      today: today,
                      color: accent,
                      empty: scheme.surfaceContainerHigh,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({
    required this.date,
    required this.habit,
    required this.today,
    required this.color,
    required this.empty,
  });

  final DateTime date;
  final Habit habit;
  final DateTime today;
  final Color color;
  final Color empty;

  @override
  Widget build(BuildContext context) {
    final bool future = date.isAfter(today);
    final bool eligible = habit.isEligibleOn(date);
    final bool completed = habit.isCompletedOn(date);
    final String day = DateFormat.E().format(date);
    final String state = future
        ? 'upcoming'
        : !eligible
        ? 'not started yet'
        : completed
        ? 'completed'
        : 'missed';

    return Semantics(
      label: '$day, $state',
      child: Center(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: future || !eligible
                ? empty.withValues(alpha: 0.5)
                : completed
                ? color
                : empty,
            shape: BoxShape.circle,
            border: CalendarDate.isSameDay(date, today)
                ? Border.all(
                    color: Theme.of(context).colorScheme.onSurface,
                    width: 1.2,
                  )
                : null,
          ),
          child: const SizedBox(width: 14, height: 14),
        ),
      ),
    );
  }
}
