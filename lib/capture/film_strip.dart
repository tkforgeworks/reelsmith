import 'package:flutter/material.dart';
import 'package:forge_ui/forge_ui.dart';

import 'film_lens.dart';

/// `0:12.4`, or `0:12` without [tenths].
String clock(int ms, {bool tenths = false}) {
  final seconds = (ms ~/ 1000 % 60).toString().padLeft(2, '0');
  final tenth = tenths ? '.${ms % 1000 ~/ 100}' : '';
  return '${ms ~/ 60000}:$seconds$tenth';
}

/// The video as a strip of frames with a one-second window to drag along it.
class FilmStrip extends StatefulWidget {
  const FilmStrip({
    super.key,
    required this.durationMs,
    required this.startMs,
    required this.frames,
    required this.onChanged,
    required this.onDragging,
  });

  final int durationMs;
  final int startMs;

  /// Frames spread evenly over the video; null while one loads.
  final List<ImageProvider?> frames;
  final ValueChanged<int> onChanged;

  /// Called with true when a drag starts and false when it ends.
  final ValueChanged<bool> onDragging;

  @override
  State<FilmStrip> createState() => _FilmStripState();
}

class _FilmStripState extends State<FilmStrip> {
  static const _height = 64.0;

  /// Where the window was when the drag started, and how far it has moved.
  double _dragFrom = 0, _dragged = 0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final lens = FilmLens(
        room: constraints.maxWidth,
        durationMs: widget.durationMs,
        startMs: widget.startMs,
      );
      void nudge(int ms) =>
          widget.onChanged((widget.startMs + ms).clamp(0, lens.lastStartMs));
      final frameMs = widget.durationMs / widget.frames.length;
      final strip = Semantics(
        slider: true,
        label: 'Second to keep',
        value: 'Starts at ${clock(widget.startMs, tenths: true)}',
        increasedValue: 'Later',
        decreasedValue: 'Earlier',
        onIncrease: () => nudge(500),
        onDecrease: () => nudge(-500),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) => widget.onChanged(
            lens.startAfterDrag(
              0,
              d.localPosition.dx - FilmLens.windowWidth / 2,
            ),
          ),
          onHorizontalDragStart: (_) {
            _dragFrom = widget.startMs.toDouble();
            _dragged = 0;
            widget.onDragging(true);
          },
          onHorizontalDragUpdate: (d) {
            _dragged += d.delta.dx;
            widget.onChanged(lens.startAfterDrag(_dragFrom, _dragged));
          },
          onHorizontalDragEnd: (_) => widget.onDragging(false),
          onHorizontalDragCancel: () => widget.onDragging(false),
          child: SizedBox(
            width: lens.width,
            height: _height,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                for (final (i, frame) in widget.frames.indexed)
                  Positioned(
                    left: lens.xOf(i * frameMs),
                    width: lens.xOf((i + 1) * frameMs) - lens.xOf(i * frameMs),
                    top: 0,
                    bottom: 0,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: context.colors.surfaceContainerHighest,
                        image: frame == null
                            ? null
                            : DecorationImage(
                                image: frame,
                                // Squeezed frames show their middle,
                                // stretched ones repeat.
                                fit: BoxFit.fitHeight,
                                repeat: ImageRepeat.repeatX,
                              ),
                      ),
                    ),
                  ),
                Positioned(
                  left: lens.windowLeft - 3,
                  width: FilmLens.windowWidth + 6,
                  top: -5,
                  bottom: -5,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: context.colors.onPrimaryContainer,
                        width: 3,
                      ),
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      return Center(heightFactor: 1, child: strip);
    },
  );
}
