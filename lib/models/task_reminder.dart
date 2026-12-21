import 'dart:convert';

enum ReminderRecurrence {
  none,
  daily,
  weekly,
  monthly,
  customDays,
}

extension ReminderRecurrenceX on ReminderRecurrence {
  String get dbValue {
    switch (this) {
      case ReminderRecurrence.daily:
        return 'daily';
      case ReminderRecurrence.weekly:
        return 'weekly';
      case ReminderRecurrence.monthly:
        return 'monthly';
      case ReminderRecurrence.customDays:
        return 'custom_days';
      case ReminderRecurrence.none:
        return 'none';
    }
  }

  static ReminderRecurrence fromString(String? value,
      {bool fallbackDaily = false}) {
    switch (value) {
      case 'daily':
        return ReminderRecurrence.daily;
      case 'weekly':
        return ReminderRecurrence.weekly;
      case 'monthly':
        return ReminderRecurrence.monthly;
      case 'custom_days':
        return ReminderRecurrence.customDays;
      case 'none':
        return ReminderRecurrence.none;
      default:
        return fallbackDaily
            ? ReminderRecurrence.daily
            : ReminderRecurrence.none;
    }
  }
}

/// Deterministic 32-bit FNV-1a hash in range [200000, 289999] so Dart, Kotlin,
/// and app restarts always derive the exact same notification ID.
int stableTaskNotifId(String id) {
  int hash = 0x811c9dc5;
  for (final code in id.codeUnits) {
    hash ^= code;
    hash = (hash * 0x01000193) & 0x7FFFFFFF;
  }
  return 200000 + (hash % 90000);
}

class TaskReminder {
  static const List<String> defaultCategories = [
    'Study',
    'Exam',
    'Revision',
    'Personal',
    'Custom',
  ];

  final String id;
  final int notifId;
  final String title;
  final String note;
  final DateTime scheduledAt;
  final bool isAlarmEnabled;
  final bool isCompleted;
  final bool isMissed;
  final bool repeatDaily;
  final ReminderRecurrence recurrenceType;
  final List<int> recurrenceDays; // 1=Mon .. 7=Sun
  final String category;
  final String customCategory;
  final String soundKey; // 'default' or URI string
  final int snoozeMinutes;
  final DateTime? snoozedUntil;
  final DateTime? completedAt;
  final int createdAt;
  final int updatedAt;

  TaskReminder({
    required this.id,
    int? notifId,
    required this.title,
    this.note = '',
    required this.scheduledAt,
    this.isAlarmEnabled = true,
    this.isCompleted = false,
    this.isMissed = false,
    this.repeatDaily = false,
    ReminderRecurrence? recurrenceType,
    this.recurrenceDays = const [],
    this.category = 'Study',
    this.customCategory = '',
    this.soundKey = 'default',
    this.snoozeMinutes = 5,
    this.snoozedUntil,
    this.completedAt,
    int? createdAt,
    int? updatedAt,
  })  : notifId = notifId ?? stableTaskNotifId(id),
        recurrenceType = recurrenceType ??
            (repeatDaily ? ReminderRecurrence.daily : ReminderRecurrence.none),
        createdAt = createdAt ?? DateTime.now().millisecondsSinceEpoch,
        updatedAt = updatedAt ?? DateTime.now().millisecondsSinceEpoch;

  bool get isRecurring =>
      recurrenceType != ReminderRecurrence.none || repeatDaily;

  String get displayCategory =>
      category == 'Custom' && customCategory.trim().isNotEmpty
          ? customCategory.trim()
          : category;

  DateTime get effectiveTriggerAt =>
      (snoozedUntil != null && snoozedUntil!.isAfter(scheduledAt))
          ? snoozedUntil!
          : scheduledAt;

  /// Computes next future occurrence at the reminder's clock time.
  DateTime? nextOccurrenceAfter(DateTime from) {
    final rec = recurrenceType == ReminderRecurrence.none && repeatDaily
        ? ReminderRecurrence.daily
        : recurrenceType;
    if (rec == ReminderRecurrence.none) return null;

    var candidate = scheduledAt;
    switch (rec) {
      case ReminderRecurrence.daily:
        candidate = DateTime(from.year, from.month, from.day, scheduledAt.hour,
            scheduledAt.minute);
        if (!candidate.isAfter(from)) {
          candidate = candidate.add(const Duration(days: 1));
        }
        return candidate;
      case ReminderRecurrence.weekly:
        while (!candidate.isAfter(from)) {
          candidate = candidate.add(const Duration(days: 7));
        }
        return candidate;
      case ReminderRecurrence.monthly:
        var year = scheduledAt.year;
        var month = scheduledAt.month;
        final targetDay = scheduledAt.day;
        for (int i = 0; i < 240; i++) {
          final daysInMonth = DateTime(year, month + 1, 0).day;
          final clampedDay = targetDay.clamp(1, daysInMonth);
          final dt = DateTime(
              year, month, clampedDay, scheduledAt.hour, scheduledAt.minute);
          if (dt.isAfter(from)) return dt;
          month++;
          if (month > 12) {
            month = 1;
            year++;
          }
        }
        return null;
      case ReminderRecurrence.customDays:
        if (recurrenceDays.isEmpty) return null;
        for (int offset = 0; offset <= 14; offset++) {
          final d = DateTime(from.year, from.month, from.day, scheduledAt.hour,
                  scheduledAt.minute)
              .add(Duration(days: offset));
          if (d.isAfter(from) && recurrenceDays.contains(d.weekday)) {
            return d;
          }
        }
        return null;
      case ReminderRecurrence.none:
        return null;
    }
  }

