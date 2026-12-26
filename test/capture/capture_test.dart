import 'dart:io';

import 'package:camera/camera.dart' show CameraException;
import 'package:flutter/material.dart' hide Clip;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reelsmith/app/theme.dart';
import 'package:reelsmith/capture/capture.dart';
import 'package:reelsmith/capture/film_camera.dart';
import 'package:reelsmith/capture/film_strip.dart';
import 'package:reelsmith/clips/clip_database.dart';
import 'package:reelsmith/clips/clip_maker.dart';
import 'package:reelsmith/clips/clip_store.dart';
import 'package:reelsmith/clips/date_stamp.dart';
import 'package:reelsmith/video/video_engine.dart';
import 'package:video_player/video_player.dart' show VideoPlayer;
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

import '../support/fake_video_platform.dart';

class FakeCamera implements FilmCamera {
  final log = <String>[];
  CameraException? error;

  @override
  Future<void> open() async {
    log.add('open');
    if (error case final error?) throw error;
  }

  @override
  Future<void> close() async => log.add('close');

  @override
  bool get canSwitch => true;

  @override
  void switchSide() => log.add('switch');

  @override
  Widget preview() => const Text('live picture');

  @override
  Future<void> startRecording() async => log.add('start');

  @override
  Future<String> stopRecording() async {
    log.add('stop');
    return 'filmed.mp4';
  }
}

class FakeEngine extends VideoEngine {
  int durationMs = 40000;
  DateTime? takenAt;

  @override
  Future<VideoProbe> probe(String path) async =>
      VideoProbe(durationMs: durationMs, takenAt: takenAt);

  @override
  Future<void> thumbnail({
    required String source,
    required String output,
    int timeMs = 0,
    bool exact = false,
    int maxSize = 480,
  }) async {}
}

typedef Made = ({
  String video,
  String day,
  ClipSource source,
  int? startMs,
  Rect? crop,
  DateTime? filmedAt,
});

class FakeMaker implements ClipMaker {
  final made = <Made>[];
  Exception? error;

  @override
  Future<SaveResult> make({
    required String video,
    required DateTime day,
    required ClipShape shape,
    required ClipSource source,
    int? startMs,
    Rect? crop,
    DateTime? filmedAt,
  }) async {
    if (error case final error?) throw error;
    made.add((
      video: video,
      day: dayKey(day),
      source: source,
      startMs: startMs,
      crop: crop,
      filmedAt: filmedAt,
    ));
    return SaveResult(
      Clip(
        day: dayKey(day),
        shape: shape,
        fileName: 'clip.mp4',
        source: source,
        galleryUri: 'content://1',
        createdAt: '',
        updatedAt: '',
      ),
      const [],
    );
  }
}

/// Knows only which days have a clip.
class FakeStore implements ClipStore {
  final days = <String, Clip>{};

  @override
  Future<Clip?> forDay(DateTime day, ClipShape shape) async =>
      days[dayKey(day)];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late FakeCamera camera;
  late FakeEngine engine;
  late FakeMaker maker;
  late FakeStore store;
  late FakeVideoPlatform player;
  late List<String?> gallery;

  final today = DateTime(2026, 12, 20);
  final now = DateTime(2026, 12, 20, 16, 42);
  final thursday = DateTime(2026, 12, 17);

