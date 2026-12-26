package com.tkforgeworks.reelsmith

import android.content.ContentValues
import android.content.Context
import android.net.Uri
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException
import java.util.concurrent.Executors

/**
 * Copies videos into a folder under Movies, which gallery apps show as an
 * album, and removes them again. Works through MediaStore, which
 * needs no permission for the app's own files from Android 10 (minSdk 29).
 *
 * Dart calls it over the `reelsmith/gallery` channel (lib/clips/gallery.dart).
 * File work runs on its own thread; answers go back on the main thread.
 */
class Gallery(context: Context, messenger: BinaryMessenger) : MethodChannel.MethodCallHandler {

    private val resolver = context.contentResolver
    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    init {
        MethodChannel(messenger, "reelsmith/gallery").setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val action: () -> Any = when (call.method) {
            "saveVideo" -> { ->
                saveVideo(File(call.arg<String>("path")), call.arg("name"), call.arg("album"))
            }
            "delete" -> { -> delete(Uri.parse(call.arg("uri")), call.arg("name")) }
            "exists" -> { -> exists(Uri.parse(call.arg("uri"))) }
            else -> return result.notImplemented()
        }
        worker.execute {
            try {
                val value = action()
                main.post { result.success(value) }
            } catch (e: Exception) {
                main.post { result.error("GALLERY", e.toString(), null) }
            }
        }
    }

    private fun saveVideo(file: File, name: String, album: String): String {
        val values = ContentValues().apply {
            put(MediaStore.Video.Media.DISPLAY_NAME, name)
            put(MediaStore.Video.Media.MIME_TYPE, "video/mp4")
            put(MediaStore.Video.Media.RELATIVE_PATH, "${Environment.DIRECTORY_MOVIES}/$album")
            // Hidden from other apps until the copy is complete.
            put(MediaStore.Video.Media.IS_PENDING, 1)
        }
        val videos = MediaStore.Video.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
        val uri = resolver.insert(videos, values) ?: throw IOException("MediaStore refused $name")
        try {
            val output = resolver.openOutputStream(uri) ?: throw IOException("could not open $uri")
            output.use { out -> file.inputStream().use { it.copyTo(out) } }
            values.clear()
            values.put(MediaStore.Video.Media.IS_PENDING, 0)
            resolver.update(uri, values, null, null)
        } catch (e: Exception) {
            resolver.delete(uri, null, null)
            throw e
        }
        return uri.toString()
    }

    /**
     * The name has to match too: after a restore to another phone, the same
     * URI can point at a different video.
     */
    private fun delete(uri: Uri, name: String): Boolean = try {
        resolver.delete(uri, "${MediaStore.Video.Media.DISPLAY_NAME} = ?", arrayOf(name)) > 0
    } catch (_: SecurityException) {
        // Not ours any more: a reinstalled app doesn't own its old files.
        false
    }

    private fun exists(uri: Uri): Boolean =
        resolver.query(uri, arrayOf(MediaStore.Video.Media._ID), null, null, null)
            ?.use { it.moveToFirst() } ?: false
}
