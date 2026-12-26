# Video engine (REEL-3 spike)

Reelsmith keeps one second of each day's clip and joins the seconds into one
video. This spike picks the library that does that work and checks it on a
real phone before any screens are built on top of it.

**Decision:** [Media3 Transformer](https://developer.android.com/media/media3/transformer),
Android's own media-editing library. FFmpeg was tried first and dropped:
see [Why not FFmpeg](#why-not-ffmpeg).

## Media3 Transformer

- **Version:** `androidx.media3` 1.9.2 (`android/app/build.gradle.kts`).
  It must match the version the `video_player` plugin uses for ExoPlayer,
  because Media3 modules can't be mixed across versions. When
  `video_player_android` moves to a new Media3 version, move
  `media3Version` with it.
- **Licence:** Apache-2.0, like the app. No extra licence obligations beyond
  listing it on the licence screen.
- **Encoder:** the phone's own MediaCodec H.264 encoder, picked and set up
  by Media3 (with its fallback to supported settings). Output is H.264 + AAC
  in MP4, which plays everywhere, iPhones included.
- **Code:** `android/app/src/main/kotlin/.../VideoEngine.kt`, called from
  Dart through `lib/video/video_engine.dart` (`reelsmith/video` channel).
  There's no maintained Flutter plugin for Transformer, so the app has its
  own thin channel.

### Per-day segment (`normalise`)

One `EditedMediaItem`:

- **Trim:** `ClippingConfiguration` from `startMs` to `startMs + 1000`.
  `startMs` is the middle of the clip for now; the pick-the-second screen
  (REEL-5) will set it later.
- **Frame:** `Presentation.createForWidthAndHeight(1080, 1920,
  LAYOUT_SCALE_TO_FIT_WITH_CROP)`, so landscape clips are centre-cropped to
  portrait. The rotation flag phones put on clips is applied first.
- **Frame rate:** at most 30 fps, with `FrameDropEffect`. 60 fps clips drop
  to 30; 24 and 15 fps clips keep their rate, because Media3 never adds
  frames. The joined MP4 plays mixed rates fine (rc.5). `setFrameRate(30)`
  alone didn't cap a 60 fps clip on the test phone.
- **Orientation:** Media3 stores portrait output as a 1920×1080 frame with a
  90° rotate flag, like the phone's camera does. Players show it as
  1080×1920. Checks must use the size after rotation (`VideoProbe.displayWidth`).
  **Changed in REEL-39:** Media3 keeps the source's flag, which is 270° for
  some front cameras, and a copied join shows those clips upside down. Clips
  are now stored upright without a flag where the encoder supports it.
- **Date stamp:** a PNG drawn with Flutter's canvas, placed with
  `BitmapOverlay` and `StaticOverlaySettings`, 32 px from the bottom-right
  corner.
- **Audio:** resampled to 48 kHz stereo (`SonicAudioProcessor` and
  `ChannelMixingAudioProcessor`). The sequence is built with audio and video
  track types, so a clip without sound gets silence. Every segment ends up
  with the same tracks and formats.
- **HDR:** phones often record HDR. It's tone-mapped to SDR with OpenGL,
  because H.264 output is SDR.

### Joining (`concat`)

All segments go in one `EditedMediaItemSequence`, with `setTransmuxVideo`
and `setTransmuxAudio`, so they're copied without re-encoding. That works
because every segment has the same format. If copying fails, the spike tries
again with re-encoding and says so in the report. Clips whose stored size or rotate
flag differ are never copied (REEL-39).

## The on-phone check

The app currently opens on the test screen (`lib/spike/`), which writes a
report and can share it (and the joined video) through Android's share sheet:

1. Phone, Android version, Media3 version, and every H.264 encoder on the
   phone, marked hardware or software and whether it supports 1080×1920 at
   30 fps.
2. **Run with test clips:** three silent clips made from still test cards
   (1920×1080 @ 30, 1280×720 @ 24, 1080×1920 @ 60). **Run with my videos:**
   up to five picked videos.
3. Each source is probed, normalised, and the result described: duration,
   size, frames, the encoder Media3 used, audio format, file size and time.
4. The segments are joined. Every segment must be one second of 1080×1920
   H.264 with 48 kHz stereo AAC, and the joined video must last one second
   per segment and keep every frame; anything else is a `CHECK FAILED` line.
   The report ends with `RESULT: PASS` or `FAIL`. A pass also says whether every segment used a hardware H.264
   encoder and whether the join had to re-encode.

## Results on a real phone

Test phone: Google Pixel 10 Pro Fold, Android 17 (SDK 37), build
CP3A.261005.005.

### rc.5 (Media3 1.9.2)

The phone has one hardware H.264 encoder, `c2.google.avc.encoder`, and two
software ones. Media3 used the hardware one for every clip.

| | Test clips | My videos |
|---|---|---|
| Sources | 3 silent test cards (1920×1080@30, 1280×720@24, 1080×1920@60) | 4× 1080p HEVC (three portrait), one 200×172 H.264 @ 15 fps without sound |
| Per segment | 593–669 ms | 558–822 ms |
| Join (copied, no re-encode) | 149 ms, 3.01 s, 114 frames (all kept) | 310 ms, 5.14 s, 135 frames (all kept) |
| Audio | 48 kHz stereo AAC, silence added | 48 kHz stereo AAC, silence added to the silent clip |
| Total run | 4.2 s | 4.2 s |
| Report | FAIL, see below | FAIL, see below |

The joined videos looked right on the phone: upright, stamp bottom-right,
landscape cards cropped, no glitches. Both FAILs were the check, not the
video: it compared the stored 1920×1080 frame to 1080×1920 without taking
the rotate flag into account. rc.6 fixes the check, caps 60 fps clips with
`FrameDropEffect`, and stamps each segment with its own date so the
per-segment overlay is visible.

### rc.6: PASS

Both runs end in `RESULT: PASS, hardware H.264`, all on
`c2.google.avc.encoder`.

| | Test clips | My videos |
|---|---|---|
| Sources | the same 3 test cards | 2× 1080p HEVC, 1024×576 H.264 (portrait), two ~200×112 H.264 at 10 and 15 fps without sound |
| Per segment | 621–726 ms | 618–827 ms |
| 60 fps clip | dropped to 30 frames | none picked |
| Join (copied) | 168 ms, 3.01 s, 82 frames (all kept) | 294 ms, 5.10 s, 110 frames (all kept) |
| Total run | 4.6 s | 4.7 s |

`FrameDropEffect` keeps one frame fewer than the source rate in a one-second
clip (29 from 30, 23 from 24, 9 from 10), because the trimmed second ends
just before the last frame. It isn't visible, so it's left as is.

**Conclusion:** Media3 Transformer does everything the app needs on the test
phone, with the hardware encoder, in under a second per day. A 30-day video
should take seconds to join.

## Why not FFmpeg

rc.2 to rc.4 used FFmpeg through `ffmpeg_kit_flutter_new_min` 5.0.0
(FFmpegKit 8.0.0, FFmpeg n9.1, LGPL build). Trimming, cropping, the overlay
and stream-copy joining all worked, but FFmpeg's hardware H.264 encoder
(`h264_mediacodec`) never did on the test phone:

- **rc.3:** the encoder failed on the first frame with
  `java.lang.IllegalStateException: Invalid to call at Released state`. The
  phone's encoder had shut down before FFmpeg sent it a frame.
- **rc.4:** eight variants, each changing one thing: `nv12` input,
  landscape 1920×1080, 720×1280, `-bitrate_mode cbr`, `-profile:v
  baseline`, and the NDK MediaCodec API (`-ndk_codec 1`, which failed with
  `stop failed, -10000`). All eight failed the same way. The report kept
  only the last log lines, so the root error wasn't captured.

So every run fell back to FFmpeg's software `mpeg4` encoder. It was fast
enough: 0.6–1.1 s per segment, and under 0.1 s to join with stream copy.
But MPEG-4 Part 2 at 1080×1920 doesn't play on iPhones and in some apps, and
the videos are meant to be shared.

| FFmpeg run | Sources | Hardware H.264 | Per segment (`mpeg4`) | Join | Result |
|---|---|---|---|---|---|
| rc.3 test clips | 3 synthetic | failed | 566–716 ms | 47 ms, 3.021 s | pass on `mpeg4` |
| rc.3 my videos | 4× 1080p HEVC (variable rate) + 200×172 H.264 without sound | failed | 573–1063 ms | 88 ms, 5.021 s | pass on `mpeg4` |
| rc.4 test clips | 3 synthetic | all 8 variants failed | 591–676 ms | 58 ms | pass on `mpeg4` |
| rc.4 my videos | same 5 | all 8 variants failed | 605–1073 ms | 88 ms | pass on `mpeg4` |

Switching to Media3 also took the arm64 release APK from 66.2 MB to 17.4 MB,
and removed the LGPL obligations that came with FFmpeg.
