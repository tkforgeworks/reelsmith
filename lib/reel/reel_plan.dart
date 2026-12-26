import '../app/dates.dart';
import '../clips/clip_database.dart';

/// Which days a video is made of.
enum ReelChoice {
  all('All days'),
  month('This month'),
  year('This year'),
  custom('Custom');

  const ReelChoice(this.label);

  final String label;
}

/// The clips a video of the days [from] to [to] is made of.
class ReelPlan {
  const ReelPlan._(this.from, this.to, this.clips);

  /// [clips] holds every clip by day, as from `ClipStore.watchAll`.
  factory ReelPlan.between(
    DateTime from,
    DateTime to,
    Map<String, Clip> clips,
  ) {
    final (first, last) = (dayKey(from), dayKey(to));
    final days = [
      for (final day in clips.keys)
        if (day.compareTo(first) >= 0 && day.compareTo(last) <= 0) day,
    ]..sort();
    return ReelPlan._(from, to, [for (final day in days) clips[day]!]);
  }

  /// The days of [choice] up to [today]. Days before the very first clip
  /// don't count, so they aren't reported as empty.
  factory ReelPlan.upTo(
    DateTime today,
    ReelChoice choice,
    Map<String, Clip> clips,
  ) {
    final start = firstDay(clips) ?? today;
    final from = switch (choice) {
      ReelChoice.month => DateTime(today.year, today.month),
      ReelChoice.year => DateTime(today.year),
      ReelChoice.all || ReelChoice.custom => start,
    };
    return ReelPlan.between(
      start.isAfter(from) && !start.isAfter(today) ? start : from,
      today,
      clips,
    );
  }

  final DateTime from, to;

  /// In day order.
  final List<Clip> clips;

  int get days => daysBetween(from, to);
  int get emptyDays => days - clips.length;

  /// The day of the oldest clip.
  static DateTime? firstDay(Map<String, Clip> clips) => clips.isEmpty
      ? null
      : DateTime.parse(clips.keys.reduce((a, b) => a.compareTo(b) < 0 ? a : b));
}

/// `1 day`, `15 days`
String countDays(int days) => days == 1 ? '1 day' : '$days days';

/// How long a video of [seconds] one-second clips is: `15 seconds`,
/// `6 min 5 s`.
String reelLength(int seconds) => switch (seconds) {
  1 => '1 second',
  < 60 => '$seconds seconds',
  _ when seconds % 60 == 0 => '${seconds ~/ 60} min',
  _ => '${seconds ~/ 60} min ${seconds % 60} s',
};
