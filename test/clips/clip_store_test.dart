import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reelsmith/clips/clip_database.dart';
import 'package:reelsmith/clips/clip_store.dart';
import 'package:reelsmith/clips/gallery.dart';
import 'package:reelsmith/video/video_engine.dart';

/// An album in memory: URI to file name.
class FakeGallery implements Gallery {
  final album = <String, String>{};
  bool broken = false;
  int _next = 0;

  @override
  Future<String> saveVideo({
    required String path,
    required String name,
    String album = Gallery.clipsAlbum,
  }) async {
    if (broken) throw PlatformException(code: 'GALLERY');
    final uri = 'content://media/${_next++}';
    this.album[uri] = name;
    return uri;
  }

  @override
  Future<bool> delete({required String uri, required String name}) async {
    if (broken) throw PlatformException(code: 'GALLERY');
    return album.remove(uri) != null;
  }

  @override
  Future<bool> exists(String uri) async => album.containsKey(uri);
}

class FakeEngine extends VideoEngine {
  bool broken = false;

  @override
  Future<void> thumbnail({
    required String source,
    required String output,
    int timeMs = 0,
    bool exact = false,
    int maxSize = 480,
  }) async {
    if (broken) throw PlatformException(code: 'BAD_CALL');
    await File(output).writeAsString('thumbnail');
  }
}

