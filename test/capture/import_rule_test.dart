import 'package:flutter_test/flutter_test.dart';
import 'package:reelsmith/capture/import_rule.dart';

void main() {
  final today = DateTime(2026, 12, 20);
  ImportVerdict judge(DateTime? takenAt, {DateTime? day}) => judgeImport(
    day: day ?? DateTime(2026, 12, 17),
    takenAt: takenAt,
    today: today,
  );

  test('a video taken any time that day matches', () {
    expect(judge(DateTime(2026, 12, 17)), ImportVerdict.matches);
    expect(judge(DateTime(2026, 12, 17, 23, 59)), ImportVerdict.matches);
    expect(judge(DateTime(2026, 12, 20, 9), day: today), ImportVerdict.matches);
  });

  test('a video from the day before or after does not', () {
    expect(judge(DateTime(2026, 12, 16, 23, 59)), ImportVerdict.otherDay);
    expect(judge(DateTime(2026, 12, 18)), ImportVerdict.otherDay);
    expect(judge(DateTime(2025, 12, 17, 12)), ImportVerdict.otherDay);
  });

  test('a video without a date is up to the user', () {
    expect(judge(null), ImportVerdict.undated);
  });

  test('a video dated after today is refused', () {
    expect(judge(DateTime(2026, 12, 21)), ImportVerdict.future);
  });
}
