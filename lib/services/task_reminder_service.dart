import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/task_reminder.dart';
import 'notification_service.dart';

class TaskReminderService extends ChangeNotifier {
  static final TaskReminderService instance = TaskReminderService._init();
  static const String _prefsKey = 'task_reminders_v1';

  List<TaskReminder> _reminders = [];
  final Map<String, Timer> _timers = {};
  Timer? _alarmRingTimer;
  TaskReminder? _pendingTriggeredReminder;
  bool _loaded = false;

  TaskReminderService._init();

  List<TaskReminder> get reminders => List.unmodifiable(_reminders);
  TaskReminder? get pendingTriggeredReminder => _pendingTriggeredReminder;

  int get activeCount => _reminders.where((r) => !r.isCompleted).length;

  Future<void> initialize() async {
    if (_loaded) return;
    _loaded = true;
    await _loadFromPrefs();
    _rescheduleAllTimers();
  }

  Future<void> _loadFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw) as List<dynamic>;
        _reminders = decoded
            .map((e) => TaskReminder.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
        _reminders.sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
      }
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _saveToPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(_reminders.map((e) => e.toJson()).toList());
      await prefs.setString(_prefsKey, encoded);
    } catch (_) {}
  }

  Future<void> addReminder(TaskReminder reminder) async {
    await initialize();
    await NotificationService.instance.requestPermission();
    _reminders.add(reminder);
    _reminders.sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    await _saveToPrefs();
    _scheduleTimerFor(reminder);
    notifyListeners();
  }

  Future<void> updateReminder(TaskReminder reminder) async {
    await initialize();
    final idx = _reminders.indexWhere((r) => r.id == reminder.id);
    if (idx != -1) {
      _reminders[idx] = reminder;
      _reminders.sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
      await _saveToPrefs();
      _timers[reminder.id]?.cancel();
      _timers.remove(reminder.id);
      if (!reminder.isCompleted) {
        _scheduleTimerFor(reminder);
      }
      notifyListeners();
    }
  }

  Future<void> toggleComplete(String id) async {
    final idx = _reminders.indexWhere((r) => r.id == id);
    if (idx == -1) return;
    final current = _reminders[idx];
    final updated = current.copyWith(isCompleted: !current.isCompleted);
    await updateReminder(updated);
  }

  Future<void> deleteReminder(String id) async {
    _timers[id]?.cancel();
    _timers.remove(id);
    _reminders.removeWhere((r) => r.id == id);
    await _saveToPrefs();
    notifyListeners();
  }

  Future<void> snoozeReminder(TaskReminder reminder, {int minutes = 5}) async {
    stopAlarmRing();
    _pendingTriggeredReminder = null;
    final snoozed = reminder.copyWith(
      scheduledAt: DateTime.now().add(Duration(minutes: minutes)),
      isCompleted: false,
    );
    await updateReminder(snoozed);
  }

  void clearPendingTriggered() {
    stopAlarmRing();
    _pendingTriggeredReminder = null;
    notifyListeners();
  }

  void _rescheduleAllTimers() {
    for (final t in _timers.values) {
      t.cancel();
    }
    _timers.clear();

    final now = DateTime.now();
    for (final r in _reminders) {
      if (r.isCompleted) continue;
      if (r.scheduledAt.isAfter(now)) {
        _scheduleTimerFor(r);
      }
    }
  }

  void _scheduleTimerFor(TaskReminder reminder) {
    _timers[reminder.id]?.cancel();
    if (reminder.isCompleted) return;
    final diff = reminder.scheduledAt.difference(DateTime.now());
    if (diff.isNegative) return;

    _timers[reminder.id] = Timer(diff, () {
      _triggerTaskAlarm(reminder);
    });
  }

  Future<void> _triggerTaskAlarm(TaskReminder reminder) async {
    _pendingTriggeredReminder = reminder;

    await NotificationService.instance.showTaskAlarmNotification(
      id: reminder.id.hashCode.abs(),
      title: reminder.title,
      body: reminder.note.isNotEmpty
          ? reminder.note
          : 'Reminder scheduled for ${_formatTime(reminder.scheduledAt)}',
      playSound: reminder.isAlarmEnabled,
      vibrate: reminder.isAlarmEnabled,
    );

    if (reminder.isAlarmEnabled) {
      startAlarmRing();
    }

    if (reminder.repeatDaily) {
      final nextDay = reminder.copyWith(
        scheduledAt: reminder.scheduledAt.add(const Duration(days: 1)),
      );
      await updateReminder(nextDay);
    }

    notifyListeners();
  }

  void startAlarmRing({int repeatCount = 4}) {
    stopAlarmRing();
    int count = 0;
    _playSinglePulse();
    _alarmRingTimer = Timer.periodic(const Duration(seconds: 2), (timer) {
      count++;
      if (count >= repeatCount) {
        timer.cancel();
        return;
      }
      _playSinglePulse();
    });
  }

  void _playSinglePulse() {
    try {
      SystemSound.play(SystemSoundType.alert);
      HapticFeedback.vibrate();
      HapticFeedback.heavyImpact();
    } catch (_) {}
  }

  void stopAlarmRing() {
    _alarmRingTimer?.cancel();
    _alarmRingTimer = null;
  }

  static String _formatTime(DateTime dt) {
    final h = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final m = dt.minute.toString().padLeft(2, '0');
    final amPm = dt.hour >= 12 ? 'PM' : 'AM';
    return '$h:$m $amPm';
  }
}
