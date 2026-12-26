import 'dart:io';

import 'package:drift_flutter/drift_flutter.dart';
import 'package:path_provider/path_provider.dart';

import '../clips/clip_database.dart';
import '../clips/clip_store.dart';
import '../clips/date_stamp.dart';
import '../clips/gallery.dart';
import '../video/video_engine.dart';
import 'spike_runner.dart';

/// The REEL-4 on-phone check of the clip store. It uses its own database and
/// folder, so test clips never end up on the real calendar. They do share the
/// gallery album. Temporary, like the rest of lib/spike.
class StorageCheck {
  final _db = ClipDatabase(driftDatabase(name: 'storage_check'));
  final _gallery = const Gallery();
  final _engine = const VideoEngine();

  static const _shape = ClipShape.portrait;

  Future<void> close() => _db.close();

  Future<ClipStore> _open() async {
    final documents = await getApplicationDocumentsDirectory();
    return ClipStore(
      db: _db,
      folder: Directory('${documents.path}/storage_check'),
      gallery: _gallery,
      engine: _engine,
    );
  }

  /// Saves, replaces and deletes made-up clips, checking the files, the row
  /// and the gallery copy after each step. Leaves one clip on today. Returns
  /// that clip's path.
  Future<String?> run(void Function(String) log) async {
    final store = await _open();
    final checks = Checks(log);
    final today = DateTime.now();
    final yesterday = DateTime(today.year, today.month, today.day - 1);
    log('# REEL-4 clip storage report');

    final before = await store.forDay(today, _shape);
    log('Kept from an earlier run: ${before?.fileName ?? 'nothing'}');
    if (before != null) await _checkSaved(store, before, checks);

    log('\n## Save a clip for today');
    final first = await _saveCard(store, 0, today, checks);
    await _checkSaved(store, first, checks);
    if (before != null) await _checkGone(store, before, checks);

    log('\n## Replace it');
    final second = await _saveCard(store, 1, today, checks);
    await _checkSaved(store, second, checks);
    await _checkGone(store, first, checks);

    log('\n## Save a clip for yesterday, then delete it');
    final other = await _saveCard(store, 2, yesterday, checks);
    await _checkSaved(store, other, checks);
    checks.that(
      'two days listed in order',
      [
            for (final c in await store.inRange(yesterday, today, _shape))
              c.fileName,
          ].join() ==
          other.fileName + second.fileName,
    );
    (await store.delete(yesterday, _shape)).forEach(checks.warn);
    checks.that(
      'yesterday is empty',
      await store.forDay(yesterday, _shape) == null,
    );
    await _checkGone(store, other, checks);
    await _checkSaved(store, second, checks);

    checks.finish();
    log('The album should now show one new test clip, "CLIP 1".');
    return store.videoFile(second).path;
  }

  /// Saves one second of the video at [path] as today's clip.
  Future<String?> saveMine(String path, void Function(String) log) async {
    final store = await _open();
    final checks = Checks(log);
    final today = DateTime.now();
    final old = await store.forDay(today, _shape);
    log('# REEL-4 report: my video saved to today');
    final clip = await _saveVideo(
      store,
      path,
      today,
      ClipSource.gallery,
      checks,
    );
    await _checkSaved(store, clip, checks);
    if (old != null) await _checkGone(store, old, checks);
    checks.finish();
    return store.videoFile(clip).path;
  }

  Future<String?> deleteToday(void Function(String) log) async {
    final store = await _open();
    final checks = Checks(log);
    final today = DateTime.now();
    log("# REEL-4 report: today's test clip deleted");
    final old = await store.forDay(today, _shape);
    if (old == null) {
      log('Nothing is saved for today.');
      return null;
    }
    (await store.delete(today, _shape)).forEach(checks.warn);
    checks.that('today is empty', await store.forDay(today, _shape) == null);
    await _checkGone(store, old, checks);
    checks.finish();
    return null;
  }

  Future<Clip> _saveCard(
    ClipStore store,
    int index,
    DateTime day,
    Checks checks,
  ) async {
    final temp = await getTemporaryDirectory();
    final image = '${temp.path}/storage-card.png';
    final source = '${temp.path}/storage-source.mp4';
    await File(image).writeAsBytes(await renderTestCard(1080, 1920, index));
    await _engine.imageToVideo(
      image: image,
      durationMs: 2000,
      fps: 30,
      output: source,
    );
    return _saveVideo(store, source, day, ClipSource.camera, checks);
  }

  Future<Clip> _saveVideo(
    ClipStore store,
    String path,
    DateTime day,
    ClipSource source,
    Checks checks,
  ) async {
    final temp = await getTemporaryDirectory();
    final stamp = '${temp.path}/storage-stamp.png';
    final segment = '${temp.path}/storage-segment.mp4';
    await File(stamp).writeAsBytes(await renderDateStamp(stampText(day)));
    final probe = await _engine.probe(path);
    await _engine.normalise(
      source: path,
      startMs: middleSecondMs(probe.durationMs),
      stampPng: stamp,
      width: _shape.width,
      height: _shape.height,
      output: segment,
    );
    final clock = Stopwatch()..start();
    final result = await store.save(
      segment: File(segment),
      day: day,
      shape: _shape,
      source: source,
      filmedAt: DateTime.now(),
    );
    checks.log(
      'Saved ${result.clip.fileName} in ${clock.elapsedMilliseconds} ms, '
      '${(await store.videoFile(result.clip).length() / 1024).round()} KiB',
    );
    result.warnings.forEach(checks.warn);
    return result.clip;
  }

  Future<void> _checkSaved(ClipStore store, Clip clip, Checks checks) async {
    final uri = clip.galleryUri;
    checks
      ..that(
        'row points to it',
        (await store.forDay(DateTime.parse(clip.day), _shape))?.fileName ==
            clip.fileName,
      )
      ..that('video file is there', store.videoFile(clip).existsSync())
      ..that(
        'thumbnail is there',
        store.thumbnailFile(clip)?.existsSync() ?? false,
      )
      ..that(
        'gallery copy is there',
        uri != null && await _gallery.exists(uri),
      );
  }

  Future<void> _checkGone(ClipStore store, Clip clip, Checks checks) async {
    final uri = clip.galleryUri;
    checks
      ..that('old video file is gone', !store.videoFile(clip).existsSync())
      ..that(
        'old thumbnail is gone',
        !(store.thumbnailFile(clip)?.existsSync() ?? false),
      )
      ..that(
        'old gallery copy is gone',
        uri == null || !await _gallery.exists(uri),
      );
  }
}

/// Counts and logs what a phone check looked at.
class Checks {
  Checks(this.log);

  final void Function(String) log;
  int _failed = 0;

  void that(String what, bool ok) {
    log(ok ? '  ok: $what' : 'CHECK FAILED: $what');
    if (!ok) _failed++;
  }

  void warn(String warning) => that(warning, false);

  void finish() =>
      log('\nRESULT: ${_failed == 0 ? 'PASS' : 'FAIL, $_failed check(s)'}');
}
