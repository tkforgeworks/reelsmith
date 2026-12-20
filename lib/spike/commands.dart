/// FFmpeg argument lists for the REEL-3 spike: normalise one clip to a
/// fixed one-second segment, and join normalised segments without
/// re-encoding. Pure functions, so the exact commands are tested and can be
/// copied into docs/ffmpeg-spike.md unchanged.
library;

/// How a segment's video is encoded. Tried in order until one works on the
/// phone; the report says which one did.
enum VideoEncoder {
  /// The phone's hardware H.264 encoder through Android MediaCodec.
  mediacodec('h264_mediacodec'),

  /// FFmpeg's built-in MPEG-4 Part 2 encoder: software, LGPL, always present.
  /// The fallback if the hardware encoder is missing or fails.
  mpeg4('mpeg4');

  const VideoEncoder(this.ffmpegName);
  final String ffmpegName;

  List<String> get args => switch (this) {
    VideoEncoder.mediacodec => [
      '-c:v', ffmpegName, '-b:v', '8M', '-g', '$fps', //
    ],
    VideoEncoder.mpeg4 => ['-c:v', ffmpegName, '-q:v', '3', '-g', '$fps'],
  };
}

/// Output frame size and rate for every segment. Portrait 9:16 for the spike.
const width = 1080;
const height = 1920;
const fps = 30;

/// Cuts one second starting at [startSeconds] from [source], scales and
/// crops it to fill [width]x[height], sets [fps], draws the [stampPng]
/// overlay in the bottom-right corner, and encodes it with [encoder] and AAC
/// audio. A source without sound gets silence, so every segment has the same
/// streams and they can be joined with stream copy.
List<String> normaliseArgs({
  required String source,
  required double startSeconds,
  required String stampPng,
  required bool sourceHasAudio,
  required VideoEncoder encoder,
  required String output,
}) {
  const margin = 32;
  final filter = [
    '[0:v]scale=$width:$height:force_original_aspect_ratio=increase,'
        'crop=$width:$height,setsar=1,fps=$fps[base]',
    '[base][1:v]overlay=W-w-$margin:H-h-$margin,format=yuv420p[v]',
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
    ...encoder.args,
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
