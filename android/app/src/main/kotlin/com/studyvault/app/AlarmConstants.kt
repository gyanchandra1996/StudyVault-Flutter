package com.studyvault.app

object AlarmConstants {
    const val CHANNEL_ALARMS = "smartdesk_native_alarms_v2"
    const val CHANNEL_REMINDERS = "smartdesk_native_reminders_v2"
    const val CHANNEL_RECORDING = "smartdesk_recording_v1"

    const val ACTION_TRIGGER_ALARM = "com.studyvault.app.ACTION_TRIGGER_ALARM"
    const val ACTION_STOP_ALARM = "com.studyvault.app.ACTION_STOP_ALARM"
    const val ACTION_DISMISS = "com.studyvault.app.ACTION_DISMISS"
    const val ACTION_SNOOZE = "com.studyvault.app.ACTION_SNOOZE"
    const val ACTION_TURN_OFF_REMINDER = "com.studyvault.app.ACTION_TURN_OFF_REMINDER"
    const val ACTION_MARK_COMPLETED = "com.studyvault.app.ACTION_MARK_COMPLETED"
    const val ACTION_STOP_RECORDING = "com.studyvault.app.ACTION_STOP_RECORDING"

    const val BROADCAST_STATE_CHANGED = "com.studyvault.app.ALARM_STATE_CHANGED"

    const val EXTRA_ITEM_ID = "item_id"
    const val EXTRA_IS_ALARM = "is_alarm"
    const val EXTRA_NOTIF_ID = "notif_id"
    const val EXTRA_TITLE = "title"
    const val EXTRA_BODY = "body"
    const val EXTRA_RINGTONE_URI = "ringtone_uri"
    const val EXTRA_VOLUME = "volume"
    const val EXTRA_VIBRATE = "vibrate"
    const val EXTRA_SNOOZE_MINUTES = "snooze_minutes"
    const val EXTRA_CATEGORY = "category"
    const val EXTRA_LOCALE = "locale"

    const val SERVICE_ALARM_FG_ID = 399001
    const val SERVICE_RECORDING_FG_ID = 399002
}
