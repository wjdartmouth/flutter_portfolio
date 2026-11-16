import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app/providers.dart';
import '../../../shared/utils/calendar_date.dart';
import '../../../shared/utils/motion.dart';
import '../../../shared/widgets/focus_skeleton.dart';
import '../../../shared/widgets/today_ring.dart';
import '../domain/habit.dart';
import '../domain/habit_stats.dart';
import 'habits_controller.dart';
import 'widgets/empty_habits.dart';
import 'widgets/habit_card.dart';

class HabitListScreen extends ConsumerStatefulWidget {
  const HabitListScreen({super.key});

  @override
  ConsumerState<HabitListScreen> createState() => _HabitListScreenState();
}

class _HabitListScreenState extends ConsumerState<HabitListScreen> {
  bool _playEntrance = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await Future<void>.delayed(const Duration(milliseconds: 900));
      if (mounted) {
        setState(() => _playEntrance = false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<List<Habit>> habits = ref.watch(habitsControllerProvider);
    final DateTime now = ref.watch(clockProvider)();

    return Scaffold(
      body: SafeArea(
        child: habits.when(
          loading: () => const TodayListSkeleton(),
          error: (Object error, StackTrace stackTrace) => _ErrorView(
            message: 'Could not load habits.',
            onRetry: () => ref.invalidate(habitsControllerProvider),
          ),
          data: (List<Habit> items) => _HabitListBody(
            habits: items,
            now: now,
            playEntrance: _playEntrance && !AppMotion.reduce(context),
            onAdd: () => context.push('/habits/new'),
            onOpen: (Habit habit) => context.push('/habits/${habit.id}'),
            onToggle: (Habit habit) => ref
                .read(habitsControllerProvider.notifier)
                .toggleCompleted(habit.id, day: now),
          ),
        ),
      ),
      floatingActionButton: habits.maybeWhen(
        data: (List<Habit> items) => items.isEmpty
            ? null
            : FloatingActionButton(
                onPressed: () => context.push('/habits/new'),
                tooltip: 'Add a habit',
                child: const Icon(Icons.add_rounded),
              ),
        orElse: () => null,
      ),
    );
  }
}

class _HabitListBody extends StatefulWidget {
  const _HabitListBody({
    required this.habits,
    required this.now,
    required this.playEntrance,
    required this.onAdd,
    required this.onOpen,
    required this.onToggle,
  });

  final List<Habit> habits;
  final DateTime now;
  final bool playEntrance;
  final VoidCallback onAdd;
  final ValueChanged<Habit> onOpen;
  final ValueChanged<Habit> onToggle;

  @override
  State<_HabitListBody> createState() => _HabitListBodyState();
}

class _HabitListBodyState extends State<_HabitListBody> {
  late int _previousCompleted;
  bool _celebrate = false;

  int get _completedCount {
    final DateTime today = CalendarDate.today(widget.now);
    return widget.habits
        .where((Habit habit) => habit.isCompletedOn(today))
        .length;
  }

  @override
  void initState() {
    super.initState();
    _previousCompleted = _completedCount;
  }

  @override
  void didUpdateWidget(covariant _HabitListBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    final int completed = _completedCount;
    final int total = widget.habits.length;
    final bool celebrate =
        total > 0 &&
        completed == total &&
        (_celebrate || _previousCompleted < total);
    if (completed < total) {
      if (_celebrate || _previousCompleted != completed) {
        setState(() {
          _celebrate = false;
          _previousCompleted = completed;
        });
      } else {
        _previousCompleted = completed;
      }
      return;
    }
    final bool becameComplete = celebrate && !_celebrate;
    if (celebrate != _celebrate || _previousCompleted != completed) {
      setState(() {
        _celebrate = celebrate;
        _previousCompleted = completed;
      });
    }
    if (becameComplete) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) {
          return;
        }
        HapticFeedback.mediumImpact();
        if (MediaQuery.supportsAnnounceOf(context)) {
          SemanticsService.sendAnnouncement(
            View.of(context),
            'Every habit is checked off today.',
            Directionality.of(context),
          );
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final DateTime today = CalendarDate.today(widget.now);
    final int completed = _completedCount;

    return CustomScrollView(
      slivers: <Widget>[
        SliverToBoxAdapter(
          child: _TodayHeader(
            now: today,
            completed: completed,
            total: widget.habits.length,
            celebrate: _celebrate,
          ),
        ),
        if (widget.habits.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: EmptyHabits(onAdd: widget.onAdd),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
            sliver: SliverList.separated(
              itemCount: widget.habits.length,
              separatorBuilder: (BuildContext context, int index) =>
                  const SizedBox(height: 12),
              itemBuilder: (BuildContext context, int index) {
                final Habit habit = widget.habits[index];
                final Widget card = HabitCard(
                  habit: habit,
                  stats: HabitStats.from(habit, now: today),
                  onToggleToday: () => widget.onToggle(habit),
                  onOpen: () => widget.onOpen(habit),
                );
                if (!widget.playEntrance) {
                  return card;
                }
                return card
                    .animate()
                    .fadeIn(duration: 400.ms, delay: (40 * index).ms)
                    .slideY(
                      begin: 0.08,
                      end: 0,
                      duration: 500.ms,
                      delay: (40 * index).ms,
                      curve: Curves.easeOutCubic,
                    );
              },
            ),
          ),
      ],
    );
  }
}

class _TodayHeader extends StatelessWidget {
  const _TodayHeader({
    required this.now,
    required this.completed,
    required this.total,
    required this.celebrate,
  });

  final DateTime now;
  final int completed;
  final int total;
  final bool celebrate;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final String weekday = DateFormat.EEEE().format(now);
    final String date = DateFormat('d MMMM').format(now);
    final bool allComplete = total > 0 && completed == total;
    final String summary = total == 0
        ? 'Add your first habit to begin a streak.'
        : allComplete
        ? 'Every habit is checked off today.'
        : '$completed of $total complete today';

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'FocusTrack',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: scheme.primary,
                    fontFamily: 'Fraunces',
                    fontStyle: FontStyle.italic,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 8),
                Text(weekday, style: theme.textTheme.displaySmall),
                Text(
                  date,
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 12),
                AnimatedSwitcher(
                  duration: AppMotion.duration(
                    context,
                    const Duration(milliseconds: 280),
                  ),
                  child: Text(
                    summary,
                    key: ValueKey<String>(summary),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: allComplete
                          ? scheme.primary
                          : scheme.onSurfaceVariant,
                      fontFamily: allComplete ? 'Fraunces' : null,
                      fontStyle: allComplete
                          ? FontStyle.italic
                          : FontStyle.normal,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          TodayRing(completed: completed, total: total, celebrate: celebrate),
        ],
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(message, style: Theme.of(context).textTheme.bodyLarge),
            const SizedBox(height: 16),
            FilledButton(onPressed: onRetry, child: const Text('Try again')),
          ],
        ),
      ),
    );
  }
}
