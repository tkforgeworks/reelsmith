# FFmpeg on Android (REEL-3 spike)

Reelsmith keeps one second of each day's clip and joins the seconds into one
video. This spike checks that the FFmpeg package can do that on a real phone
before any screens are built on top of it.

## Package and licence

- **Package:** [`ffmpeg_kit_flutter_new_min`](https://pub.dev/packages/ffmpeg_kit_flutter_new_min)
  5.0.0. It's the Minimal variant of the maintained FFmpegKit fork, and pulls
  in `com.antonkarpenko:ffmpeg-kit-min` 3.0.0 from Maven Central.
- **Licence:** LGPL-3.0. Its README says it has no GPL parts. The GPL codecs
  (x264, x265, xvidcore, vid.stab) ship only in the `-gpl` variants, which
  Reelsmith must not use. On the phone, the spike confirms that
  `--enable-gpl` is missing from `-buildconf`.
- **What Reelsmith needs from it:** the `h264_mediacodec` encoder (through
  MediaCodec, in every variant), the built-in `aac` encoder, the `overlay`
  filter, the PNG decoder and the concat demuxer. They're all core FFmpeg,
  so `min` is enough.
- **Licence obligations:** the library is dynamically linked (`.so` files in
  the APK), which LGPL allows. The app's licence screen must list FFmpeg
  under LGPL-3.0 and say where its source can be found. That's tracked with
  the About screen.
- **Android:** needs `minSdk` 24, which is Flutter's default.

## Commands

The commands come from `lib/spike/commands.dart`, which has unit tests.
Paths are shortened here.

**1. Normalise.** Keep one second, fill a 1080×1920 frame, convert to 30 fps,
draw the date stamp, and encode H.264 + AAC:

```
ffmpeg -y -ss <start> -t 1 -i source.mp4 \
  -i stamp.png \
  -f lavfi -t 1 -i anullsrc=r=48000:cl=stereo \
  -filter_complex "[0:v]scale=1080:1920:force_original_aspect_ratio=increase,crop=1080:1920,setsar=1,fps=30[base];[base][1:v]overlay=W-w-32:H-h-32,format=yuv420p[v]" \
  -map [v] -map 0:a:0 \
  -c:v h264_mediacodec -b:v 8M -g 30 \
  -c:a aac -b:a 128k -ar 48000 -ac 2 \
  -frames:v 30 -t 1 -movflags +faststart segment.mp4
```

- `<start>` is the middle of the clip for now. The pick-the-second screen
  (REEL-5) will set it later.
- A source without sound maps `2:a:0`, the silent `anullsrc` input, instead.
  That gives every segment the same streams, so they can be joined without
  re-encoding.
- The date stamp is a PNG drawn with Flutter's canvas, so the FFmpeg build
  doesn't need `drawtext` or font support.

**2. Join.** Concatenate the segments with stream copy, without re-encoding:

```
# list.txt: one line per segment
file '/…/segment0.mp4'
file '/…/segment1.mp4'

ffmpeg -y -f concat -safe 0 -i list.txt -c copy -movflags +faststart joined.mp4
```

## Fallback if the hardware encoder fails

If `h264_mediacodec` is missing or fails on a phone, the spike switches to
FFmpeg's built-in `mpeg4` encoder (`-c:v mpeg4 -q:v 3`). It's software-only,
LGPL, and present in every build. Its files are bigger and lower quality
than H.264, but they play everywhere and still join with stream copy.

The spike never mixes encoders within one video. Once an encoder fails, it
isn't tried again for later segments.

An LGPL software H.264 encoder (OpenH264) would need a different FFmpegKit
variant. That's only worth looking at if MediaCodec turns out to be
unreliable across phones.

## Results on a real phone

Run the check from the app's test screen (0.1.0-rc.2), using test clips and
then your own videos, and paste the copied reports here.

| | Test clips | My videos |
|---|---|---|
| Phone / Android | | |
| `h264_mediacodec` available | | |
| Encoder used | | |
| Per segment (ms) | | |
| Concat (ms) | | |
| Joined duration | | |
| Result | | |
