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

If `h264_mediacodec` doesn't work on a phone, the spike switches to FFmpeg's
built-in `mpeg4` encoder (`-c:v mpeg4 -q:v 3`). It's software-only, LGPL,
and present in every build. It's fast enough (about 0.6–1 s per segment on
the test phone), and the segments still join with stream copy.

The catch is playback. MPEG-4 Part 2 at 1080×1920 plays on Android and
desktop players, but iPhones and some apps only play it at small sizes. A
video meant to be shared needs H.264, so `mpeg4` is a fallback, not the plan.

The spike never mixes encoders within one video. If the chosen encoder fails
on any clip, every clip is encoded again with the next one.

## Hardware encoder matrix (rc.4)

On rc.3, `h264_mediacodec` failed on the first frame on the test phone with
`java.lang.IllegalStateException: Invalid to call at Released state`. That
means the encoder turned down its configuration and FFmpeg only found out on
the first frame. From rc.4, the spike encodes one second of a synthetic clip
with each of these variants before the main run, and uses the first portrait
variant that works:

| Id | Changes from A |
|---|---|
| A | none: `yuv420p`, 1080×1920, 8 Mbit/s (the rc.3 setup) |
| B | `nv12` input |
| C | `nv12`, landscape 1920×1080 (checks whether portrait is the problem) |
| D | `nv12`, 720×1280 |
| E | `nv12`, `-bitrate_mode cbr` |
| F | `nv12`, `-profile:v baseline` |
| G | `nv12`, `-ndk_codec 1` (Android's NDK MediaCodec instead of the Java one) |
| H | `yuv420p`, `-ndk_codec 1` |

If none of them work, the next step is to make the final video's H.264 with
Android's own Media3 Transformer instead of FFmpeg, and keep FFmpeg for the
per-day segments.

## Results on a real phone

### rc.3 (FFmpegKit 8.0.0, FFmpeg n9.1, Android build CP3A.261005.005)

| | Test clips | My videos |
|---|---|---|
| Sources | 3 synthetic (1920×1080@30, 1280×720@24, 1080×1920@60) | 5 picked: four 1080p HEVC with variable frame rate, one 200×172 H.264 without sound |
| `h264_mediacodec` in the build | yes | yes |
| `--enable-gpl` | absent | absent |
| Hardware encode | failed (`Released state`) | failed (`Released state`) |
| Encoder used | `mpeg4` | `mpeg4` |
| Per segment | 566–716 ms | 573–1063 ms |
| Concat (stream copy) | 47 ms | 88 ms |
| Joined | 3.021 s, 1080×1920, AAC | 5.021 s, 1080×1920, AAC |
| Total run | 8.6 s (with making the sources) | 6.8 s |
| Result | PASS | PASS |

The clip without sound got silent AAC and joined cleanly.

### rc.4

Shared from the app's report button; to be filled in.
