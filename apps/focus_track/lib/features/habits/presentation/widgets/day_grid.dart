import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../shared/utils/calendar_date.dart';
import '../../../../shared/utils/motion.dart';
import '../../domain/habit.dart';

const double _cellGap = 8;

/// A four-week contribution grid used on the habit detail screen.
///
/// The window is Monday–Sunday and ends on the Sunday of the week that
/// contains [now], so the rest of the current week stays visible as upcoming.
/// Days before the habit existed use a separate not-started treatment.
/// Column labels follow [CalendarDate.mondayOf] (Monday-start week).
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

  /// Cell count. The default, 28, is four Monday–Sunday weeks ending this
  /// Sunday. A shorter multiple of 7 still ends on that Sunday.
  final int days;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final DateTime today = CalendarDate.today(now);
    final DateTime start = CalendarDate.addDays(
      CalendarDate.fourWeekGridStart(today),
      28 - days,
    );
    final DateFormat format = DateFormat.MMMd();
    final String historyLabel = days == 28
        ? 'Completion history for four weeks ending this Sunday'
        : 'Completion history for $days days ending this Sunday';
    final _CellStyle done = _CellStyle.done(color);
    final _CellStyle missed = _CellStyle.missed(scheme);
    final _CellStyle notStarted = _CellStyle.notStarted(scheme);
    final _CellStyle upcoming = _CellStyle.upcoming(scheme);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Semantics(
          container: true,
          label: historyLabel,
          explicitChildNodes: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _WeekdayHeader(start: start),
              const SizedBox(height: 6),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: days,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  mainAxisSpacing: _cellGap,
                  crossAxisSpacing: _cellGap,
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
            ],
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 12,
          runSpacing: 6,
          children: <Widget>[
            _LegendSwatch(style: done, label: 'Done'),
            _LegendSwatch(style: missed, label: 'Missed'),
            _LegendSwatch(style: notStarted, label: 'Not started'),
            _LegendSwatch(style: upcoming, label: 'Upcoming'),
          ],
        ),
      ],
    );
  }
}

/// Monday–Sunday labels aligned to the seven history columns.
class _WeekdayHeader extends StatelessWidget {
  const _WeekdayHeader({required this.start});

  final DateTime start;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final TextStyle style = theme.textTheme.labelSmall!.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final DateFormat format = DateFormat.E();

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double cell = (constraints.maxWidth - _cellGap * 6) / 7;
        return Row(
          children: <Widget>[
            for (var i = 0; i < 7; i++) ...<Widget>[
              SizedBox(
                width: cell,
                child: Text(
                  format.format(CalendarDate.addDays(start, i)),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  style: style,
                ),
              ),
              if (i < 6) const SizedBox(width: _cellGap),
            ],
          ],
        );
      },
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
    final _CellStyle style = _CellStyle.forDay(
      scheme: scheme,
      accent: color,
      future: _future,
      eligible: eligible,
      completed: completed,
    );
    final bool isToday = CalendarDate.isSameDay(date, today);
    final Widget box = AnimatedContainer(
      duration: AppMotion.duration(context, const Duration(milliseconds: 220)),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: style.fill,
        borderRadius: BorderRadius.circular(8),
        border: isToday
            ? Border.all(color: scheme.onSurface, width: 1.4)
            : style.border,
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

/// Fill, and border when the day needs one, shared by a cell and its swatch.
///
/// Done is the habit accent. Missed is [ColorScheme.surfaceContainerHigh].
/// Not started is [ColorScheme.surfaceContainerLowest] with an
/// [ColorScheme.outlineVariant] border. Upcoming stays the solid
/// [ColorScheme.surfaceContainerLow] fill.
class _CellStyle {
  const _CellStyle({required this.fill, this.border});

  final Color fill;
  final BoxBorder? border;

  static _CellStyle done(Color accent) => _CellStyle(fill: accent);

  static _CellStyle missed(ColorScheme scheme) =>
      _CellStyle(fill: scheme.surfaceContainerHigh);

  static _CellStyle notStarted(ColorScheme scheme) => _CellStyle(
    fill: scheme.surfaceContainerLowest,
    border: Border.all(color: scheme.outlineVariant),
  );

  static _CellStyle upcoming(ColorScheme scheme) =>
      _CellStyle(fill: scheme.surfaceContainerLow);

  static _CellStyle forDay({
    required ColorScheme scheme,
    required Color accent,
    required bool future,
    required bool eligible,
    required bool completed,
  }) {
    if (future) {
      return upcoming(scheme);
    }
    if (!eligible) {
      return notStarted(scheme);
    }
    if (completed) {
      return done(accent);
    }
    return missed(scheme);
  }
}

class _LegendSwatch extends StatelessWidget {
  const _LegendSwatch({required this.style, required this.label});

  final _CellStyle style;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        DecoratedBox(
          decoration: BoxDecoration(
            color: style.fill,
            borderRadius: BorderRadius.circular(4),
            border: style.border,
          ),
          child: const SizedBox(width: 10, height: 10),
        ),
        const SizedBox(width: 6),
        Text(label, style: Theme.of(context).textTheme.labelSmall),
      ],
    );
  }
}
