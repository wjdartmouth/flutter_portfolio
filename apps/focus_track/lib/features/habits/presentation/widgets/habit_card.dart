import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../shared/utils/motion.dart';
import '../../../../shared/widgets/habit_visuals.dart';
import '../../domain/habit.dart';
import '../../domain/habit_stats.dart';
import 'completion_toggle.dart';
import 'streak_badge.dart';

class HabitCard extends StatelessWidget {
  const HabitCard({
    super.key,
    required this.habit,
    required this.stats,
    required this.onToggleToday,
    required this.onOpen,
  });

  final Habit habit;
  final HabitStats stats;
  final VoidCallback onToggleToday;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final Brightness brightness = scheme.brightness;
    final Color accent = AppColors.accent(habit.accent, brightness);
    final Color container = AppColors.accentContainer(habit.accent, brightness);
    final bool done = stats.completedToday;

    return AnimatedContainer(
      duration: AppMotion.duration(context, const Duration(milliseconds: 280)),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: done
            ? Color.lerp(scheme.surfaceContainerLowest, container, 0.55)
            : scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: done ? accent.withValues(alpha: 0.35) : scheme.outlineVariant,
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onOpen,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
            child: Row(
              children: <Widget>[
                Hero(
                  tag: 'habit-icon-${habit.id}',
                  child: Material(
                    type: MaterialType.transparency,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: container,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: SizedBox(
                        width: 48,
                        height: 48,
                        child: Icon(
                          HabitVisuals.icon(habit.icon),
                          color: accent,
                          size: 24,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Hero(
                        tag: 'habit-name-${habit.id}',
                        child: Material(
                          type: MaterialType.transparency,
                          child: Text(
                            habit.name,
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontSize: 20,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      StreakBadge(streak: stats.currentStreak),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                CompletionToggle(
                  completed: done,
                  color: accent,
                  semanticLabel: done
                      ? '${habit.name}, completed today. Activate to undo.'
                      : 'Mark ${habit.name} complete',
                  onChanged: (_) => onToggleToday(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
