import 'dart:async';
import 'dart:io';

import '../clips/clip_database.dart';
import '../clips/clip_store.dart';
import '../clips/gallery.dart';
import '../video/video_engine.dart';
import 'reel_joiner.dart';

/// Makes one video of many days' clips and saves it to the phone's gallery,
/// one video at a time.
///
/// The app keeps its own copy in [folder] only while it's shown, to play and
/// share it.
class ReelMaker {
  ReelMaker({
    required this._store,
    required this._engine,
    required this._gallery,
    required this.folder,
    required this._keepScreenOn,
    this._now = DateTime.now,
  });

  final ClipStore _store;
  final VideoEngine _engine;
  final Gallery _gallery;

  /// Holds nothing but the last video, and is emptied before the next.
  final Directory folder;
  final Future<void> Function(bool on) _keepScreenOn;
  final DateTime Function() _now;

  _Run? _run;

  /// Joins [clips], which are in day order, and saves the result. Clips whose
  /// file is gone are left out. Throws [ReelCancelled] after [cancel], and
  /// then leaves nothing behind.
  Future<Reel> make(
    List<Clip> clips, {
    void Function(double progress)? onProgress,
    void Function()? onSaving,
  }) async {
    await cancel();
    final run = _run = _Run();
    try {
      await _screen(true);
      return await _make(run, clips, onProgress, onSaving);
    } catch (_) {
      await discard();
      rethrow;
    } finally {
      await _screen(false);
      _run = null;
      run.ended.complete();
    }
  }

  Future<Reel> _make(
    _Run run,
    List<Clip> clips,
    void Function(double progress)? onProgress,
    void Function()? onSaving,
  ) async {
    final segments = <String>[];
    for (final clip in clips) {
      final file = _store.videoFile(clip);
      if (await file.exists()) segments.add(file.path);
    }
    if (segments.isEmpty) throw const NoClipsLeft();

    await discard();
    await folder.create(recursive: true);
    // The time keeps names apart: Android renames a second file of one name.
    final time = _now().toIso8601String().substring(0, 19);
    final name =
        'Reelsmith ${time.replaceAll(':', '').replaceAll('T', ' ')}.mp4';
    final file = File('${folder.path}/$name');
    await ReelJoiner(_engine).join(
      segments: segments,
      output: file.path,
      isCancelled: () => run.cancelled,
      onProgress: onProgress,
    );

    onSaving?.call();
    String? uri;
    try {
      uri = await _gallery.saveVideo(
        path: file.path,
        name: name,
        album: Gallery.videosAlbum,
      );
    } on Exception {
      // The video itself is fine and can still be shared.
    }
    if (run.cancelled) {
      if (uri != null) await _gallery.delete(uri: uri, name: name);
      throw const ReelCancelled();
    }
    return Reel(
      file: file,
      seconds: segments.length,
      missing: clips.length - segments.length,
      inGallery: uri != null,
    );
  }

  /// Stops the video being made, if any, and waits until it's cleaned up.
  Future<void> cancel() async {
    final run = _run;
    if (run == null) return;
    run.cancelled = true;
    try {
      await _engine.cancel();
    } on Exception {
      // It then stops at the next step instead.
    }
    await run.ended.future;
  }

  /// Deletes the app's own copy of the last video. The gallery keeps its own.
  Future<void> discard() async {
    try {
      if (await folder.exists()) await folder.delete(recursive: true);
    } on FileSystemException {
      // Tried again before the next video.
    }
  }

  Future<void> _screen(bool on) async {
    try {
      await _keepScreenOn(on);
    } on Exception {
      // Not worth stopping for.
    }
  }
}

class _Run {
  bool cancelled = false;
  final ended = Completer<void>();
}

/// A finished video.
class Reel {
  const Reel({
    required this.file,
    required this.seconds,
    required this.missing,
    required this.inGallery,
  });

  final File file;

  /// How many one-second clips it has.
  final int seconds;

  /// How many clips were left out because their file is gone.
  final int missing;
  final bool inGallery;
}

/// None of the chosen clips has a file any more.
class NoClipsLeft implements Exception {
  const NoClipsLeft();
}