  setUp(() {
    camera = FakeCamera();
    engine = FakeEngine()..takenAt = DateTime(2026, 12, 17, 9, 30);
    maker = FakeMaker();
    store = FakeStore();
    VideoPlayerPlatform.instance = player = FakeVideoPlatform()
      ..duration = const Duration(seconds: 40);
    gallery = ['picked.mp4'];
  });

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    ClipShape shape = ClipShape.portrait,
    String? Function(DateTime) stampFor = stampText,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final capture = Capture(
      store: store,
      maker: maker,
      engine: engine,
      temp: Directory('cache'),
      stampFor: stampFor,
      camera: () => camera,
      pickVideo: () async => gallery.removeAt(0),
      now: () => now,
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: reelsmithTheme(),
        home: Builder(
          builder: (context) => Scaffold(
            body: Column(
              children: [
                TextButton(
                  onPressed: () =>
                      capture.film(context, day: today, shape: shape),
                  child: const Text('film'),
                ),
                TextButton(
                  onPressed: () =>
                      capture.import(context, day: thursday, shape: shape),
                  child: const Text('import'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Finder record() => find.bySemanticsLabel('Record');
  Finder stop() => find.bySemanticsLabel('Stop');
  final save = find.text('Save this second');

  /// Not until settled: the running clock never settles.
  Future<void> startFilming(WidgetTester tester) async {
    await tester.tap(record());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 10));
  }

  /// Films for [seconds] and stops.
  Future<void> film(WidgetTester tester, {int seconds = 3}) async {
    await tap(tester, find.text('film'));
    await startFilming(tester);
    await tester.pump(Duration(seconds: seconds));
    await tap(tester, stop());
  }

  testWidgets('films today, picks the second and saves it', (tester) async {
    engine.durationMs = 4000;
    await open(tester);
    await tap(tester, find.text('film'));
    expect(find.text('live picture'), findsOneWidget);
    expect(find.text('SUN 20 DEC · 9:16'), findsOneWidget);

    await startFilming(tester);
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('0:03 · TAP TO STOP'), findsOneWidget);
    await tap(tester, stop());

    expect(find.text('Pick the second'), findsOneWidget);
    expect(find.text('20 DEC 26'), findsOneWidget);
    expect(camera.log.last, 'close', reason: 'the camera is let go');

    await tap(tester, save);
    expect(maker.made, [
      (
        video: 'filmed.mp4',
        day: '2026-12-20',
        source: ClipSource.camera,
        startMs: 1500,
        crop: null,
        filmedAt: now,
      ),
    ]);
    expect(find.text('film'), findsOneWidget);
    expect(find.text('Pick the second'), findsNothing);
  });

  testWidgets('a quick double tap still films enough for a second', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, find.text('film'));
    await startFilming(tester);
    await tester.tap(stop());
    await tester.pump(const Duration(milliseconds: 300));
    expect(camera.log, isNot(contains('stop')));

    await tester.pump(const Duration(milliseconds: 1500));
    await tester.pumpAndSettle();
    expect(camera.log, contains('stop'));
    expect(find.text('Pick the second'), findsOneWidget);
  });

  testWidgets('going back from the pick opens the camera again', (
    tester,
  ) async {
    await open(tester);
    await film(tester);
    await tap(tester, find.byTooltip('Back'));

    expect(find.text('live picture'), findsOneWidget);
    expect(camera.log.last, 'open');
    expect(maker.made, isEmpty);
  });

  testWidgets('without the camera, importing still works', (tester) async {
    camera.error = CameraException('CameraAccessDenied', 'no');
    engine.takenAt = now;
    await open(tester);
    await tap(tester, find.text('film'));
    expect(find.textContaining('needs the camera'), findsOneWidget);

    await tap(tester, find.byTooltip('Import from gallery'));
    await tap(tester, save);
    expect(maker.made.single.day, '2026-12-20');
    expect(maker.made.single.source, ClipSource.gallery);
    expect(find.text('film'), findsOneWidget);
  });

  testWidgets('the camera can be tried again and switched', (tester) async {
    camera.error = CameraException('Broken', 'lens cap');
    await open(tester);
    await tap(tester, find.text('film'));
    expect(find.textContaining('Broken: lens cap'), findsOneWidget);

    camera.error = null;
    await tap(tester, find.text('Try again'));
    expect(find.text('live picture'), findsOneWidget);
    await tap(tester, find.byTooltip('Switch camera'));
    expect(camera.log, ['open', 'open', 'switch', 'open']);
  });

  testWidgets('leaving the app while filming lets the camera go', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, find.text('film'));
    await startFilming(tester);
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump();
    expect(camera.log.last, 'close');

    for (final state in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    expect(camera.log.last, 'open');
    expect(find.text('live picture'), findsOneWidget);
    expect(find.textContaining('Filming stopped'), findsOneWidget);
  });

  testWidgets('dragging the strip changes the second that plays and saves', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, find.text('import'));
    expect(find.text('START 0:19.5'), findsOneWidget);
    expect(player.seeks.last, 19500);

    await tester.drag(find.byType(FilmStrip), const Offset(-500, 0));
    await tester.pump();
    expect(find.text('START 0:00.0'), findsOneWidget);
    await tap(tester, find.byTooltip('A little later'));
    expect(find.text('START 0:00.1'), findsOneWidget);

    player.seeks.clear();
    for (var i = 0; i < 25; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(player.seeks.length, greaterThanOrEqualTo(2), reason: 'it loops');
    expect(player.seeks, everyElement(100));

    await tap(tester, save);
    expect(maker.made.single.startMs, 100);
    expect(maker.made.single.day, '2026-12-17');
    expect(maker.made.single.filmedAt, isNull);
  });

