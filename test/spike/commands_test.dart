import 'package:flutter_test/flutter_test.dart';
import 'package:reelsmith/spike/commands.dart';

void main() {
  group('normaliseArgs', () {
    List<String> build({
      bool audio = true,
      VideoEncoder enc = VideoEncoder.mediacodec,
    }) => normaliseArgs(
      source: 'in.mp4',
      startSeconds: 1.5,
      stampPng: 'stamp.png',
      sourceHasAudio: audio,
      encoder: enc,
      output: 'out.mp4',
    );

    test('keeps exactly one second from the given start', () {
      final args = build();
      expect(args.sublist(1, 7), ['-ss', '1.500', '-t', '1', '-i', 'in.mp4']);
      expect(args, containsAllInOrder(['-frames:v', '30', '-t', '1']));
    });

    test('fills the portrait frame and draws the stamp bottom-right', () {
      final filter = build()[build().indexOf('-filter_complex') + 1];
      expect(
        filter,
        contains('scale=1080:1920:force_original_aspect_ratio=increase'),
      );
      expect(filter, contains('crop=1080:1920'));
      expect(filter, contains('fps=30'));
      expect(filter, contains('overlay=W-w-32:H-h-32'));
    });

    test('uses the source sound, or silence when the source has none', () {
      expect(build(audio: true), containsAllInOrder(['-map', '0:a:0']));
      expect(build(audio: false), containsAllInOrder(['-map', '2:a:0']));
    });

    test('encodes with the chosen video encoder and AAC audio', () {
      expect(build(), containsAllInOrder(['-c:v', 'h264_mediacodec']));
      expect(
        build(enc: VideoEncoder.mpeg4),
        containsAllInOrder(['-c:v', 'mpeg4']),
      );
      expect(build(), containsAllInOrder(['-c:a', 'aac']));
      expect(build().last, 'out.mp4');
    });
  });

  test('concat joins with stream copy, no re-encode', () {
    final args = concatArgs(listFile: 'list.txt', output: 'joined.mp4');
    expect(
      args,
      containsAllInOrder(['-f', 'concat', '-safe', '0', '-i', 'list.txt']),
    );
    expect(args, containsAllInOrder(['-c', 'copy']));
    expect(args, isNot(contains('-c:v')));
  });

  test('concat list quotes each path, escaping single quotes', () {
    expect(
      concatList(['/a/one.mp4', "/b/it's.mp4"]),
      "file '/a/one.mp4'\nfile '/b/it'\\''s.mp4'\n",
    );
  });

  test('keeps the middle second of a clip', () {
    expect(middleSecond(5), 2);
    expect(middleSecond(1), 0);
    expect(middleSecond(0.4), 0);
  });
}
