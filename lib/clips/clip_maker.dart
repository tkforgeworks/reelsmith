import 'dart:io';

import '../video/video_engine.dart';
import 'clip_database.dart';
import 'clip_store.dart';
import 'date_stamp.dart';

/// Turns a video into a day's clip: keeps one second, crops it, stamps the
/// date and hands it to the [ClipStore].
class ClipMaker {
  const ClipMaker({
    required this._store,
    required this._engine,
    required this._temp,
  });

  final ClipStore _store;
  final VideoEngine _engine;

  /// Where unfinished files go.
  final Directory _temp;

  /// [startMs] is where the kept second starts; the middle of the video by
  /// default. [filmedAt] defaults to the time recorded in the file, if any.
  Future<SaveResult> make({
    required String video,
    required DateTime day,
    required ClipShape shape,
    required ClipSource source,
    int? startMs,
    DateTime? filmedAt,
  }) async {
    final work = await _temp.createTemp('clip');
    try {
      final probe = await _engine.probe(video);
      final stamp = File('${work.path}/stamp.png');
      await stamp.writeAsBytes(await renderDateStamp(stampText(day)));
      final segment = File('${work.path}/segment.mp4');
      await _engine.normalise(
        source: video,
        startMs: startMs ?? middleSecondMs(probe.durationMs),
        stampPng: stamp.path,
        width: shape.width,
        height: shape.height,
        output: segment.path,
      );
      return await _store.save(
        segment: segment,
        day: day,
        shape: shape,
        source: source,
        filmedAt: filmedAt ?? probe.takenAt,
      );
    } finally {
      await work.delete(recursive: true);
    }
  }
}
