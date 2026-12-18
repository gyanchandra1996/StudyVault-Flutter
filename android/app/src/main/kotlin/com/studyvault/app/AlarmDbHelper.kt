package com.studyvault.app

import android.content.ContentValues
import android.content.Context
import android.database.sqlite.SQLiteDatabase
import org.json.JSONArray
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

data class NativeAlarmRecord(
    val id: String,
    val notifId: Int,
    val label: String,
    val hour: Int,
    val minute: Int,
    val isEnabled: Boolean,
    val repeatDays: List<Int>,
    val ringtoneUri: String,
    val volume: Float,
    val vibrate: Boolean,
    val snoozeMinutes: Int,
    val snoozedUntilIso: String?,
    val nextTriggerIso: String?
)

data class NativeReminderRecord(
    val id: String,
    val notifId: Int,
    val title: String,
    val note: String,
    val scheduledAtIso: String,
    val isAlarmEnabled: Boolean,
    val isCompleted: Boolean,
    val recurrenceType: String,
    val recurrenceDays: List<Int>,
    val category: String,
    val soundKey: String,
    val snoozeMinutes: Int,
    val snoozedUntilIso: String?
)

object AlarmDbHelper {
    private const val DB_NAME = "study_vault_v2.db"

    private fun openDb(context: Context, readOnly: Boolean = false): SQLiteDatabase? {
        return try {
            val file = context.getDatabasePath(DB_NAME)
            if (!file.exists()) return null
            val flags = if (readOnly) SQLiteDatabase.OPEN_READONLY else SQLiteDatabase.OPEN_READWRITE
            SQLiteDatabase.openDatabase(file.absolutePath, null, flags)
        } catch (_: Exception) {
            null
        }
    }

    private fun parseIntList(json: String?): List<Int> {
        if (json.isNullOrBlank()) return emptyList()
        return try {
            val arr = JSONArray(json)
            val list = ArrayList<Int>(arr.length())
            for (i in 0 until arr.length()) {
                val v = arr.optInt(i, -1)
                if (v >= 0) list.add(v)
            }
            list
        } catch (_: Exception) {
            emptyList()
        }
    }

    fun parseIsoToMillis(iso: String?): Long? {
        if (iso.isNullOrBlank()) return null
        val patterns = listOf(
            "yyyy-MM-dd'T'HH:mm:ss.SSSSSS",
            "yyyy-MM-dd'T'HH:mm:ss.SSS",
            "yyyy-MM-dd'T'HH:mm:ss",
            "yyyy-MM-dd'T'HH:mm"
        )
        val clean = iso.replace("Z", "").trim()
        for (pat in patterns) {
            try {
                val sdf = SimpleDateFormat(pat, Locale.US)
                val d = sdf.parse(clean)
                if (d != null) return d.time
            } catch (_: Exception) {}
        }
        return null
    }

    fun formatMillisIso(ms: Long): String {
        val sdf = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss.SSS", Locale.US)
        return sdf.format(Date(ms))
    }

    fun getAlarmById(context: Context, id: String): NativeAlarmRecord? {
        val db = openDb(context, readOnly = true) ?: return null
        return try {
            db.rawQuery("SELECT * FROM alarms WHERE id = ? LIMIT 1", arrayOf(id)).use { c ->
                if (!c.moveToFirst()) return null
                NativeAlarmRecord(
                    id = c.getString(c.getColumnIndexOrThrow("id")),
                    notifId = c.getInt(c.getColumnIndexOrThrow("notif_id")),
                    label = c.getString(c.getColumnIndexOrThrow("label")) ?: "Study Alarm",
                    hour = c.getInt(c.getColumnIndexOrThrow("hour")),
                    minute = c.getInt(c.getColumnIndexOrThrow("minute")),
                    isEnabled = c.getInt(c.getColumnIndexOrThrow("is_enabled")) == 1,
                    repeatDays = parseIntList(c.getString(c.getColumnIndexOrThrow("repeat_days_json"))),
                    ringtoneUri = c.getString(c.getColumnIndexOrThrow("ringtone_uri")) ?: "default",
                    volume = c.getDouble(c.getColumnIndexOrThrow("volume")).toFloat().coerceIn(0.1f, 1.0f),
                    vibrate = c.getInt(c.getColumnIndexOrThrow("vibrate")) == 1,
                    snoozeMinutes = c.getInt(c.getColumnIndexOrThrow("snooze_minutes")).coerceIn(1, 60),
                    snoozedUntilIso = c.getString(c.getColumnIndexOrThrow("snoozed_until")),
                    nextTriggerIso = c.getString(c.getColumnIndexOrThrow("next_trigger_at"))
                )
            }
        } catch (_: Exception) {
            null
        } finally {
            db.close()
        }
    }

