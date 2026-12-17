/// Short, plain date labels for journal entries.
abstract final class NoteDates {
  static const List<String> _months = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  /// "Today", "Yesterday", "3 Dec", or "3 Dec 2025" for another year.
  static String label(DateTime value, DateTime now) {
    final DateTime day = DateTime(value.year, value.month, value.day);
    final DateTime today = DateTime(now.year, now.month, now.day);
    final int days = DateTime.utc(
      today.year,
      today.month,
      today.day,
    ).difference(DateTime.utc(day.year, day.month, day.day)).inDays;
    if (days == 0) {
      return 'Today';
    }
    if (days == 1) {
      return 'Yesterday';
    }
    final String base = '${value.day} ${_months[value.month - 1]}';
    return value.year == now.year ? base : '$base ${value.year}';
  }

  /// "3 Dec 2026, 09:30".
  static String full(DateTime value) {
    final String hh = value.hour.toString().padLeft(2, '0');
    final String mm = value.minute.toString().padLeft(2, '0');
    return '${value.day} ${_months[value.month - 1]} ${value.year}, $hh:$mm';
  }
}
