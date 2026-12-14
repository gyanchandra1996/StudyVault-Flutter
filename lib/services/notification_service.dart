import 'dart:ui';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import '../models/target_exam_reminder.dart';

class NotificationService {
  static final NotificationService instance = NotificationService._init();
  static const int dailyQuoteNotifId = 77777;
  static const String dailyQuotePayload = 'daily_quote';

  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  bool _isInitialized = false;
  bool _tzInitialized = false;
  VoidCallback? onDailyQuoteNotificationTap;

  NotificationService._init();

  void _ensureTimezoneInitialized() {
    if (_tzInitialized) return;
    _tzInitialized = true;
    try {
      tzdata.initializeTimeZones();
      final offsetMs = DateTime.now().timeZoneOffset.inMilliseconds;
      for (final loc in tz.timeZoneDatabase.locations.values) {
        if (loc.currentTimeZone.offset == offsetMs) {
          tz.setLocalLocation(loc);
          return;
        }
      }
      tz.setLocalLocation(tz.getLocation('Asia/Kolkata'));
    } catch (_) {}
  }

  Future<void> initialize() async {
    if (_isInitialized) return;
    try {
      _ensureTimezoneInitialized();
      const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
      const initSettings = InitializationSettings(android: androidSettings);

      await _plugin.initialize(
        initSettings,
        onDidReceiveNotificationResponse: (response) {
          if (response.payload == dailyQuotePayload) {
            onDailyQuoteNotificationTap?.call();
          }
        },
      );
      _isInitialized = true;
    } catch (_) {
      // Graceful fallback for environments where notifications are unavailable
    }
  }

  Future<bool> launchedFromDailyQuoteNotification() async {
    try {
      await initialize();
      final details = await _plugin.getNotificationAppLaunchDetails();
      return details?.didNotificationLaunchApp == true &&
          details?.notificationResponse?.payload == dailyQuotePayload;
    } catch (_) {
      return false;
    }
  }

  Future<void> requestPermission() async {
    try {
      await initialize();
      final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.requestNotificationsPermission();
    } catch (_) {}
  }

  Future<void> scheduleExamReminder(TargetExamReminder exam) async {
    if (!exam.isNotificationEnabled) return;
    await initialize();

    try {
      final days = exam.daysRemaining;
      if (days < 0) return;

      const androidDetails = AndroidNotificationDetails(
        'exam_reminders_channel',
        'Target Exam Reminders',
        channelDescription: 'Daily and milestone study countdown notifications',
        importance: Importance.high,
        priority: Priority.high,
        icon: '@mipmap/ic_launcher',
      );

      const notificationDetails = NotificationDetails(android: androidDetails);

      // Notification title and body based on days left
      final title = '🎯 ${exam.title} Countdown';
      final body = days == 0
          ? '🚨 Today is your ${exam.title}! Give it your absolute best!'
          : '⏳ Only $days days left for ${exam.title}. Review your flashcards and weak topics today!';

      // Use a consistent ID based on exam ID
      final notifId = (exam.id ?? 100) % 100000;
      await _plugin.show(
        notifId,
        title,
        body,
        notificationDetails,
      );
    } catch (_) {}
  }

  Future<void> cancelExamReminder(int examId) async {
    try {
      await initialize();
      final notifId = examId % 100000;
      await _plugin.cancel(notifId);
    } catch (_) {}
  }

  Future<void> showTestNotification({required String title, required String body}) async {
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
      const notificationDetails = NotificationDetails(android: androidDetails);
      await _plugin.show(9999, title, body, notificationDetails);
    } catch (_) {}
  }

  Future<void> showTaskAlarmNotification({
    required int id,
    required String title,
    required String body,
    bool playSound = true,
    bool vibrate = true,
  }) async {
    try {
      await initialize();
      await requestPermission();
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
      );
      final notificationDetails = NotificationDetails(android: androidDetails);
      await _plugin.show(
        id % 100000,
        '⏰ $title',
        body.isNotEmpty ? body : 'Scheduled task reminder is due now!',
        notificationDetails,
      );
    } catch (_) {}
  }

  Future<void> showPomodoroAlarmNotification({
    required bool isWorkFinished,
    required int nextMinutes,
    bool playSound = true,
    bool vibrate = true,
  }) async {
    try {
      await initialize();
      await requestPermission();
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
      final notificationDetails = NotificationDetails(android: androidDetails);
      final title = isWorkFinished
          ? '⏰ Focus Session Complete!'
          : '🔔 Break Time Over!';
      final body = isWorkFinished
          ? 'Great job! Take a $nextMinutes min break to recharge.'
          : 'Break finished! Ready for your next $nextMinutes min study session?';
      await _plugin.show(88888, title, body, notificationDetails);
    } catch (_) {}
  }

  NotificationDetails _buildQuoteNotificationDetails({
    required String title,
    required String body,
  }) {
    final androidDetails = AndroidNotificationDetails(
      'daily_quotes_gk_channel',
      'Daily Quotes & Study GK',
      channelDescription: 'Daily motivational quotes and high-yield GK notifications',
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
    try {
      await initialize();
      await requestPermission();
      _ensureTimezoneInitialized();

      final now = tz.TZDateTime.now(tz.local);
      var scheduled = tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
      if (!scheduled.isAfter(now)) {
        scheduled = scheduled.add(const Duration(days: 1));
      }

      await _plugin.zonedSchedule(
        dailyQuoteNotifId + 1,
        title,
        body,
        scheduled,
        _buildQuoteNotificationDetails(title: title, body: body),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.time,
        payload: dailyQuotePayload,
      );
    } catch (_) {}
  }

  Future<void> cancelDailyQuoteNotification() async {
    try {
      await initialize();
      await _plugin.cancel(dailyQuoteNotifId);
      await _plugin.cancel(dailyQuoteNotifId + 1);
    } catch (_) {}
  }
}
