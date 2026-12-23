package com.tkforgeworks.reelsmith

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.MediaCodec
import android.media.MediaCodecList
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMetadataRetriever
import android.media.MediaMuxer
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import androidx.media3.common.C
import androidx.media3.common.MediaItem
import androidx.media3.common.MediaLibraryInfo
import androidx.media3.common.MimeTypes
import androidx.media3.common.audio.ChannelMixingAudioProcessor
import androidx.media3.common.audio.ChannelMixingMatrix
import androidx.media3.common.audio.SonicAudioProcessor
import androidx.media3.common.util.UnstableApi
import androidx.media3.effect.BitmapOverlay
import androidx.media3.effect.Crop
import androidx.media3.effect.FrameDropEffect
import androidx.media3.effect.OverlayEffect
import androidx.media3.effect.Presentation
import androidx.media3.effect.StaticOverlaySettings
import androidx.media3.effect.TextureOverlay
import androidx.media3.transformer.Composition
import androidx.media3.transformer.DefaultEncoderFactory
import androidx.media3.transformer.EditedMediaItem
import androidx.media3.transformer.EditedMediaItemSequence
import androidx.media3.transformer.Effects
import androidx.media3.transformer.ExportException
import androidx.media3.transformer.ExportResult
import androidx.media3.transformer.ProgressHolder
import androidx.media3.transformer.Transformer
import androidx.media3.transformer.VideoEncoderSettings
import com.google.common.collect.ImmutableList
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.nio.ByteBuffer
import java.util.concurrent.Executors

/**
 * The app's video engine, on Media3 Transformer: cuts one second from a clip
 * into a fixed-format segment, and joins segments into one video. Output is
 * H.264 + AAC in MP4, encoded with the phone's own MediaCodec encoder.
 *
 * Dart calls it over the `reelsmith/video` channel (lib/video/video_engine.dart).
 * Transformer runs on the main looper and calls back there, so each call
 * answers from its listener. One export runs at a time. Frames are read on a
 * thread of their own, because that is slow enough to freeze the screen.
 */
