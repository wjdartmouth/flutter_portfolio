import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../habits/domain/habit_accent.dart';

/// A compact typography and accent specimen for the Settings look section.
class LookSpecimen extends StatelessWidget {
  const LookSpecimen({super.key});

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final Brightness brightness = scheme.brightness;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Paper and ink',
              style: theme.textTheme.headlineMedium?.copyWith(
                fontStyle: FontStyle.italic,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Titles use Fraunces. Interface text uses Figtree. Accents stay consistent in light and dark.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: <Widget>[
                for (final HabitAccent accent in HabitAccent.values)
                  _AccentDot(
                    accent: accent,
                    color: AppColors.accent(accent, brightness),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AccentDot extends StatelessWidget {
  const _AccentDot({required this.accent, required this.color});

  final HabitAccent accent;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final String label = switch (accent) {
      HabitAccent.teal => 'Teal',
      HabitAccent.amber => 'Amber',
      HabitAccent.terracotta => 'Terracotta',
      HabitAccent.slate => 'Slate',
      HabitAccent.olive => 'Olive',
    };

    return Semantics(
      label: '$label accent',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          DecoratedBox(
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            child: const SizedBox(width: 20, height: 20),
          ),
          const SizedBox(height: 4),
          Text(label, style: Theme.of(context).textTheme.labelSmall),
        ],
      ),
    );
  }
}
