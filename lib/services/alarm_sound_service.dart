import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class DeviceRingtone {
  final String title;
  final String uri;
  final String type;

  const DeviceRingtone({
    required this.title,
    required this.uri,
    required this.type,
  });
}

/// Plays device alarms / ringtones / notifications via native Android MediaPlayer
/// and bridges native AlarmManager + ForegroundService scheduling & notification state sync.
class AlarmSoundService {
  AlarmSoundService._() {
    _channel.setMethodCallHandler(_handleNativeCallback);
  }

  static final AlarmSoundService instance = AlarmSoundService._();

  static const MethodChannel _channel =
      MethodChannel('com.studyvault.app/alarm');
  Timer? _autoStopTimer;
  Timer? _hapticTimer;

  void Function(String itemId, bool isAlarm, String event)?
      onNativeStateChanged;

  Future<void> _handleNativeCallback(MethodCall call) async {
    if (call.method == 'onAlarmStateChanged') {
      final args = call.arguments;
      if (args is Map) {
        final itemId = args['itemId']?.toString() ?? '';
        final isAlarm = args['isAlarm'] == true;
        final event = args['event']?.toString() ?? '';
        onNativeStateChanged?.call(itemId, isAlarm, event);
      }
    }
  }

  Future<void> startAlarm({
    bool vibrate = true,
    int maxDurationSeconds = 45,
    String ringtoneUri = 'default',
    double volume = 0.85,
  }) async {
    await stopAlarm();

    bool nativePlayed = false;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        final res = await _channel.invokeMethod<bool>('playAlarm', {
          'ringtoneUri': ringtoneUri,
          'volume': volume.clamp(0.1, 1.0),
        });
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

  Future<void> playNotificationChime({
    bool vibrate = true,
    String ringtoneUri = 'default',
    double volume = 0.85,
  }) async {
    if (vibrate) {
      _triggerVibration();
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        final res = await _channel.invokeMethod<bool>('playNotification', {
          'ringtoneUri': ringtoneUri,
          'volume': volume.clamp(0.1, 1.0),
        });
        if (res == true) return;
      } catch (_) {}
    }
    try {
      SystemSound.play(SystemSoundType.alert);
    } catch (_) {}
  }

  Future<void> previewRingtone({
    required String ringtoneUri,
    double volume = 0.85,
  }) async {
    await stopAlarm();
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        await _channel.invokeMethod<bool>('previewRingtone', {
          'ringtoneUri': ringtoneUri,
          'volume': volume.clamp(0.1, 1.0),
        });
        _autoStopTimer = Timer(const Duration(seconds: 6), () {
          stopAlarm();
        });
        return;
      } catch (_) {}
    }
    SystemSound.play(SystemSoundType.alert);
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

  Future<List<DeviceRingtone>> getDeviceRingtones() async {
    const fallback = [
      DeviceRingtone(
          title: 'Default System Alarm', uri: 'default', type: 'alarm'),
      DeviceRingtone(
          title: 'Gentle Study Chime', uri: 'chime', type: 'notification'),
    ];
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return fallback;
    }
    try {
      final raw =
          await _channel.invokeMethod<List<dynamic>>('getAlarmRingtones');
      if (raw == null || raw.isEmpty) return fallback;
      return raw
          .whereType<Map>()
          .map(
            (m) => DeviceRingtone(
              title: m['title']?.toString() ?? 'Alarm Tone',
              uri: m['uri']?.toString() ?? 'default',
              type: m['type']?.toString() ?? 'alarm',
            ),
          )
          .toList();
    } catch (_) {
      return fallback;
    }
  }

  Future<bool> scheduleNativeTrigger({
    required int triggerAtMs,
    required String itemId,
    required bool isAlarm,
    required int notifId,
    required String title,
    required String body,
    String ringtoneUri = 'default',
    double volume = 0.85,
    bool vibrate = true,
    int snoozeMinutes = 5,
    String category = 'Study',
  }) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      final ok = await _channel.invokeMethod<bool>('scheduleNativeTrigger', {
        'triggerAtMs': triggerAtMs,
        'itemId': itemId,
        'isAlarm': isAlarm,
        'notifId': notifId,
        'title': title,
        'body': body,
        'ringtoneUri': ringtoneUri,
        'volume': volume.clamp(0.1, 1.0),
        'vibrate': vibrate,
        'snoozeMinutes': snoozeMinutes.clamp(1, 60),
        'category': category,
      });
      return ok == true;
    } catch (_) {
      return false;
    }
  }

  Future<void> cancelNativeTrigger({
    required String itemId,
    required bool isAlarm,
    required int notifId,
  }) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod('cancelNativeTrigger', {
        'itemId': itemId,
        'isAlarm': isAlarm,
        'notifId': notifId,
      });
    } catch (_) {}
  }

  Future<void> rescheduleAllFromDb() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod('rescheduleAllFromDb');
    } catch (_) {}
  }

  Future<bool> canScheduleExactAlarms() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return true;
    try {
      final res = await _channel.invokeMethod<bool>('canScheduleExactAlarms');
      return res ?? true;
    } catch (_) {
      return true;
    }
  }

  Future<bool> openExactAlarmSettings() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      final res = await _channel.invokeMethod<bool>('openExactAlarmSettings');
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  void _triggerVibration() {
    try {
      HapticFeedback.vibrate();
      HapticFeedback.heavyImpact();
    } catch (_) {}
  }
}
