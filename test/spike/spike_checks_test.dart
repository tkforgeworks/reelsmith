import 'package:flutter_test/flutter_test.dart';
import 'package:reelsmith/spike/spike_runner.dart';
import 'package:reelsmith/video/video_engine.dart';

ExportInfo export({
  int durationMs = 1000,
  int width = 1080,
  int height = 1920,
  int frames = 30,
  String videoMime = 'video/avc',
  String audioMime = 'audio/mp4a-latm',
  int sampleRate = 48000,
  int channels = 2,
}) => ExportInfo(
  elapsedMs: 0,
  durationMs: durationMs,
  width: width,
  height: height,
  frames: frames,
  bytes: 0,
  videoMime: videoMime,
  audioMime: audioMime,
  sampleRate: sampleRate,
  channels: channels,
);

void main() {
  test('a one-second portrait H.264 segment with 48 kHz stereo passes', () {
    expect(segmentProblems(0, export()), isEmpty);
    expect(segmentProblems(0, export(frames: 24)), isEmpty);
  });

  test('a segment in the wrong shape or format is reported', () {
    expect(segmentProblems(1, export(width: 1920, height: 1080)), [
      'segment 1 is 1920x1080',
    ]);
    expect(segmentProblems(1, export(durationMs: 1400)), [
      'segment 1 lasts 1400 ms',
    ]);
    expect(segmentProblems(1, export(videoMime: 'video/hevc')), [
      'segment 1 video is video/hevc',
    ]);
    expect(segmentProblems(1, export(sampleRate: 44100)), [
      'segment 1 audio is 44100 Hz 2ch',
    ]);
  });

  test('a join must keep every second and every frame', () {
    expect(joinProblems(export(durationMs: 3000, frames: 84), 3, 84), isEmpty);
    expect(joinProblems(export(durationMs: 1000, frames: 30), 3, 84), [
      'joined video lasts 1000 ms, expected 3000',
      'joined video has 30 frames, segments had 84',
    ]);
  });
}
