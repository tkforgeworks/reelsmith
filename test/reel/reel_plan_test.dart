import 'package:flutter_test/flutter_test.dart';
import 'package:reelsmith/app/dates.dart';
import 'package:reelsmith/reel/reel_plan.dart';

import '../support/clips.dart';

void main() {
  final today = DateTime(2026, 12, 20);
  final clips = clipsOn([
    DateTime(2026, 12, 19),
    DateTime(2025, 11, 30),
    DateTime(2026, 12, 2),
    DateTime(2026, 3, 1),
  ]);

  List<String> days(ReelPlan plan) => [for (final c in plan.clips) c.day];

  test('each choice takes its own days, in date order', () {
    expect(days(ReelPlan.upTo(today, ReelChoice.all, clips)), [
      '2025-11-30',
      '2026-03-01',
      '2026-12-02',
      '2026-12-19',
    ]);
    expect(days(ReelPlan.upTo(today, ReelChoice.year, clips)), [
      '2026-03-01',
      '2026-12-02',
      '2026-12-19',
    ]);
    expect(days(ReelPlan.upTo(today, ReelChoice.month, clips)), [
      '2026-12-02',
      '2026-12-19',
    ]);
  });

  test('a custom range includes both its ends', () {
    final plan = ReelPlan.between(
      DateTime(2026, 3),
      DateTime(2026, 12, 2),
      clips,
    );
    expect(days(plan), ['2026-03-01', '2026-12-02']);
  });

  test('counts the empty days', () {
    final plan = ReelPlan.upTo(today, ReelChoice.month, clips);
    expect(plan.days, 20);
    expect(plan.emptyDays, 18);
  });

  test('days before the first clip are not empty days', () {
    final plan = ReelPlan.upTo(
      today,
      ReelChoice.month,
      clipsOn([DateTime(2026, 12, 18), DateTime(2026, 12, 20)]),
    );
    expect(plan.from, DateTime(2026, 12, 18));
    expect(plan.emptyDays, 1);
  });

  test('without clips there is nothing to make', () {
    final plan = ReelPlan.upTo(today, ReelChoice.all, const {});
    expect(plan.clips, isEmpty);
    expect(plan.from, today);
  });

  test('counts calendar days across a clock change', () {
    expect(daysBetween(DateTime(2026, 3), DateTime(2026, 3, 31)), 31);
    expect(daysBetween(DateTime(2026, 11), DateTime(2026, 11, 30)), 30);
  });

  test('says the range and the length in words', () {
    String range(DateTime from, DateTime to) =>
        dateRange(from, to, today: today);
    expect(range(DateTime(2026, 12), today), '1 to 20 December');
    expect(range(DateTime(2026, 11, 8), today), '8 November to 20 December');
    expect(range(today, today), '20 December');
    expect(
      range(DateTime(2025, 11, 8), today),
      '8 November 2025 to 20 December 2026',
    );
    expect(
      range(DateTime(2025, 11, 8), DateTime(2025, 11, 9)),
      '8 to 9 November 2025',
    );
    expect(reelLength(1), '1 second');
    expect(reelLength(59), '59 seconds');
    expect(reelLength(120), '2 min');
    expect(reelLength(365), '6 min 5 s');
  });
}
