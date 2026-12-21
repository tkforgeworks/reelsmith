import 'package:flutter_test/flutter_test.dart';
import 'package:reelsmith/spike/commands.dart';

void main() {
  group('normaliseArgs', () {
    List<String> build({
      bool audio = true,
      EncoderVariant enc = const EncoderVariant(
        id: 'A',
        encoder: 'h264_mediacodec',
      ),
    }) => normaliseArgs(
      source: 'in.mp4',
      startSeconds: 1.5,
      stampPng: 'stamp.png',
      sourceHasAudio: audio,
      variant: enc,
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
        build(enc: softwareFallback),
        containsAllInOrder(['-c:v', 'mpeg4', '-q:v', '3']),
      );
      expect(build(), containsAllInOrder(['-c:a', 'aac']));
      expect(build().last, 'out.mp4');
    });
  });

  group('encoder variants', () {
    String filterOf(EncoderVariant v) {
      final args = normaliseArgs(
        source: 'in.mp4',
        startSeconds: 0,
        stampPng: 's.png',
        sourceHasAudio: true,
        variant: v,
        output: 'o.mp4',
      );
      return args[args.indexOf('-filter_complex') + 1];
    }

    test('hand the encoder their pixel format and frame size', () {
      const v = EncoderVariant(
        id: 'x',
        encoder: 'h264_mediacodec',
        pixelFormat: 'nv12',
        width: 1920,
        height: 1080,
      );
      expect(filterOf(v), contains('scale=1920:1080:'));
      expect(filterOf(v), contains('crop=1920:1080'));
      expect(filterOf(v), endsWith('format=nv12[v]'));
      expect(v.isPortrait, isFalse);
    });

    test('pass their encoder options after the encoder', () {
      const v = EncoderVariant(
        id: 'x',
        encoder: 'h264_mediacodec',
        options: ['-ndk_codec', '1'],
      );
      expect(v.videoArgs, [
        '-c:v',
        'h264_mediacodec',
        '-b:v',
        '8M',
        '-g',
        '30',
        '-ndk_codec',
        '1',
      ]);
    });

    test('hardware matrix tries only h264_mediacodec, with unique ids', () {
      expect(hardwareVariants.every((v) => v.isHardware), isTrue);
      expect(
        hardwareVariants.map((v) => v.id).toSet(),
        hasLength(hardwareVariants.length),
      );
      expect(hardwareVariants.first.pixelFormat, 'yuv420p'); // the rc.3 setup
      expect(softwareFallback.isHardware, isFalse);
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
