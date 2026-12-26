package com.tkforgeworks.reelsmith

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import java.time.LocalDate
import java.time.ZonedDateTime

/**
 * The daily reminder to film. The time and the last filmed day are kept here,
 * outside Flutter, so the reminder works while the app is closed and after a
 * restart of the phone.
 *
 * It uses approximate alarms, which need no permission: usually within ten
 * minutes, at most about an hour late on a phone that lies still.
 */
class Reminder(private val context: Context) {
    private val prefs = context.getSharedPreferences("reminder", Context.MODE_PRIVATE)
    private val alarms = context.getSystemService(AlarmManager::class.java)
    private val notifications = context.getSystemService(NotificationManager::class.java)

    /** Reminds every day at [minutes] after midnight, or never when null. */
    fun set(minutes: Int?) {
        prefs.edit().putInt(MINUTES, minutes ?: OFF).apply()
        schedule()
        if (minutes == null) notifications.cancel(NOTIFICATION)
    }

    /** [day] (`YYYY-MM-DD`) has a clip and needs no reminder; null when today has none. */
    fun setFilmed(day: String?) {
        prefs.edit().putString(FILMED, day).apply()
        if (day != null) notifications.cancel(NOTIFICATION)
    }

    /** Sets the next alarm in the phone's current time zone, replacing the last. */
    fun schedule() {
        val prompt = alarm(PROMPT)
        val idle = alarm(IDLE)
        alarms.cancel(prompt)
        alarms.cancel(idle)
        val minutes = prefs.getInt(MINUTES, OFF)
        if (minutes == OFF) return
        val at = nextReminder(ZonedDateTime.now(), minutes).toInstant().toEpochMilli()
        // The first is prompt but waits while the phone sleeps deeply; the
        // second gets through then. Whichever comes first replaces both.
        alarms.setWindow(AlarmManager.RTC_WAKEUP, at, TEN_MINUTES, prompt)
        alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, idle)
    }

    fun remind() {
        schedule()
        if (prefs.getString(FILMED, null) == LocalDate.now().toString()) return
        notifications.createNotificationChannel(
            NotificationChannel(
                CHANNEL, "Daily reminder", NotificationManager.IMPORTANCE_DEFAULT,
            ),
        )
        val open = Intent(context, MainActivity::class.java)
            .putExtra(EXTRA_FILM, true)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        // Does nothing when notifications aren't allowed.
        notifications.notify(
            NOTIFICATION,
            Notification.Builder(context, CHANNEL)
                .setSmallIcon(R.drawable.ic_reminder)
                .setColor(context.getColor(R.color.brand))
                .setContentTitle("Film today’s second")
                .setContentText("Today has no clip yet.")
                .setContentIntent(PendingIntent.getActivity(context, 0, open, FLAGS))
                .setAutoCancel(true)
                .build(),
        )
    }

    private fun alarm(request: Int) = PendingIntent.getBroadcast(
        context,
        request,
        Intent(context, ReminderReceiver::class.java).setAction(ACTION_REMIND),
        FLAGS,
    )

    companion object {
        const val ACTION_REMIND = "com.tkforgeworks.reelsmith.REMIND"

        /** On the intent that opens the app from the reminder. */
        const val EXTRA_FILM = "film"

        private const val MINUTES = "minutes"
        private const val FILMED = "filmed"
        private const val OFF = -1
        private const val CHANNEL = "reminder"
        private const val NOTIFICATION = 1
        private const val PROMPT = 1
        private const val IDLE = 2
        private const val TEN_MINUTES = 10 * 60 * 1000L
        private const val FLAGS =
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
    }
}

/** The first time after [now] that is [minutes] after midnight on the clock. */
internal fun nextReminder(now: ZonedDateTime, minutes: Int): ZonedDateTime {
    fun on(day: LocalDate) = day.atTime(minutes / 60, minutes % 60).atZone(now.zone)
    val today = on(now.toLocalDate())
    return if (today.isAfter(now)) today else on(now.toLocalDate().plusDays(1))
}

/**
 * Shows the reminder when its alarm goes off. Android forgets alarms on a
 * restart, and a changed clock or time zone moves them, so it sets them again
 * after those too.
 */
class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val reminder = Reminder(context.applicationContext)
        if (intent.action == Reminder.ACTION_REMIND) reminder.remind() else reminder.schedule()
    }
}