    fun readEnabledAlarms(context: Context): List<NativeAlarmRecord> {
        val db = openDb(context, readOnly = true) ?: return emptyList()
        val list = mutableListOf<NativeAlarmRecord>()
        try {
            db.rawQuery("SELECT * FROM alarms WHERE is_enabled = 1", null).use { c ->
                while (c.moveToNext()) {
                    list.add(
                        NativeAlarmRecord(
                            id = c.getString(c.getColumnIndexOrThrow("id")),
                            notifId = c.getInt(c.getColumnIndexOrThrow("notif_id")),
                            label = c.getString(c.getColumnIndexOrThrow("label")) ?: "Study Alarm",
                            hour = c.getInt(c.getColumnIndexOrThrow("hour")),
                            minute = c.getInt(c.getColumnIndexOrThrow("minute")),
                            isEnabled = true,
                            repeatDays = parseIntList(c.getString(c.getColumnIndexOrThrow("repeat_days_json"))),
                            ringtoneUri = c.getString(c.getColumnIndexOrThrow("ringtone_uri")) ?: "default",
                            volume = c.getDouble(c.getColumnIndexOrThrow("volume")).toFloat().coerceIn(0.1f, 1.0f),
                            vibrate = c.getInt(c.getColumnIndexOrThrow("vibrate")) == 1,
                            snoozeMinutes = c.getInt(c.getColumnIndexOrThrow("snooze_minutes")).coerceIn(1, 60),
                            snoozedUntilIso = c.getString(c.getColumnIndexOrThrow("snoozed_until")),
                            nextTriggerIso = c.getString(c.getColumnIndexOrThrow("next_trigger_at"))
                        )
                    )
                }
            }
        } catch (_: Exception) {
        } finally {
            db.close()
        }
        return list
    }

    fun getReminderById(context: Context, id: String): NativeReminderRecord? {
        val db = openDb(context, readOnly = true) ?: return null
        return try {
            db.rawQuery("SELECT * FROM task_reminders WHERE id = ? LIMIT 1", arrayOf(id)).use { c ->
                if (!c.moveToFirst()) return null
                NativeReminderRecord(
                    id = c.getString(c.getColumnIndexOrThrow("id")),
                    notifId = c.getInt(c.getColumnIndexOrThrow("notif_id")),
                    title = c.getString(c.getColumnIndexOrThrow("title")) ?: "Reminder",
                    note = c.getString(c.getColumnIndexOrThrow("note")) ?: "",
                    scheduledAtIso = c.getString(c.getColumnIndexOrThrow("scheduled_at")) ?: "",
                    isAlarmEnabled = c.getInt(c.getColumnIndexOrThrow("is_alarm_enabled")) == 1,
                    isCompleted = c.getInt(c.getColumnIndexOrThrow("is_completed")) == 1,
                    recurrenceType = c.getString(c.getColumnIndexOrThrow("recurrence_type")) ?: "none",
                    recurrenceDays = parseIntList(c.getString(c.getColumnIndexOrThrow("recurrence_days_json"))),
                    category = c.getString(c.getColumnIndexOrThrow("category")) ?: "Study",
                    soundKey = c.getString(c.getColumnIndexOrThrow("sound_key")) ?: "default",
                    snoozeMinutes = c.getInt(c.getColumnIndexOrThrow("snooze_minutes")).coerceIn(1, 60),
                    snoozedUntilIso = c.getString(c.getColumnIndexOrThrow("snoozed_until"))
                )
            }
        } catch (_: Exception) {
            null
        } finally {
            db.close()
        }
    }

