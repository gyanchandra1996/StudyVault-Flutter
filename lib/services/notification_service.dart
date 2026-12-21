import 'dart:io';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import '../database/app_database.dart';
import '../models/alarm_item.dart';
import '../models/target_exam_reminder.dart';
import '../models/task_reminder.dart';
import 'alarm_sound_service.dart';

/// Background isolate handler for notification action buttons so Dismiss, Stop,
/// Snooze, Turn Off, and Mark Completed update SQLite immediately without opening UI.
@pragma('vm:entry-point')
Future<void> notificationTapBackground(NotificationResponse response) async {
  WidgetsFlutterBinding.ensureInitialized();
  final actionId = response.actionId ?? '';
  final payload = response.payload ?? '';
  if (actionId.isEmpty && payload.isEmpty) return;

  try {
    final db = await AppDatabase.instance.database;
    final now = DateTime.now();

    if (payload.startsWith(NotificationService.taskAlarmPayloadPrefix)) {
      final taskId =
          payload.substring(NotificationService.taskAlarmPayloadPrefix.length);
      final rows = await db.query('task_reminders',
          where: 'id = ?', whereArgs: [taskId], limit: 1);
      if (rows.isEmpty) return;
      final rem = TaskReminder.fromMap(rows.first);
      final plugin = FlutterLocalNotificationsPlugin();
      await plugin.cancel(rem.notifId);

      String historyAction = 'dismissed';
      if (actionId == NotificationService.actionMarkCompleted) {
        historyAction = 'completed';
        await db.update(
          'task_reminders',
          {
            'is_completed': 1,
            'is_missed': 0,
            'completed_at': now.toIso8601String(),
            'snoozed_until': null,
            'updated_at': now.millisecondsSinceEpoch,
          },
          where: 'id = ?',
          whereArgs: [taskId],
        );
      } else if (actionId == NotificationService.actionTurnOff) {
        historyAction = 'turned_off';
        await db.update(
          'task_reminders',
          {
            'is_alarm_enabled': 0,
            'snoozed_until': null,
            'updated_at': now.millisecondsSinceEpoch,
          },
          where: 'id = ?',
          whereArgs: [taskId],
        );
      } else if (actionId == NotificationService.actionSnooze) {
        historyAction = 'snoozed';
        final nextAt = now.add(Duration(minutes: rem.snoozeMinutes));
        await db.update(
          'task_reminders',
          {
            'scheduled_at': nextAt.toIso8601String(),
            'snoozed_until': nextAt.toIso8601String(),
            'is_missed': 0,
            'updated_at': now.millisecondsSinceEpoch,
          },
          where: 'id = ?',
          whereArgs: [taskId],
        );
      }
      await db.insert('reminder_history', {
        'reminder_id': taskId,
        'title': rem.title,
        'category': rem.displayCategory,
        'action': historyAction,
        'occurred_at': now.toIso8601String(),
        'details': 'Notification action',
      });
    } else if (payload.startsWith(NotificationService.alarmPayloadPrefix)) {
      final alarmId =
          payload.substring(NotificationService.alarmPayloadPrefix.length);
      final rows = await db.query('alarms',
          where: 'id = ?', whereArgs: [alarmId], limit: 1);
      if (rows.isEmpty) return;
      final alarm = AlarmItem.fromMap(rows.first);
      final plugin = FlutterLocalNotificationsPlugin();
      await plugin.cancel(alarm.notifId);

      if (actionId == NotificationService.actionSnooze) {
        final nextAt = now.add(Duration(minutes: alarm.snoozeMinutes));
        await db.update(
          'alarms',
          {
            'is_enabled': 1,
            'snoozed_until': nextAt.toIso8601String(),
            'next_trigger_at': nextAt.toIso8601String(),
            'snooze_count': alarm.snoozeCount + 1,
            'updated_at': now.millisecondsSinceEpoch,
          },
          where: 'id = ?',
          whereArgs: [alarmId],
        );
      } else {
        await db.update(
          'alarms',
          {
            'is_enabled': alarm.isRecurring ? 1 : 0,
            'snoozed_until': null,
            'snooze_count': 0,
            'updated_at': now.millisecondsSinceEpoch,
          },
          where: 'id = ?',
          whereArgs: [alarmId],
        );
      }
    }
  } catch (_) {}
}

