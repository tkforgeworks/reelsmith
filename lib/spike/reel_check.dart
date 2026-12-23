import 'dart:io';
import 'dart:ui' as ui;

import 'package:path_provider/path_provider.dart';

import '../clips/clip_database.dart';
import '../clips/date_stamp.dart';
import '../reel/reel_joiner.dart';
import '../video/video_engine.dart';
import 'spike_runner.dart';
import 'storage_check.dart';

/// The REEL-8 on-phone check: joins a year of clips the way the app does, to
/// see that it doesn't run out of memory. It repeats the user's own clips, or
/// a made-up one when there are none, and saves nothing. Then REEL-39: clips
/// stored different ways up, as the front and back cameras do, must all show
/// upright once joined.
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
      await _checkMixed(folder, checks);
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
    if (clips.isNotEmpty && !await _engine.sameLayout(clips)) {
      log('They are stored different ways up, so a test card is used instead');
      clips = [];
    }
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

  /// Joins two clips whose rotate flags differ, before and after they're made
  /// into day clips, and compares the pictures with the clips' own.
  Future<void> _checkMixed(Directory folder, Checks checks) async {
    checks.log('\n## Clips stored different ways up');
    final image = '${folder.path}/mixed.png';
    final back = '${folder.path}/back.mp4';
    final front = '${folder.path}/front.mp4';
    await File(image).writeAsBytes(await _topAndBottom());
    await _engine.imageToVideo(
      image: image,
      durationMs: 1000,
      fps: 30,
      output: back,
    );
    await _engine.turn(source: back, output: front);
    checks.that(
      'the test clips are stored different ways up',
      !await _engine.sameLayout([back, front]),
    );

    Future<List<String>> dayClips() async {
      final made = <String>[];
      for (final source in [back, front]) {
        final clip = '${folder.path}/day${made.length}.mp4';
        await _engine.normalise(
          source: source,
          startMs: 0,
          width: ClipShape.portrait.width,
          height: ClipShape.portrait.height,
          output: clip,
        );
        made.add(clip);
      }
      return made;
    }

    for (final (name, clips) in [
      ('as filmed', [back, front]),
      ('as day clips', await dayClips()),
    ]) {
      for (final clip in clips) {
        checks.log('$name: ${(await _engine.probe(clip)).describe}');
      }
      final output = '${folder.path}/mixed.mp4';
      final joined = await const ReelJoiner(_engine)
          .join(segments: clips, output: output, isCancelled: () => false);
      checks.log(
        joined.copyProblem == null
            ? 'Joined by copying'
            : 'Encoded again: ${joined.copyProblem}',
      );
      for (final (i, clip) in clips.indexed) {
        final own = await _picture(clip, 500, folder);
        final shown = await _picture(output, i * 1000 + 500, folder);
        final difference = _difference(own, shown);
        checks.that(
          '$name: clip ${i + 1} is the right way up in the video '
          '(difference ${difference.toStringAsFixed(1)})',
          difference < 10,
        );
      }
    }
  }

  /// A white top half over a black bottom half, so upside down is a big
  /// difference.
  Future<List<int>> _topAndBottom() async {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder)
      ..drawColor(const ui.Color(0xFF000000), ui.BlendMode.src)
      ..drawRect(
        const ui.Rect.fromLTWH(0, 0, 1080, 960),
        ui.Paint()..color = const ui.Color(0xFFFFFFFF),
      );
    final image = await recorder.endRecording().toImage(1080, 1920);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    return bytes!.buffer.asUint8List();
  }

  /// The pixels of [video] at [timeMs], as shown.
  Future<List<int>> _picture(String video, int timeMs, Directory folder) async {
    final file = File('${folder.path}/frame.jpg');
    await _engine.thumbnail(
      source: video,
      output: file.path,
      timeMs: timeMs,
      exact: true,
    );
    final codec = await ui.instantiateImageCodec(
      await file.readAsBytes(),
      targetWidth: 90,
      targetHeight: 160,
    );
    final frame = (await codec.getNextFrame()).image;
    final bytes = await frame.toByteData();
    return bytes!.buffer.asUint8List();
  }

  /// The average difference between two pictures, from 0 to 255.
  double _difference(List<int> a, List<int> b) {
    var total = 0;
    for (var i = 0; i < a.length; i++) {
      total += (a[i] - b[i]).abs();
    }
    return total / a.length;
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
