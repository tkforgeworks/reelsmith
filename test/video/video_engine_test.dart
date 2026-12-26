import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reelsmith/video/video_engine.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('reelsmith/video');
  final calls = <MethodCall>[];
  Object? Function(MethodCall) answer = (_) => null;

  setUp(() {
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          return answer(call);
        });
  });

  const exported = {
    'elapsedMs': 412,
    'durationMs': 1000,
    'width': 1080,
    'height': 1920,
    'frames': 30,
    'bytes': 1048576,
    'videoMime': 'video/avc',
    'videoEncoder': 'c2.hw.avc.encoder',
    'audioMime': 'audio/mp4a-latm',
    'audioEncoder': 'c2.android.aac.encoder',
    'sampleRate': 48000,
    'channels': 2,
  };

  test('sameLayout compares every clip', () async {
    answer = (_) => false;
    expect(await const VideoEngine().sameLayout(['a.mp4', 'b.mp4']), isFalse);
    expect(calls.single.method, 'sameLayout');
    expect(calls.single.arguments, {
      'paths': ['a.mp4', 'b.mp4'],
    });
  });

  test(
    'normalise asks for one second in the wanted size with the stamp',
    () async {
      answer = (_) => exported;
      final r = await const VideoEngine().normalise(
        source: 'in.mp4',
        startMs: 2500,
        crop: const Rect.fromLTRB(0.25, 0, 0.75, 0.5),
        stampPng: 'stamp.png',
        width: 1920,
        height: 1080,
        output: 'out.mp4',
      );
      expect(calls.single.method, 'normalise');
      expect(calls.single.arguments, {
        'source': 'in.mp4',
        'startMs': 2500,
        'crop': [0.25, 0.0, 0.75, 0.5],
        'stampPng': 'stamp.png',
        'output': 'out.mp4',
        'width': 1920,
        'height': 1080,
        'fps': 30,
        'marginPx': 32,
      });
      expect(r.videoEncoder, 'c2.hw.avc.encoder');
      expect(r.describe, contains('1.000 s, video/avc 1080x1920, 30 frames'));
      expect(r.describe, contains('48000 Hz 2ch, 1024 KiB'));
    },
  );

  test('concat copies without re-encoding unless told not to', () async {
    answer = (_) => {...exported, 'videoEncoder': null};
    final r = await const VideoEngine().concat(
      segments: ['a.mp4', 'b.mp4'],
      output: 'j.mp4',
    );
    expect(calls.single.arguments, {
      'segments': ['a.mp4', 'b.mp4'],
      'output': 'j.mp4',
      'transmux': true,
    });
    expect(r.describe, contains('video encoder none (copied)'));
  });

  test('a failed export surfaces as a PlatformException', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async {
          throw PlatformException(
            code: 'ERROR_CODE_ENCODER_INIT_FAILED',
            message: 'Codec exception\n  caused by IllegalStateException',
          );
        });
    expect(
      const VideoEngine().normalise(
        source: 'in.mp4',
        startMs: 0,
        stampPng: 's.png',
        width: 1080,
        height: 1920,
        output: 'o.mp4',
      ),
      throwsA(
        isA<PlatformException>().having(
          (e) => e.code,
          'code',
          'ERROR_CODE_ENCODER_INIT_FAILED',
        ),
      ),
    );
  });

  test('probe reads tracks and notes a missing audio track', () async {
    answer = (_) => {
      'durationMs': 1733,
      'width': 200,
      'height': 172,
      'rotation': 0,
      'frameRate': 15.0,
      'videoMime': 'video/avc',
      'audioMime': null,
    };
    final p = await const VideoEngine().probe('clip.mp4');
    expect(p.hasAudio, isFalse);
    expect(p.describe, '1.733 s, video/avc 200x172 15.0 fps, audio none');
  });

  test('info lists the H.264 encoders', () async {
    answer = (_) => {
      'media3': '1.9.2',
      'h264Encoders': [
        {'name': 'c2.hw.avc', 'hardware': true, 'portrait1080p30': true},
        {'name': 'c2.android.avc', 'hardware': false, 'portrait1080p30': true},
      ],
    };
    final info = await const VideoEngine().info();
    expect(info.media3, '1.9.2');
    expect(info.h264Encoders.map((e) => e.hardware), [true, false]);
  });

  test('keeps the middle second of a clip', () {
    expect(middleSecondMs(4000), 1500);
    expect(middleSecondMs(1733), 366);
    expect(middleSecondMs(800), 0);
  });

  test('a video says when it was taken, unless its clock was never set', () {
    DateTime? takenAt(String? date) =>
        VideoProbe.fromMap({'durationMs': 1000, 'date': date}).takenAt;

    expect(
      takenAt('20261221T214500.000Z'),
      DateTime.utc(2026, 12, 21, 21, 45).toLocal(),
    );
    expect(takenAt('19040101T000000.000Z'), isNull);
    expect(takenAt('nonsense'), isNull);
    expect(takenAt(null), isNull);
  });
}