class NotificationPermissionStatus {
  final bool notificationsGranted;
  final bool exactAlarmsGranted;

  const NotificationPermissionStatus({
    required this.notificationsGranted,
    required this.exactAlarmsGranted,
  });

  bool get allGranted => notificationsGranted && exactAlarmsGranted;
}

class NotificationService {
  static final NotificationService instance = NotificationService._init();

  // Strictly partitioned notification ID spaces (zero collisions)
  static const int dailyQuoteNotifId = 77777;
  static const int testTaskAlarmNotifId = 77778;
  static const int dailyQuoteScheduledNotifId = 77779;
  static const int pomodoroNotifId = 88888;
  static const int testNotifId = 99999;

  static const String dailyQuotePayload = 'daily_quote';
  static const String taskAlarmPayloadPrefix = 'task_alarm:';
  static const String examReminderPayloadPrefix = 'exam_reminder:';
  static const String alarmPayloadPrefix = 'alarm:';

  static const String actionStopAlarm = 'stop_alarm';
  static const String actionDismiss = 'dismiss';
  static const String actionSnooze = 'snooze';
  static const String actionTurnOff = 'turn_off';
  static const String actionMarkCompleted = 'mark_completed';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _isInitialized = false;
  bool _tzInitialized = false;
  bool _permissionRequestedOnce = false;

  VoidCallback? onDailyQuoteNotificationTap;
  void Function(String taskId)? onTaskReminderNotificationTap;
  void Function(String alarmId)? onAlarmNotificationTap;
  VoidCallback? onExamReminderNotificationTap;
  void Function(String actionId, String payload)? onActionPerformedForeground;

  NotificationService._init();

  void _ensureTimezoneInitialized() {
    if (_tzInitialized) return;
    _tzInitialized = true;
    try {
      tzdata.initializeTimeZones();
      final offset = DateTime.now().timeZoneOffset;
      final offsetMs = offset.inMilliseconds;
      if (offset.inMinutes == 330) {
        tz.setLocalLocation(tz.getLocation('Asia/Kolkata'));
        return;
      }
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      for (final loc in tz.timeZoneDatabase.locations.values) {
        if (loc.timeZone(nowMs).offset == offsetMs) {
          tz.setLocalLocation(loc);
          return;
        }
      }
      tz.setLocalLocation(tz.getLocation('Asia/Kolkata'));
    } catch (_) {}
  }

  static int examNotificationId(int? examId) =>
      100000 + ((examId ?? 100).abs() % 50000);

  static int taskNotificationId(String taskId) => stableTaskNotifId(taskId);

  static int alarmNotificationId(String alarmId) => stableAlarmNotifId(alarmId);

