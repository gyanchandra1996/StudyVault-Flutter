import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/alarm_sound_service.dart';
import '../services/notification_service.dart';

class PomodoroProvider extends ChangeNotifier {
  int _workMinutes = 25;
  int _breakMinutes = 5;
  int _remainingSeconds = 25 * 60;
  bool _isRunning = false;
  bool _isWorkMode = true;
  bool _alarmEnabled = true;
  bool _alarmVibrate = true;
  int _alarmRepeatCount = 4;
  String? _pendingAlarmMessage;
  Timer? _timer;
  Timer? _alarmRingTimer;
  int? _targetEndEpochMs;

  PomodoroProvider() {
    _loadDurations();
  }

  Future<void> _loadDurations() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final w = prefs.getInt('pomodoro_work_minutes');
      final b = prefs.getInt('pomodoro_break_minutes');
      final alarmOn = prefs.getBool('pomodoro_alarm_enabled');
      final vibOn = prefs.getBool('pomodoro_alarm_vibrate');
      final repeat = prefs.getInt('pomodoro_alarm_repeat');
      if (w != null && w > 0) _workMinutes = w;
      if (b != null && b > 0) _breakMinutes = b;
      if (alarmOn != null) _alarmEnabled = alarmOn;
      if (vibOn != null) _alarmVibrate = vibOn;
      if (repeat != null && repeat > 0) _alarmRepeatCount = repeat;
      _remainingSeconds = (_isWorkMode ? _workMinutes : _breakMinutes) * 60;
      notifyListeners();
    } catch (_) {}
  }

  int get workMinutes => _workMinutes;
  int get breakMinutes => _breakMinutes;
  int get remainingSeconds => _remainingSeconds;
  bool get isRunning => _isRunning;
  bool get isWorkMode => _isWorkMode;
  bool get alarmEnabled => _alarmEnabled;
  bool get alarmVibrate => _alarmVibrate;
  int get alarmRepeatCount => _alarmRepeatCount;
  String? get pendingAlarmMessage => _pendingAlarmMessage;

  String get formattedTime {
    final mins = _remainingSeconds ~/ 60;
    final secs = _remainingSeconds % 60;
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  double get progress {
    final total = (_isWorkMode ? _workMinutes : _breakMinutes) * 60;
    if (total == 0) return 0;
    return (total - _remainingSeconds) / total;
  }

  void clearPendingAlarm() {
    stopAlarm();
    _pendingAlarmMessage = null;
    notifyListeners();
  }

  void stopAlarm() {
    _alarmRingTimer?.cancel();
    _alarmRingTimer = null;
    AlarmSoundService.instance.stopAlarm();
  }

  void _triggerAlarm({required bool justFinishedWork}) {
    NotificationService.instance.showPomodoroAlarmNotification(
      isWorkFinished: justFinishedWork,
      nextMinutes: justFinishedWork ? _breakMinutes : _workMinutes,
      playSound: _alarmEnabled,
      vibrate: _alarmVibrate,
    );

    if (!_alarmEnabled && !_alarmVibrate) return;

    stopAlarm();
    if (_alarmEnabled) {
      AlarmSoundService.instance.startAlarm(
        vibrate: _alarmVibrate,
        maxDurationSeconds: (_alarmRepeatCount * 5).clamp(15, 45),
      );
    } else if (_alarmVibrate) {
      AlarmSoundService.instance.playNotificationChime(vibrate: true);
    }
  }

  void testAlarm() {
    stopAlarm();
    AlarmSoundService.instance.startAlarm(
      vibrate: _alarmVibrate,
      maxDurationSeconds: 5,
    );
    NotificationService.instance.showPomodoroAlarmNotification(
      isWorkFinished: true,
      nextMinutes: _breakMinutes,
      playSound: _alarmEnabled,
      vibrate: _alarmVibrate,
    );
  }

  Future<void> setAlarmSettings({
    bool? alarmEnabled,
    bool? alarmVibrate,
    int? alarmRepeatCount,
  }) async {
    if (alarmEnabled != null) _alarmEnabled = alarmEnabled;
    if (alarmVibrate != null) _alarmVibrate = alarmVibrate;
    if (alarmRepeatCount != null && alarmRepeatCount > 0) {
      _alarmRepeatCount = alarmRepeatCount;
    }
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('pomodoro_alarm_enabled', _alarmEnabled);
      await prefs.setBool('pomodoro_alarm_vibrate', _alarmVibrate);
      await prefs.setInt('pomodoro_alarm_repeat', _alarmRepeatCount);
    } catch (_) {}
  }

  void start() {
    if (_isRunning) return;
    stopAlarm();
    NotificationService.instance.requestPermission();
    _isRunning = true;
    _targetEndEpochMs =
        DateTime.now().millisecondsSinceEpoch + (_remainingSeconds * 1000);
    NotificationService.instance.schedulePomodoroCompletion(
      delaySeconds: _remainingSeconds,
      isWorkFinished: _isWorkMode,
      nextMinutes: _isWorkMode ? _breakMinutes : _workMinutes,
    );
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      final targetMs = _targetEndEpochMs;
      if (targetMs != null) {
        final left =
            ((targetMs - DateTime.now().millisecondsSinceEpoch) / 1000).ceil();
        _remainingSeconds = left.clamp(0, 7200);
      } else if (_remainingSeconds > 0) {
        _remainingSeconds--;
      }

      if (_remainingSeconds > 0) {
        notifyListeners();
      } else {
        // Timer reached zero - alarm and switch mode
        _targetEndEpochMs = null;
        final justFinishedWork = _isWorkMode;
        _triggerAlarm(justFinishedWork: justFinishedWork);
        _isRunning = false;
        timer.cancel();

        _isWorkMode = !_isWorkMode;
        _remainingSeconds = (_isWorkMode ? _workMinutes : _breakMinutes) * 60;

        _pendingAlarmMessage = justFinishedWork
            ? '⏰ Study Focus session complete!\nTake a well-deserved $_breakMinutes minute break to refresh your mind. ☕'
            : '🔔 Break finished!\nReady for your next focused study session? 📚';

        notifyListeners();
      }
    });
    notifyListeners();
  }

  void pause() {
    final targetMs = _targetEndEpochMs;
    if (_isRunning && targetMs != null) {
      _remainingSeconds =
          ((targetMs - DateTime.now().millisecondsSinceEpoch) / 1000)
              .ceil()
              .clamp(0, 7200);
    }
    _targetEndEpochMs = null;
    _isRunning = false;
    _timer?.cancel();
    NotificationService.instance.cancelPomodoroCompletion();
    notifyListeners();
  }

  void reset() {
    stopAlarm();
    _targetEndEpochMs = null;
    _isRunning = false;
    _timer?.cancel();
    NotificationService.instance.cancelPomodoroCompletion();
    _remainingSeconds = (_isWorkMode ? _workMinutes : _breakMinutes) * 60;
    notifyListeners();
  }

  void switchMode(bool workMode) {
    stopAlarm();
    _targetEndEpochMs = null;
    _isWorkMode = workMode;
    _remainingSeconds = (_isWorkMode ? _workMinutes : _breakMinutes) * 60;
    _isRunning = false;
    _timer?.cancel();
    NotificationService.instance.cancelPomodoroCompletion();
    notifyListeners();
  }

  Future<void> setDurations(int work, int breakTime) async {
    _workMinutes = work > 0 ? work : 25;
    _breakMinutes = breakTime > 0 ? breakTime : 5;
    _isRunning = false;
    _timer?.cancel();
    _remainingSeconds = (_isWorkMode ? _workMinutes : _breakMinutes) * 60;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('pomodoro_work_minutes', _workMinutes);
      await prefs.setInt('pomodoro_break_minutes', _breakMinutes);
    } catch (_) {}
  }

  @override
  void dispose() {
    _timer?.cancel();
    _alarmRingTimer?.cancel();
    super.dispose();
  }
}
