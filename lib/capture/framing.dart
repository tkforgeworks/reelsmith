import 'dart:ui';

/// The part of a video a clip shows. It always has the clip's shape and never
/// reaches outside the video, so there are no empty edges.
class Framing {
  /// As much of the middle as fits a clip of [aspectRatio].
  factory Framing.middle(Size video, double aspectRatio) {
    final wider = video.aspectRatio / aspectRatio;
    final whole = wider > 1 ? Size(1 / wider, 1) : Size(1, wider);
    return Framing._(
      whole,
      1,
      Rect.fromCenter(
        center: const Offset(0.5, 0.5),
        width: whole.width,
        height: whole.height,
      ),
    );
  }

  const Framing._(this._whole, this.zoom, this.crop);

  static const maxZoom = 4.0;

  /// The size of [crop] without zoom.
  final Size _whole;
  final double zoom;

  /// The part shown, in fractions of the video's width and height as it's
  /// shown, from its top-left corner.
  final Rect crop;

  /// The framing after a pinch by [scale] that began at [from] and is now at
  /// [to], both in fractions of the frame. What was under the fingers stays
  /// under them, as far as the edges of the video allow.
  Framing pinched({
    required double scale,
    required Offset from,
    required Offset to,
  }) {
    final zoom = (this.zoom * scale).clamp(1.0, maxZoom);
    final size = _whole / zoom;
    double start(
      double cropStart,
      double cropSize,
      double newSize,
      double a,
      double b,
    ) => (cropStart + a * cropSize - b * newSize).clamp(0.0, 1 - newSize);
    return Framing._(
      _whole,
      zoom,
      Offset(
            start(crop.left, crop.width, size.width, from.dx, to.dx),
            start(crop.top, crop.height, size.height, from.dy, to.dy),
          ) &
          size,
    );
  }
}
