import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../app/theme/app_colors.dart';
import '../../../shared/widgets/focus_skeleton.dart';
import '../../../shared/widgets/habit_visuals.dart';
import '../domain/habit.dart';
import '../domain/habit_stats.dart';
import 'habits_controller.dart';
import 'widgets/day_grid.dart';
import 'widgets/habit_deleted_snackbar.dart';
import 'widgets/streak_badge.dart';

class HabitDetailScreen extends ConsumerWidget {
  const HabitDetailScreen({super.key, required this.habitId});

  final String habitId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<Habit?> habitValue = ref.watch(habitByIdProvider(habitId));
    final DateTime now = ref.watch(clockProvider)();

    return habitValue.when(
      loading: () =>
          const Scaffold(body: SafeArea(child: HabitDetailSkeleton())),
      error: (Object error, StackTrace stackTrace) => Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Could not load this habit.')),
      ),
      data: (Habit? habit) {
        if (habit == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(
              child: Text('This habit is no longer available.'),
            ),
          );
        }
        return _HabitDetailBody(
          habit: habit,
          now: now,
          onEdit: () => context.push('/habits/${habit.id}/edit'),
          onDelete: () => _confirmDelete(context, ref, habit),
          onToggleDay: (DateTime day) {
            ref
                .read(habitsControllerProvider.notifier)
                .toggleCompleted(habit.id, day: day);
          },
        );
      },
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    Habit habit,
  ) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Delete this habit?'),
          content: Text(
            '${habit.name} and its streak history will be removed from this device.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !context.mounted) {
      return;
    }
    final HabitsController controller = ref.read(
      habitsControllerProvider.notifier,
    );
    final List<Habit> current =
        ref.read(habitsControllerProvider).asData?.value ?? const <Habit>[];
    final int index = current.indexWhere((Habit item) => item.id == habit.id);
    final Habit removed = index >= 0 ? current[index] : habit;
    // Captured before pop so Undo still has a messenger after this route
    // leaves, including when the user has already moved on.
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    controller.deleteHabit(removed.id);
    if (context.mounted) {
      context.pop();
    }
    showHabitDeletedSnackBar(
      messenger,
      controller: controller,
      habit: removed,
      index: index < 0 ? null : index,
    );
  }
}

class _HabitDetailBody extends StatelessWidget {
  const _HabitDetailBody({
    required this.habit,
    required this.now,
    required this.onEdit,
    required this.onDelete,
    required this.onToggleDay,
  });

  final Habit habit;
  final DateTime now;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final ValueChanged<DateTime> onToggleDay;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final Color accent = AppColors.accent(habit.accent, scheme.brightness);
    final Color container = AppColors.accentContainer(
      habit.accent,
      scheme.brightness,
    );
    final HabitStats stats = HabitStats.from(habit, now: now);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Habit'),
        actions: <Widget>[
          IconButton(
            onPressed: onEdit,
            tooltip: 'Edit habit',
            icon: const Icon(Icons.edit_outlined),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: <Widget>[
          Row(
            children: <Widget>[
              Hero(
                tag: 'habit-icon-${habit.id}',
                child: Material(
                  type: MaterialType.transparency,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: container,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: SizedBox(
                      width: 64,
                      height: 64,
                      child: Icon(
                        HabitVisuals.icon(habit.icon),
                        color: accent,
                        size: 32,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Hero(
                  tag: 'habit-name-${habit.id}',
                  child: Material(
                    type: MaterialType.transparency,
                    child: Text(
                      habit.name,
                      style: theme.textTheme.headlineMedium,
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (habit.note.isNotEmpty) ...<Widget>[
            const SizedBox(height: 16),
            Text(
              habit.note,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: 24),
          Row(
            children: <Widget>[
              Expanded(
                child: _StatCard(
                  label: 'Current streak',
                  child: StreakBadge(
                    streak: stats.currentStreak,
                    compact: false,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _StatCard(
                  label: 'Best streak',
                  value: stats.longestStreak == 1
                      ? '1 day'
                      : '${stats.longestStreak} days',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _StatCard(
            label: 'This week',
            value: stats.completedThisWeek == 1
                ? 'Completed 1 day so far'
                : 'Completed ${stats.completedThisWeek} days so far',
          ),
          const SizedBox(height: 28),
          Text('Four weeks', style: theme.textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(
            'Tap a past day or today to correct a check-off. The rest of this week is upcoming.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          DayGrid(
            habit: habit,
            now: now,
            color: accent,
            onToggleDay: onToggleDay,
          ),
          const SizedBox(height: 32),
          OutlinedButton(
            onPressed: onDelete,
            style: OutlinedButton.styleFrom(foregroundColor: scheme.error),
            child: const Text('Delete habit'),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.label, this.value, this.child});

  final String label;
  final String? value;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              label,
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            ?child,
            if (value != null) Text(value!, style: theme.textTheme.titleLarge),
          ],
        ),
      ),
    );
  }
}
