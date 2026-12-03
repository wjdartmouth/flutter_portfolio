import '../../../shared/utils/calendar_date.dart';

/// Plain-language due copy for a calendar day.
String describeDue(DateTime due, DateTime today) {
  final int days = CalendarDate.daysFrom(today, due);
  if (days < 0) {
    final int late = -days;
    return late == 1 ? '1 day overdue' : '$late days overdue';
  }
  if (days == 0) {
    return 'Due today';
  }
  if (days == 1) {
    return 'Due tomorrow';
  }
  return 'Due in $days days';
}
