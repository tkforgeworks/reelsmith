import 'dart:io';
import 'dart:ui' as ui;

import 'package:device_info_plus/device_info_plus.dart';
import 'package:ffmpeg_kit_flutter_new_min/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new_min/ffmpeg_kit_config.dart';
import 'package:ffmpeg_kit_flutter_new_min/ffprobe_kit.dart';
import 'package:ffmpeg_kit_flutter_new_min/return_code.dart';
import 'package:flutter/painting.dart';
import 'package:path_provider/path_provider.dart';

import 'commands.dart';

/// Runs the REEL-3 checks on the phone and writes a plain-text report, so the
/// results can be copied off the device without a debugger.
class SpikeRunner {
  SpikeRunner(this.onLine);

  /// Called with each report line as it is written.
  final void Function(String line) onLine;

  final _lines = <String>[];
  String get report => _lines.join('\n');

  /// The joined video, when the run got that far.
  String? output;

  void _log(String line) {
    _lines.add(line);
    onLine(line);
  }

  /// Runs every check. [sources] are the user's own videos; when empty, three
  /// synthetic clips of different sizes and frame rates are used. Either way
  /// the hardware encoder variants are tried first on a synthetic clip, and
  /// the first that works encodes the segments.
  Future<void> run({List<String> sources = const []}) async {
    final total = Stopwatch()..start();
    final dir = Directory(
      '${(await getTemporaryDirectory()).path}/reel3-spike',
    );
    if (dir.existsSync()) dir.deleteSync(recursive: true);
    dir.createSync(recursive: true);

    final device = await DeviceInfoPlugin().androidInfo;
    _log('# REEL-3 FFmpeg spike report');
    _log('Phone: ${device.manufacturer} ${device.model}');
    _log(
      'Android: ${device.version.release} (SDK ${device.version.sdkInt}), '
      'build ${device.display}',
    );
    _log('FFmpegKit: ${await FFmpegKitConfig.getVersion()}');
    _log('FFmpeg: ${await FFmpegKitConfig.getFFmpegVersion()}');
    await _checkBuild();

    final stamp = '${dir.path}/stamp.png';
    await File(stamp).writeAsBytes(await renderDateStamp('20 DEC 2026'));
    _log('Date stamp PNG: rendered with Flutter canvas');

    _log('\n## Synthetic sources (software mpeg4, 4 s each)');
    final synthetic = <String>[];
    const variants = [
      ('1920x1080', 30, 440),
      ('1280x720', 24, 660),
      ('1080x1920', 60, 880),
    ];
    for (final (i, (size, rate, tone)) in variants.indexed) {
      if (i > 0 && sources.isNotEmpty) break; // only the matrix clip needed
      final path = '${dir.path}/source$i.mp4';
      final ok = await _ffmpeg(
        'source $i ($size @ $rate fps)',
        testSourceArgs(size: size, rate: rate, toneHz: tone, output: path),
      );
      if (ok) synthetic.add(path);
    }
    if (synthetic.isEmpty) {
      _log('\nRESULT: FAIL, could not make a synthetic clip');
      return;
    }

    _log('\n## Hardware encoder matrix (1 s of source 0 each)');
    final working = <EncoderVariant>[];
    for (final variant in hardwareVariants) {
      final out = '${dir.path}/matrix-${hardwareVariants.indexOf(variant)}.mp4';
      final ok = await _ffmpeg(
        '${variant.id}: ${variant.describe}',
        normaliseArgs(
          source: synthetic.first,
          startSeconds: 1.5,
          stampPng: stamp,
          sourceHasAudio: true,
          variant: variant,
          output: out,
        ),
        tailLines: 6,
      );
      if (ok) {
        working.add(variant);
        _log(
          '  -> ${(await _probe(out)).describe}, '
          '${(File(out).lengthSync() / 1024).round()} KiB',
        );
      }
    }
    _log(
      'Working hardware variants: '
      '${working.isEmpty ? 'none' : working.map((v) => v.id).join(', ')}',
    );
    final chosen =
        working.where((v) => v.isPortrait).firstOrNull ?? softwareFallback;
    if (chosen == softwareFallback && working.isNotEmpty) {
      _log(
        'Note: only non-portrait variants worked; using mpeg4 for the '
        'portrait segments.',
      );
    }

    final inputs = sources.isEmpty ? synthetic : sources;
    _log(
      sources.isEmpty
          ? '\n## Sources: ${inputs.length} synthetic clips'
          : '\n## Sources: ${inputs.length} picked videos',
    );

    var segments = <String>[];
    var used = chosen;
    for (final attempt in {chosen, softwareFallback}) {
      used = attempt;
      _log('\n## Normalise with ${attempt.describe}');
      segments = await _normaliseAll(inputs, stamp, dir, attempt);
      if (segments.length == inputs.length) break;
      _log('Not every clip encoded; retrying all with the next encoder.');
    }
    _log('Encoder used: ${used.describe}');
    if (segments.length != inputs.length) {
      _log('\nRESULT: FAIL, segments could not be encoded');
      return;
    }

    _log('\n## Concat with stream copy');
    final list = '${dir.path}/list.txt';
    await File(list).writeAsString(concatList(segments));
    final joined = '${dir.path}/joined.mp4';
    final joinedOk = await _ffmpeg(
      'concat ${segments.length} segments',
      concatArgs(listFile: list, output: joined),
    );
    if (joinedOk) {
      output = joined;
      _log('  -> ${(await _probe(joined)).describe}');
    }

    _log('\nTotal: ${total.elapsedMilliseconds} ms');
    _log(
      'RESULT: ${joinedOk ? 'PASS' : 'FAIL'}'
      '${used.isHardware ? '' : ' (software mpeg4 only)'}',
    );
  }

