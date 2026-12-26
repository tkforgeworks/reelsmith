import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../app/dates.dart';
import '../clips/clip_database.dart' show ClipShape, ClipSource;
import '../clips/clip_maker.dart';
import '../clips/clip_store.dart';
import '../video/video_engine.dart';
import 'camera_screen.dart';
import 'film_camera.dart';
import 'import_rule.dart';
import 'import_sheet.dart';
import 'pick_second_screen.dart';

/// Gets a day its clip: from the camera or the gallery, through picking the
/// second, to a saved clip.
class Capture {
  const Capture({
    required this._store,
    required this._maker,
    required this._engine,
    required this._temp,
    required this._stampFor,
    this._camera = PhoneCamera.new,
    this._pickVideo = _pickFromGallery,
    this._now = DateTime.now,
  });

  final ClipStore _store;
  final ClipMaker _maker;
  final VideoEngine _engine;

  /// The app's cache, where the camera and the gallery picker leave videos.
  final Directory _temp;

  /// The date stamp for a day, or null for none.
  final String? Function(DateTime day) _stampFor;
  final FilmCamera Function() _camera;

  /// Returns the path of a copy of the chosen video, or null.
  final Future<String?> Function() _pickVideo;
  final DateTime Function() _now;

  static Future<String?> _pickFromGallery() async =>
      (await ImagePicker().pickVideo(source: ImageSource.gallery))?.path;

  /// Films the clip for [day], which is today.
  Future<void> film(
    BuildContext context, {
    required DateTime day,
    required ClipShape shape,
  }) {
    final navigator = Navigator.of(context);
    return navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => CameraScreen(
          camera: _camera(),
          day: day,
          shape: shape,
          onFilmed: (video) => _filmed(navigator, video, day, shape),
          onImport: () => _import(navigator, day, shape),
        ),
      ),
    );
  }

  /// Fills [day] with a video from the gallery that was taken that day.
  Future<void> import(
    BuildContext context, {
    required DateTime day,
    required ClipShape shape,
  }) => _import(Navigator.of(context), day, shape);

  Future<bool> _filmed(
    NavigatorState navigator,
    String video,
    DateTime day,
    ClipShape shape,
  ) async {
    final filmedAt = _now();
    try {
      final probe = await _engine.probe(video);
      return await _pickSecond(
        navigator,
        video: video,
        probe: probe,
        day: day,
        shape: shape,
        source: ClipSource.camera,
        filmedAt: filmedAt,
      );
    } on Exception catch (e) {
      _say(navigator, 'That recording couldn’t be read: $e');
      return false;
    } finally {
      await _discard(video);
    }
  }

  /// Returns whether a clip was saved.
  Future<bool> _import(
    NavigatorState navigator,
    DateTime day,
    ClipShape shape,
  ) async {
    String? video;
    try {
      final picked = await _whileWaiting(navigator, () async {
        video = await _pickVideo();
        return video == null ? null : await _engine.probe(video!);
      });
      if (picked == null || !navigator.mounted) return false;
      if (picked.durationMs < 1000) {
        _say(navigator, 'That video is shorter than one second.');
        return false;
      }
      final takenAt = picked.takenAt;
      final verdict = judgeImport(
        day: day,
        takenAt: takenAt,
        today: dateOnly(_now()),
      );
      var target = day;
      if (verdict != ImportVerdict.matches) {
        if (verdict == ImportVerdict.otherDay) target = dateOnly(takenAt!);
        final replaces = await _store.forDay(target, shape) != null;
        if (!navigator.mounted) return false;
        final answer = await showImportSheet(
          navigator.context,
          verdict: verdict,
          day: day,
          takenAt: takenAt,
          today: dateOnly(_now()),
          replaces: replaces,
        );
        if (!navigator.mounted || answer == null) return false;
        if (answer == ImportAnswer.chooseAnother) {
          return await _import(navigator, day, shape);
        }
      }
      return await _pickSecond(
        navigator,
        video: video!,
        probe: picked,
        day: target,
        shape: shape,
        source: ClipSource.gallery,
      );
    } on Exception catch (e) {
      _say(navigator, 'That video couldn’t be opened: $e');
      return false;
    } finally {
      if (video case final video?) await _discard(video);
    }
  }

  Future<bool> _pickSecond(
    NavigatorState navigator, {
    required String video,
    required VideoProbe probe,
    required DateTime day,
    required ClipShape shape,
    required ClipSource source,
    DateTime? filmedAt,
  }) async {
    if (!navigator.mounted) return false;
    final frames = _FrameFolder(_engine, video, _temp);
    final saved = await navigator.push(
      MaterialPageRoute<bool>(
        builder: (_) => PickSecondScreen(
          video: File(video),
          durationMs: probe.durationMs,
          stamp: _stampFor(day),
          shape: shape,
          readFrame: frames.read,
          onSave: (startMs, crop) async {
            try {
              final result = await _maker.make(
                video: video,
                day: day,
                shape: shape,
                source: source,
                startMs: startMs,
                crop: crop,
                filmedAt: filmedAt,
              );
              if (result.clip.galleryUri == null) {
                _say(
                  navigator,
                  'Saved, but it couldn’t be copied to your gallery.',
                );
              }
              return null;
            } on Exception catch (e) {
              return 'Couldn’t save the clip: $e';
            }
          },
        ),
      ),
    );
    unawaited(frames.delete());
    return saved ?? false;
  }

  /// Covers the screen while the gallery copies a long video for the app,
  /// which can take several seconds.
  Future<T> _whileWaiting<T>(
    NavigatorState navigator,
    Future<T> Function() action,
  ) async {
    final cover = DialogRoute<void>(
      context: navigator.context,
      barrierDismissible: false,
      builder: (_) => const PopScope(
        canPop: false,
        child: Center(child: CircularProgressIndicator()),
      ),
    );
    unawaited(navigator.push(cover));
    try {
      return await action();
    } finally {
      if (cover.isActive) navigator.removeRoute(cover);
    }
  }

  void _say(NavigatorState navigator, String text) {
    if (!navigator.mounted) return;
    ScaffoldMessenger.of(navigator.context)
        .showSnackBar(SnackBar(content: Text(text)));
  }

  /// Deletes a video the camera or picker left in the cache. Never touches a
  /// file anywhere else.
  Future<void> _discard(String video) async {
    if (!video.startsWith(_temp.path)) return;
    try {
      await File(video).delete();
    } on FileSystemException {
      // The phone clears the cache by itself in the end.
    }
  }
}

/// Reads frames of a video into a folder of their own.
class _FrameFolder {
  _FrameFolder(this._engine, this._video, this._temp);

  final VideoEngine _engine;
  final String _video;
  final Directory _temp;
  late final Future<Directory> _folder = _temp.createTemp('strip');
  bool _used = false;

  Future<ImageProvider> read(int timeMs, {required bool exact}) async {
    _used = true;
    // Images are cached by name, so the exact frame needs one of its own.
    final name = '$timeMs${exact ? '-exact' : ''}.jpg';
    final file = File('${(await _folder).path}/$name');
    await _engine.thumbnail(
      source: _video,
      output: file.path,
      timeMs: timeMs,
      exact: exact,
      maxSize: 192,
    );
    return FileImage(file);
  }

  Future<void> delete() async {
    if (!_used) return;
    try {
      await (await _folder).delete(recursive: true);
    } on FileSystemException {
      // As above.
    }
  }
}