    fun readActiveReminders(context: Context): List<NativeReminderRecord> {
        val db = openDb(context, readOnly = true) ?: return emptyList()
        val list = mutableListOf<NativeReminderRecord>()
        try {
            db.rawQuery("SELECT * FROM task_reminders WHERE is_completed = 0", null).use { c ->
                while (c.moveToNext()) {
                    list.add(
                        NativeReminderRecord(
                            id = c.getString(c.getColumnIndexOrThrow("id")),
                            notifId = c.getInt(c.getColumnIndexOrThrow("notif_id")),
                            title = c.getString(c.getColumnIndexOrThrow("title")) ?: "Reminder",
                            note = c.getString(c.getColumnIndexOrThrow("note")) ?: "",
                            scheduledAtIso = c.getString(c.getColumnIndexOrThrow("scheduled_at")) ?: "",
                            isAlarmEnabled = c.getInt(c.getColumnIndexOrThrow("is_alarm_enabled")) == 1,
                            isCompleted = false,
                            recurrenceType = c.getString(c.getColumnIndexOrThrow("recurrence_type")) ?: "none",
                            recurrenceDays = parseIntList(c.getString(c.getColumnIndexOrThrow("recurrence_days_json"))),
                            category = c.getString(c.getColumnIndexOrThrow("category")) ?: "Study",
                            soundKey = c.getString(c.getColumnIndexOrThrow("sound_key")) ?: "default",
                            snoozeMinutes = c.getInt(c.getColumnIndexOrThrow("snooze_minutes")).coerceIn(1, 60),
                            snoozedUntilIso = c.getString(c.getColumnIndexOrThrow("snoozed_until"))
                        )
                    )
                }
            }
        } catch (_: Exception) {
        } finally {
            db.close()
        }
        return list
    }

    fun computeNextAlarmTriggerMs(alarm: NativeAlarmRecord, fromMs: Long = System.currentTimeMillis()): Long? {
        alarm.snoozedUntilIso?.let {
            val snoozeMs = parseIsoToMillis(it)
            if (snoozeMs != null && snoozeMs > fromMs) return snoozeMs
        }
        val base = Calendar.getInstance().apply {
            timeInMillis = fromMs
            set(Calendar.HOUR_OF_DAY, alarm.hour)
            set(Calendar.MINUTE, alarm.minute)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }
        if (alarm.repeatDays.isEmpty()) {
            if (base.timeInMillis <= fromMs) {
                base.add(Calendar.DAY_OF_MONTH, 1)
            }
            return base.timeInMillis
        }
        // repeatDays stores Dart weekday (1=Mon..7=Sun). Calendar: Sun=1, Mon=2..Sat=7
        for (offset in 0..7) {
            val candidate = (base.clone() as Calendar).apply {
                add(Calendar.DAY_OF_MONTH, offset)
            }
            if (candidate.timeInMillis <= fromMs) continue
            val calDow = candidate.get(Calendar.DAY_OF_WEEK)
            val dartDow = if (calDow == Calendar.SUNDAY) 7 else calDow - 1
            if (alarm.repeatDays.contains(dartDow)) {
                return candidate.timeInMillis
            }
        }
        return null
    }

