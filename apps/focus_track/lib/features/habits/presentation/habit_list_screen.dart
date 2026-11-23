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
            onReorder: (int oldIndex, int newIndex) {
              ref
                  .read(habitsControllerProvider.notifier)
                  .reorder(oldIndex, newIndex);
            },
            onDelete: (Habit habit, int index) =>
                _deleteWithUndo(context, ref, habit, index),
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

  void _deleteWithUndo(
    BuildContext context,
    WidgetRef ref,
    Habit habit,
    int index,
  ) {
    final HabitsController controller = ref.read(
      habitsControllerProvider.notifier,
    );
    // State updates before the first await, so the dismissed row leaves the
    // tree in this turn.
    controller.deleteHabit(habit.id);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        content: Text('${habit.name} deleted.'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () => controller.restoreHabit(habit, index: index),
        ),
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
    required this.onReorder,
    required this.onDelete,
  });

  final List<Habit> habits;
  final DateTime now;
  final bool playEntrance;
  final VoidCallback onAdd;
  final ValueChanged<Habit> onOpen;
  final ValueChanged<Habit> onToggle;
  final void Function(int oldIndex, int newIndex) onReorder;
  final void Function(Habit habit, int index) onDelete;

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
            sliver: SliverReorderableList(
              itemCount: widget.habits.length,
              onReorder: widget.onReorder,
              proxyDecorator: _habitDragProxy,
              findChildIndexCallback: (Key key) {
                if (key is! ValueKey<String>) {
                  return null;
                }
                final int index = widget.habits.indexWhere(
                  (Habit habit) => habit.id == key.value,
                );
                return index < 0 ? null : index;
              },
              itemBuilder: (BuildContext context, int index) {
                final Habit habit = widget.habits[index];
                final bool reduce = AppMotion.reduce(context);
                Widget card = HabitCard(
                  habit: habit,
                  stats: HabitStats.from(habit, now: today),
                  onToggleToday: () => widget.onToggle(habit),
                  onOpen: () => widget.onOpen(habit),
                  leading: _ReorderHandle(index: index),
                );
                if (widget.playEntrance) {
                  card = card
                      .animate()
                      .fadeIn(duration: 400.ms, delay: (40 * index).ms)
                      .slideY(
                        begin: 0.08,
                        end: 0,
                        duration: 500.ms,
                        delay: (40 * index).ms,
                        curve: Curves.easeOutCubic,
                      );
                }
                return Padding(
                  key: ValueKey<String>(habit.id),
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Dismissible(
                    key: ValueKey<String>('dismiss-${habit.id}'),
                    direction: DismissDirection.endToStart,
                    movementDuration: AppMotion.duration(
                      context,
                      const Duration(milliseconds: 200),
                    ),
                    resizeDuration: reduce
                        ? null
                        : const Duration(milliseconds: 280),
                    background: const _DeleteBackdrop(),
                    onDismissed: (_) => widget.onDelete(habit, index),
                    child: card,
                  ),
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

Widget _habitDragProxy(Widget child, int index, Animation<double> animation) {
  return AnimatedBuilder(
    animation: animation,
    builder: (BuildContext context, Widget? child) {
      final ColorScheme scheme = Theme.of(context).colorScheme;
      final bool reduce = AppMotion.reduce(context);
      final double elevation = reduce
          ? 0
          : 6 * Curves.easeOutCubic.transform(animation.value);
      return Material(
        elevation: elevation,
        color: scheme.surfaceContainerLowest,
        shadowColor: scheme.shadow.withValues(alpha: 0.28),
        borderRadius: BorderRadius.circular(20),
        child: child,
      );
    },
    child: child,
  );
}

class _ReorderHandle extends StatelessWidget {
  const _ReorderHandle({required this.index});

  final int index;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return ReorderableDragStartListener(
      index: index,
      child: Tooltip(
        message: 'Reorder habit',
        excludeFromSemantics: true,
        child: Semantics(
          button: true,
          label: 'Reorder habit',
          child: SizedBox(
            width: 48,
            height: 48,
            child: Center(
              child: Icon(
                Icons.drag_handle_rounded,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DeleteBackdrop extends StatelessWidget {
  const _DeleteBackdrop();

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Align(
        alignment: AlignmentDirectional.centerEnd,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                Icons.delete_outline_rounded,
                color: scheme.onErrorContainer,
              ),
              const SizedBox(width: 8),
              Text(
                'Delete',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: scheme.onErrorContainer,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
