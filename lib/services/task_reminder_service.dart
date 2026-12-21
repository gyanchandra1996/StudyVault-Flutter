import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import '../database/app_database.dart';
import '../models/task_reminder.dart';
import 'alarm_sound_service.dart';
import 'notification_service.dart';

class TaskReminderService extends ChangeNotifier {
  static final TaskReminderService instance = TaskReminderService._init();
  static const String _prefsKey = 'task_reminders_v1';
  static const String _migratedKey = 'task_reminders_migrated_sql_v12';
  static const String _missedShownPrefsKey = 'task_reminders_missed_shown_v1';

  List<TaskReminder> _reminders = [];
  List<ReminderHistoryEntry> _history = [];
  final Map<String, Timer> _timers = {};
  Timer? _alarmRingTimer;
  TaskReminder? _pendingTriggeredReminder;
  bool _loaded = false;
  bool _loadingNow = false;

  TaskReminderService._init();

  List<TaskReminder> get reminders => List.unmodifiable(_reminders);
  List<ReminderHistoryEntry> get history => List.unmodifiable(_history);
  TaskReminder? get pendingTriggeredReminder => _pendingTriggeredReminder;

  int get activeCount => upcomingReminders.length;

  List<TaskReminder> get upcomingReminders {
    final now = DateTime.now();
    return _reminders
        .where((r) =>
            !r.isCompleted &&
            (r.effectiveTriggerAt.isAfter(now) || r.isRecurring))
        .toList();
  }

  List<TaskReminder> get completedReminders =>
      _reminders.where((r) => r.isCompleted).toList()
        ..sort((a, b) => (b.completedAt ?? b.scheduledAt)
            .compareTo(a.completedAt ?? a.scheduledAt));

  List<TaskReminder> get missedReminders {
    final now = DateTime.now();
    return _reminders
        .where((r) =>
            !r.isCompleted &&
            !r.isRecurring &&
            !r.effectiveTriggerAt.isAfter(now))
        .toList()
      ..sort((a, b) => b.scheduledAt.compareTo(a.scheduledAt));
  }

  Future<void> initialize() async {
    if (_loaded) return;
    _loaded = true;
    await _migratePrefsToSqlIfNeeded();
    await _loadFromDb();
    await _recoverMissedAndReschedule();
  }

  Future<void> reloadFromDb() async {
    if (_loadingNow) return;
    _loadingNow = true;
    try {
      await _migratePrefsToSqlIfNeeded();
      await _loadFromDb();
      await _recoverMissedAndReschedule(scheduleOs: false);
    } finally {
      _loadingNow = false;
    }
  }

