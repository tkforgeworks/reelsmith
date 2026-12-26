import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:reelsmith/capture/framing.dart';

void main() {
  const portrait = 1080 / 1920;
  const middle = Offset(0.5, 0.5);

  /// The shape of what's shown, in the video's own pixels.
  double shownShape(Framing f, Size video) =>
      f.crop.width * video.width / (f.crop.height * video.height);

  test('starts with as much of the middle as fits', () {
    expect(
      Framing.middle(const Size(1080, 1920), portrait).crop,
      const Rect.fromLTWH(0, 0, 1, 1),
    );
    final wide = Framing.middle(const Size(1920, 1080), portrait).crop;
    expect(wide.height, 1);
    expect(wide.width, closeTo(0.3164, 0.0001));
    expect(wide.center, middle);
    final tall = Framing.middle(const Size(1080, 2400), portrait).crop;
    expect(tall.width, 1);
    expect(tall.height, closeTo(0.8, 0.0001));
  });

  test('keeps the shape of the clip and stays inside the video', () {
    for (final video in const [Size(1920, 1080), Size(1080, 2400)]) {
      for (final scale in [0.2, 1.0, 1.7, 9.0]) {
        for (final to in const [
          Offset(-5, 7),
          Offset(0.3, 0.6),
          Offset(9, -9),
        ]) {
          final f = Framing.middle(
            video,
            portrait,
          ).pinched(scale: scale, from: middle, to: to);
          expect(f.zoom, inInclusiveRange(1, Framing.maxZoom));
          expect(shownShape(f, video), closeTo(portrait, 0.0001));
          expect(f.crop.left, greaterThanOrEqualTo(0));
          expect(f.crop.top, greaterThanOrEqualTo(0));
          expect(f.crop.right, lessThanOrEqualTo(1.0001));
          expect(f.crop.bottom, lessThanOrEqualTo(1.0001));
        }
      }
    }
  });

  test('what is under the fingers stays there', () {
    const from = Offset(0.7, 0.4), to = Offset(0.6, 0.5);
    final before = Framing.middle(const Size(1080, 1920), portrait);
    final after = before.pinched(scale: 2, from: from, to: to);
    Offset under(Framing f, Offset at) =>
        f.crop.topLeft + Offset(at.dx * f.crop.width, at.dy * f.crop.height);
    expect((under(after, to) - under(before, from)).distance, lessThan(1e-9));
  });
}
