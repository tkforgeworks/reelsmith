import 'dart:math' as math;

/// Where each moment of a video sits on the film strip.
///
/// The start and end of the video are pinned to the ends of the strip and the
/// kept second has the same width in every video. Around it the film is
/// stretched and further away it's squeezed, like under a magnifying lens. The
/// window moves evenly along the strip, so it stays under the finger that drags
/// it.
class FilmLens {
  /// [room] is the width there is for the strip. A video too short to fill it
  /// gets a shorter strip.
  FilmLens({
    required double room,
    required this.durationMs,
    required this.startMs,
  }) : _toScale = durationMs / 1000 * windowWidth <= room,
       width = math.min(
         room,
         math.max(windowWidth, durationMs / 1000 * windowWidth),
       );

  static const windowWidth = 80.0;

  /// How far the stretched part reaches from the window, in seconds.
  static const _reach = 1.0;

  final double width;
  final int durationMs;
  final int startMs;

  /// Whether the whole strip is at the window's scale, without a lens.
  final bool _toScale;

  int get lastStartMs => math.max(0, durationMs - 1000);

  double get windowLeft =>
      lastStartMs == 0 ? 0 : startMs / lastStartMs * (width - windowWidth);

  /// The start time after dragging the window by [dx].
  int startAfterDrag(double fromMs, double dx) => lastStartMs == 0
      ? 0
      : (fromMs + dx / (width - windowWidth) * lastStartMs).round().clamp(
          0,
          lastStartMs,
        );

  /// Position of the moment [ms] on the strip.
  double xOf(double ms) {
    final fromWindow = ms - startMs;
    if (fromWindow < 0) {
      return windowLeft * (1 - _share(-fromWindow, startMs.toDouble()));
    }
    if (fromWindow <= 1000) return windowLeft + fromWindow / 1000 * windowWidth;
    final right = windowLeft + windowWidth;
    return right +
        (width - right) *
            _share(fromWindow - 1000, (lastStartMs - startMs).toDouble());
  }

  /// The share of one side of the strip taken by the [ms] next to the window,
  /// of the [sideMs] on that side.
  double _share(double ms, double sideMs) =>
      sideMs <= 0 ? 0 : (_stretched(ms) / _stretched(sideMs)).clamp(0, 1);

  double _stretched(double ms) {
    final s = ms / 1000;
    if (_toScale) return s;
    // Picks the squeeze so that film leaves the window at the window's scale.
    final squeezed = math.max(
      0.005,
      ((width - windowWidth) / windowWidth - 2 * _reach) / (lastStartMs / 1000),
    );
    return squeezed * s + _reach * _tanh(s / _reach);
  }

  static double _tanh(double x) => 1 - 2 / (math.exp(2 * x) + 1);
}
