import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import '../database/app_database.dart';
import '../models/alarm_item.dart';
import 'alarm_sound_service.dart';
import 'notification_service.dart';

class AlarmService extends ChangeNotifier {
  AlarmService._();
  static final AlarmService instance = AlarmService._();

  List<AlarmItem> _alarms = [];
  bool _loaded = false;
  bool _loading = false;
  final Map<String, Timer> _fgTimers = {};

  List<AlarmItem> get alarms => List.unmodifiable(_alarms);
  List<AlarmItem> get enabledAlarms =>
      _alarms.where((a) => a.isEnabled).toList();

  AlarmItem? get nextUpcomingAlarm {
    final now = DateTime.now();
    AlarmItem? best;
    DateTime? bestAt;
    for (final alarm in _alarms) {
      if (!alarm.isEnabled) continue;
      final t = alarm.computeNextTrigger(now);
      if (t != null && (bestAt == null || t.isBefore(bestAt))) {
        bestAt = t;
        best = alarm;
      }
    }
    return best;
  }

  DateTime? nextTriggerFor(AlarmItem alarm) =>
      alarm.computeNextTrigger(DateTime.now());

  Future<void> initialize() async {
    if (_loaded) return;
    _loaded = true;
    await reloadFromDb();
  }

  Future<void> reloadFromDb() async {
    if (_loading) return;
    _loading = true;
    try {
      final db = await AppDatabase.instance.database;
      final rows = await db.query('alarms', orderBy: 'hour ASC, minute ASC');
      _alarms = rows.map((m) => AlarmItem.fromMap(m)).toList();
      _rescheduleForegroundTimers();
      notifyListeners();
    } catch (_) {
    } finally {
      _loading = false;
    }
  }

  Future<void> addOrUpdateAlarm(AlarmItem item) async {
    await initialize();
    await NotificationService.instance.requestPermission();

    final now = DateTime.now();
    final nextAt = item.isEnabled ? item.computeNextTrigger(now) : null;
    final prepared = item.copyWith(
      nextTriggerAt: nextAt,
      clearNextTrigger: !item.isEnabled,
    );

    final db = await AppDatabase.instance.database;
    await db.insert('alarms', prepared.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);

    final idx = _alarms.indexWhere((a) => a.id == prepared.id);
    if (idx == -1) {
      _alarms.add(prepared);
    } else {
      _alarms[idx] = prepared;
    }
    _alarms.sort(
        (a, b) => (a.hour * 60 + a.minute).compareTo(b.hour * 60 + b.minute));

    if (prepared.isEnabled && nextAt != null) {
      await _scheduleAlarm(prepared, nextAt);
    } else {
      await _cancelAlarm(prepared);
    }
    _rescheduleForegroundTimers();
    notifyListeners();
  }

  Future<void> toggleAlarm(String id, bool enabled) async {
    await initialize();
    final idx = _alarms.indexWhere((a) => a.id == id);
    if (idx == -1) return;
    final updated = _alarms[idx].copyWith(
      isEnabled: enabled,
      clearSnoozedUntil: true,
      snoozeCount: 0,
    );
    await addOrUpdateAlarm(updated);
  }

  Future<void> deleteAlarm(String id) async {
    await initialize();
    final idx = _alarms.indexWhere((a) => a.id == id);
    if (idx != -1) {
      await _cancelAlarm(_alarms[idx]);
      _alarms.removeAt(idx);
    }
    final db = await AppDatabase.instance.database;
    await db.delete('alarms', where: 'id = ?', whereArgs: [id]);
    _rescheduleForegroundTimers();
    notifyListeners();
  }

  Future<void> snoozeAlarm(AlarmItem alarm) async {
    await AlarmSoundService.instance.stopAlarm();
    final snoozeAt = DateTime.now().add(Duration(minutes: alarm.snoozeMinutes));
    final updated = alarm.copyWith(
      isEnabled: true,
      snoozedUntil: snoozeAt,
      nextTriggerAt: snoozeAt,
      snoozeCount: alarm.snoozeCount + 1,
    );
    await addOrUpdateAlarm(updated);
  }

  Future<void> dismissAlarm(AlarmItem alarm) async {
    await AlarmSoundService.instance.stopAlarm();
    await _cancelAlarm(alarm);
    if (alarm.isRecurring) {
      final nextAt = alarm.copyWith(clearSnoozedUntil: true).computeNextTrigger(
            DateTime.now().add(const Duration(minutes: 1)),
          );
      await addOrUpdateAlarm(
        alarm.copyWith(
            clearSnoozedUntil: true, snoozeCount: 0, nextTriggerAt: nextAt),
      );
    } else {
      await addOrUpdateAlarm(
        alarm.copyWith(
            isEnabled: false,
            clearSnoozedUntil: true,
            snoozeCount: 0,
            clearNextTrigger: true),
      );
    }
  }

  Future<void> _scheduleAlarm(AlarmItem alarm, DateTime triggerAt) async {
    await AlarmSoundService.instance.scheduleNativeTrigger(
      triggerAtMs: triggerAt.millisecondsSinceEpoch,
      itemId: alarm.id,
      isAlarm: true,
      notifId: alarm.notifId,
      title: alarm.label,
      body: '${alarm.formattedTime12h} • ${alarm.repeatSummary()}',
      ringtoneUri: alarm.ringtoneUri,
      volume: alarm.volume,
      vibrate: alarm.vibrate,
      snoozeMinutes: alarm.snoozeMinutes,
      category: 'Alarm',
    );
  }

  Future<void> _cancelAlarm(AlarmItem alarm) async {
    _fgTimers[alarm.id]?.cancel();
    _fgTimers.remove(alarm.id);
    await AlarmSoundService.instance.cancelNativeTrigger(
      itemId: alarm.id,
      isAlarm: true,
      notifId: alarm.notifId,
    );
  }

  void _rescheduleForegroundTimers() {
    for (final t in _fgTimers.values) {
      t.cancel();
    }
    _fgTimers.clear();
  }
}