  /// Normalises every input with [variant]; stops at the first failure.
  Future<List<String>> _normaliseAll(
    List<String> inputs,
    String stamp,
    Directory dir,
    EncoderVariant variant,
  ) async {
    final segments = <String>[];
    for (final (i, source) in inputs.indexed) {
      final probe = await _probe(source);
      _log('Source $i: ${probe.describe}');
      final segment = '${dir.path}/segment$i.mp4';
      final ok = await _ffmpeg(
        'segment $i',
        normaliseArgs(
          source: source,
          startSeconds: middleSecond(probe.duration),
          stampPng: stamp,
          sourceHasAudio: probe.hasAudio,
          variant: variant,
          output: segment,
        ),
      );
      if (!ok) return segments;
      segments.add(segment);
      _log('  -> ${(await _probe(segment)).describe}');
    }
    return segments;
  }

  /// Checks the build has the pieces the app needs and nothing GPL.
  Future<void> _checkBuild() async {
    final encoders = await _capture(['-hide_banner', '-encoders']);
    final filters = await _capture(['-hide_banner', '-filters']);
    final conf = await _capture(['-hide_banner', '-buildconf']);
    bool has(String text, String word) => RegExp('\\s$word\\s').hasMatch(text);
    _log('\n## Build');
    _log(
      'h264_mediacodec encoder: ${has(encoders, 'h264_mediacodec') ? 'yes' : 'NO'}',
    );
    _log('aac encoder: ${has(encoders, 'aac') ? 'yes' : 'NO'}');
    _log('mpeg4 encoder (fallback): ${has(encoders, 'mpeg4') ? 'yes' : 'NO'}');
    _log('overlay filter: ${has(filters, 'overlay') ? 'yes' : 'NO'}');
    _log(
      '--enable-gpl: ${conf.contains('--enable-gpl') ? 'PRESENT (not allowed)' : 'absent'}',
    );
    _log(
      '--enable-mediacodec: ${conf.contains('--enable-mediacodec') ? 'yes' : 'no'}',
    );
  }

  Future<String> _capture(List<String> args) async {
    final session = await FFmpegKit.executeWithArguments(args);
    return await session.getOutput() ?? '';
  }

  /// Runs one FFmpeg command, logs its time, and on failure the tail of its
  /// log so the cause can be read off the report.
  Future<bool> _ffmpeg(
    String label,
    List<String> args, {
    int tailLines = 12,
  }) async {
    final clock = Stopwatch()..start();
    final session = await FFmpegKit.executeWithArguments(args);
    final ok = ReturnCode.isSuccess(await session.getReturnCode());
    _log('$label: ${ok ? 'ok' : 'FAILED'} in ${clock.elapsedMilliseconds} ms');
    if (!ok) {
      final log = (await session.getOutput() ?? '').trim().split('\n');
      final tail = log.length > tailLines
          ? log.sublist(log.length - tailLines)
          : log;
      _log('  ffmpeg ${args.join(' ')}');
      for (final line in tail) {
        _log('  | $line');
      }
    }
    return ok;
  }

  Future<_Probe> _probe(String path) async {
    final session = await FFprobeKit.getMediaInformation(path);
    final info = session.getMediaInformation();
    final streams = info?.getStreams() ?? [];
    final video = streams.where((s) => s.getType() == 'video').firstOrNull;
    final audio = streams.where((s) => s.getType() == 'audio').firstOrNull;
    return _Probe(
      duration: double.tryParse(info?.getDuration() ?? '') ?? 0,
      video: video == null
          ? 'no video'
          : '${video.getCodec()} ${video.getWidth()}x${video.getHeight()} '
                '${video.getStringProperty('avg_frame_rate')}',
      audio: audio?.getCodec(),
    );
  }
}

class _Probe {
  const _Probe({required this.duration, required this.video, this.audio});
  final double duration;
  final String video;
  final String? audio;
  bool get hasAudio => audio != null;
  String get describe =>
      '${duration.toStringAsFixed(3)} s, $video, audio ${audio ?? 'none'}';
}

/// Draws the date stamp as a PNG with Flutter's own text rendering, so the
/// FFmpeg build needs no drawtext or font support.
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