  Future<void> _migratePrefsToSqlIfNeeded() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final already = prefs.getBool(_migratedKey) ?? false;
      final raw = prefs.getString(_prefsKey);
      if (!already && raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw) as List<dynamic>;
        final db = await AppDatabase.instance.database;
        for (final item in decoded) {
          if (item is Map) {
            final rem = TaskReminder.fromJson(Map<String, dynamic>.from(item));
            await db.insert(
              'task_reminders',
              rem.toMap(),
              conflictAlgorithm: ConflictAlgorithm.ignore,
            );
          }
        }
      }
      if (!already) {
        await prefs.setBool(_migratedKey, true);
      }
    } catch (_) {}
  }

  Future<void> _loadFromDb() async {
    try {
      final db = await AppDatabase.instance.database;
      final rows =
          await db.query('task_reminders', orderBy: 'scheduled_at ASC');
      _reminders = rows.map((m) => TaskReminder.fromMap(m)).toList();

      final histRows = await db.query(
        'reminder_history',
        orderBy: 'occurred_at DESC',
        limit: 120,
      );
      _history = histRows.map((m) => ReminderHistoryEntry.fromMap(m)).toList();

      // Mirror cleanly to legacy SharedPreferences key for older backup readers
      await _mirrorToPrefs();
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _mirrorToPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(_reminders.map((e) => e.toJson()).toList());
      await prefs.setString(_prefsKey, encoded);
    } catch (_) {}
  }

  Future<void> _logHistory(
    String reminderId,
    String title,
    String category,
    String action, {
    String details = '',
  }) async {
    try {
      final db = await AppDatabase.instance.database;
      final entry = ReminderHistoryEntry(
        reminderId: reminderId,
        title: title,
        category: category,
        action: action,
        occurredAt: DateTime.now(),
        details: details,
      );
      final id = await db.insert('reminder_history', entry.toMap());
      _history.insert(
          0,
          ReminderHistoryEntry(
            id: id,
            reminderId: entry.reminderId,
            title: entry.title,
            category: entry.category,
            action: entry.action,
            occurredAt: entry.occurredAt,
            details: entry.details,
          ));
      if (_history.length > 120) _history = _history.sublist(0, 120);
    } catch (_) {}
  }

  Future<void> _recoverMissedAndReschedule({bool scheduleOs = true}) async {
    final now = DateTime.now();
    bool dbDirty = false;
    final db = await AppDatabase.instance.database;
    final prefs = await SharedPreferences.getInstance();
    final shownIds =
        (prefs.getStringList(_missedShownPrefsKey) ?? const <String>[]).toSet();

    for (int i = 0; i < _reminders.length; i++) {
      final r = _reminders[i];
      if (r.isCompleted) continue;

      final triggerAt = r.effectiveTriggerAt;
      if (!triggerAt.isAfter(now)) {
        if (r.isRecurring) {
          final nextAt = r.nextOccurrenceAfter(now);
          if (nextAt != null) {
            final updated = r.copyWith(
              scheduledAt: nextAt,
              clearSnoozedUntil: true,
              isMissed: false,
            );
            _reminders[i] = updated;
            await db.update('task_reminders', updated.toMap(),
                where: 'id = ?', whereArgs: [r.id]);
            dbDirty = true;
          }
        } else {
          if (!r.isMissed) {
            final markedMissed = r.copyWith(isMissed: true);
            _reminders[i] = markedMissed;
            await db.update('task_reminders', markedMissed.toMap(),
                where: 'id = ?', whereArgs: [r.id]);
            await _logHistory(r.id, r.title, r.displayCategory, 'missed');
            dbDirty = true;
          }
          if (now.difference(triggerAt).inHours <= 12 &&
              !shownIds.contains(r.id) &&
              _pendingTriggeredReminder == null) {
            _pendingTriggeredReminder = _reminders[i];
            shownIds.add(r.id);
            await prefs.setStringList(_missedShownPrefsKey, shownIds.toList());
          }
        }
      }
    }

    if (dbDirty) {
      _reminders.sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
      await _mirrorToPrefs();
    }
    _rescheduleAllTimers(scheduleOs: scheduleOs);
    notifyListeners();
  }

  Future<void> addReminder(TaskReminder reminder) async {
    await initialize();
    await NotificationService.instance.requestPermission();

    var prepared = reminder;
    final now = DateTime.now();
    if (!prepared.effectiveTriggerAt.isAfter(now) && prepared.isRecurring) {
      final nextAt = prepared.nextOccurrenceAfter(now);
      if (nextAt != null) {
        prepared = prepared.copyWith(scheduledAt: nextAt, isMissed: false);
      }
    }

    final db = await AppDatabase.instance.database;
    await db.insert(
      'task_reminders',
      prepared.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    _reminders.removeWhere((e) => e.id == prepared.id);
    _reminders.add(prepared);
    _reminders.sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));

    await _logHistory(
        prepared.id, prepared.title, prepared.displayCategory, 'created');
    await _mirrorToPrefs();
    _scheduleTimerFor(prepared);
    await NotificationService.instance.scheduleTaskReminder(prepared);
    notifyListeners();
  }

  Future<void> updateReminder(TaskReminder reminder) async {
    await initialize();
    var prepared = reminder;
    final now = DateTime.now();
    if (!prepared.isCompleted &&
        !prepared.effectiveTriggerAt.isAfter(now) &&
        prepared.isRecurring) {
      final nextAt = prepared.nextOccurrenceAfter(now);
      if (nextAt != null) {
        prepared = prepared.copyWith(scheduledAt: nextAt, isMissed: false);
      }
    }

    final db = await AppDatabase.instance.database;
    final idx = _reminders.indexWhere((r) => r.id == prepared.id);
    if (idx != -1) {
      _reminders[idx] = prepared;
    } else {
      _reminders.add(prepared);
    }
    _reminders.sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    await db.insert('task_reminders', prepared.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
    await _mirrorToPrefs();

    _timers[prepared.id]?.cancel();
    _timers.remove(prepared.id);
    if (!prepared.isCompleted && prepared.effectiveTriggerAt.isAfter(now)) {
      _scheduleTimerFor(prepared);
      await NotificationService.instance.scheduleTaskReminder(prepared);
    } else {
      await NotificationService.instance
          .cancelTaskReminder(prepared.id, notifId: prepared.notifId);
    }
    await _logHistory(
        prepared.id, prepared.title, prepared.displayCategory, 'edited');
    notifyListeners();
  }

  Future<void> toggleComplete(String id) async {
    await initialize();
    final idx = _reminders.indexWhere((r) => r.id == id);
    if (idx == -1) return;
    final current = _reminders[idx];
    final nextDone = !current.isCompleted;
    final updated = current.copyWith(
      isCompleted: nextDone,
      isMissed: false,
      clearSnoozedUntil: true,
      completedAt: nextDone ? DateTime.now() : null,
      clearCompletedAt: !nextDone,
    );
    await updateReminder(updated);
    await _logHistory(
      updated.id,
      updated.title,
      updated.displayCategory,
      nextDone ? 'completed' : 'reopened',
    );
    notifyListeners();
  }

  Future<void> turnOffReminder(String id) async {
    await initialize();
    stopAlarmRing();
    final idx = _reminders.indexWhere((r) => r.id == id);
    if (idx == -1) return;
    final current = _reminders[idx];
    final updated =
        current.copyWith(isAlarmEnabled: false, clearSnoozedUntil: true);
    _reminders[idx] = updated;
    final db = await AppDatabase.instance.database;
    await db.update('task_reminders', updated.toMap(),
        where: 'id = ?', whereArgs: [id]);
    _timers[id]?.cancel();
    _timers.remove(id);
    await NotificationService.instance
        .cancelTaskReminder(id, notifId: updated.notifId);
    await _logHistory(
        updated.id, updated.title, updated.displayCategory, 'turned_off');
    await _mirrorToPrefs();
    notifyListeners();
  }

  Future<void> deleteReminder(String id) async {
    await initialize();
    final existing = _reminders.where((e) => e.id == id).toList();
    _timers[id]?.cancel();
    _timers.remove(id);
    _reminders.removeWhere((r) => r.id == id);
    final db = await AppDatabase.instance.database;
    await db.delete('task_reminders', where: 'id = ?', whereArgs: [id]);
    await _mirrorToPrefs();
    await NotificationService.instance.cancelTaskReminder(
      id,
      notifId: existing.isNotEmpty ? existing.first.notifId : null,
    );
    notifyListeners();
  }

  Future<void> snoozeReminder(TaskReminder reminder, {int? minutes}) async {
    await initialize();
    stopAlarmRing();
    _pendingTriggeredReminder = null;
    final mins = (minutes ?? reminder.snoozeMinutes).clamp(1, 60);
    final nextAt = DateTime.now().add(Duration(minutes: mins));
    final snoozed = reminder.copyWith(
      scheduledAt: nextAt,
      snoozedUntil: nextAt,
      isCompleted: false,
      isMissed: false,
    );
    await updateReminder(snoozed);
    await _logHistory(
      snoozed.id,
      snoozed.title,
      snoozed.displayCategory,
      'snoozed',
      details: 'Snoozed for $mins min',
    );
    notifyListeners();
  }

  Future<void> clearHistory() async {
    final db = await AppDatabase.instance.database;
    await db.delete('reminder_history');
    _history.clear();
    notifyListeners();
  }

  void clearPendingTriggered() {
    stopAlarmRing();
    _pendingTriggeredReminder = null;
    notifyListeners();
  }

  void _rescheduleAllTimers({bool scheduleOs = true}) {
    for (final t in _timers.values) {
      t.cancel();
    }
    _timers.clear();

    final now = DateTime.now();
    for (final r in _reminders) {
      if (r.isCompleted) continue;
      if (r.effectiveTriggerAt.isAfter(now)) {
        _scheduleTimerFor(r);
        if (scheduleOs) {
          NotificationService.instance.scheduleTaskReminder(r);
        }
      }
    }
  }

  void _scheduleTimerFor(TaskReminder reminder) {
    _timers[reminder.id]?.cancel();
    if (reminder.isCompleted) return;
    final triggerAt = reminder.effectiveTriggerAt;
    final diff = triggerAt.difference(DateTime.now());
    if (diff.isNegative) return;

    _timers[reminder.id] = Timer(diff, () {
      _triggerTaskAlarm(reminder);
    });
  }

  Future<void> _triggerTaskAlarm(TaskReminder reminder) async {
    // Re-check latest DB/in-memory state so cancelled/completed items never fire unexpectedly
    final idx = _reminders.indexWhere((e) => e.id == reminder.id);
    if (idx == -1 || _reminders[idx].isCompleted) return;
    final liveReminder = _reminders[idx];

    _pendingTriggeredReminder = liveReminder;
    await _logHistory(liveReminder.id, liveReminder.title,
        liveReminder.displayCategory, 'triggered');

    await NotificationService.instance.showTaskAlarmNotification(
      id: liveReminder.notifId,
      title: liveReminder.title,
      body: liveReminder.note.isNotEmpty
          ? liveReminder.note
          : 'Reminder scheduled for ${_formatTime(liveReminder.effectiveTriggerAt)}',
      taskId: liveReminder.id,
      snoozeMinutes: liveReminder.snoozeMinutes,
      playSound: liveReminder.isAlarmEnabled,
      vibrate: liveReminder.isAlarmEnabled,
    );

    if (liveReminder.isAlarmEnabled) {
      startAlarmRing(ringtoneUri: liveReminder.soundKey);
    } else {
      AlarmSoundService.instance.playNotificationChime(
        vibrate: true,
        ringtoneUri: liveReminder.soundKey,
      );
    }

    if (liveReminder.isRecurring) {
      final nextAt = liveReminder
          .nextOccurrenceAfter(DateTime.now().add(const Duration(seconds: 2)));
      if (nextAt != null) {
        final nextItem = liveReminder.copyWith(
          scheduledAt: nextAt,
          clearSnoozedUntil: true,
          isMissed: false,
        );
        await updateReminder(nextItem);
      }
    }

    notifyListeners();
  }

  void startAlarmRing(
      {int repeatCount = 4,
      String ringtoneUri = 'default',
      double volume = 0.85}) {
    stopAlarmRing();
    AlarmSoundService.instance.startAlarm(
      vibrate: true,
      maxDurationSeconds: (repeatCount * 6).clamp(20, 60),
      ringtoneUri: ringtoneUri,
      volume: volume,
    );
  }

  void stopAlarmRing() {
    _alarmRingTimer?.cancel();
    _alarmRingTimer = null;
    AlarmSoundService.instance.stopAlarm();
  }

  static String _formatTime(DateTime dt) {
    final h = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final m = dt.minute.toString().padLeft(2, '0');
    final amPm = dt.hour >= 12 ? 'PM' : 'AM';
    return '$h:$m $amPm';
  }
}
