import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../shared/utils/calendar_date.dart';
import '../../../../shared/utils/motion.dart';
import '../../domain/habit.dart';

/// A 28-day contribution grid used on the habit detail screen.
class DayGrid extends StatelessWidget {
  const DayGrid({
    super.key,
    required this.habit,
    required this.now,
    required this.color,
    this.onToggleDay,
    this.days = 28,
  });

  final Habit habit;
  final DateTime now;
  final Color color;
  final ValueChanged<DateTime>? onToggleDay;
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
          explicitChildNodes: true,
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
              return DayGridCell(
                key: ValueKey<String>('day-${CalendarDate.toKey(date)}'),
                date: date,
                today: today,
                dateLabel: format.format(date),
                completed: habit.isCompletedOn(date),
                eligible: habit.isEligibleOn(date),
                color: color,
                onToggle: onToggleDay,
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

/// One day in [DayGrid]. Future days and days before the habit existed ignore taps.
class DayGridCell extends StatelessWidget {
  const DayGridCell({
    super.key,
    required this.date,
    required this.today,
    required this.dateLabel,
    required this.completed,
    required this.eligible,
    required this.color,
    this.onToggle,
  });

  final DateTime date;
  final DateTime today;
  final String dateLabel;
  final bool completed;
  final bool eligible;
  final Color color;
  final ValueChanged<DateTime>? onToggle;

  bool get _future => CalendarDate.isAfterDay(date, today);

  bool get _interactive => onToggle != null && !_future && eligible;

  String get _stateLabel {
    if (_future) {
      return 'upcoming';
    }
    if (!eligible) {
      return 'not started yet';
    }
    return completed ? 'completed' : 'missed';
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Color fill = _future || !eligible
        ? scheme.surfaceContainerLow
        : completed
        ? color
        : scheme.surfaceContainerHigh;
    final Widget box = AnimatedContainer(
      duration: AppMotion.duration(context, const Duration(milliseconds: 220)),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(8),
        border: CalendarDate.isSameDay(date, today)
            ? Border.all(color: scheme.onSurface, width: 1.4)
            : null,
      ),
      child: const SizedBox.expand(),
    );

    return Semantics(
      button: _interactive,
      checked: _interactive ? completed : null,
      enabled: _interactive ? true : null,
      label: '$dateLabel, $_stateLabel',
      child: _interactive
          ? Material(
              type: MaterialType.transparency,
              child: InkWell(
                onTap: () => onToggle!(CalendarDate.of(date)),
                borderRadius: BorderRadius.circular(8),
                child: box,
              ),
            )
          : box,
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
