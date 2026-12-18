package com.studyvault.app

import android.app.NotificationManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

class AlarmActionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action ?: return
        val itemId = intent.getStringExtra(AlarmConstants.EXTRA_ITEM_ID) ?: ""
        val isAlarm = intent.getBooleanExtra(AlarmConstants.EXTRA_IS_ALARM, true)
        val notifId = intent.getIntExtra(AlarmConstants.EXTRA_NOTIF_ID, AlarmConstants.SERVICE_ALARM_FG_ID)
        val snoozeMins = intent.getIntExtra(AlarmConstants.EXTRA_SNOOZE_MINUTES, 5)

        // Immediately silence AlarmForegroundService and cancel notification
        try {
            context.stopService(Intent(context, AlarmForegroundService::class.java))
        } catch (_: Exception) {}

        try {
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.cancel(notifId)
            nm.cancel(AlarmConstants.SERVICE_ALARM_FG_ID)
        } catch (_: Exception) {}

        if (itemId.isNotEmpty()) {
            val (rescheduleMs, title) = AlarmDbHelper.handleAction(
                context = context,
                action = action,
                itemId = itemId,
                isAlarm = isAlarm,
                snoozeMinutes = snoozeMins
            )

            // Prevent stale triggers on dismiss/turn-off/complete, or schedule new snooze/next recurrence
            if (action == AlarmConstants.ACTION_TURN_OFF_REMINDER ||
                action == AlarmConstants.ACTION_MARK_COMPLETED ||
                (action == AlarmConstants.ACTION_DISMISS && rescheduleMs == null) ||
                (action == AlarmConstants.ACTION_STOP_ALARM && rescheduleMs == null)
            ) {
                AlarmSchedulerHelper.cancelScheduled(context, itemId, isAlarm, notifId)
            } else if (rescheduleMs != null) {
                if (isAlarm) {
                    val alarm = AlarmDbHelper.getAlarmById(context, itemId)
                    if (alarm != null) {
                        AlarmSchedulerHelper.scheduleNativeTrigger(
                            context = context,
                            triggerAtMs = rescheduleMs,
                            itemId = alarm.id,
                            isAlarm = true,
                            notifId = alarm.notifId,
                            title = alarm.label,
                            body = if (action == AlarmConstants.ACTION_SNOOZE) "Snoozed Alarm" else "SmartDesk Alarm",
                            ringtoneUri = alarm.ringtoneUri,
                            volume = alarm.volume,
                            vibrate = alarm.vibrate,
                            snoozeMinutes = alarm.snoozeMinutes,
                            category = "Alarm"
                        )
                    }
                } else {
                    val rem = AlarmDbHelper.getReminderById(context, itemId)
                    if (rem != null && !rem.isCompleted) {
                        AlarmSchedulerHelper.scheduleNativeTrigger(
                            context = context,
                            triggerAtMs = rescheduleMs,
                            itemId = rem.id,
                            isAlarm = false,
                            notifId = rem.notifId,
                            title = rem.title,
                            body = if (rem.note.isNotEmpty()) rem.note else (title ?: "Study Reminder"),
                            ringtoneUri = rem.soundKey,
                            volume = 0.85f,
                            vibrate = rem.isAlarmEnabled,
                            snoozeMinutes = rem.snoozeMinutes,
                            category = rem.category
                        )
                    }
                }
            }
        }

        // Notify foreground UI if running
        context.sendBroadcast(
            Intent(AlarmConstants.BROADCAST_STATE_CHANGED).apply {
                setPackage(context.packageName)
                putExtra(AlarmConstants.EXTRA_ITEM_ID, itemId)
                putExtra(AlarmConstants.EXTRA_IS_ALARM, isAlarm)
                putExtra("event", action)
            }
        )
    }
}