    fun computeNextReminderOccurrenceMs(r: NativeReminderRecord, fromMs: Long): Long? {
        val baseMs = parseIsoToMillis(r.scheduledAtIso) ?: return null
        if (r.recurrenceType == "none") return null
        val cal = Calendar.getInstance().apply { timeInMillis = baseMs }
        when (r.recurrenceType) {
            "daily" -> {
                while (cal.timeInMillis <= fromMs) cal.add(Calendar.DAY_OF_MONTH, 1)
                return cal.timeInMillis
            }
            "weekly" -> {
                while (cal.timeInMillis <= fromMs) cal.add(Calendar.DAY_OF_MONTH, 7)
                return cal.timeInMillis
            }
            "monthly" -> {
                while (cal.timeInMillis <= fromMs) cal.add(Calendar.MONTH, 1)
                return cal.timeInMillis
            }
            "custom_days" -> {
                val days = r.recurrenceDays
                if (days.isEmpty()) return null
                for (i in 1..14) {
                    cal.add(Calendar.DAY_OF_MONTH, 1)
                    if (cal.timeInMillis <= fromMs) continue
                    val calDow = cal.get(Calendar.DAY_OF_WEEK)
                    val dartDow = if (calDow == Calendar.SUNDAY) 7 else calDow - 1
                    if (days.contains(dartDow)) return cal.timeInMillis
                }
                return null
            }
        }
        return null
    }

    fun appendHistory(
        context: Context,
        reminderId: String,
        title: String,
        category: String,
        action: String,
        details: String = ""
    ) {
        val db = openDb(context, readOnly = false) ?: return
        try {
            val cv = ContentValues().apply {
                put("reminder_id", reminderId)
                put("title", title)
                put("category", category)
                put("action", action)
                put("occurred_at", formatMillisIso(System.currentTimeMillis()))
                put("details", details)
            }
            db.insert("reminder_history", null, cv)
        } catch (_: Exception) {
        } finally {
            db.close()
        }
    }

    fun onAlarmFired(context: Context, alarmId: String): Long? {
        val alarm = getAlarmById(context, alarmId) ?: return null
        val db = openDb(context, readOnly = false) ?: return null
        var nextMs: Long? = null
        try {
            val now = System.currentTimeMillis()
            val cv = ContentValues().apply {
                putNull("snoozed_until")
                put("updated_at", now)
                if (alarm.repeatDays.isEmpty()) {
                    // Wait until user stops/dismisses, OR if ignored, disable one-shot so it doesn't ghost-repeat
                    put("is_enabled", 0)
                    putNull("next_trigger_at")
                } else {
                    val temp = alarm.copy(snoozedUntilIso = null)
                    nextMs = computeNextAlarmTriggerMs(temp, now + 61_000L)
                    if (nextMs != null) {
                        put("next_trigger_at", formatMillisIso(nextMs!!))
                    }
                }
            }
            db.update("alarms", cv, "id = ?", arrayOf(alarmId))
        } catch (_: Exception) {
        } finally {
            db.close()
        }
        appendHistory(context, alarmId, alarm.label, "Alarm", "triggered")
        return nextMs
    }

    fun onReminderFired(context: Context, reminderId: String): Long? {
        val r = getReminderById(context, reminderId) ?: return null
        val db = openDb(context, readOnly = false) ?: return null
        var nextMs: Long? = null
        try {
            val now = System.currentTimeMillis()
            val cv = ContentValues().apply {
                putNull("snoozed_until")
                put("updated_at", now)
                if (r.recurrenceType != "none") {
                    nextMs = computeNextReminderOccurrenceMs(r, now + 1_000L)
                    if (nextMs != null) {
                        put("scheduled_at", formatMillisIso(nextMs!!))
                    }
                }
            }
            db.update("task_reminders", cv, "id = ?", arrayOf(reminderId))
        } catch (_: Exception) {
        } finally {
            db.close()
        }
        appendHistory(context, reminderId, r.title, r.category, "triggered")
        return nextMs
    }

