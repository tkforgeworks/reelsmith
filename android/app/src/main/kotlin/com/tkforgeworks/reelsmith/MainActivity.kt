package com.tkforgeworks.reelsmith

import android.content.Intent
import android.os.Bundle
import android.view.WindowManager
import androidx.media3.common.util.UnstableApi
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var reminderChannel: MethodChannel? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        // Android restores the activity with the intent it was first opened
        // with, so an earlier tap on the reminder would count again.
        if (savedInstanceState != null) intent.removeExtra(Reminder.EXTRA_FILM)
        super.onCreate(savedInstanceState)
    }

    @UnstableApi
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        VideoEngine(applicationContext, messenger)
        Gallery(applicationContext, messenger)
        MethodChannel(messenger, "reelsmith/screen").setMethodCallHandler { call, result ->
            if (call.method != "keepOn") return@setMethodCallHandler result.notImplemented()
            if (call.arguments == true) {
                window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
            } else {
                window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
            }
            result.success(null)
        }
        val reminder = Reminder(applicationContext)
        reminderChannel = MethodChannel(messenger, "reelsmith/reminder").apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "set" -> {
                        reminder.set(call.arguments as Int?)
                        result.success(null)
                    }
                    "setFilmed" -> {
                        reminder.setFilmed(call.arguments as String?)
                        result.success(null)
                    }
                    "takeTap" -> result.success(takeTap())
                    else -> result.notImplemented()
                }
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        if (intent.getBooleanExtra(Reminder.EXTRA_FILM, false)) {
            reminderChannel?.invokeMethod("tapped", null)
        }
    }

    /** Whether the app was opened from the reminder; true once per tap. */
    private fun takeTap(): Boolean {
        // Opening the app from the recent apps repeats its last intent.
        val old = intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0
        val tapped = !old && intent.getBooleanExtra(Reminder.EXTRA_FILM, false)
        intent.removeExtra(Reminder.EXTRA_FILM)
        return tapped
    }
}
