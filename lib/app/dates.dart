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

/// How many days there are from [from] to [to], both included.
int daysBetween(DateTime from, DateTime to) =>
    DateTime.utc(
      to.year,
      to.month,
      to.day,
    ).difference(DateTime.utc(from.year, from.month, from.day)).inDays +
    1;

/// `December`
String monthName(DateTime day) => _months[day.month - 1];

/// `20 December`
String shortDate(DateTime day) => '${day.day} ${monthName(day)}';

/// `Sunday 20 December`
String longDate(DateTime day) =>
    '${_weekdays[day.weekday - 1]} ${shortDate(day)}';

/// `Sun 8 Nov`
String briefDate(DateTime day) =>
    '${_weekdays[day.weekday - 1].substring(0, 3)} ${day.day} '
    '${monthName(day).substring(0, 3)}';

/// `1 to 20 December`, with years where [today]'s year doesn't fit.
String dateRange(DateTime from, DateTime to, {required DateTime today}) {
  final years = from.year != to.year || to.year != today.year;
  String full(DateTime day) =>
      years ? '${shortDate(day)} ${day.year}' : shortDate(day);
  if (from == to) return full(to);
  final sameMonth = from.year == to.year && from.month == to.month;
  return '${sameMonth ? from.day : full(from)} to ${full(to)}';
}
