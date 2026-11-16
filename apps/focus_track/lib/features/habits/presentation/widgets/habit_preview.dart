import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../shared/utils/motion.dart';
import '../../domain/habit.dart';
import '../../domain/habit_accent.dart';
import '../../domain/habit_icon_kind.dart';
import '../../domain/habit_stats.dart';
import 'habit_card.dart';

const Key habitPreviewKey = Key('habit-preview');

/// A live, non-interactive preview of how a habit will look in the Today list.
class HabitPreview extends StatelessWidget {
  const HabitPreview({
    super.key = habitPreviewKey,
    required this.name,
    required this.icon,
    required this.accent,
    this.existing,
    this.now,
  });

  final String name;
  final HabitIconKind icon;
  final HabitAccent accent;
  final Habit? existing;
  final DateTime? now;

  static const String placeholderName = 'Habit name';

  bool get _usesPlaceholder => name.trim().isEmpty;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final DateTime clock = now ?? DateTime.now();
    final String resolvedName = _usesPlaceholder
        ? placeholderName
        : name.trim();
    final Habit habit = Habit(
      id: existing?.id ?? 'preview',
      name: resolvedName,
      note: existing?.note ?? '',
      icon: icon,
      accent: accent,
      createdAt: existing?.createdAt ?? clock,
      completionDays: existing?.completionDays ?? const <DateTime>{},
    );
    final Color accentColor = AppColors.accent(accent, scheme.brightness);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'Preview',
          style: theme.textTheme.labelLarge?.copyWith(
            color: scheme.primary,
            fontFamily: 'Fraunces',
            fontStyle: FontStyle.italic,
            fontSize: 16,
          ),
        ),
        const SizedBox(height: 12),
        Semantics(
          label: 'Preview of $resolvedName',
          child: IgnorePointer(
            child: AnimatedContainer(
              duration: AppMotion.duration(
                context,
                const Duration(milliseconds: 280),
              ),
              curve: Curves.easeOutCubic,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: accentColor.withValues(alpha: 0.12),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: HabitCard(
                habit: habit,
                stats: HabitStats.from(habit, now: clock),
                onToggleToday: () {},
                onOpen: () {},
              ),
            ),
          ),
        ),
      ],
    );
  }
}
