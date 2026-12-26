import 'package:flutter_test/flutter_test.dart';
import 'package:reelsmith/clips/clip_database.dart';
import 'package:reelsmith/clips/date_stamp.dart';
import 'package:reelsmith/spike/spike_runner.dart';
import 'package:reelsmith/video/video_engine.dart';

ExportInfo export({
  int durationMs = 1000,
  int frames = 30,
  String videoMime = 'video/avc',
  int sampleRate = 48000,
}) => ExportInfo(
  elapsedMs: 0,
  durationMs: durationMs,
  width: 1920,
  height: 1080,
  frames: frames,
  bytes: 0,
  videoMime: videoMime,
  audioMime: 'audio/mp4a-latm',
  sampleRate: sampleRate,
  channels: 2,
);

/// How Media3 stores portrait output on the test phone (rc.5).
const portrait = VideoProbe(
  durationMs: 1000,
  width: 1920,
  height: 1080,
  rotation: 90,
);

void main() {
  test('portrait stored as a rotated landscape frame passes', () {
    expect(portrait.displayWidth, 1080);
    expect(portrait.displayHeight, 1920);
    expect(segmentProblems('s0', export(), portrait), isEmpty);
    expect(segmentProblems('s0', export(frames: 24), portrait), isEmpty);
  });

  test('a segment that would show landscape is reported', () {
    const landscape = VideoProbe(durationMs: 1000, width: 1920, height: 1080);
    expect(segmentProblems('s1', export(), landscape), [
      's1 shows as 1920x1080',
    ]);
    expect(
      segmentProblems('s1', export(), landscape, shape: ClipShape.landscape),
      isEmpty,
    );
  });

  test(
    'a segment over 30 frames, too long or in the wrong format is reported',
    () {
      expect(segmentProblems('s1', export(frames: 60), portrait), [
        's1 has 60 frames',
      ]);
      expect(segmentProblems('s1', export(durationMs: 1400), portrait), [
        's1 lasts 1400 ms',
      ]);
      expect(segmentProblems('s1', export(videoMime: 'video/hevc'), portrait), [
        's1 video is video/hevc',
      ]);
      expect(segmentProblems('s1', export(sampleRate: 44100), portrait), [
        's1 audio is 44100 Hz 2ch',
      ]);
    },
  );

  test('a join must keep every second and every frame', () {
    expect(
      joinProblems(export(durationMs: 3000, frames: 84), portrait, 3, 84),
      isEmpty,
    );
    expect(joinProblems(export(durationMs: 1000), portrait, 3, 84), [
      'joined video lasts 1000 ms, expected 3000',
      'joined video has 30 frames, segments had 84',
    ]);
  });

  test('stamps read like the design', () {
    expect(stampText(DateTime(2026, 12, 21)), '21 DEC 26');
    expect(stampText(DateTime(2027, 1, 3)), '03 JAN 27');
    final day = DateTime(2027, 1, 3);
    expect(stampText(day, StampFormat.monthFirstSlashes), '01/03/27');
    expect(stampText(day, StampFormat.monthFirstDashes), '01-03-27');
  });
}
