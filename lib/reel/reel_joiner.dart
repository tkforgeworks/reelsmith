import 'dart:async';

import 'package:flutter/services.dart';

import '../video/video_engine.dart';

/// Joins one-second clips into one video and says how far it is.
class ReelJoiner {
  const ReelJoiner(
    this._engine, {
    this._pollEvery = const Duration(milliseconds: 200),
  });

  final VideoEngine _engine;
  final Duration _pollEvery;

  /// Joins [segments] in order into [output]. They're copied as they are; if
  /// that fails, or gives a video of the wrong length, they're encoded again.
  /// So are clips that aren't all stored the same way up, because a copy would
  /// show some of them upside down.
  /// Throws [ReelCancelled] once [isCancelled] says so.
  Future<JoinedReel> join({
    required List<String> segments,
    required String output,
    required bool Function() isCancelled,
    void Function(double progress)? onProgress,
  }) async {
    Future<ExportInfo> attempt({required bool transmux}) async {
      if (isCancelled()) throw const ReelCancelled();
      final poll = Timer.periodic(_pollEvery, (timer) async {
        try {
          final progress = await _engine.progress();
          if (progress != null && timer.isActive) onProgress?.call(progress);
        } on PlatformException {
          // The next one may work, and the export doesn't depend on it.
        }
      });
      try {
        final info = await _engine.concat(
          segments: segments,
          output: output,
          transmux: transmux,
        );
        if (isCancelled()) throw const ReelCancelled();
        return info;
      } on PlatformException catch (e) {
        if (isCancelled() || e.code == VideoEngine.cancelled) {
          throw const ReelCancelled();
        }
        rethrow;
      } finally {
        poll.cancel();
      }
    }

    String? copyProblem;
    try {
      if (await _engine.sameLayout(segments)) {
        final info = await attempt(transmux: true);
        final expected = segments.length * 1000;
        if ((info.durationMs - expected).abs() <= expected ~/ 10) {
          return JoinedReel(info);
        }
        copyProblem = 'the copy lasts ${info.durationMs} ms, not $expected';
      } else {
        copyProblem = 'the clips are not all stored the same way up';
      }
    } on PlatformException catch (e) {
      if (e.code == 'BUSY') rethrow;
      copyProblem = '${e.code}: ${e.message}';
    }
    return JoinedReel(await attempt(transmux: false), copyProblem);
  }
}

class JoinedReel {
  const JoinedReel(this.info, [this.copyProblem]);

  final ExportInfo info;

  /// Why the clips had to be encoded again, or null when they were copied.
  final String? copyProblem;
}

class ReelCancelled implements Exception {
  const ReelCancelled();
}
