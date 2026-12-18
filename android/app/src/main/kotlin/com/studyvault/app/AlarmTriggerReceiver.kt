package com.studyvault.app

import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import androidx.core.app.NotificationCompat

class AlarmTriggerReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val itemId = intent.getStringExtra(AlarmConstants.EXTRA_ITEM_ID) ?: return
        val isAlarm = intent.getBooleanExtra(AlarmConstants.EXTRA_IS_ALARM, true)
        val notifId = intent.getIntExtra(AlarmConstants.EXTRA_NOTIF_ID, 300001)
        val titleExtra = intent.getStringExtra(AlarmConstants.EXTRA_TITLE) ?: "SmartDesk Alert"
        val bodyExtra = intent.getStringExtra(AlarmConstants.EXTRA_BODY) ?: "Scheduled study alert"
        val ringtoneExtra = intent.getStringExtra(AlarmConstants.EXTRA_RINGTONE_URI) ?: "default"
        val volumeExtra = intent.getFloatExtra(AlarmConstants.EXTRA_VOLUME, 0.85f)
        val vibrateExtra = intent.getBooleanExtra(AlarmConstants.EXTRA_VIBRATE, true)
        val snoozeExtra = intent.getIntExtra(AlarmConstants.EXTRA_SNOOZE_MINUTES, 5)
        val categoryExtra = intent.getStringExtra(AlarmConstants.EXTRA_CATEGORY) ?: "Study"

        // Re-verify live SQLite state so dismissed, disabled, or completed items never fire unexpectedly
        if (isAlarm) {
            val dbAlarm = AlarmDbHelper.getAlarmById(context, itemId) ?: return
            if (!dbAlarm.isEnabled) return

            val nextTriggerMs = AlarmDbHelper.onAlarmFired(context, itemId)
            if (nextTriggerMs != null) {
                AlarmSchedulerHelper.scheduleNativeTrigger(
                    context = context,
                    triggerAtMs = nextTriggerMs,
                    itemId = dbAlarm.id,
                    isAlarm = true,
                    notifId = dbAlarm.notifId,
                    title = dbAlarm.label,
                    body = bodyExtra,
                    ringtoneUri = dbAlarm.ringtoneUri,
                    volume = dbAlarm.volume,
                    vibrate = dbAlarm.vibrate,
                    snoozeMinutes = dbAlarm.snoozeMinutes,
                    category = "Alarm"
                )
            }

            val svcIntent = Intent(context, AlarmForegroundService::class.java).apply {
                putExtra(AlarmConstants.EXTRA_ITEM_ID, dbAlarm.id)
                putExtra(AlarmConstants.EXTRA_IS_ALARM, true)
                putExtra(AlarmConstants.EXTRA_NOTIF_ID, dbAlarm.notifId)
                putExtra(AlarmConstants.EXTRA_TITLE, dbAlarm.label)
                putExtra(AlarmConstants.EXTRA_BODY, bodyExtra)
                putExtra(AlarmConstants.EXTRA_RINGTONE_URI, dbAlarm.ringtoneUri)
                putExtra(AlarmConstants.EXTRA_VOLUME, dbAlarm.volume)
                putExtra(AlarmConstants.EXTRA_VIBRATE, dbAlarm.vibrate)
                putExtra(AlarmConstants.EXTRA_SNOOZE_MINUTES, dbAlarm.snoozeMinutes)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(svcIntent)
            } else {
                context.startService(svcIntent)
            }
        } else {
            val dbReminder = AlarmDbHelper.getReminderById(context, itemId) ?: return
            if (dbReminder.isCompleted) return

            val nextTriggerMs = AlarmDbHelper.onReminderFired(context, itemId)
            if (nextTriggerMs != null) {
                AlarmSchedulerHelper.scheduleNativeTrigger(
                    context = context,
                    triggerAtMs = nextTriggerMs,
                    itemId = dbReminder.id,
                    isAlarm = false,
                    notifId = dbReminder.notifId,
                    title = dbReminder.title,
                    body = if (dbReminder.note.isNotEmpty()) dbReminder.note else bodyExtra,
                    ringtoneUri = dbReminder.soundKey,
                    volume = 0.85f,
                    vibrate = dbReminder.isAlarmEnabled,
                    snoozeMinutes = dbReminder.snoozeMinutes,
                    category = dbReminder.category
                )
            }

            if (dbReminder.isAlarmEnabled) {
                val svcIntent = Intent(context, AlarmForegroundService::class.java).apply {
                    putExtra(AlarmConstants.EXTRA_ITEM_ID, dbReminder.id)
                    putExtra(AlarmConstants.EXTRA_IS_ALARM, false)
                    putExtra(AlarmConstants.EXTRA_NOTIF_ID, dbReminder.notifId)
                    putExtra(AlarmConstants.EXTRA_TITLE, dbReminder.title)
                    putExtra(AlarmConstants.EXTRA_BODY, if (dbReminder.note.isNotEmpty()) dbReminder.note else bodyExtra)
                    putExtra(AlarmConstants.EXTRA_RINGTONE_URI, dbReminder.soundKey)
                    putExtra(AlarmConstants.EXTRA_VOLUME, volumeExtra)
                    putExtra(AlarmConstants.EXTRA_VIBRATE, vibrateExtra)
                    putExtra(AlarmConstants.EXTRA_SNOOZE_MINUTES, dbReminder.snoozeMinutes)
                }
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    context.startForegroundService(svcIntent)
                } else {
                    context.startService(svcIntent)
                }
            } else {
                showSilentActionableReminderNotification(
                    context = context,
                    itemId = dbReminder.id,
                    notifId = dbReminder.notifId,
                    title = dbReminder.title.ifEmpty { titleExtra },
                    body = dbReminder.note.ifEmpty { bodyExtra },
                    category = dbReminder.category.ifEmpty { categoryExtra },
                    snoozeMins = snoozeExtra
                )
            }
        }

        context.sendBroadcast(
            Intent(AlarmConstants.BROADCAST_STATE_CHANGED).apply {
                setPackage(context.packageName)
                putExtra(AlarmConstants.EXTRA_ITEM_ID, itemId)
                putExtra(AlarmConstants.EXTRA_IS_ALARM, isAlarm)
                putExtra("event", "triggered")
            }
        )
    }

    private fun showSilentActionableReminderNotification(
        context: Context,
        itemId: String,
        notifId: Int,
        title: String,
        body: String,
        category: String,
        snoozeMins: Int
    ) {
        AlarmSchedulerHelper.ensureChannels(context)
        val isHindi = AlarmDbHelper.getAppLocale(context) == "hi"
        val piFlags = PendingIntent.FLAG_UPDATE_CURRENT or
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0

        val openIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        val openPi = PendingIntent.getActivity(context, notifId + 500000, openIntent, piFlags)

        fun actionPi(action: String, codeOffset: Int): PendingIntent {
            val actIntent = Intent(context, AlarmActionReceiver::class.java).apply {
                this.action = action
                putExtra(AlarmConstants.EXTRA_ITEM_ID, itemId)
                putExtra(AlarmConstants.EXTRA_IS_ALARM, false)
                putExtra(AlarmConstants.EXTRA_NOTIF_ID, notifId)
                putExtra(AlarmConstants.EXTRA_SNOOZE_MINUTES, snoozeMins)
            }
            return PendingIntent.getBroadcast(context, (notifId * 10 + codeOffset).and(0x7FFFFFFF), actIntent, piFlags)
        }

        val completeLabel = if (isHindi) "पूर्ण चिह्नित करें" else "Mark Completed"
        val snoozeLabel = if (isHindi) "स्नूज़ (${snoozeMins}m)" else "Snooze (${snoozeMins}m)"
        val turnOffLabel = if (isHindi) "रिमाइंडर बंद करें" else "Turn Off"

        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val notif = NotificationCompat.Builder(context, AlarmConstants.CHANNEL_REMINDERS)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle("🔔 [$category] $title")
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setCategory(NotificationCompat.CATEGORY_REMINDER)
            .setAutoCancel(true)
            .setContentIntent(openPi)
            .addAction(0, completeLabel, actionPi(AlarmConstants.ACTION_MARK_COMPLETED, 4))
            .addAction(0, snoozeLabel, actionPi(AlarmConstants.ACTION_SNOOZE, 2))
            .addAction(0, turnOffLabel, actionPi(AlarmConstants.ACTION_TURN_OFF_REMINDER, 5))
            .build()
        nm.notify(notifId, notif)
    }
}
