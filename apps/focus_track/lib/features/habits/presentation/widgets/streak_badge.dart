import 'package:flutter/material.dart';

class StreakBadge extends StatelessWidget {
  const StreakBadge({
    super.key,
    required this.streak,
    this.compact = true,
  });

  final int streak;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme text = Theme.of(context).textTheme;
    final bool active = streak > 0;
    final Color foreground = active ? scheme.onSecondaryContainer : scheme.onSurfaceVariant;
    final Color background =
        active ? scheme.secondaryContainer : scheme.surfaceContainerLow;
    final String label = streak == 1 ? '1 day streak' : '$streak day streak';

    return Semantics(
      label: active ? label : 'No current streak',
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 8 : 12,
            vertical: compact ? 4 : 6,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                Icons.local_fire_department_rounded,
                size: compact ? 14 : 18,
                color: foreground,
              ),
              const SizedBox(width: 4),
              Text(
                compact ? '$streak' : label,
                style: (compact ? text.labelMedium : text.labelLarge)?.copyWith(
                  color: foreground,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
