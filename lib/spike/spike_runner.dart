import 'dart:io';
import 'dart:ui' as ui;

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../video/video_engine.dart';

/// Runs the REEL-3 checks on the phone and writes a plain-text report, so the
/// results can be shared off the device without a debugger.
class SpikeRunner {
  SpikeRunner(this.onLine, {this.engine = const VideoEngine()});

  /// Called with each report line as it is written.
  final void Function(String line) onLine;
  final VideoEngine engine;

  final _lines = <String>[];
  String get report => _lines.join('\n');

  /// The joined video, when the run got that far.
  String? output;

  void _log(String line) {
    _lines.add(line);
    onLine(line);
  }

  /// Runs every check. [sources] are the user's own videos; when empty, three
  /// silent test clips of different sizes and frame rates are made first.
  Future<void> run({List<String> sources = const []}) async {
    final total = Stopwatch()..start();
    final dir = Directory(
      '${(await getTemporaryDirectory()).path}/reel3-spike',
    );
    if (dir.existsSync()) dir.deleteSync(recursive: true);
    dir.createSync(recursive: true);

    final device = await DeviceInfoPlugin().androidInfo;
    final info = await engine.info();
    _log('# REEL-3 video engine report (Media3 Transformer)');
    _log('Phone: ${device.manufacturer} ${device.model}');
    _log(
      'Android: ${device.version.release} (SDK ${device.version.sdkInt}), '
      'build ${device.display}',
    );
    _log('Media3: ${info.media3}');
    _log('\n## H.264 encoders on this phone');
    for (final e in info.h264Encoders) {
      _log(
        '${e.name}: ${switch (e.hardware) {
          true => 'hardware',
          false => 'software',
          null => 'unknown',
        }}, 1080x1920@30 ${e.portrait1080p30 ? 'supported' : 'NOT supported'}',
      );
    }
    final hardwareNames = {
      for (final e in info.h264Encoders)
        if (e.hardware ?? false) e.name,
    };

    _log('Date stamps: one per segment, counting back from today');

    var inputs = sources;
    if (sources.isEmpty) {
      _log('\n## Test clips (still image, no sound, 4 s each)');
      inputs = [];
      const clips = [(1920, 1080, 30), (1280, 720, 24), (1080, 1920, 60)];
      for (final (i, (w, h, rate)) in clips.indexed) {
        final image = '${dir.path}/card$i.png';
        await File(image).writeAsBytes(await renderTestCard(w, h, i));
        final path = '${dir.path}/source$i.mp4';
        final made = await _step(
          'clip $i (${w}x$h @ $rate fps)',
          () => engine.imageToVideo(
            image: image,
            durationMs: 4000,
            fps: rate,
            output: path,
          ),
        );
        if (made != null) inputs.add(path);
      }
      if (inputs.length != clips.length) {
        _log('\nRESULT: FAIL, could not make the test clips');
        return;
      }
    } else {
      _log('\n## Sources: ${sources.length} picked videos');
    }

    _log(
      '\n## Normalise: 1 s, ${VideoEngine.width}x${VideoEngine.height}, '
      'max ${VideoEngine.fps} fps, stamp overlay, H.264 + AAC 48 kHz stereo',
    );
    final segments = <String>[];
    final encoders = <String>{};
    final problems = <String>[];
    var segmentFrames = 0;
    for (final (i, source) in inputs.indexed) {
      final probe = await engine.probe(source);
      _log('Source $i: ${probe.describe}');
      final segment = '${dir.path}/segment$i.mp4';
      final stamp = '${dir.path}/stamp$i.png';
      final day = DateTime.now().subtract(
        Duration(days: inputs.length - 1 - i),
      );
      await File(stamp).writeAsBytes(await renderDateStamp(stampText(day)));
      final result = await _step(
        'segment $i',
        () => engine.normalise(
          source: source,
          startMs: middleSecondMs(probe.durationMs),
          stampPng: stamp,
          output: segment,
        ),
      );
      if (result == null) continue;
      segments.add(segment);
      segmentFrames += result.frames;
      problems.addAll(
        segmentProblems('segment $i', result, await engine.probe(segment)),
      );
      if (result.videoEncoder != null) encoders.add(result.videoEncoder!);
    }
    if (segments.length != inputs.length) {
      _log(
        '\nRESULT: FAIL, ${inputs.length - segments.length} segment(s) failed',
      );
      return;
    }

    _log('\n## Join');
    final joined = '${dir.path}/joined.mp4';
    var ok = await _step(
      'concat ${segments.length} segments, copied (no re-encode)',
      () => engine.concat(segments: segments, output: joined),
    );
    var copied = ok != null;
    if (!copied) {
      ok = await _step(
        'concat ${segments.length} segments, re-encoded',
        () =>
            engine.concat(segments: segments, output: joined, transmux: false),
      );
    }
    if (ok != null) {
      output = joined;
      final probe = await engine.probe(joined);
      _log('  probe: ${probe.describe}');
      problems.addAll(joinProblems(ok, probe, segments.length, segmentFrames));
    }

    final hardware =
        encoders.isNotEmpty && encoders.every(hardwareNames.contains);
    _log('\nSegment encoder(s): ${encoders.join(', ')}');
    _log('Total: ${total.elapsedMilliseconds} ms');
    for (final p in problems) {
      _log('CHECK FAILED: $p');
    }
    final pass = ok != null && problems.isEmpty;
    _log(
      'RESULT: ${pass ? 'PASS' : 'FAIL'}'
      '${ok == null
          ? ''
          : hardware
          ? ', hardware H.264'
          : ', NOT hardware H.264'}'
      '${ok != null && !copied ? ', join had to re-encode' : ''}',
    );
  }

  /// Runs one engine call, logs its time and result, or its error with every
  /// cause so the report shows the root of a failure.
  Future<ExportInfo?> _step(
    String label,
    Future<ExportInfo> Function() action,
  ) async {
    final clock = Stopwatch()..start();
    try {
      final r = await action();
      _log('$label: ok in ${r.elapsedMs} ms');
      _log('  -> ${r.describe}');
      return r;
    } on PlatformException catch (e) {
      _log('$label: FAILED in ${clock.elapsedMilliseconds} ms (${e.code})');
      for (final line in '${e.message}'.split('\n')) {
        _log('  | $line');
      }
      return null;
    }
  }
}

