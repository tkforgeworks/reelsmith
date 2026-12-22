import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../clips/clip_database.dart';
import '../clips/date_stamp.dart';
import '../reel/reel_joiner.dart';
import '../video/video_engine.dart';
import 'spike_runner.dart';
import 'storage_check.dart';

/// The REEL-8 on-phone check: joins a year of clips the way the app does, to
/// see that it doesn't run out of memory. It repeats the user's own clips, or
/// a made-up one when there are none, and saves nothing.
class ReelCheck {
  static const _count = 365;
  static const _engine = VideoEngine();

  Future<String?> run(void Function(String) log) async {
    final checks = Checks(log);
    log('# REEL-8 report: a year of clips in one video');
    final folder = Directory(
      '${(await getTemporaryDirectory()).path}/reel-check',
    );
    if (await folder.exists()) await folder.delete(recursive: true);
    await folder.create(recursive: true);
    try {
      await _run(folder, log, checks);
    } finally {
      // A year is hundreds of megabytes.
      await folder.delete(recursive: true);
    }
    checks.finish();
    return null;
  }

  Future<void> _run(
    Directory folder,
    void Function(String) log,
    Checks checks,
  ) async {
    var clips = await _ownClips();
    log(
      clips.isEmpty ? 'Clips: a test card' : 'Clips: ${clips.length} of mine',
    );
    if (clips.isEmpty) clips = [await _testClip(folder)];

    final lengths = <int>[];
    for (final clip in clips) {
      lengths.add((await _engine.probe(clip)).durationMs);
    }
    final segments = [for (var i = 0; i < _count; i++) clips[i % clips.length]];
    var expectedMs = 0;
    for (var i = 0; i < _count; i++) {
      expectedMs += lengths[i % lengths.length];
    }

    String mb(int bytes) => '${(bytes / (1024 * 1024)).round()} MB';
    log('Memory before: ${mb(ProcessInfo.currentRss)}');
    final output = '${folder.path}/joined.mp4';
    await _checkCancel(segments, output, checks);

    log('\n## Join $_count clips');
    final progress = <double>[];
    final joined = await const ReelJoiner(_engine).join(
      segments: segments,
      output: output,
      isCancelled: () => false,
      onProgress: progress.add,
    );
    log('Joined in ${joined.info.elapsedMs} ms');
    log('  -> ${joined.info.describe}');
    log('Highest memory: ${mb(ProcessInfo.maxRss)}');
    final readings = progress.map((p) => '${(p * 100).round()}%').toSet();
    log('Progress: ${readings.isEmpty ? 'none' : readings.join(' ')}');

    final problem = joined.copyProblem;
    checks.that(
      'copied without encoding again${problem == null ? '' : ': $problem'}',
      problem == null,
    );
    final probe = await _engine.probe(output);
    log('  probe: ${probe.describe}');
    checks
      ..that(
        'lasts as long as its clips ($expectedMs ms)',
        (probe.durationMs - expectedMs).abs() <= _count * 50,
      )
      ..that('has sound', probe.hasAudio);
    sizeProblems(
      'joined video',
      probe,
      ClipShape.portrait,
    ).forEach(checks.warn);
  }

  /// Stops a join on its way. The join after it shows that the engine is free
  /// again.
  Future<void> _checkCancel(
    List<String> segments,
    String output,
    Checks checks,
  ) async {
    checks.log('\n## Cancel a join');
    var cancelled = false;
    final result = const ReelJoiner(_engine)
        .join(segments: segments, output: output, isCancelled: () => cancelled)
        .then((_) => 'it finished')
        .onError<ReelCancelled>((_, _) => 'cancelled');
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final started = await File(output).exists();
    cancelled = true;
    await _engine.cancel();
    checks.log('Unfinished file before cancelling: ${started ? 'yes' : 'no'}');
    final outcome = await result;
    checks
      ..that('the join says so: $outcome', outcome == 'cancelled')
      ..that('unfinished file is gone', !await File(output).exists());
  }

  /// The clips on the calendar, which are only read.
  Future<List<String>> _ownClips() async {
    final documents = await getApplicationDocumentsDirectory();
    final folder = Directory('${documents.path}/clips');
    if (!await folder.exists()) return [];
    return [
      await for (final file in folder.list())
        if (file.path.contains('-${ClipShape.portrait.name}-') &&
            file.path.endsWith('.mp4'))
          file.path,
    ];
  }

  Future<String> _testClip(Directory folder) async {
    final image = '${folder.path}/card.png';
    final source = '${folder.path}/source.mp4';
    final stamp = '${folder.path}/stamp.png';
    final clip = '${folder.path}/clip.mp4';
    await File(image).writeAsBytes(await renderTestCard(1080, 1920, 0));
    await _engine.imageToVideo(
      image: image,
      durationMs: 2000,
      fps: 30,
      output: source,
    );
    await File(stamp)
        .writeAsBytes(await renderDateStamp(stampText(DateTime.now())));
    await _engine.normalise(
      source: source,
      startMs: 0,
      stampPng: stamp,
      width: ClipShape.portrait.width,
      height: ClipShape.portrait.height,
      output: clip,
    );
    return clip;
  }
}