  testWidgets('pinching crops the clip the way the preview shows', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, find.text('import'));
    final picture = tester.getRect(find.bySemanticsLabel('Turn sound on'));
    expect(find.byTooltip('Undo the crop'), findsNothing);

    // Twice as large, around the middle.
    final middle = picture.center;
    final left = await tester.startGesture(middle - const Offset(40, 0));
    final right = await tester.startGesture(middle + const Offset(40, 0));
    await left.moveTo(middle - const Offset(60, 0));
    await right.moveTo(middle + const Offset(60, 0));
    await left.moveTo(middle - const Offset(120, 0));
    await right.moveTo(middle + const Offset(120, 0));
    await left.up();
    await right.up();
    await tester.pump();
    final zoomed = tester.getRect(find.byType(VideoPlayer));
    expect(zoomed.width, greaterThan(picture.width * 1.5));

    // To the top-left corner of the video.
    await tester.dragFrom(middle, const Offset(800, 1500));
    await tester.pump();
    final shown = tester.getRect(find.byType(VideoPlayer));
    expect(shown.topLeft, picture.topLeft);
    expect(find.bySemanticsLabel('Turn sound on'), findsOneWidget);

    await tap(tester, save);
    final crop = maker.made.single.crop!;
    expect(crop.topLeft, Offset.zero);
    expect(crop.width, closeTo(picture.width / shown.width, 0.001));
    expect(crop.height, closeTo(picture.height / shown.height, 0.001));
  });

  testWidgets('without a pinch, or after undoing it, the middle is kept', (
    tester,
  ) async {
    player.size = const Size(1920, 1080);
    await open(tester);
    await tap(tester, find.text('import'));
    final picture = find.bySemanticsLabel('Turn sound on');
    final before = tester.getRect(find.byType(VideoPlayer));
    expect(before.center.dx, closeTo(tester.getCenter(picture).dx, 0.01));

    // A wide video can be moved sideways without zooming.
    await tester.drag(picture, const Offset(60, 0));
    await tester.pump();
    expect(
      tester.getRect(find.byType(VideoPlayer)).left,
      closeTo(before.left + 40, 0.01),
    );
    await tap(tester, find.byTooltip('Undo the crop'));
    expect(tester.getRect(find.byType(VideoPlayer)), before);

    await tap(tester, save);
    expect(maker.made.single.crop, isNull);
  });

  testWidgets('the preview plays the whole second on a slow phone', (
    tester,
  ) async {
    player.seekDelay = const Duration(milliseconds: 400);
    await open(tester);
    await tap(tester, find.text('import'));
    player
      ..seeks.clear()
      ..playedTo.clear();
    for (var i = 0; i < 500; i++) {
      await tester.pump(const Duration(milliseconds: 10));
    }

    expect(player.playedTo, hasLength(greaterThanOrEqualTo(3)));
    for (final end in player.playedTo) {
      expect(end, inInclusiveRange(20500, 20600));
    }
  });

  testWidgets('a failed save says so and can be tried again', (tester) async {
    maker.error = PlatformException(code: 'DECODER_INIT_FAILED');
    await open(tester);
    await tap(tester, find.text('import'));
    await tap(tester, save);
    expect(find.textContaining('DECODER_INIT_FAILED'), findsOneWidget);

    maker.error = null;
    await tap(tester, save);
    expect(maker.made, hasLength(1));
    expect(find.text('Pick the second'), findsNothing);
  });

  testWidgets('a video from another day can only go on its own day', (
    tester,
  ) async {
    engine.takenAt = DateTime(2026, 12, 16, 23, 59);
    await open(tester);
    await tap(tester, find.text('import'));
    expect(find.text('This video is from another day'), findsOneWidget);
    expect(
      find.textContaining('can’t be used for Thursday 17 December'),
      findsOneWidget,
    );
    expect(find.text('Wednesday 16 December'), findsOneWidget);
    expect(find.textContaining('has no clip yet'), findsOneWidget);

    await tap(tester, find.text('Add it to that day'));
    expect(find.text('16 DEC 26'), findsOneWidget);
    await tap(tester, save);
    expect(maker.made.single.day, '2026-12-16');
  });

  testWidgets('from the camera, it asks before replacing the clip of its day', (
    tester,
  ) async {
    store.days['2026-12-17'] = const Clip(
      day: '2026-12-17',
      shape: ClipShape.portrait,
      fileName: 'old.mp4',
      source: ClipSource.camera,
      createdAt: '',
      updatedAt: '',
    );
    await open(tester);
    await tap(tester, find.text('film'));
    await tap(tester, find.byTooltip('Import from gallery'));
    expect(find.textContaining('already has a clip'), findsOneWidget);

    await tester.tapAt(const Offset(200, 40));
    await tester.pumpAndSettle();
    expect(find.text('live picture'), findsOneWidget);
    expect(maker.made, isEmpty);
  });

  testWidgets('a video without a date gives a warning but can be used', (
    tester,
  ) async {
    engine.takenAt = null;
    await open(tester);
    await tap(tester, find.text('import'));
    expect(find.text('When was this video taken?'), findsOneWidget);

    await tap(tester, find.text('Use it anyway'));
    await tap(tester, save);
    expect(maker.made.single.day, '2026-12-17');
  });

  testWidgets('a video dated in the future can only be swapped', (
    tester,
  ) async {
    gallery = ['future.mp4', null];
    engine.takenAt = DateTime(2027, 1, 1, 8);
    await open(tester);
    await tap(tester, find.text('import'));
    expect(find.text('Friday 1 January 2027'), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);

    await tap(tester, find.text('Choose another video'));
    expect(gallery, isEmpty);
    expect(maker.made, isEmpty);
  });

  testWidgets('filming today never asks for a date', (tester) async {
    engine.takenAt = null;
    await open(tester);
    await film(tester);
    expect(find.text('Pick the second'), findsOneWidget);
  });

  testWidgets('a video under a second is turned down', (tester) async {
    engine.durationMs = 900;
    await open(tester);
    await tap(tester, find.text('import'));

    expect(find.textContaining('shorter than one second'), findsOneWidget);
    expect(find.text('Pick the second'), findsNothing);
  });

  testWidgets('backing out of the gallery changes nothing', (tester) async {
    gallery = [null];
    await open(tester);
    await tap(tester, find.text('import'));

    expect(find.text('Pick the second'), findsNothing);
    expect(maker.made, isEmpty);
  });

  testWidgets('without stamps, the pick shows no date', (tester) async {
    await open(tester, stampFor: (_) => null);
    await film(tester);
    expect(find.text('Pick the second'), findsOneWidget);
    expect(find.text('20 DEC 26'), findsNothing);
  });

  testWidgets('landscape films sideways, then lets the phone turn back', (
    tester,
  ) async {
    final asked = <List<Object?>>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'SystemChrome.setPreferredOrientations') {
          asked.add(call.arguments as List<Object?>);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await open(tester, size: const Size(844, 390), shape: ClipShape.landscape);
    await film(tester);
    expect(asked.first, [
      'DeviceOrientation.landscapeLeft',
      'DeviceOrientation.landscapeRight',
    ]);
    expect(asked.last, isEmpty);
    expect(find.text('Pick the second'), findsOneWidget);
    await tap(tester, save);
    expect(asked.last, isEmpty);
  });

  for (final shape in ClipShape.values) {
    for (final (name, size) in [
      ('a small phone', const Size(320, 568)),
      ('a phone on its side', const Size(844, 390)),
      ('a small phone on its side', const Size(568, 320)),
      ('an unfolded phone', const Size(850, 880)),
    ]) {
      testWidgets('${shape.name} fits $name with large text', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 1.6;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        camera.error = CameraException('CameraAccessDenied', 'no');
        await open(tester, size: size, shape: shape);
        await tap(tester, find.text('film'));
        expect(tester.takeException(), isNull);
        camera.error = null;
        await tester.ensureVisible(find.text('Try again'));
        await tap(tester, find.text('Try again'));
        await startFilming(tester);
        await tester.pump(const Duration(seconds: 2));
        expect(tester.takeException(), isNull);
        await tap(tester, stop());
        expect(find.text('Pick the second'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
