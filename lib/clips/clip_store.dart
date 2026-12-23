import 'dart:io';

import 'package:drift/drift.dart';

import '../video/video_engine.dart';
import 'clip_database.dart';
import 'gallery.dart';

/// Keeps one finished one-second clip per day and shape: the video and its
/// thumbnail in [folder], a row in the database, and a copy in the phone's
/// gallery.
///
/// The app's own files are what counts. A failed gallery copy or thumbnail
/// never loses a clip; it's reported in [SaveResult.warnings].
class ClipStore {
  ClipStore({
    required this._db,
    required this.folder,
    required this._gallery,
    required this._engine,
    this._now = DateTime.now,
  });

  final ClipDatabase _db;
  final Directory folder;
  final Gallery _gallery;
  final VideoEngine _engine;
  final DateTime Function() _now;

  Future<void> _last = Future.value();

  File videoFile(Clip clip) => File('${folder.path}/${clip.fileName}');

  File? thumbnailFile(Clip clip) => clip.thumbnailName == null
      ? null
      : File('${folder.path}/${clip.thumbnailName}');

  /// Saves a copy of the finished [segment] as the clip for [day], replacing
  /// the day's clip of the same [shape], its files and its gallery copy. The
  /// old clip is only removed once the new one is safely stored.
  Future<SaveResult> save({
    required File segment,
    required DateTime day,
    required ClipShape shape,
    required ClipSource source,
    DateTime? filmedAt,
  }) => _inTurn(() async {
    final now = _now().toUtc();
    final base = '${dayKey(day)}-${shape.name}-${now.microsecondsSinceEpoch}';
    final name = '$base.mp4';
    final warnings = <String>[];

    await folder.create(recursive: true);
    final video = File('${folder.path}/$name');
    File? thumbnail = File('${folder.path}/$base.jpg');
    String? galleryUri;
    final Clip? old;
    final Clip clip;
    try {
      await segment.copy(video.path);
      try {
        await _engine.thumbnail(source: video.path, output: thumbnail.path);
      } on Exception catch (e) {
        warnings.add('No thumbnail: $e');
        await _deleteFile(thumbnail);
        thumbnail = null;
      }
      try {
        galleryUri = await _gallery.saveVideo(path: video.path, name: name);
      } on Exception catch (e) {
        warnings.add('No gallery copy: $e');
      }

      old = await forDay(day, shape);
      clip = Clip(
        day: dayKey(day),
        shape: shape,
        fileName: name,
        thumbnailName: thumbnail == null ? null : '$base.jpg',
        source: source,
        filmedAt: filmedAt?.toLocal().toIso8601String(),
        galleryUri: galleryUri,
        createdAt: old?.createdAt ?? now.toIso8601String(),
        updatedAt: now.toIso8601String(),
      );
      await _db.into(_db.clips).insertOnConflictUpdate(clip);
    } catch (_) {
      // Not saved: leave nothing behind, and the old clip as it was.
      await _deleteFile(video);
      if (thumbnail != null) await _deleteFile(thumbnail);
      if (galleryUri != null) await _deleteCopy(galleryUri, name);
      rethrow;
    }

    if (old != null) warnings.addAll(await _deleteFilesOf(old));
    return SaveResult(clip, warnings);
  });

  /// Deletes [day]'s clip of [shape] with its files and gallery copy.
  /// Returns what couldn't be cleaned up; does nothing without a clip.
  Future<List<String>> delete(DateTime day, ClipShape shape) =>
      _inTurn(() async {
        final clip = await forDay(day, shape);
        if (clip == null) return const [];
        await _db.delete(_db.clips).delete(clip);
        return _deleteFilesOf(clip);
      });

  Future<Clip?> forDay(DateTime day, ClipShape shape) =>
      (_db.select(_db.clips)..where(
            (c) => c.day.equals(dayKey(day)) & c.shape.equalsValue(shape),
          ))
          .getSingleOrNull();

  /// Clips of [shape] from [from] to [to], both included, in day order.
  Future<List<Clip>> inRange(DateTime from, DateTime to, ClipShape shape) =>
      (_db.select(_db.clips)
            ..where(
              (c) =>
                  c.day.isBetweenValues(dayKey(from), dayKey(to)) &
                  c.shape.equalsValue(shape),
            )
            ..orderBy([(c) => OrderingTerm(expression: c.day)]))
          .get();

  /// The clips to show, sent again after each change.
  Stream<ClipLibrary> watchAll() =>
      (_db.select(_db.clips)
            ..orderBy([(c) => OrderingTerm(expression: c.createdAt)]))
          .watch()
          .map(ClipLibrary.new);

  /// See [ClipLibrary.lockedShape].
  Future<ClipShape?> lockedShape() async =>
      (await watchAll().first).lockedShape;

  Future<List<String>> _deleteFilesOf(Clip clip) async {
    final uri = clip.galleryUri;
    return [
      ?await _deleteFile(videoFile(clip)),
      if (thumbnailFile(clip) case final file?) ?await _deleteFile(file),
      if (uri != null) ?await _deleteCopy(uri, clip.fileName),
    ];
  }

  /// Null when [file] is gone, otherwise why it isn't.
  Future<String?> _deleteFile(File file) async {
    try {
      if (await file.exists()) await file.delete();
      return null;
    } on FileSystemException catch (e) {
      return 'Could not delete an old file: $e';
    }
  }

  /// Null when the gallery copy is gone, whoever removed it.
  Future<String?> _deleteCopy(String uri, String name) async {
    try {
      await _gallery.delete(uri: uri, name: name);
      return null;
    } on Exception catch (e) {
      return 'Could not remove the old gallery copy: $e';
    }
  }

  /// Runs saves and deletes one at a time, so two for the same day can't
  /// leave files behind.
  Future<T> _inTurn<T>(Future<T> Function() action) {
    final result = _last.then((_) => action());
    _last = result.then<void>((_) {}, onError: (_) {});
    return result;
  }
}

class SaveResult {
  const SaveResult(this.clip, this.warnings);

  final Clip clip;

  /// What went wrong without stopping the save.
  final List<String> warnings;
}

/// The user's clips.
class ClipLibrary {
  /// [clips] is every saved clip, the first one made at the front.
  ClipLibrary(List<Clip> clips) : this._(clips, clips.firstOrNull?.shape);

  ClipLibrary._(List<Clip> clips, this.lockedShape)
    : byDay = {
        for (final c in clips)
          if (c.shape == lockedShape) c.day: c,
      };

  /// The shape of the first clip, which every later one follows so they all
  /// fit one video. Null while there are no clips.
  final ClipShape? lockedShape;

  /// The clips of [lockedShape] by [Clip.day].
  final Map<String, Clip> byDay;
}
