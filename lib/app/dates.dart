const _months = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July', //
  'August', 'September', 'October', 'November', 'December',
];
const _weekdays = [
  'Monday', 'Tuesday', 'Wednesday', 'Thursday', //
  'Friday', 'Saturday', 'Sunday',
];

/// [time] without its time of day.
DateTime dateOnly(DateTime time) => DateTime(time.year, time.month, time.day);

/// [day] moved by [days]. Counts calendar days, so clock changes don't matter.
DateTime addDays(DateTime day, int days) =>
    DateTime(day.year, day.month, day.day + days);

/// `December`
String monthName(DateTime day) => _months[day.month - 1];

/// `20 December`
String shortDate(DateTime day) => '${day.day} ${monthName(day)}';

/// `Sunday 20 December`
String longDate(DateTime day) =>
    '${_weekdays[day.weekday - 1]} ${shortDate(day)}';
