import 'package:flutter/services.dart';

/// The app's video engine: Media3 Transformer on Android
/// (android/.../VideoEngine.kt), over the `reelsmith/video` channel. Cuts one
/// second of a clip into a fixed-format segment and joins segments, as H.264
/// and AAC in MP4. A failed export throws a [PlatformException] whose code is
/// Media3's error code name and whose message lists every cause.
class VideoEngine {
  const VideoEngine([this._channel = const MethodChannel('reelsmith/video')]);

  final MethodChannel _channel;

  /// Maximum frame rate of a segment.
  static const fps = 30;

  /// Distance of the date stamp from the bottom-right corner, in pixels.
  static const stampMarginPx = 32;

  Future<EngineInfo> info() async =>
      EngineInfo.fromMap(await _invoke<Map<Object?, Object?>>('info', {}));

  Future<VideoProbe> probe(String path) async => VideoProbe.fromMap(
    await _invoke<Map<Object?, Object?>>('probe', {'path': path}),
  );

  /// Writes the frame of [source] at [timeMs] to [output] as a JPEG, at most
  /// [maxSize] pixels on its longer side. Unless [exact], it's the nearest
  /// key frame, which is much quicker to get.
  Future<void> thumbnail({
    required String source,
    required String output,
    int timeMs = 0,
    bool exact = false,
    int maxSize = 480,
  }) => _channel.invokeMethod<void>('thumbnail', {
    'source': source,
    'output': output,
    'timeMs': timeMs,
    'exact': exact,
    'maxSize': maxSize,
  });

  /// One second of [source] from [startMs], cropped to fill a frame of
  /// [width] by [height], with the [stampPng] overlay if there is
  /// one, written to [output]. [crop] is the part of the picture to keep, in
  /// fractions of its width and height as shown; the middle when it's null.
  Future<ExportInfo> normalise({
    required String source,
    required int startMs,
    Rect? crop,
    String? stampPng,
    required int width,
    required int height,
    required String output,
  }) => _export('normalise', {
    'source': source,
    'startMs': startMs,
    'crop': crop == null
        ? null
        : [crop.left, crop.top, crop.right, crop.bottom],
    'stampPng': stampPng,
    'output': output,
    'width': width,
    'height': height,
    'fps': fps,
    'marginPx': stampMarginPx,
  });

  /// Whether the videos at [paths] store their frames the same way: the same
  /// size and the same rotate flag.
  Future<bool> sameLayout(List<String> paths) =>
      _invoke<bool>('sameLayout', {'paths': paths});

  /// Joins [segments] in order into [output]. With [transmux] the segments
  /// are copied without re-encoding, which needs them all in one format and
  /// with the [sameLayout]: the others would be shown turned.
  Future<ExportInfo> concat({
    required List<String> segments,
    required String output,
    bool transmux = true,
  }) => _export('concat', {
    'segments': segments,
    'output': output,
    'transmux': transmux,
  });

  /// A silent video of the still [image], for test clips.
  Future<ExportInfo> imageToVideo({
    required String image,
    required int durationMs,
    required int fps,
    required String output,
  }) => _export('imageToVideo', {
    'image': image,
    'durationMs': durationMs,
    'fps': fps,
    'output': output,
  });

  /// A silent copy of [source] with its rotate flag turned half way round,
  /// for test clips.
  Future<void> turn({required String source, required String output}) =>
      _channel.invokeMethod<void>('turn', {'source': source, 'output': output});

  /// How far the running export is, from 0 to 1, or null if that isn't known.
  Future<double?> progress() => _channel.invokeMethod<double>('progress');

  /// Stops the running export, if any, and removes its unfinished file. The
  /// stopped call throws a [PlatformException] with code [cancelled].
  Future<void> cancel() => _channel.invokeMethod<void>('cancel');

  static const cancelled = 'CANCELLED';

  Future<ExportInfo> _export(String method, Map<String, Object?> args) async =>
      ExportInfo.fromMap(await _invoke<Map<Object?, Object?>>(method, args));

  Future<T> _invoke<T>(String method, Map<String, Object?> args) async {
    final value = await _channel.invokeMethod<T>(method, args);
    if (value == null) {
      throw PlatformException(code: 'NO_RESULT', message: '$method: no result');
    }
    return value;
  }
}

/// Start of the kept second: the middle of the clip, so a slow start
/// (fumbling with the phone) isn't what gets kept.
int middleSecondMs(int durationMs) =>
    durationMs <= 1000 ? 0 : (durationMs - 1000) ~/ 2;

class EngineInfo {
  const EngineInfo({required this.media3, required this.h264Encoders});

