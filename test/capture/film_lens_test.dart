import 'package:flutter_test/flutter_test.dart';
import 'package:reelsmith/capture/film_lens.dart';
import 'package:reelsmith/capture/film_strip.dart';

void main() {
  FilmLens lens(int durationMs, int startMs, {double width = 356}) =>
      FilmLens(room: width, durationMs: durationMs, startMs: startMs);

  test('the ends stay pinned and the film never runs backwards', () {
    for (final duration in [1000, 1500, 4000, 7000, 40000, 300000]) {
      final last = duration - 1000;
      for (final start in [0, last ~/ 7, last ~/ 2, last]) {
        for (final width in [280.0, 356.0, 446.0]) {
          final l = lens(duration, start, width: width);
          final xs = [for (var i = 0; i <= 200; i++) l.xOf(duration * i / 200)];
          final reason = '$duration ms from $start, $width wide';
          expect(xs.first, closeTo(0, 0.01), reason: reason);
          expect(xs.last, closeTo(l.width, 0.01), reason: reason);
          for (var i = 1; i < xs.length; i++) {
            expect(xs[i], greaterThanOrEqualTo(xs[i - 1]), reason: reason);
          }
        }
      }
    }
  });

  test('the kept second is as wide in a short video as in a long one', () {
    for (final duration in [1000, 1500, 4000, 6000, 10000, 40000, 300000]) {
      final start = (duration - 1000) ~/ 2;
      final l = lens(duration, start);
      expect(l.xOf(start + 1000) - l.xOf(start.toDouble()), closeTo(80, 0.01));
    }
  });

  test('a long video is stretched by the window and squeezed far from it', () {
    final l = lens(40000, 12000);
    double second(double s) => l.xOf((s + 1) * 1000) - l.xOf(s * 1000);

    expect(second(13), greaterThan(30));
    expect(second(30), inInclusiveRange(1, 5));
  });

  test('a short video gets a shorter strip, shown to scale', () {
    final l = lens(3000, 1500);
    expect(l.width, 240);
    expect(l.xOf(500), closeTo(40, 0.01));
    expect(l.xOf(2500), closeTo(200, 0.01));
    expect(lens(40000, 1500).width, 356);
  });

  test('the window follows the finger and stops at the ends', () {
    final from = lens(40000, 10000);
    final to = lens(40000, from.startAfterDrag(10000, 50));
    expect(to.windowLeft - from.windowLeft, closeTo(50, 0.01));

    expect(from.startAfterDrag(10000, -1000), 0);
    expect(from.startAfterDrag(10000, 1000), 39000);
    expect(lens(1000, 0).startAfterDrag(0, 50), 0);
  });

  test('times read like the design', () {
    expect(clock(12400, tenths: true), '0:12.4');
    expect(clock(40000), '0:40');
    expect(clock(65999), '1:05');
  });
}
