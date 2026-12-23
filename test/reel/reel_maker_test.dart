import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reelsmith/clips/clip_database.dart';
import 'package:reelsmith/clips/clip_store.dart';
import 'package:reelsmith/clips/gallery.dart';
import 'package:reelsmith/reel/reel_joiner.dart';
import 'package:reelsmith/reel/reel_maker.dart';
import 'package:reelsmith/video/video_engine.dart';

import '../support/clips.dart';

/// Joins text files, so a test can read what went into the video.
class FakeEngine extends VideoEngine {
  /// Whether each join was a copy.
  final joins = <bool>[];
  bool copyFails = false;
  bool sameWayUp = true;
  bool allFail = false;

  /// What a copied join says it lasts, when that isn't right.
  int? copyLasts;

  /// When set, a join only ends by [cancel].
  bool hangs = false;
  Completer<void>? _stop;

  /// Completes when a join is under way.
  final started = Completer<void>();

  @override
  Future<bool> sameLayout(List<String> paths) async => sameWayUp;

  @override
  Future<ExportInfo> concat({
    required List<String> segments,
    required String output,
    bool transmux = true,
  }) async {
    joins.add(transmux);
    final text = [for (final s in segments) File(s).readAsStringSync()].join();
    File(output).writeAsStringSync(text);
    if (!started.isCompleted) started.complete();
    if (hangs) {
      await (_stop = Completer<void>()).future;
      throw PlatformException(code: VideoEngine.cancelled);
    }
    if (allFail || transmux && copyFails) {
      throw PlatformException(code: 'MUXING_FAILED');
    }
    return ExportInfo(
      elapsedMs: 1,
      durationMs: transmux && copyLasts != null
          ? copyLasts!
          : segments.length * 990,
      width: 1080,
      height: 1920,
      frames: segments.length * 30,
      bytes: 1,
    );
  }

  @override
  Future<double?> progress() async => 0.5;

  @override
  Future<void> cancel() async => _stop?.complete();
}

class FakeGallery implements Gallery {
  /// Name to (album, content).
  final saved = <String, (String, String)>{};
  bool broken = false;
  Completer<void>? hold;
  final saving = Completer<void>();

  @override
  Future<String> saveVideo({
    required String path,
    required String name,
    String album = Gallery.clipsAlbum,
  }) async {
    if (broken) throw PlatformException(code: 'GALLERY');
    saved[name] = (album, File(path).readAsStringSync());
    if (!saving.isCompleted) saving.complete();
    await hold?.future;
    return 'content://$name';
  }

  @override
  Future<bool> delete({required String uri, required String name}) async =>
      saved.remove(name) != null;

  @override
  Future<bool> exists(String uri) async => true;
}

void main() {
  late Directory temp;
  late ClipDatabase db;
  late FakeEngine engine;
  late FakeGallery gallery;
  late ReelMaker maker;
  late List<bool> screen;

  final clips = clipsOn([
    for (var day = 1; day <= 3; day++) DateTime(2026, 12, day),
  ]).values.toList();

  setUp(() {
    temp = Directory.systemTemp.createTempSync('reel_maker_test');
    db = ClipDatabase(NativeDatabase.memory());
    engine = FakeEngine();
    gallery = FakeGallery();
    screen = [];
    final store = ClipStore(
      db: db,
      folder: Directory('${temp.path}/clips')..createSync(),
      gallery: gallery,
      engine: engine,
    );
    for (final clip in clips) {
      store.videoFile(clip).writeAsStringSync('[${clip.day}]');
    }
    maker = ReelMaker(
      store: store,
      engine: engine,
      gallery: gallery,
      folder: Directory('${temp.path}/reel'),
      keepScreenOn: (on) async => screen.add(on),
      now: () => DateTime(2026, 12, 20, 16, 42, 5),
    );
  });

  tearDown(() async {
    await db.close();
    temp.deleteSync(recursive: true);
  });

  void deleteClip(int index) =>
      File('${temp.path}/clips/${clips[index].fileName}').deleteSync();

  void expectNothingLeft() {
    expect(gallery.saved, isEmpty);
    expect(maker.folder.existsSync(), isFalse);
    expect(screen.last, isFalse);
  }

  test('copies the clips in order into the videos album', () async {
    final reel = await maker.make(clips);

    const content = '[2026-12-01][2026-12-02][2026-12-03]';
    expect(reel.file.readAsStringSync(), content);
    expect(reel.seconds, 3);
    expect(reel.missing, 0);
    expect(reel.inGallery, isTrue);
    expect(gallery.saved, {
      'Reelsmith 2026-12-20 164205.mp4': ('Reelsmith videos', content),
    });
    expect(engine.joins, [true]);
    expect(screen, [true, false]);
  });

  test('leaves out a day whose file is gone, and says so', () async {
    deleteClip(1);
    final reel = await maker.make(clips);

    expect(reel.file.readAsStringSync(), '[2026-12-01][2026-12-03]');
    expect(reel.seconds, 2);
    expect(reel.missing, 1);
  });

  test('makes nothing when every file is gone', () async {
    for (var i = 0; i < clips.length; i++) {
      deleteClip(i);
    }
    await expectLater(maker.make(clips), throwsA(isA<NoClipsLeft>()));
    expect(engine.joins, isEmpty);
    expectNothingLeft();
  });

  test('encodes again when copying fails', () async {
    engine.copyFails = true;
    final reel = await maker.make(clips);

    expect(engine.joins, [true, false]);
    expect(reel.inGallery, isTrue);
  });

  test('never copies clips that are stored different ways up', () async {
    engine.sameWayUp = false;
    final reel = await maker.make(clips);

    expect(engine.joins, [false]);
    expect(reel.seconds, 3);
    expect(reel.inGallery, isTrue);
  });

  test('encodes again when the copy has the wrong length', () async {
    engine.copyLasts = 1000;
    await maker.make(clips);
    expect(engine.joins, [true, false]);
  });

  test('a failure leaves nothing behind', () async {
    engine.allFail = true;
    await expectLater(maker.make(clips), throwsA(isA<PlatformException>()));
    expectNothingLeft();
  });

  test('cancelling a join leaves nothing and allows another', () async {
    engine.hangs = true;
    final cancelled = expectLater(
      maker.make(clips),
      throwsA(isA<ReelCancelled>()),
    );
    await engine.started.future;
    await maker.cancel();
    await cancelled;
    expect(engine.joins, [true]);
    expectNothingLeft();

    engine.hangs = false;
    expect((await maker.make(clips)).seconds, 3);
  });

  test('cancelling while saving takes it out of the gallery again', () async {
    gallery.hold = Completer<void>();
    final cancelled = expectLater(
      maker.make(clips),
      throwsA(isA<ReelCancelled>()),
    );
    await gallery.saving.future;
    final cancel = maker.cancel();
    gallery.hold!.complete();
    await cancel;
    await cancelled;
    expectNothingLeft();
  });

  test('keeps the video when the gallery refuses it', () async {
    gallery.broken = true;
    final reel = await maker.make(clips);
    expect(reel.inGallery, isFalse);
    expect(reel.file.existsSync(), isTrue);
  });

  test('says how far it is', () async {
    engine.hangs = true;
    final progress = Completer<double>();
    final join = expectLater(
      maker.make(
        clips,
        onProgress: (p) {
          if (!progress.isCompleted) progress.complete(p);
        },
      ),
      throwsA(isA<ReelCancelled>()),
    );
    expect(await progress.future, 0.5);
    await maker.cancel();
    await join;
  });
}
