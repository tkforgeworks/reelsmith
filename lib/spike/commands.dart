/// FFmpeg argument lists for the REEL-3 spike: normalise one clip to a
/// fixed one-second segment, and join normalised segments without
/// re-encoding. Pure functions, so the exact commands are tested and can be
/// copied into docs/ffmpeg-spike.md unchanged.
library;

/// Output frame rate for every segment.
const fps = 30;

/// One way to encode a segment's video: the encoder, its options, the pixel
/// format handed to it, and the frame size. The spike tries a matrix of these
/// on the phone to find a hardware H.264 setup the encoder accepts.
class EncoderVariant {
  const EncoderVariant({
    required this.id,
    required this.encoder,
    this.options = const [],
    this.pixelFormat = 'yuv420p',
    this.width = 1080,
    this.height = 1920,
  });

  /// Short name used in the report.
  final String id;

  /// FFmpeg encoder name, e.g. `h264_mediacodec`.
  final String encoder;

  /// Extra encoder options after `-c:v <encoder>`.
  final List<String> options;

  /// Pixel format the filter graph ends in, which the encoder receives.
  final String pixelFormat;
  final int width;
  final int height;

  bool get isHardware => encoder == 'h264_mediacodec';
  bool get isPortrait => height > width;

  List<String> get videoArgs => [
    '-c:v', encoder, //
    if (encoder == 'mpeg4') ...['-q:v', '3'] else ...['-b:v', '8M'],
    '-g', '$fps',
    ...options,
  ];

  String get describe =>
      '$encoder ${width}x$height $pixelFormat'
      '${options.isEmpty ? '' : ' ${options.join(' ')}'}';
}

/// The hardware encoder settings tried on the phone, most likely to work
/// first. rc.3 showed the first one failing on a Pixel with "Invalid to call
/// at Released state" on the first frame; the others each change one thing
/// (pixel format, orientation, size, rate control, profile, NDK API).
const hardwareVariants = [
  EncoderVariant(id: 'A yuv420p', encoder: 'h264_mediacodec'),
  EncoderVariant(id: 'B nv12', encoder: 'h264_mediacodec', pixelFormat: 'nv12'),
  EncoderVariant(
    id: 'C nv12 landscape',
    encoder: 'h264_mediacodec',
    pixelFormat: 'nv12',
    width: 1920,
    height: 1080,
  ),
  EncoderVariant(
    id: 'D nv12 720p',
    encoder: 'h264_mediacodec',
    pixelFormat: 'nv12',
    width: 720,
    height: 1280,
  ),
  EncoderVariant(
    id: 'E nv12 cbr',
    encoder: 'h264_mediacodec',
    pixelFormat: 'nv12',
    options: ['-bitrate_mode', 'cbr'],
  ),
  EncoderVariant(
    id: 'F nv12 baseline',
    encoder: 'h264_mediacodec',
    pixelFormat: 'nv12',
    options: ['-profile:v', 'baseline'],
  ),
  EncoderVariant(
    id: 'G nv12 ndk',
    encoder: 'h264_mediacodec',
    pixelFormat: 'nv12',
    options: ['-ndk_codec', '1'],
  ),
  EncoderVariant(
    id: 'H yuv420p ndk',
    encoder: 'h264_mediacodec',
    options: ['-ndk_codec', '1'],
  ),
];

/// FFmpeg's built-in MPEG-4 Part 2 encoder: software, LGPL, always present.
/// Used when no hardware variant works.
const softwareFallback = EncoderVariant(id: 'mpeg4', encoder: 'mpeg4');

/// Cuts one second starting at [startSeconds] from [source], scales and
/// crops it to fill the [variant]'s frame, sets [fps], draws the [stampPng]
/// overlay in the bottom-right corner, and encodes it with the [variant] and
/// AAC audio. A source without sound gets silence, so every segment has the
/// same streams and they can be joined with stream copy.
List<String> normaliseArgs({
  required String source,
  required double startSeconds,
  required String stampPng,
  required bool sourceHasAudio,
  required EncoderVariant variant,
  required String output,
}) {
  const margin = 32;
  final w = variant.width, h = variant.height;
  final filter = [
    '[0:v]scale=$w:$h:force_original_aspect_ratio=increase,'
        'crop=$w:$h,setsar=1,fps=$fps[base]',
    '[base][1:v]overlay=W-w-$margin:H-h-$margin,'
        'format=${variant.pixelFormat}[v]',
  ].join(';');
  return [
    '-y',
    '-ss',
    startSeconds.toStringAsFixed(3),
    '-t',
    '1',
    '-i',
    source,
    '-i',
    stampPng,
    '-f',
    'lavfi',
    '-t',
    '1',
    '-i',
    'anullsrc=r=48000:cl=stereo',
    '-filter_complex',
    filter,
    '-map',
    '[v]',
    '-map',
    sourceHasAudio ? '0:a:0' : '2:a:0',
    ...variant.videoArgs,
    '-c:a',
    'aac',
    '-b:a',
    '128k',
    '-ar',
    '48000',
    '-ac',
    '2',
    '-frames:v',
    '$fps',
    '-t',
    '1',
    '-movflags',
    '+faststart',
    output,
  ];
}

/// The concat demuxer's list file for [segments], one `file` line each.
String concatList(List<String> segments) =>
    segments.map((s) => "file '${s.replaceAll("'", r"'\''")}'\n").join();

/// Joins the segments named in [listFile] with stream copy: no re-encode.
List<String> concatArgs({required String listFile, required String output}) => [
  '-y',
  '-f',
  'concat',
  '-safe',
  '0',
  '-i',
  listFile,
  '-c',
  'copy',
  '-movflags',
  '+faststart',
  output,
];

/// A synthetic source clip, so the spike runs without picking any videos:
/// a moving test pattern with a tone, encoded with the always-present
/// software encoder. [size] and [rate] vary per clip to exercise scaling,
/// cropping and frame-rate conversion.
List<String> testSourceArgs({
  required String size,
  required int rate,
  required int toneHz,
  required String output,
}) => [
  '-y',
  '-f',
  'lavfi',
  '-i',
  'testsrc2=size=$size:rate=$rate:duration=4',
  '-f',
  'lavfi',
  '-i',
  'sine=frequency=$toneHz:sample_rate=48000:duration=4',
  '-c:v',
  'mpeg4',
  '-q:v',
  '5',
  '-c:a',
  'aac',
  '-b:a',
  '96k',
  '-shortest',
  output,
];

/// Start of the kept second: the middle of the clip, so a slow start
/// (fumbling with the phone) isn't what gets kept.
double middleSecond(double durationSeconds) =>
    durationSeconds <= 1 ? 0 : (durationSeconds - 1) / 2;