/// What's wrong with a segment, if anything: every segment must show as one
/// second of 1080x1920 H.264 with 48 kHz stereo AAC, so they join cleanly.
/// The size comes from the probe, which knows about the rotate flag.
List<String> segmentProblems(String name, ExportInfo r, VideoProbe p) => [
  ...sizeProblems(name, p),
  if ((r.durationMs - 1000).abs() > 100) '$name lasts ${r.durationMs} ms',
  if (r.frames > VideoEngine.fps) '$name has ${r.frames} frames',
  if (r.videoMime != 'video/avc') '$name video is ${r.videoMime}',
  if (r.audioMime != 'audio/mp4a-latm') '$name audio is ${r.audioMime}',
  if (r.sampleRate != 48000 || r.channels != 2)
    '$name audio is ${r.sampleRate} Hz ${r.channels}ch',
];

/// What's wrong with the joined video: it must show as 1080x1920, last one
/// second per segment and keep every segment's frames.
List<String> joinProblems(
  ExportInfo r,
  VideoProbe p,
  int segments,
  int segmentFrames,
) => [
  ...sizeProblems('joined video', p),
  if ((r.durationMs - segments * 1000).abs() > 100 * segments)
    'joined video lasts ${r.durationMs} ms, expected ${segments * 1000}',
  if (r.frames != segmentFrames)
    'joined video has ${r.frames} frames, segments had $segmentFrames',
];

List<String> sizeProblems(String name, VideoProbe p) => [
  if (p.displayWidth != VideoEngine.width ||
      p.displayHeight != VideoEngine.height)
    '$name shows as ${p.displayWidth}x${p.displayHeight}',
];

/// The stamp text for [day], e.g. `21 DEC 2026`.
String stampText(DateTime day) {
  const months = [
    'JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN', //
    'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC',
  ];
  return '${day.day} ${months[day.month - 1]} ${day.year}';
}

/// A test card for the synthetic clips: a coloured frame with corner marks
/// and a label, so cropping and orientation are visible in the joined video.
Future<List<int>> renderTestCard(int w, int h, int index) async {
  const colours = [Color(0xFF1E6A72), Color(0xFF8A3B12), Color(0xFF3B3F8A)];
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final size = Size(w.toDouble(), h.toDouble());
  canvas.drawRect(Offset.zero & size, Paint()..color = colours[index % 3]);
  final mark = Paint()..color = const Color(0xFFFFFFFF);
  final m = size.shortestSide / 12;
  for (final c in [
    Offset.zero,
    Offset(size.width - m, 0),
    Offset(0, size.height - m),
    Offset(size.width - m, size.height - m),
  ]) {
    canvas.drawRect(c & Size(m, m), mark);
  }
  final painter = TextPainter(
    text: TextSpan(
      text: 'CLIP $index\n${w}x$h',
      style: TextStyle(
        color: const Color(0xFFFFFFFF),
        fontSize: size.shortestSide / 8,
        fontWeight: FontWeight.w700,
      ),
    ),
    textAlign: TextAlign.center,
    textDirection: TextDirection.ltr,
  )..layout();
  painter.paint(
    canvas,
    Offset((w - painter.width) / 2, (h - painter.height) / 2),
  );
  final image = await recorder.endRecording().toImage(w, h);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  return bytes!.buffer.asUint8List();
}

/// Draws the date stamp as a PNG with Flutter's own text rendering, so the
/// video engine needs no text rendering of its own.
Future<List<int>> renderDateStamp(String text) async {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: const TextStyle(
        color: Color(0xFFFFFFFF),
        fontSize: 44,
        fontWeight: FontWeight.w600,
        letterSpacing: 2,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  const padX = 24.0, padY = 12.0;
  final w = (painter.width + padX * 2).ceil();
  final h = (painter.height + padY * 2).ceil();
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRRect(
    RRect.fromLTRBR(
      0,
      0,
      w.toDouble(),
      h.toDouble(),
      const Radius.circular(10),
    ),
    Paint()..color = const Color(0xB3000000),
  );
  painter.paint(canvas, const Offset(padX, padY));
  final image = await recorder.endRecording().toImage(w, h);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  return bytes!.buffer.asUint8List();
}
