package com.wonjongseo.puzmori

import android.Manifest
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import java.util.Calendar

/** Opt-in local reminder. No exact-alarm permission or network service. */
class DailyReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        if (!prefs.getBoolean("enabled", false)) return
        if (intent.action == ACTION) {
            val allowed = Build.VERSION.SDK_INT < 33 ||
                context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
            val notifications = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (allowed && notifications.areNotificationsEnabled()) {
                if (Build.VERSION.SDK_INT >= 26) {
                    notifications.createNotificationChannel(NotificationChannel(CHANNEL, "Puzmori", NotificationManager.IMPORTANCE_DEFAULT))
                }
                val launch = Intent(context, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
                val click = PendingIntent.getActivity(context, 606, launch, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
                val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(context, CHANNEL) else Notification.Builder(context)
                notifications.notify(606, builder
                    .setSmallIcon(android.R.drawable.ic_dialog_info)
                    .setContentTitle(prefs.getString("title", "Puzmori"))
                    .setContentText(prefs.getString("body", "Your daily puzzles are ready."))
                    .setAutoCancel(true)
                    .setContentIntent(click)
                    .build())
            }
        }
        schedule(context)
    }

    companion object {
        private const val PREFS = "puzmori_daily_reminder"
        private const val ACTION = "com.wonjongseo.puzmori.DAILY_REMINDER"
        private const val CHANNEL = "daily_puzzles"

        private fun alarm(context: Context): PendingIntent =
            PendingIntent.getBroadcast(context, 606,
                Intent(context, DailyReminderReceiver::class.java).setAction(ACTION),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)

        fun configure(context: Context, enabled: Boolean, title: String, body: String): Boolean {
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
                .putBoolean("enabled", enabled).putString("title", title).putString("body", body).apply()
            val manager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            manager.cancel(alarm(context))
            if (enabled) schedule(context)
            else (context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).cancel(606)
            return true
        }

        fun schedule(context: Context) {
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            if (!prefs.getBoolean("enabled", false)) return
            val next = Calendar.getInstance().apply {
                set(Calendar.HOUR_OF_DAY, 19)
                set(Calendar.MINUTE, 0)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
                if (timeInMillis <= System.currentTimeMillis()) add(Calendar.DAY_OF_YEAR, 1)
            }
            val manager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            manager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next.timeInMillis, alarm(context))
        }
    }
}