  TaskReminder copyWith({
    String? id,
    int? notifId,
    String? title,
    String? note,
    DateTime? scheduledAt,
    bool? isAlarmEnabled,
    bool? isCompleted,
    bool? isMissed,
    bool? repeatDaily,
    ReminderRecurrence? recurrenceType,
    List<int>? recurrenceDays,
    String? category,
    String? customCategory,
    String? soundKey,
    int? snoozeMinutes,
    DateTime? snoozedUntil,
    bool clearSnoozedUntil = false,
    DateTime? completedAt,
    bool clearCompletedAt = false,
    int? createdAt,
    int? updatedAt,
  }) {
    final nextRecurrence = recurrenceType ??
        (repeatDaily != null
            ? (repeatDaily ? ReminderRecurrence.daily : ReminderRecurrence.none)
            : this.recurrenceType);
    final nextRepeatDaily =
        repeatDaily ?? (nextRecurrence == ReminderRecurrence.daily);
    final nextId = id ?? this.id;
    return TaskReminder(
      id: nextId,
      notifId: notifId ?? (id != null ? stableTaskNotifId(id) : this.notifId),
      title: title ?? this.title,
      note: note ?? this.note,
      scheduledAt: scheduledAt ?? this.scheduledAt,
      isAlarmEnabled: isAlarmEnabled ?? this.isAlarmEnabled,
      isCompleted: isCompleted ?? this.isCompleted,
      isMissed: isMissed ?? this.isMissed,
      repeatDaily: nextRepeatDaily,
      recurrenceType: nextRecurrence,
      recurrenceDays: recurrenceDays ?? this.recurrenceDays,
      category: category ?? this.category,
      customCategory: customCategory ?? this.customCategory,
      soundKey: soundKey ?? this.soundKey,
      snoozeMinutes: snoozeMinutes ?? this.snoozeMinutes,
      snoozedUntil:
          clearSnoozedUntil ? null : (snoozedUntil ?? this.snoozedUntil),
      completedAt: clearCompletedAt ? null : (completedAt ?? this.completedAt),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? DateTime.now().millisecondsSinceEpoch,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'notif_id': notifId,
        'title': title,
        'note': note,
        'scheduled_at': scheduledAt.toIso8601String(),
        'is_alarm_enabled': isAlarmEnabled ? 1 : 0,
        'is_completed': isCompleted ? 1 : 0,
        'is_missed': isMissed ? 1 : 0,
        'repeat_daily':
            (repeatDaily || recurrenceType == ReminderRecurrence.daily) ? 1 : 0,
        'recurrence_type': recurrenceType.dbValue,
        'recurrence_days_json': jsonEncode(recurrenceDays),
        'category': category,
        'custom_category': customCategory,
        'sound_key': soundKey,
        'snooze_minutes': snoozeMinutes,
        'snoozed_until': snoozedUntil?.toIso8601String(),
        'completed_at': completedAt?.toIso8601String(),
        'created_at': createdAt,
        'updated_at': updatedAt,
      };

  factory TaskReminder.fromMap(Map<String, dynamic> map) {
    final id = map['id']?.toString() ??
        DateTime.now().millisecondsSinceEpoch.toString();
    final repDaily = (map['repeat_daily'] as int? ?? 0) == 1;
    List<int> days = const [];
    try {
      final rawDays = map['recurrence_days_json']?.toString();
      if (rawDays != null && rawDays.isNotEmpty) {
        days = (jsonDecode(rawDays) as List<dynamic>)
            .map((e) => (e as num).toInt())
            .toList();
      }
    } catch (_) {}
    return TaskReminder(
      id: id,
      notifId: (map['notif_id'] as int?) ?? stableTaskNotifId(id),
      title: map['title']?.toString() ?? 'Study Task',
      note: map['note']?.toString() ?? '',
      scheduledAt: DateTime.tryParse(map['scheduled_at']?.toString() ?? '') ??
          DateTime.now().add(const Duration(minutes: 10)),
      isAlarmEnabled: (map['is_alarm_enabled'] as int? ?? 1) == 1,
      isCompleted: (map['is_completed'] as int? ?? 0) == 1,
      isMissed: (map['is_missed'] as int? ?? 0) == 1,
      repeatDaily: repDaily,
      recurrenceType: ReminderRecurrenceX.fromString(
        map['recurrence_type']?.toString(),
        fallbackDaily: repDaily,
      ),
      recurrenceDays: days,
      category: map['category']?.toString() ?? 'Study',
      customCategory: map['custom_category']?.toString() ?? '',
      soundKey: map['sound_key']?.toString() ?? 'default',
      snoozeMinutes: ((map['snooze_minutes'] as int?) ?? 5).clamp(1, 60),
      snoozedUntil: DateTime.tryParse(map['snoozed_until']?.toString() ?? ''),
      completedAt: DateTime.tryParse(map['completed_at']?.toString() ?? ''),
      createdAt:
          (map['created_at'] as int?) ?? DateTime.now().millisecondsSinceEpoch,
      updatedAt:
          (map['updated_at'] as int?) ?? DateTime.now().millisecondsSinceEpoch,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'notifId': notifId,
        'title': title,
        'note': note,
        'scheduledAt': scheduledAt.toIso8601String(),
        'isAlarmEnabled': isAlarmEnabled,
        'isCompleted': isCompleted,
        'isMissed': isMissed,
        'repeatDaily': repeatDaily,
        'recurrenceType': recurrenceType.dbValue,
        'recurrenceDays': recurrenceDays,
        'category': category,
        'customCategory': customCategory,
        'soundKey': soundKey,
        'snoozeMinutes': snoozeMinutes,
        'snoozedUntil': snoozedUntil?.toIso8601String(),
        'completedAt': completedAt?.toIso8601String(),
        'createdAt': createdAt,
        'updatedAt': updatedAt,
      };

  factory TaskReminder.fromJson(Map<String, dynamic> json) {
    final id = json['id']?.toString() ??
        DateTime.now().millisecondsSinceEpoch.toString();
    final repDaily = json['repeatDaily'] as bool? ?? false;
    final rawDays = json['recurrenceDays'];
    final days = rawDays is List
        ? rawDays.map((e) => (e as num).toInt()).toList()
        : const <int>[];
    return TaskReminder(
      id: id,
      notifId: (json['notifId'] as int?) ?? stableTaskNotifId(id),
      title: json['title']?.toString() ?? 'Study Task',
      note: json['note']?.toString() ?? '',
      scheduledAt: DateTime.tryParse(json['scheduledAt']?.toString() ?? '') ??
          DateTime.now().add(const Duration(minutes: 10)),
      isAlarmEnabled: json['isAlarmEnabled'] as bool? ?? true,
      isCompleted: json['isCompleted'] as bool? ?? false,
      isMissed: json['isMissed'] as bool? ?? false,
      repeatDaily: repDaily,
      recurrenceType: ReminderRecurrenceX.fromString(
        json['recurrenceType']?.toString(),
        fallbackDaily: repDaily,
      ),
      recurrenceDays: days,
      category: json['category']?.toString() ?? 'Study',
      customCategory: json['customCategory']?.toString() ?? '',
      soundKey: json['soundKey']?.toString() ?? 'default',
      snoozeMinutes: ((json['snoozeMinutes'] as int?) ?? 5).clamp(1, 60),
      snoozedUntil: DateTime.tryParse(json['snoozedUntil']?.toString() ?? ''),
      completedAt: DateTime.tryParse(json['completedAt']?.toString() ?? ''),
      createdAt: json['createdAt'] as int?,
      updatedAt: json['updatedAt'] as int?,
    );
  }
}

class ReminderHistoryEntry {
  final int? id;
  final String reminderId;
  final String title;
  final String category;
  final String action;
  final DateTime occurredAt;
  final String details;

  const ReminderHistoryEntry({
    this.id,
    required this.reminderId,
    required this.title,
    required this.category,
    required this.action,
    required this.occurredAt,
    this.details = '',
  });

  factory ReminderHistoryEntry.fromMap(Map<String, dynamic> map) {
    return ReminderHistoryEntry(
      id: map['id'] as int?,
      reminderId: map['reminder_id']?.toString() ?? '',
      title: map['title']?.toString() ?? '',
      category: map['category']?.toString() ?? 'Study',
      action: map['action']?.toString() ?? 'triggered',
      occurredAt: DateTime.tryParse(map['occurred_at']?.toString() ?? '') ??
          DateTime.now(),
      details: map['details']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'reminder_id': reminderId,
        'title': title,
        'category': category,
        'action': action,
        'occurred_at': occurredAt.toIso8601String(),
        'details': details,
      };
}