    fun handleAction(
        context: Context,
        action: String,
        itemId: String,
        isAlarm: Boolean,
        snoozeMinutes: Int
    ): Pair<Long?, String?> {
        val db = openDb(context, readOnly = false) ?: return Pair(null, null)
        val now = System.currentTimeMillis()
        var rescheduleAtMs: Long? = null
        var titleForLog = "Study Alert"

        try {
            if (isAlarm) {
                val alarm = getAlarmById(context, itemId)
                titleForLog = alarm?.label ?: "Alarm"
                val cv = ContentValues()
                cv.put("updated_at", now)
                when (action) {
                    AlarmConstants.ACTION_SNOOZE -> {
                        val mins = snoozeMinutes.coerceIn(1, 60)
                        val snoozeAt = now + mins * 60_000L
                        val iso = formatMillisIso(snoozeAt)
                        cv.put("is_enabled", 1)
                        cv.put("snoozed_until", iso)
                        cv.put("next_trigger_at", iso)
                        cv.put("snooze_count", 1)
                        rescheduleAtMs = snoozeAt
                    }
                    AlarmConstants.ACTION_TURN_OFF_REMINDER -> {
                        cv.put("is_enabled", 0)
                        cv.putNull("snoozed_until")
                        cv.putNull("next_trigger_at")
                        cv.put("snooze_count", 0)
                    }
                    AlarmConstants.ACTION_STOP_ALARM, AlarmConstants.ACTION_DISMISS -> {
                        cv.putNull("snoozed_until")
                        cv.put("snooze_count", 0)
                        if (alarm != null && alarm.repeatDays.isNotEmpty()) {
                            val next = computeNextAlarmTriggerMs(alarm.copy(snoozedUntilIso = null), now + 61_000L)
                            if (next != null) {
                                cv.put("next_trigger_at", formatMillisIso(next))
                                rescheduleAtMs = next
                            }
                        } else {
                            cv.put("is_enabled", 0)
                            cv.putNull("next_trigger_at")
                        }
                    }
                }
                db.update("alarms", cv, "id = ?", arrayOf(itemId))
            } else {
                val rem = getReminderById(context, itemId)
                titleForLog = rem?.title ?: "Reminder"
                val cv = ContentValues()
                cv.put("updated_at", now)
                when (action) {
                    AlarmConstants.ACTION_SNOOZE -> {
                        val mins = snoozeMinutes.coerceIn(1, 60)
                        val snoozeAt = now + mins * 60_000L
                        val iso = formatMillisIso(snoozeAt)
                        cv.put("is_completed", 0)
                        cv.put("is_missed", 0)
                        cv.put("snoozed_until", iso)
                        cv.put("scheduled_at", iso)
                        rescheduleAtMs = snoozeAt
                    }
                    AlarmConstants.ACTION_TURN_OFF_REMINDER -> {
                        cv.put("is_alarm_enabled", 0)
                        cv.putNull("snoozed_until")
                    }
                    AlarmConstants.ACTION_MARK_COMPLETED -> {
                        cv.putNull("snoozed_until")
                        cv.put("is_missed", 0)
                        cv.put("is_completed", 1)
                        cv.put("completed_at", formatMillisIso(now))
                    }
                    AlarmConstants.ACTION_STOP_ALARM, AlarmConstants.ACTION_DISMISS -> {
                        cv.putNull("snoozed_until")
                        cv.put("is_missed", 0)
                    }
                }
                db.update("task_reminders", cv, "id = ?", arrayOf(itemId))
            }
        } catch (_: Exception) {
        } finally {
            db.close()
        }

        val actionName = when (action) {
            AlarmConstants.ACTION_SNOOZE -> "snoozed"
            AlarmConstants.ACTION_TURN_OFF_REMINDER -> "turned_off"
            AlarmConstants.ACTION_MARK_COMPLETED -> "completed"
            AlarmConstants.ACTION_STOP_ALARM -> "stopped"
            else -> "dismissed"
        }
        appendHistory(context, itemId, titleForLog, if (isAlarm) "Alarm" else "Reminder", actionName)
        return Pair(rescheduleAtMs, titleForLog)
    }

    fun getAppLocale(context: Context): String {
        return try {
            val prefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            prefs.getString("flutter.appLocaleCode", "en") ?: "en"
        } catch (_: Exception) {
            "en"
        }
    }
}