void main() {
  late Directory temp;
  late ClipDatabase db;
  late FakeGallery gallery;
  late FakeEngine engine;
  late ClipStore store;
  late DateTime now;

  const portrait = ClipShape.portrait;
  final day = DateTime(2026, 12, 21);

  setUp(() {
    temp = Directory.systemTemp.createTempSync('clip_store_test');
    db = ClipDatabase(NativeDatabase.memory());
    gallery = FakeGallery();
    engine = FakeEngine();
    now = DateTime.utc(2026, 12, 21, 18);
    store = ClipStore(
      db: db,
      folder: Directory('${temp.path}/clips'),
      gallery: gallery,
      engine: engine,
      now: () => now = now.add(const Duration(seconds: 1)),
    );
  });

  tearDown(() async {
    await db.close();
    temp.deleteSync(recursive: true);
  });

  Future<SaveResult> save(
    String content, {
    DateTime? on,
    ClipShape shape = portrait,
    DateTime? filmedAt,
  }) async {
    final segment = File('${temp.path}/segment.mp4');
    await segment.writeAsString(content);
    return store.save(
      segment: segment,
      day: on ?? day,
      shape: shape,
      source: ClipSource.camera,
      filmedAt: filmedAt ?? DateTime(2026, 12, 21, 16, 42),
    );
  }

  List<String> storedFiles() => store.folder.existsSync()
      ? [for (final f in store.folder.listSync()) f.uri.pathSegments.last]
      : [];

  test('a saved clip has its video, thumbnail and gallery copy', () async {
    final result = await save('first');

    final clip = (await store.forDay(day, portrait))!;
    expect(clip, result.clip);
    expect(result.warnings, isEmpty);
    expect(store.videoFile(clip).readAsStringSync(), 'first');
    expect(store.thumbnailFile(clip)!.existsSync(), isTrue);
    expect(gallery.album, {clip.galleryUri: clip.fileName});
    expect(clip.source, ClipSource.camera);
    expect(DateTime.parse(clip.filmedAt!), DateTime(2026, 12, 21, 16, 42));
  });

  test('a second clip for a day replaces the first everywhere', () async {
    final first = (await save('first')).clip;
    final second = (await save('second')).clip;

    expect(await store.inRange(day, day, portrait), [second]);
    expect(store.videoFile(second).readAsStringSync(), 'second');
    expect(
      storedFiles(),
      unorderedEquals([second.fileName, second.thumbnailName]),
    );
    expect(gallery.album.values, [second.fileName]);
    expect(second.createdAt, first.createdAt);
    expect(second.updatedAt, isNot(first.updatedAt));
  });

  test('the time of day does not matter, only the day', () async {
    await save('morning', on: DateTime(2026, 12, 21, 0, 1));
    await save('night', on: DateTime(2026, 12, 21, 23, 59));

    final clips = await store.inRange(day, day, portrait);
    expect(clips, hasLength(1));
    expect(store.videoFile(clips.single).readAsStringSync(), 'night');
  });

  test('a day can hold one clip per shape', () async {
    await save('portrait');
    await save('landscape', shape: ClipShape.landscape);

    for (final shape in ClipShape.values) {
      final clip = (await store.forDay(day, shape))!;
      expect(store.videoFile(clip).readAsStringSync(), shape.name);
    }
  });

  test('a range includes both ends, in day order, for one shape', () async {
    for (final d in [
      DateTime(2027, 1, 1),
      DateTime(2026, 12, 30),
      DateTime(2026, 12, 31),
      DateTime(2027, 1, 2),
      DateTime(2026, 12, 29),
    ]) {
      await save('$d', on: d);
    }
    await save(
      'landscape',
      on: DateTime(2026, 12, 31),
      shape: ClipShape.landscape,
    );

    final clips = await store.inRange(
      DateTime(2026, 12, 30),
      DateTime(2027, 1, 1),
      portrait,
    );
    expect(clips.map((c) => c.day), ['2026-12-30', '2026-12-31', '2027-01-01']);
  });

  test('deleting a day removes its files and gallery copy only', () async {
    final kept = (await save('kept', on: DateTime(2026, 12, 20))).clip;
    await save('deleted');

    expect(await store.delete(day, portrait), isEmpty);

    expect(await store.forDay(day, portrait), isNull);
    expect(storedFiles(), unorderedEquals([kept.fileName, kept.thumbnailName]));
    expect(gallery.album.values, [kept.fileName]);
  });

  test('watching sends the clips again after each change', () async {
    final days = store.watchAll(portrait).map((clips) => clips.keys.toList());
    final seen = expectLater(
      days,
      emitsInOrder([
        isEmpty,
        ['2026-12-21'],
        isEmpty,
      ]),
    );
    await pumpEventQueue();
    await save('first');
    await pumpEventQueue();
    await store.delete(day, portrait);
    await seen;
  });

  test('deleting an empty day does nothing', () async {
    expect(await store.delete(day, portrait), isEmpty);
  });

  test('a clip is saved even when the gallery copy fails', () async {
    gallery.broken = true;
    final result = await save('first');

    expect(result.warnings, hasLength(1));
    expect(result.clip.galleryUri, isNull);
    expect(store.videoFile(result.clip).readAsStringSync(), 'first');
  });

  test('a clip is saved even when the thumbnail fails', () async {
    engine.broken = true;
    final result = await save('first');

    expect(result.warnings, hasLength(1));
    expect(store.thumbnailFile(result.clip), isNull);
    expect(storedFiles(), [result.clip.fileName]);
  });

  test('a clip already gone from the gallery can still be replaced', () async {
    await save('first');
    gallery.album.clear();

    expect((await save('second')).warnings, isEmpty);
  });

  test('a failed save keeps the old clip and leaves nothing behind', () async {
    final first = (await save('first')).clip;
    await db.customStatement(
      'CREATE TRIGGER full BEFORE INSERT ON clips '
      "BEGIN SELECT RAISE(ABORT, 'disk full'); END",
    );

    await expectLater(save('second'), throwsA(isA<Exception>()));

    expect(await store.forDay(day, portrait), first);
    expect(
      storedFiles(),
      unorderedEquals([first.fileName, first.thumbnailName]),
    );
    expect(gallery.album.values, [first.fileName]);
  });

  test('two saves at once leave one clip and no stray files', () async {
    await Future.wait([save('first'), save('second')]);

    final clip = (await store.forDay(day, portrait))!;
    expect(storedFiles(), unorderedEquals([clip.fileName, clip.thumbnailName]));
    expect(gallery.album.values, [clip.fileName]);
  });
}
