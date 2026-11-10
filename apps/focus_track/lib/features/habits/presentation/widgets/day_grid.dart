import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../shared/utils/calendar_date.dart';
import '../../domain/habit.dart';

/// A 28-day contribution grid used on the habit detail screen.
class DayGrid extends StatelessWidget {
  const DayGrid({
    super.key,
    required this.habit,
    required this.now,
    required this.color,
    this.days = 28,
  });

  final Habit habit;
  final DateTime now;
  final Color color;
  final int days;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final DateTime today = CalendarDate.today(now);
    final DateTime start = CalendarDate.addDays(today, -(days - 1));
    final DateFormat format = DateFormat.MMMd();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Semantics(
          label: 'Completion history for the last $days days',
          child: GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: days,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
            ),
            itemBuilder: (BuildContext context, int index) {
              final DateTime date = CalendarDate.addDays(start, index);
              final bool completed = habit.isCompletedOn(date);
              final bool future = date.isAfter(today);
              final bool eligible = habit.isEligibleOn(date);
              final String dateLabel = format.format(date);
              final String stateLabel = future
                  ? 'upcoming'
                  : !eligible
                      ? 'not started yet'
                      : completed
                          ? 'completed'
                          : 'missed';

              return Semantics(
                label: '$dateLabel, $stateLabel',
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: future || !eligible
                        ? scheme.surfaceContainerLow
                        : completed
                            ? color
                            : scheme.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(8),
                    border: CalendarDate.isSameDay(date, today)
                        ? Border.all(color: scheme.onSurface, width: 1.4)
                        : null,
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            _LegendSwatch(color: color, label: 'Done'),
            const SizedBox(width: 16),
            _LegendSwatch(color: scheme.surfaceContainerHigh, label: 'Missed'),
            const SizedBox(width: 16),
            _LegendSwatch(color: scheme.surfaceContainerLow, label: 'Upcoming'),
          ],
        ),
      ],
    );
  }
}

class _LegendSwatch extends StatelessWidget {
  const _LegendSwatch({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        DecoratedBox(
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
          ),
          child: const SizedBox(width: 10, height: 10),
        ),
        const SizedBox(width: 6),
        Text(label, style: Theme.of(context).textTheme.labelSmall),
      ],
    );
  }
}