  Future<bool> _isHindiLocale() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString('appLocaleCode') == 'hi';
    } catch (_) {
      return false;
    }
  }

  Future<void> initialize() async {
    if (_isInitialized || Platform.environment.containsKey('FLUTTER_TEST')) {
      return;
    }
    try {
      _ensureTimezoneInitialized();
      const androidSettings =
          AndroidInitializationSettings('@mipmap/ic_launcher');
      const initSettings = InitializationSettings(android: androidSettings);

      await _plugin.initialize(
        initSettings,
        onDidReceiveNotificationResponse: (response) async {
          final actionId = response.actionId ?? '';
          final payload = response.payload ?? '';
          if (actionId.isNotEmpty) {
            await AlarmSoundService.instance.stopAlarm();
            await notificationTapBackground(response);
            onActionPerformedForeground?.call(actionId, payload);
            return;
          }
          if (payload == dailyQuotePayload) {
            onDailyQuoteNotificationTap?.call();
          } else if (payload.startsWith(taskAlarmPayloadPrefix)) {
            onTaskReminderNotificationTap
                ?.call(payload.substring(taskAlarmPayloadPrefix.length));
          } else if (payload.startsWith(examReminderPayloadPrefix)) {
            onExamReminderNotificationTap?.call();
          } else if (payload.startsWith(alarmPayloadPrefix)) {
            final id = payload.substring(alarmPayloadPrefix.length);
            if (onAlarmNotificationTap != null) {
              onAlarmNotificationTap!(id);
            } else {
              onTaskReminderNotificationTap?.call('');
            }
          }
        },
        onDidReceiveBackgroundNotificationResponse: notificationTapBackground,
      ).timeout(const Duration(seconds: 2));
      _isInitialized = true;
    } catch (_) {}
  }

  Future<bool> launchedFromDailyQuoteNotification() async {
    if (Platform.environment.containsKey('FLUTTER_TEST')) return false;
    try {
      await initialize();
      final details = await _plugin.getNotificationAppLaunchDetails();
      return details?.didNotificationLaunchApp == true &&
          details?.notificationResponse?.payload == dailyQuotePayload;
    } catch (_) {
      return false;
    }
  }

  Future<NotificationPermissionStatus> checkPermissions() async {
    if (Platform.environment.containsKey('FLUTTER_TEST') ||
        !Platform.isAndroid) {
      return const NotificationPermissionStatus(
          notificationsGranted: true, exactAlarmsGranted: true);
    }
    try {
      await initialize();
      final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final notifOk = await androidPlugin?.areNotificationsEnabled() ?? true;
      final exactOk = await AlarmSoundService.instance.canScheduleExactAlarms();
      return NotificationPermissionStatus(
        notificationsGranted: notifOk,
        exactAlarmsGranted: exactOk,
      );
    } catch (_) {
      return const NotificationPermissionStatus(
          notificationsGranted: true, exactAlarmsGranted: true);
    }
  }

  Future<NotificationPermissionStatus> requestPermission(
      {bool force = false}) async {
    if (Platform.environment.containsKey('FLUTTER_TEST') ||
        !Platform.isAndroid) {
      return const NotificationPermissionStatus(
          notificationsGranted: true, exactAlarmsGranted: true);
    }
    if (_permissionRequestedOnce && !force) {
      return checkPermissions();
    }
    _permissionRequestedOnce = true;
    try {
      await initialize();
      final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.requestNotificationsPermission();
      if (force) {
        final canExact =
            await AlarmSoundService.instance.canScheduleExactAlarms();
        if (!canExact) {
          await androidPlugin?.requestExactAlarmsPermission();
        }
      }
    } catch (_) {}
    return checkPermissions();
  }

  Future<void> scheduleExamReminder(TargetExamReminder exam) async {
    if (Platform.environment.containsKey('FLUTTER_TEST')) return;
    await initialize();
    final notifId = examNotificationId(exam.id);
    if (!exam.isNotificationEnabled) {
      await cancelExamReminder(exam.id ?? 100);
      return;
    }

    try {
      final days = exam.daysRemaining;
      if (days < 0) {
        await _plugin.cancel(notifId);
        return;
      }

      await requestPermission();
      _ensureTimezoneInitialized();
      final isHi = await _isHindiLocale();

      final androidDetails = AndroidNotificationDetails(
        'exam_reminders_channel',
        isHi ? 'लक्ष्य परीक्षा रिमाइंडर' : 'Target Exam Reminders',
        channelDescription: isHi
            ? 'दैनिक और परीक्षा उलटी गिनती सूचनाएं'
            : 'Daily and milestone study countdown notifications',
        importance: Importance.high,
        priority: Priority.high,
        icon: '@mipmap/ic_launcher',
      );
      final notificationDetails = NotificationDetails(android: androidDetails);

      final title = isHi
          ? '🎯 ${exam.title} परीक्षा रिमाइंडर'
          : '🎯 ${exam.title} Countdown';
      final body = days == 0
          ? (isHi
              ? '🚨 आज आपकी ${exam.title} परीक्षा है! शुभकामनाएं!'
              : '🚨 Today is your ${exam.title}! Give it your absolute best!')
          : (isHi
              ? '📚 अपनी ${exam.title} परीक्षा की तैयारी और रिवीज़न जारी रखें!'
              : '⏳ Keep revising for ${exam.title} — daily target focus check!');

      final timeParts = exam.reminderTime.split(':');
      final hour = timeParts.isNotEmpty
          ? (int.tryParse(timeParts[0]) ?? 8).clamp(0, 23)
          : 8;
      final minute = timeParts.length > 1
          ? (int.tryParse(timeParts[1]) ?? 0).clamp(0, 59)
          : 0;

      final now = tz.TZDateTime.now(tz.local);
      var scheduled =
          tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
      if (!scheduled.isAfter(now)) {
        scheduled = scheduled.add(const Duration(days: 1));
      }

      await _plugin.zonedSchedule(
        notifId,
        title,
        body,
        scheduled,
        notificationDetails,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.time,
        payload: '$examReminderPayloadPrefix${exam.id ?? 0}',
      );
    } catch (_) {}
  }

  Future<void> cancelExamReminder(int examId) async {
    if (Platform.environment.containsKey('FLUTTER_TEST')) return;
    try {
      await initialize();
      await _plugin.cancel(examNotificationId(examId));
      await _plugin.cancel(examId % 100000);
    } catch (_) {}
  }

  Future<List<AndroidNotificationAction>> _reminderActions(
      TaskReminder reminder) async {
    final isHi = await _isHindiLocale();
    return [
      AndroidNotificationAction(
        actionMarkCompleted,
        isHi ? 'पूर्ण चिह्नित करें' : 'Mark Completed',
        cancelNotification: true,
        showsUserInterface: false,
      ),
      AndroidNotificationAction(
        actionSnooze,
        isHi
            ? 'स्नूज़ (${reminder.snoozeMinutes}m)'
            : 'Snooze (${reminder.snoozeMinutes}m)',
        cancelNotification: true,
        showsUserInterface: false,
      ),
      AndroidNotificationAction(
        actionTurnOff,
        isHi ? 'रिमाइंडर बंद करें' : 'Turn Off',
        cancelNotification: true,
        showsUserInterface: false,
      ),
    ];
  }

  Future<void> scheduleTaskReminder(TaskReminder reminder) async {
    if (Platform.environment.containsKey('FLUTTER_TEST')) return;
    await initialize();
    final notifId = reminder.notifId;
    if (reminder.isCompleted) {
      await cancelTaskReminder(reminder.id, notifId: notifId);
      return;
    }

    final triggerAt = reminder.effectiveTriggerAt;
    if (!triggerAt.isAfter(DateTime.now())) {
      return;
    }

    // Prefer native Android AlarmManager + AlarmForegroundService for reliable
    // ringing, custom sound, wake lock, and background action buttons without opening app.
    if (Platform.isAndroid) {
      await AlarmSoundService.instance.scheduleNativeTrigger(
        triggerAtMs: triggerAt.millisecondsSinceEpoch,
        itemId: reminder.id,
        isAlarm: false,
        notifId: notifId,
        title: reminder.title,
        body: reminder.note.isNotEmpty
            ? reminder.note
            : '[${reminder.displayCategory}] Scheduled study reminder',
        ringtoneUri: reminder.soundKey,
        volume: 0.85,
        vibrate: reminder.isAlarmEnabled,
        snoozeMinutes: reminder.snoozeMinutes,
        category: reminder.displayCategory,
      );
      return;
    }

    try {
      await requestPermission();
      _ensureTimezoneInitialized();
      final actions = await _reminderActions(reminder);

      final androidDetails = AndroidNotificationDetails(
        'task_alarms_channel',
        'Task Reminders & Alarms',
        channelDescription: 'Alarm notifications for scheduled study tasks',
        importance: Importance.max,
        priority: Priority.max,
        playSound: reminder.isAlarmEnabled,
        enableVibration: reminder.isAlarmEnabled,
        fullScreenIntent: reminder.isAlarmEnabled,
        audioAttributesUsage: AudioAttributesUsage.alarm,
        category: AndroidNotificationCategory.alarm,
        icon: '@mipmap/ic_launcher',
        actions: actions,
      );
      final scheduled = tz.TZDateTime.from(triggerAt, tz.local);
      final status = await checkPermissions();
      await _plugin.zonedSchedule(
        notifId,
        '⏰ ${reminder.title}',
        reminder.note.isNotEmpty
            ? reminder.note
            : 'Scheduled task reminder is due now!',
        scheduled,
        NotificationDetails(android: androidDetails),
        androidScheduleMode: status.exactAlarmsGranted
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        payload: '$taskAlarmPayloadPrefix${reminder.id}',
      );
    } catch (_) {}
  }

  Future<void> cancelTaskReminder(String taskId, {int? notifId}) async {
    if (Platform.environment.containsKey('FLUTTER_TEST')) return;
    final resolvedId = notifId ?? taskNotificationId(taskId);
    try {
      await AlarmSoundService.instance.cancelNativeTrigger(
        itemId: taskId,
        isAlarm: false,
        notifId: resolvedId,
      );
      await initialize();
      await _plugin.cancel(resolvedId);
    } catch (_) {}
  }

  Future<void> showTestNotification(
      {required String title, required String body}) async {
    if (Platform.environment.containsKey('FLUTTER_TEST')) return;
    try {
      await initialize();
      const androidDetails = AndroidNotificationDetails(
        'test_channel',
        'Study Reminders',
        channelDescription: 'General Study Alerts',
        importance: Importance.high,
        priority: Priority.high,
        icon: '@mipmap/ic_launcher',
      );
      await _plugin.show(testNotifId, title, body,
          const NotificationDetails(android: androidDetails));
    } catch (_) {}
  }

  Future<void> showTaskAlarmNotification({
    required int id,
    required String title,
    required String body,
    String? taskId,
    int snoozeMinutes = 5,
    bool playSound = true,
    bool vibrate = true,
  }) async {
    if (Platform.environment.containsKey('FLUTTER_TEST')) return;
    try {
      await initialize();
      await requestPermission();
      final isHi = await _isHindiLocale();
      final actions = taskId == null
          ? const <AndroidNotificationAction>[]
          : <AndroidNotificationAction>[
              AndroidNotificationAction(
                actionStopAlarm,
                isHi ? 'अलार्म बंद करें' : 'Stop Alarm',
                cancelNotification: true,
                showsUserInterface: false,
              ),
              AndroidNotificationAction(
                actionSnooze,
                isHi
                    ? 'स्नूज़ (${snoozeMinutes}m)'
                    : 'Snooze (${snoozeMinutes}m)',
                cancelNotification: true,
                showsUserInterface: false,
              ),
              AndroidNotificationAction(
                actionMarkCompleted,
                isHi ? 'पूर्ण चिह्नित करें' : 'Mark Completed',
                cancelNotification: true,
                showsUserInterface: false,
              ),
            ];

      final androidDetails = AndroidNotificationDetails(
        'task_alarms_channel',
        'Task Reminders & Alarms',
        channelDescription: 'Alarm notifications for scheduled study tasks',
        importance: Importance.max,
        priority: Priority.max,
        playSound: playSound,
        enableVibration: vibrate,
        fullScreenIntent: true,
        audioAttributesUsage: AudioAttributesUsage.alarm,
        category: AndroidNotificationCategory.alarm,
        icon: '@mipmap/ic_launcher',
        actions: actions,
      );
      await _plugin.show(
        id,
        '⏰ $title',
        body.isNotEmpty ? body : 'Scheduled task reminder is due now!',
        NotificationDetails(android: androidDetails),
        payload: taskId != null ? '$taskAlarmPayloadPrefix$taskId' : null,
      );
    } catch (_) {}
  }

  Future<void> schedulePomodoroCompletion({
    required int delaySeconds,
    required bool isWorkFinished,
    required int nextMinutes,
  }) async {
    if (Platform.environment.containsKey('FLUTTER_TEST') || delaySeconds <= 0) {
      return;
    }
    try {
      await initialize();
      _ensureTimezoneInitialized();
      final scheduled =
          tz.TZDateTime.now(tz.local).add(Duration(seconds: delaySeconds));
      final androidDetails = AndroidNotificationDetails(
        'pomodoro_alarm_channel',
        'Pomodoro Timer Alarms',
        channelDescription: 'Alerts when focus or break session completes',
        importance: Importance.max,
        priority: Priority.max,
        playSound: true,
        enableVibration: true,
        audioAttributesUsage: AudioAttributesUsage.alarm,
        category: AndroidNotificationCategory.alarm,
        icon: '@mipmap/ic_launcher',
      );
      final title =
          isWorkFinished ? '⏰ Focus Session Complete!' : '🔔 Break Time Over!';
      final body = isWorkFinished
          ? 'Great job! Take a $nextMinutes min break to recharge.'
          : 'Break finished! Ready for your next $nextMinutes min study session?';
      await _plugin.zonedSchedule(
        pomodoroNotifId,
        title,
        body,
        scheduled,
        NotificationDetails(android: androidDetails),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
    } catch (_) {}
  }

  Future<void> cancelPomodoroCompletion() async {
    if (Platform.environment.containsKey('FLUTTER_TEST')) return;
    try {
      await initialize();
      await _plugin.cancel(pomodoroNotifId);
    } catch (_) {}
  }

  Future<void> showPomodoroAlarmNotification({
    required bool isWorkFinished,
    required int nextMinutes,
    bool playSound = true,
    bool vibrate = true,
  }) async {
    if (Platform.environment.containsKey('FLUTTER_TEST')) return;
    try {
      await initialize();
      final androidDetails = AndroidNotificationDetails(
        'pomodoro_alarm_channel',
        'Pomodoro Timer Alarms',
        channelDescription: 'Alerts when focus or break session completes',
        importance: Importance.max,
        priority: Priority.max,
        playSound: playSound,
        enableVibration: vibrate,
        fullScreenIntent: true,
        audioAttributesUsage: AudioAttributesUsage.alarm,
        category: AndroidNotificationCategory.alarm,
        icon: '@mipmap/ic_launcher',
      );
      final title =
          isWorkFinished ? '⏰ Focus Session Complete!' : '🔔 Break Time Over!';
      final body = isWorkFinished
          ? 'Great job! Take a $nextMinutes min break to recharge.'
          : 'Break finished! Ready for your next $nextMinutes min study session?';
      await _plugin.show(pomodoroNotifId, title, body,
          NotificationDetails(android: androidDetails));
    } catch (_) {}
  }

  NotificationDetails _buildQuoteNotificationDetails({
    required String title,
    required String body,
  }) {
    final androidDetails = AndroidNotificationDetails(
      'daily_quotes_gk_channel',
      'Daily Quotes & Study GK',
      channelDescription:
          'Daily motivational quotes and high-yield GK notifications',
      importance: Importance.high,
      priority: Priority.high,
      styleInformation: BigTextStyleInformation(
        body,
        contentTitle: title,
        summaryText: 'SmartDesk Daily Quote & GK',
      ),
      icon: '@mipmap/ic_launcher',
    );
    return NotificationDetails(android: androidDetails);
  }

  Future<void> showQuoteOrGkNotification({
    required String title,
    required String body,
  }) async {
    if (Platform.environment.containsKey('FLUTTER_TEST')) return;
    try {
      await initialize();
      await requestPermission();
      await _plugin.show(
        dailyQuoteNotifId,
        title,
        body,
        _buildQuoteNotificationDetails(title: title, body: body),
        payload: dailyQuotePayload,
      );
    } catch (_) {}
  }

  Future<void> scheduleDailyQuoteNotification({
    required String title,
    required String body,
    required int hour,
    required int minute,
  }) async {
    if (Platform.environment.containsKey('FLUTTER_TEST')) return;
    try {
      await initialize();
      await requestPermission();
      _ensureTimezoneInitialized();

      final now = tz.TZDateTime.now(tz.local);
      var scheduled =
          tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
      if (!scheduled.isAfter(now)) {
        scheduled = scheduled.add(const Duration(days: 1));
      }

      await _plugin.zonedSchedule(
        dailyQuoteScheduledNotifId,
        title,
        body,
        scheduled,
        _buildQuoteNotificationDetails(title: title, body: body),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.time,
        payload: dailyQuotePayload,
      );
    } catch (_) {}
  }

  Future<void> cancelDailyQuoteNotification() async {
    if (Platform.environment.containsKey('FLUTTER_TEST')) return;
    try {
      await initialize();
      await _plugin.cancel(dailyQuoteNotifId);
      await _plugin.cancel(dailyQuoteScheduledNotifId);
    } catch (_) {}
  }
}
