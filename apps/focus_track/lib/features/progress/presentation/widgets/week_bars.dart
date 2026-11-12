import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:intl/intl.dart';

import '../../../../shared/utils/calendar_date.dart';
import '../../../../shared/utils/motion.dart';
import '../../domain/weekly_progress.dart';

class WeekBars extends StatelessWidget {
  const WeekBars({super.key, required this.progress, required this.today});

  final WeeklyProgress progress;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final DateFormat dayName = DateFormat.E();
    final DateTime current = CalendarDate.today(today);

    return SizedBox(
      height: 220,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (var i = 0; i < progress.days.length; i++)
            Expanded(
              child: _DayBar(
                day: progress.days[i],
                label: dayName.format(progress.days[i].date),
                isToday: CalendarDate.isSameDay(progress.days[i].date, current),
                isFuture: progress.days[i].date.isAfter(current),
                color: scheme.primary,
                track: scheme.surfaceContainerHigh,
                todayOutline: scheme.secondary,
                textStyle: theme.textTheme.labelSmall!,
                delay: Duration(milliseconds: 40 * i),
              ),
            ),
        ],
      ),
    );
  }
}

class _DayBar extends StatelessWidget {
  const _DayBar({
    required this.day,
    required this.label,
    required this.isToday,
    required this.isFuture,
    required this.color,
    required this.track,
    required this.todayOutline,
    required this.textStyle,
    required this.delay,
  });

  final DayProgress day;
  final String label;
  final bool isToday;
  final bool isFuture;
  final Color color;
  final Color track;
  final Color todayOutline;
  final TextStyle textStyle;
  final Duration delay;

  @override
  Widget build(BuildContext context) {
    final String value = day.eligible == 0
        ? 'No habits'
        : '${day.completed} of ${day.eligible} complete';

    return Semantics(
      label: '$label, $value',
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Column(
          children: <Widget>[
            Expanded(
              child: LayoutBuilder(
                builder: (BuildContext context, BoxConstraints constraints) {
                  final double height = constraints.maxHeight;
                  final double fill = isFuture ? 0 : day.rate * height;
                  return Stack(
                    alignment: Alignment.bottomCenter,
                    children: <Widget>[
                      Container(
                        width: 22,
                        decoration: BoxDecoration(
                          color: track,
                          borderRadius: BorderRadius.circular(11),
                          border: isToday
                              ? Border.all(color: todayOutline, width: 1.5)
                              : null,
                        ),
                      ),
                      if (fill > 0)
                        _FillBar(
                          height: fill.clamp(8, height),
                          color: color,
                          delay: delay,
                        ),
                    ],
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
            Text(
              label.substring(0, 1),
              style: textStyle.copyWith(
                fontWeight: isToday ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FillBar extends StatelessWidget {
  const _FillBar({
    required this.height,
    required this.color,
    required this.delay,
  });

  final double height;
  final Color color;
  final Duration delay;

  @override
  Widget build(BuildContext context) {
    final Widget bar = Container(
      width: 22,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(11),
      ),
    );
    if (AppMotion.reduce(context)) {
      return bar;
    }
    return bar.animate().scaleY(
      begin: 0.05,
      end: 1,
      alignment: Alignment.bottomCenter,
      duration: 520.ms,
      delay: delay,
      curve: Curves.easeOutCubic,
    );
  }
}
