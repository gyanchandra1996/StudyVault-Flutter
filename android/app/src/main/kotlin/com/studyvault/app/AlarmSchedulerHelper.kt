package com.studyvault.app

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.os.Build

object AlarmSchedulerHelper {

    fun ensureChannels(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        if (nm.getNotificationChannel(AlarmConstants.CHANNEL_ALARMS) == null) {
            val alarmChannel = NotificationChannel(
                AlarmConstants.CHANNEL_ALARMS,
                "SmartDesk Alarms",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "Full-background study alarms with Stop & Snooze controls"
                enableVibration(true)
                setSound(
                    null,
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_ALARM)
                        .build()
                )
            }
            nm.createNotificationChannel(alarmChannel)
        }

        if (nm.getNotificationChannel(AlarmConstants.CHANNEL_REMINDERS) == null) {
            val reminderChannel = NotificationChannel(
                AlarmConstants.CHANNEL_REMINDERS,
                "SmartDesk Study Reminders",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "Scheduled task reminders with quick action controls"
                enableVibration(true)
            }
            nm.createNotificationChannel(reminderChannel)
        }

        if (nm.getNotificationChannel(AlarmConstants.CHANNEL_RECORDING) == null) {
            val recChannel = NotificationChannel(
                AlarmConstants.CHANNEL_RECORDING,
                "SmartDesk Audio Recorder",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Ongoing audio recording status"
            }
            nm.createNotificationChannel(recChannel)
        }
    }

    fun canScheduleExactAlarms(context: Context): Boolean {
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            am.canScheduleExactAlarms()
        } else {
            true
        }
    }

    private fun buildTriggerPendingIntent(
        context: Context,
        itemId: String,
        isAlarm: Boolean,
        notifId: Int,
        title: String,
        body: String,
        ringtoneUri: String,
        volume: Float,
        vibrate: Boolean,
        snoozeMinutes: Int,
        category: String
    ): PendingIntent {
        val intent = Intent(context, AlarmTriggerReceiver::class.java).apply {
            action = AlarmConstants.ACTION_TRIGGER_ALARM
            putExtra(AlarmConstants.EXTRA_ITEM_ID, itemId)
            putExtra(AlarmConstants.EXTRA_IS_ALARM, isAlarm)
            putExtra(AlarmConstants.EXTRA_NOTIF_ID, notifId)
            putExtra(AlarmConstants.EXTRA_TITLE, title)
            putExtra(AlarmConstants.EXTRA_BODY, body)
            putExtra(AlarmConstants.EXTRA_RINGTONE_URI, ringtoneUri)
            putExtra(AlarmConstants.EXTRA_VOLUME, volume)
            putExtra(AlarmConstants.EXTRA_VIBRATE, vibrate)
            putExtra(AlarmConstants.EXTRA_SNOOZE_MINUTES, snoozeMinutes)
            putExtra(AlarmConstants.EXTRA_CATEGORY, category)
        }
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
        return PendingIntent.getBroadcast(context, notifId, intent, flags)
    }

    fun scheduleNativeTrigger(
        context: Context,
        triggerAtMs: Long,
        itemId: String,
        isAlarm: Boolean,
        notifId: Int,
        title: String,
        body: String,
        ringtoneUri: String = "default",
        volume: Float = 0.85f,
        vibrate: Boolean = true,
        snoozeMinutes: Int = 5,
        category: String = "Study"
    ): Boolean {
        if (triggerAtMs <= System.currentTimeMillis() - 1000L) return false
        ensureChannels(context)
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pi = buildTriggerPendingIntent(
            context, itemId, isAlarm, notifId, title, body, ringtoneUri, volume, vibrate, snoozeMinutes, category
        )

        return try {
            if (isAlarm && canScheduleExactAlarms(context)) {
                val showIntent = Intent(context, MainActivity::class.java)
                val showFlags = PendingIntent.FLAG_UPDATE_CURRENT or
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
                val showPi = PendingIntent.getActivity(context, notifId + 100000, showIntent, showFlags)
                am.setAlarmClock(AlarmManager.AlarmClockInfo(triggerAtMs, showPi), pi)
            } else if (canScheduleExactAlarms(context)) {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMs, pi)
                } else {
                    am.setExact(AlarmManager.RTC_WAKEUP, triggerAtMs, pi)
                }
            } else {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMs, pi)
                } else {
                    am.set(AlarmManager.RTC_WAKEUP, triggerAtMs, pi)
                }
            }
            true
        } catch (_: SecurityException) {
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMs, pi)
                } else {
                    am.set(AlarmManager.RTC_WAKEUP, triggerAtMs, pi)
                }
                true
            } catch (_: Exception) {
                false
            }
        } catch (_: Exception) {
            false
        }
    }

    fun cancelScheduled(context: Context, itemId: String, isAlarm: Boolean, notifId: Int) {
        try {
            val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val intent = Intent(context, AlarmTriggerReceiver::class.java).apply {
                action = AlarmConstants.ACTION_TRIGGER_ALARM
                putExtra(AlarmConstants.EXTRA_ITEM_ID, itemId)
                putExtra(AlarmConstants.EXTRA_IS_ALARM, isAlarm)
            }
            val flags = PendingIntent.FLAG_NO_CREATE or
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
            val pi = PendingIntent.getBroadcast(context, notifId, intent, flags)
            if (pi != null) {
                am.cancel(pi)
                pi.cancel()
            }
        } catch (_: Exception) {}

        try {
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.cancel(notifId)
        } catch (_: Exception) {}
    }

    fun rescheduleAllFromDb(context: Context) {
        ensureChannels(context)
        val now = System.currentTimeMillis()
        val alarms = AlarmDbHelper.readEnabledAlarms(context)
        for (alarm in alarms) {
            val triggerMs = AlarmDbHelper.computeNextAlarmTriggerMs(alarm, now)
            if (triggerMs != null && triggerMs > now) {
                scheduleNativeTrigger(
                    context = context,
                    triggerAtMs = triggerMs,
                    itemId = alarm.id,
                    isAlarm = true,
                    notifId = alarm.notifId,
                    title = alarm.label,
                    body = "SmartDesk Alarm • Tap to manage",
                    ringtoneUri = alarm.ringtoneUri,
                    volume = alarm.volume,
                    vibrate = alarm.vibrate,
                    snoozeMinutes = alarm.snoozeMinutes,
                    category = "Alarm"
                )
            }
        }

        val reminders = AlarmDbHelper.readActiveReminders(context)
        for (r in reminders) {
            val schedMs = AlarmDbHelper.parseIsoToMillis(r.scheduledAtIso) ?: continue
            val nextMs = if (schedMs > now) schedMs else AlarmDbHelper.computeNextReminderOccurrenceMs(r, now)
            if (nextMs != null && nextMs > now) {
                scheduleNativeTrigger(
                    context = context,
                    triggerAtMs = nextMs,
                    itemId = r.id,
                    isAlarm = false,
                    notifId = r.notifId,
                    title = r.title,
                    body = if (r.note.isNotEmpty()) r.note else "Scheduled study reminder",
                    ringtoneUri = r.soundKey,
                    volume = 0.85f,
                    vibrate = r.isAlarmEnabled,
                    snoozeMinutes = r.snoozeMinutes,
                    category = r.category
                )
            }
        }
    }
}