@UnstableApi
class VideoEngine(private val context: Context, messenger: BinaryMessenger) :
    MethodChannel.MethodCallHandler {

    private val channel = MethodChannel(messenger, "reelsmith/video")
    private var running: Export? = null
    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    /** The export under way, and the call waiting for it. */
    private class Export(
        val transformer: Transformer,
        val output: String,
        val result: MethodChannel.Result,
    )

    init {
        channel.setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "info" -> result.success(info())
                "probe" -> result.success(probe(call.arg("path")))
                "thumbnail" -> worker.execute {
                    try {
                        thumbnail(call)
                        main.post { result.success(null) }
                    } catch (e: Exception) {
                        main.post { result.error("THUMBNAIL", e.toString(), null) }
                    }
                }
                "sameLayout" -> worker.execute {
                    try {
                        val same = call.arg<List<String>>("paths").map(::layout).distinct().size <= 1
                        main.post { result.success(same) }
                    } catch (e: Exception) {
                        main.post { result.error("LAYOUT", e.toString(), null) }
                    }
                }
                "normalise" -> {
                    val upright = encodesUpright(call.arg("width"), call.arg("height"), call.arg("fps"))
                    export(result, upright) { normalise(call) }
                }
                "concat" -> export(result) { concat(call) }
                "imageToVideo" -> export(result) { imageToVideo(call) }
                "turn" -> worker.execute {
                    try {
                        turn(call.arg("source"), call.arg("output"))
                        main.post { result.success(null) }
                    } catch (e: Exception) {
                        main.post { result.error("TURN", e.toString(), null) }
                    }
                }
                "progress" -> result.success(progress())
                "cancel" -> {
                    cancel()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        } catch (e: Exception) {
            result.error("BAD_CALL", e.toString(), null)
        }
    }

    /** Media3 version and the phone's H.264 encoders. */
    private fun info(): Map<String, Any?> {
        val encoders = MediaCodecList(MediaCodecList.REGULAR_CODECS).codecInfos
            .filter { it.isEncoder && it.supportedTypes.any { t -> t == MimeTypes.VIDEO_H264 } }
            .map { codec ->
                val video = codec.getCapabilitiesForType(MimeTypes.VIDEO_H264).videoCapabilities
                mapOf(
                    "name" to codec.name,
                    "hardware" to if (Build.VERSION.SDK_INT >= 29) codec.isHardwareAccelerated else null,
                    "portrait1080p30" to video.areSizeAndRateSupported(1080, 1920, 30.0),
                )
            }
        return mapOf("media3" to MediaLibraryInfo.VERSION, "h264Encoders" to encoders)
    }

    private fun probe(path: String): Map<String, Any?> {
        val retriever = MediaMetadataRetriever()
        try {
            retriever.setDataSource(path)
            fun meta(key: Int) = retriever.extractMetadata(key)
            val durationMs = meta(MediaMetadataRetriever.METADATA_KEY_DURATION)?.toLongOrNull() ?: 0
            val frames = meta(MediaMetadataRetriever.METADATA_KEY_VIDEO_FRAME_COUNT)?.toLongOrNull()
            var videoMime: String? = null
            var audioMime: String? = null
            val extractor = MediaExtractor()
            try {
                extractor.setDataSource(path)
                for (i in 0 until extractor.trackCount) {
                    val mime = extractor.getTrackFormat(i).getString(MediaFormat.KEY_MIME) ?: continue
                    if (mime.startsWith("video/") && videoMime == null) videoMime = mime
                    if (mime.startsWith("audio/") && audioMime == null) audioMime = mime
                }
            } finally {
                extractor.release()
            }
            return mapOf(
                "durationMs" to durationMs,
                "width" to meta(MediaMetadataRetriever.METADATA_KEY_VIDEO_WIDTH)?.toIntOrNull(),
                "height" to meta(MediaMetadataRetriever.METADATA_KEY_VIDEO_HEIGHT)?.toIntOrNull(),
                "rotation" to meta(MediaMetadataRetriever.METADATA_KEY_VIDEO_ROTATION)?.toIntOrNull(),
                "frameRate" to if (frames != null && durationMs > 0) frames * 1000.0 / durationMs else null,
                "videoMime" to videoMime,
                "audioMime" to audioMime,
                "date" to meta(MediaMetadataRetriever.METADATA_KEY_DATE),
            )
        } finally {
            retriever.release()
        }
    }

    /** How a video's frames are stored: width, height and the rotate flag. */
    private fun layout(path: String): List<Int> {
        val extractor = MediaExtractor()
        try {
            extractor.setDataSource(path)
            val format = (0 until extractor.trackCount).map(extractor::getTrackFormat)
                .firstOrNull { it.getString(MediaFormat.KEY_MIME)?.startsWith("video/") == true }
                ?: throw IllegalArgumentException("no video in $path")
            return listOf(
                format.getInteger(MediaFormat.KEY_WIDTH),
                format.getInteger(MediaFormat.KEY_HEIGHT),
                format.getInteger(MediaFormat.KEY_ROTATION, 0),
            )
        } finally {
            extractor.release()
        }
    }

    /**
     * Whether the phone can encode frames of this size as they are. Without
     * that, Media3 stores portrait frames on their side with a rotate flag.
     * Media3 picks a hardware encoder when there is one, so those decide.
     */
    private fun encodesUpright(width: Int, height: Int, fps: Int): Boolean {
        val encoders = MediaCodecList(MediaCodecList.REGULAR_CODECS).codecInfos
            .filter { it.isEncoder && it.supportedTypes.any { t -> t == MimeTypes.VIDEO_H264 } }
        return encoders.filter { it.isHardwareAccelerated }.ifEmpty { encoders }.all {
            it.getCapabilitiesForType(MimeTypes.VIDEO_H264).videoCapabilities
                .areSizeAndRateSupported(width, height, fps.toDouble())
        }
    }

    /**
     * Writes the frame of `source` at `timeMs` to `output` as a JPEG, upright
     * and at most `maxSize` pixels on its longer side. Takes the nearest key
     * frame unless `exact`.
     */
    private fun thumbnail(call: MethodCall) {
        val maxSize: Int = call.arg("maxSize")
        val timeUs = call.arg<Number>("timeMs").toLong() * 1000
        val option = if (call.arg("exact")) {
            MediaMetadataRetriever.OPTION_CLOSEST
        } else {
            MediaMetadataRetriever.OPTION_CLOSEST_SYNC
        }
        val retriever = MediaMetadataRetriever()
        val frame = try {
            retriever.setDataSource(call.arg<String>("source"))
            retriever.getScaledFrameAtTime(timeUs, option, maxSize, maxSize)
        } finally {
            retriever.release()
        } ?: throw IllegalArgumentException("no frame to make a thumbnail from")
        File(call.arg<String>("output")).outputStream().use {
            check(frame.compress(Bitmap.CompressFormat.JPEG, 85, it)) { "JPEG was not written" }
        }
        frame.recycle()
    }

    /**
     * One second of `source` from `startMs`, scaled and cropped to fill
     * width x height, from the part of the picture in `crop` (left, top, right
     * and bottom as fractions of the upright picture) if there is one, at most `fps` (frames dropped, never added), with the
     * `stampPng` overlay, if there is one, in the bottom-right corner
     * `marginPx` from the edges. Audio is resampled to
     * 48 kHz stereo; a source without sound gets silence, so every segment
     * has the same tracks and formats.
     */
    private fun normalise(call: MethodCall): Pair<Composition, String> {
        val width: Int = call.arg("width")
        val height: Int = call.arg("height")
        val margin: Int = call.arg("marginPx")
        val startMs = (call.arg<Number>("startMs")).toLong()
        val media = MediaItem.Builder()
            .setUri(Uri.fromFile(File(call.arg<String>("source"))))
            .setClippingConfiguration(
                MediaItem.ClippingConfiguration.Builder()
                    .setStartPositionMs(startMs)
                    .setEndPositionMs(startMs + 1000)
                    .build(),
            )
            .build()
        val stamp = call.argument<String>("stampPng")?.let { path ->
            val png = BitmapFactory.decodeFile(path)
                ?: throw IllegalArgumentException("stamp PNG could not be read")
            BitmapOverlay.createStaticBitmapOverlay(
                png,
                StaticOverlaySettings.Builder()
                    .setOverlayFrameAnchor(1f, -1f)
                    .setBackgroundFrameAnchor(1f - 2f * margin / width, -1f + 2f * margin / height)
                    .build(),
            )
        }
        // Media3 measures from -1 to 1, with 1 at the top.
        val crop = call.argument<List<Double>>("crop")?.map { it.toFloat() }?.let { (left, top, right, bottom) ->
            Crop(2 * left - 1, 2 * right - 1, 1 - 2 * bottom, 1 - 2 * top)
        }
        val fps: Int = call.arg("fps")
        val item = EditedMediaItem.Builder(media)
            .setEffects(
                Effects(
                    audioTo48kStereo(),
                    listOfNotNull(
                        // EditedMediaItem.setFrameRate didn't cap a 60 fps clip
                        // on the test phone (rc.5); this drop effect does.
                        FrameDropEffect.createDefaultFrameDropEffect(fps.toFloat()),
                        crop,
                        Presentation.createForWidthAndHeight(
                            width, height, Presentation.LAYOUT_SCALE_TO_FIT_WITH_CROP,
                        ),
                        stamp?.let { OverlayEffect(ImmutableList.of<TextureOverlay>(it)) },
                    ),
                ),
            )
            .build()
        val sequence = EditedMediaItemSequence.Builder(
            setOf(C.TRACK_TYPE_AUDIO, C.TRACK_TYPE_VIDEO),
        ).addItem(item).build()
        val composition = Composition.Builder(sequence)
            .setHdrMode(Composition.HDR_MODE_TONE_MAP_HDR_TO_SDR_USING_OPEN_GL)
            .build()
        return composition to call.arg("output")
    }

    /**
     * Joins `segments` in order; with `transmux`, without re-encoding. The
     * copy keeps only the first segment's rotate flag, so all of them must
     * have the same layout.
     */
    private fun concat(call: MethodCall): Pair<Composition, String> {
        val transmux: Boolean = call.arg("transmux")
        val items = call.arg<List<String>>("segments").map {
            EditedMediaItem.Builder(MediaItem.fromUri(Uri.fromFile(File(it)))).build()
        }
        val composition = Composition.Builder(EditedMediaItemSequence.Builder(items).build())
            .setTransmuxVideo(transmux)
            .setTransmuxAudio(transmux)
            .build()
        return composition to call.arg("output")
    }

    /** A video of the still `image` for `durationMs` at `fps`, no sound. */
    private fun imageToVideo(call: MethodCall): Pair<Composition, String> {
        val media = MediaItem.Builder()
            .setUri(Uri.fromFile(File(call.arg<String>("image"))))
            .setImageDurationMs((call.arg<Number>("durationMs")).toLong())
            .build()
        val item = EditedMediaItem.Builder(media).setFrameRate(call.arg("fps")).build()
        return Composition.Builder(EditedMediaItemSequence.Builder(item).build()).build() to
            call.arg("output")
    }

    /**
     * Copies the picture of `source`, without its sound, with the rotate flag
     * turned half way round. For tests; Transformer would encode it again.
     */
    private fun turn(source: String, output: String) {
        val extractor = MediaExtractor()
        val muxer = MediaMuxer(output, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
        try {
            extractor.setDataSource(source)
            val index = (0 until extractor.trackCount).first {
                extractor.getTrackFormat(it).getString(MediaFormat.KEY_MIME)?.startsWith("video/") == true
            }
            extractor.selectTrack(index)
            val format = extractor.getTrackFormat(index)
            muxer.setOrientationHint((format.getInteger(MediaFormat.KEY_ROTATION, 0) + 180) % 360)
            val track = muxer.addTrack(format)
            muxer.start()
            val buffer = ByteBuffer.allocate(4 * 1024 * 1024)
            val info = MediaCodec.BufferInfo()
            while (true) {
                val size = extractor.readSampleData(buffer, 0)
                if (size < 0) break
                val key = extractor.sampleFlags and MediaExtractor.SAMPLE_FLAG_SYNC != 0
                info.set(0, size, extractor.sampleTime, if (key) MediaCodec.BUFFER_FLAG_KEY_FRAME else 0)
                muxer.writeSampleData(track, buffer, info)
                extractor.advance()
            }
            muxer.stop()
        } finally {
            muxer.release()
            extractor.release()
        }
    }

    private fun audioTo48kStereo() = listOf(
        SonicAudioProcessor().apply { setOutputSampleRateHz(48_000) },
        ChannelMixingAudioProcessor().apply {
            putChannelMixingMatrix(ChannelMixingMatrix.createForConstantGain(1, 2))
            putChannelMixingMatrix(ChannelMixingMatrix.createForConstantGain(2, 2))
        },
    )

    /**
     * Runs one export and answers `result` from its listener. With `upright`,
     * frames are stored the way they're shown, without a rotate flag.
     */
    private fun export(
        result: MethodChannel.Result,
        upright: Boolean = false,
        build: () -> Pair<Composition, String>,
    ) {
        if (running != null) {
            result.error("BUSY", "another export is running", null)
            return
        }
        val (composition, output) = build()
        File(output).delete()
        val started = SystemClock.elapsedRealtime()
        val transformer = buildTransformer(result, started, upright)
        running = Export(transformer, output, result)
        try {
            transformer.start(composition, output)
        } catch (e: Exception) {
            running = null
            result.error("START_FAILED", causes(e), null)
        }
    }

    /** How far the running export is, from 0 to 1, or null if not known. */
    private fun progress(): Double? {
        val holder = ProgressHolder()
        val state = running?.transformer?.getProgress(holder)
        return if (state == Transformer.PROGRESS_STATE_AVAILABLE) holder.progress / 100.0 else null
    }

    /**
     * Stops the running export, if any, and removes its unfinished file.
     * Transformer doesn't call its listener for this, so the waiting call is
     * answered here.
     */
    private fun cancel() {
        val export = running ?: return
        running = null
        try {
            export.transformer.cancel()
        } finally {
            File(export.output).delete()
            export.result.error("CANCELLED", "the export was cancelled", null)
        }
    }

    private fun buildTransformer(result: MethodChannel.Result, started: Long, upright: Boolean) =
        Transformer.Builder(context)
            .setVideoMimeType(MimeTypes.VIDEO_H264)
            .setAudioMimeType(MimeTypes.AUDIO_AAC)
            // Otherwise Media3 keeps the source's flag, which differs between
            // the front and back cameras.
            .setPortraitEncodingEnabled(upright)
            .setEncoderFactory(
                DefaultEncoderFactory.Builder(context)
                    .setRequestedVideoEncoderSettings(
                        VideoEncoderSettings.Builder().setBitrate(8_000_000).build(),
                    )
                    .build(),
            )
            .addListener(object : Transformer.Listener {
                override fun onCompleted(composition: Composition, exportResult: ExportResult) {
                    // A cancelled export has had its answer.
                    if (running?.result !== result) return
                    running = null
                    result.success(describe(exportResult, SystemClock.elapsedRealtime() - started))
                }

                override fun onError(
                    composition: Composition,
                    exportResult: ExportResult,
                    exportException: ExportException,
                ) {
                    if (running?.result !== result) return
                    running = null
                    result.error(
                        exportException.errorCodeName,
                        causes(exportException),
                        describe(exportResult, SystemClock.elapsedRealtime() - started),
                    )
                }
            })
            .build()

    private fun describe(r: ExportResult, elapsedMs: Long) = mapOf(
        "elapsedMs" to elapsedMs,
        "durationMs" to r.approximateDurationMs,
        "width" to r.width,
        "height" to r.height,
        "frames" to r.videoFrameCount,
        "videoMime" to r.videoMimeType,
        "videoEncoder" to r.videoEncoderName,
        "audioMime" to r.audioMimeType,
        "audioEncoder" to r.audioEncoderName,
        "sampleRate" to r.sampleRate,
        "channels" to r.channelCount,
        "bytes" to r.fileSizeBytes,
    )

    /** The exception and every cause, so the report shows the root error. */
    private fun causes(e: Throwable): String =
        generateSequence(e) { it.cause }.take(6).joinToString("\n  caused by ") { it.toString() }
}

internal fun <T> MethodCall.arg(name: String): T =
    argument<T>(name) ?: throw IllegalArgumentException("missing argument $name")
