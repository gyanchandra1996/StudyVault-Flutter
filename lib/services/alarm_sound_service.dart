import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Plays real device alarm / notification sounds via native Android MediaPlayer
/// (using USAGE_ALARM) with graceful fallback on other platforms.
class AlarmSoundService {
  AlarmSoundService._();
  static final AlarmSoundService instance = AlarmSoundService._();

  static const MethodChannel _channel = MethodChannel('com.studyvault.app/alarm');
  Timer? _autoStopTimer;
  Timer? _hapticTimer;

  /// Plays a looping alarm sound + optional vibration until [stopAlarm] is called
  /// or [maxDurationSeconds] elapses.
  Future<void> startAlarm({
    bool vibrate = true,
    int maxDurationSeconds = 45,
  }) async {
    await stopAlarm();

    bool nativePlayed = false;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        final res = await _channel.invokeMethod<bool>('playAlarm');
        nativePlayed = res == true;
      } catch (_) {
        nativePlayed = false;
      }
    }

    if (!nativePlayed) {
      try {
        SystemSound.play(SystemSoundType.alert);
      } catch (_) {}
    }

    if (vibrate) {
      _triggerVibration();
      _hapticTimer = Timer.periodic(const Duration(seconds: 2), (_) {
        _triggerVibration();
        if (!nativePlayed) {
          try {
            SystemSound.play(SystemSoundType.alert);
          } catch (_) {}
        }
      });
    }

    _autoStopTimer = Timer(Duration(seconds: maxDurationSeconds), () {
      stopAlarm();
    });
  }

  /// Plays a single notification chime (for non-alarm reminders).
  Future<void> playNotificationChime({bool vibrate = true}) async {
    if (vibrate) {
      _triggerVibration();
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        final res = await _channel.invokeMethod<bool>('playNotification');
        if (res == true) return;
      } catch (_) {}
    }
    try {
      SystemSound.play(SystemSoundType.alert);
    } catch (_) {}
  }

  Future<void> stopAlarm() async {
    _autoStopTimer?.cancel();
    _autoStopTimer = null;
    _hapticTimer?.cancel();
    _hapticTimer = null;

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        await _channel.invokeMethod('stopAlarm');
      } catch (_) {}
    }
  }

  void _triggerVibration() {
    try {
      HapticFeedback.vibrate();
      HapticFeedback.heavyImpact();
    } catch (_) {}
  }
}