  factory EngineInfo.fromMap(Map<Object?, Object?> m) => EngineInfo(
    media3: m['media3'] as String,
    h264Encoders: [
      for (final e in m['h264Encoders'] as List<Object?>)
        H264Encoder.fromMap(e as Map<Object?, Object?>),
    ],
  );

  final String media3;
  final List<H264Encoder> h264Encoders;
}

class H264Encoder {
  const H264Encoder({
    required this.name,
    required this.hardware,
    required this.portrait1080p30,
  });

  factory H264Encoder.fromMap(Map<Object?, Object?> m) => H264Encoder(
    name: m['name'] as String,
    hardware: m['hardware'] as bool?,
    portrait1080p30: m['portrait1080p30'] as bool,
  );

  final String name;

  /// Null on Android 9 and older, which can't tell.
  final bool? hardware;
  final bool portrait1080p30;
}

class VideoProbe {
  const VideoProbe({
    required this.durationMs,
    this.width,
    this.height,
    this.rotation,
    this.frameRate,
    this.videoMime,
    this.audioMime,
    this.takenAt,
  });

  factory VideoProbe.fromMap(Map<Object?, Object?> m) => VideoProbe(
    durationMs: (m['durationMs'] as num).toInt(),
    width: m['width'] as int?,
    height: m['height'] as int?,
    rotation: m['rotation'] as int?,
    frameRate: (m['frameRate'] as num?)?.toDouble(),
    videoMime: m['videoMime'] as String?,
    audioMime: m['audioMime'] as String?,
    takenAt: _takenAt(m['date'] as String?),
  );

  /// Android gives `20261221T214500.000Z`. Files without a date often say
  /// 1904 or 1970, the zero of their clock.
  static DateTime? _takenAt(String? date) {
    final parsed = date == null ? null : DateTime.tryParse(date);
    return parsed == null || parsed.year < 2000 ? null : parsed.toLocal();
  }

  final int durationMs;
  final int? width, height, rotation;
  final double? frameRate;
  final String? videoMime, audioMime;

  /// When the video was recorded, in local time, if the file says.
  final DateTime? takenAt;

  bool get hasAudio => audioMime != null;

  bool get _sideways => rotation == 90 || rotation == 270;

  /// Size as players show it. Phone cameras, and Media3 on phones that can't
  /// encode portrait frames, store portrait video as a landscape frame flagged
  /// to rotate 90 or 270 degrees.
  int? get displayWidth => _sideways ? height : width;
  int? get displayHeight => _sideways ? width : height;

  String get describe =>
      '${(durationMs / 1000).toStringAsFixed(3)} s, ${videoMime ?? 'no video'} '
      '${width}x$height'
      '${rotation != null && rotation != 0 ? ' rot $rotation' : ''}'
      '${frameRate != null ? ' ${frameRate!.toStringAsFixed(1)} fps' : ''}, '
      'audio ${audioMime ?? 'none'}';
}

class ExportInfo {
  const ExportInfo({
    required this.elapsedMs,
    required this.durationMs,
    required this.width,
    required this.height,
    required this.frames,
    required this.bytes,
    this.videoMime,
    this.videoEncoder,
    this.audioMime,
    this.audioEncoder,
    this.sampleRate,
    this.channels,
  });

  factory ExportInfo.fromMap(Map<Object?, Object?> m) {
    int i(String k) => (m[k] as num?)?.toInt() ?? 0;
    return ExportInfo(
      elapsedMs: i('elapsedMs'),
      durationMs: i('durationMs'),
      width: i('width'),
      height: i('height'),
      frames: i('frames'),
      bytes: i('bytes'),
      videoMime: m['videoMime'] as String?,
      videoEncoder: m['videoEncoder'] as String?,
      audioMime: m['audioMime'] as String?,
      audioEncoder: m['audioEncoder'] as String?,
      sampleRate: (m['sampleRate'] as num?)?.toInt(),
      channels: (m['channels'] as num?)?.toInt(),
    );
  }

  final int elapsedMs, durationMs, width, height, frames, bytes;
  final String? videoMime, videoEncoder, audioMime, audioEncoder;
  final int? sampleRate, channels;

  /// Media3 reports no encoder for a track it copied without re-encoding.
  String get describe =>
      '${(durationMs / 1000).toStringAsFixed(3)} s, ${videoMime ?? '?'} '
      '${width}x$height, $frames frames, '
      'video encoder ${videoEncoder ?? 'none (copied)'}, '
      '${audioMime ?? 'no audio'}'
      '${sampleRate != null && sampleRate! > 0 ? ' $sampleRate Hz' : ''}'
      '${channels != null && channels! > 0 ? ' ${channels}ch' : ''}, '
      '${(bytes / 1024).round()} KiB';
}
