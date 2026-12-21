import 'dart:convert';

int stableAlarmNotifId(String id) {
  int hash = 0x811c9dc5;
  for (final code in id.codeUnits) {
    hash ^= code;
    hash = (hash * 0x01000193) & 0x7FFFFFFF;
  }
  return 300000 + (hash % 90000);
}

class AlarmItem {
  final String id;
  final int notifId;
  final String label;
  final int hour; // 0..23
  final int minute; // 0..59
  final bool isEnabled;
  final List<int> repeatDays; // 1=Mon .. 7=Sun; empty => one-shot
  final String ringtoneUri; // 'default' or content:// URI
  final String ringtoneTitle;
  final double volume; // 0.1..1.0
  final bool vibrate;
  final int snoozeMinutes;
  final int snoozeCount;
  final DateTime? snoozedUntil;
  final DateTime? nextTriggerAt;
  final int createdAt;
  final int updatedAt;

  AlarmItem({
    required this.id,
    int? notifId,
    this.label = 'Study Alarm',
    required this.hour,
    required this.minute,
    this.isEnabled = true,
    this.repeatDays = const [],
    this.ringtoneUri = 'default',
    this.ringtoneTitle = 'Default System Alarm',
    this.volume = 0.85,
    this.vibrate = true,
    this.snoozeMinutes = 5,
    this.snoozeCount = 0,
    this.snoozedUntil,
    this.nextTriggerAt,
    int? createdAt,
    int? updatedAt,
  })  : notifId = notifId ?? stableAlarmNotifId(id),
        createdAt = createdAt ?? DateTime.now().millisecondsSinceEpoch,
        updatedAt = updatedAt ?? DateTime.now().millisecondsSinceEpoch;

  bool get isRecurring => repeatDays.isNotEmpty;

  String get formattedTime12h {
    final h = hour % 12 == 0 ? 12 : hour % 12;
    final m = minute.toString().padLeft(2, '0');
    final amPm = hour >= 12 ? 'PM' : 'AM';
    return '$h:$m $amPm';
  }

  String repeatSummary({bool hindi = false}) {
    if (repeatDays.isEmpty) return hindi ? 'एक बार' : 'Once';
    if (repeatDays.length == 7) return hindi ? 'प्रतिदिन' : 'Every day';
    final sorted = [...repeatDays]..sort();
    if (sorted.length == 5 && sorted.every((d) => d >= 1 && d <= 5)) {
      return hindi ? 'सोम–शुक्र' : 'Weekdays';
    }
    if (sorted.length == 2 && sorted.contains(6) && sorted.contains(7)) {
      return hindi ? 'सप्ताहांत' : 'Weekends';
    }
    const enDays = {
      1: 'Mon',
      2: 'Tue',
      3: 'Wed',
      4: 'Thu',
      5: 'Fri',
      6: 'Sat',
      7: 'Sun'
    };
    const hiDays = {
      1: 'सोम',
      2: 'मंगल',
      3: 'बुध',
      4: 'गुरु',
      5: 'शुक्र',
      6: 'शनि',
      7: 'रवि'
    };
    final map = hindi ? hiDays : enDays;
    return sorted
        .map((d) => map[d] ?? '')
        .where((s) => s.isNotEmpty)
        .join(', ');
  }

  DateTime? computeNextTrigger([DateTime? from]) {
    if (!isEnabled) return null;
    final now = from ?? DateTime.now();
    if (snoozedUntil != null && snoozedUntil!.isAfter(now)) {
      return snoozedUntil;
    }
    var candidate = DateTime(now.year, now.month, now.day, hour, minute);
    if (repeatDays.isEmpty) {
      if (!candidate.isAfter(now)) {
        candidate = candidate.add(const Duration(days: 1));
      }
      return candidate;
    }
    for (int offset = 0; offset <= 7; offset++) {
      final d = candidate.add(Duration(days: offset));
      if (d.isAfter(now) && repeatDays.contains(d.weekday)) {
        return d;
      }
    }
    return null;
  }

  AlarmItem copyWith({
    String? id,
    int? notifId,
    String? label,
    int? hour,
    int? minute,
    bool? isEnabled,
    List<int>? repeatDays,
    String? ringtoneUri,
    String? ringtoneTitle,
    double? volume,
    bool? vibrate,
    int? snoozeMinutes,
    int? snoozeCount,
    DateTime? snoozedUntil,
    bool clearSnoozedUntil = false,
    DateTime? nextTriggerAt,
    bool clearNextTrigger = false,
    int? createdAt,
    int? updatedAt,
  }) {
    final nextId = id ?? this.id;
    return AlarmItem(
      id: nextId,
      notifId: notifId ?? (id != null ? stableAlarmNotifId(id) : this.notifId),
      label: label ?? this.label,
      hour: hour ?? this.hour,
      minute: minute ?? this.minute,
      isEnabled: isEnabled ?? this.isEnabled,
      repeatDays: repeatDays ?? this.repeatDays,
      ringtoneUri: ringtoneUri ?? this.ringtoneUri,
      ringtoneTitle: ringtoneTitle ?? this.ringtoneTitle,
      volume: (volume ?? this.volume).clamp(0.1, 1.0),
      vibrate: vibrate ?? this.vibrate,
      snoozeMinutes: (snoozeMinutes ?? this.snoozeMinutes).clamp(1, 60),
      snoozeCount: snoozeCount ?? this.snoozeCount,
      snoozedUntil:
          clearSnoozedUntil ? null : (snoozedUntil ?? this.snoozedUntil),
      nextTriggerAt:
          clearNextTrigger ? null : (nextTriggerAt ?? this.nextTriggerAt),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? DateTime.now().millisecondsSinceEpoch,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'notif_id': notifId,
        'label': label,
        'hour': hour,
        'minute': minute,
        'is_enabled': isEnabled ? 1 : 0,
        'repeat_days_json': jsonEncode(repeatDays),
        'ringtone_uri': ringtoneUri,
        'ringtone_title': ringtoneTitle,
        'volume': volume,
        'vibrate': vibrate ? 1 : 0,
        'snooze_minutes': snoozeMinutes,
        'snooze_count': snoozeCount,
        'snoozed_until': snoozedUntil?.toIso8601String(),
        'next_trigger_at': nextTriggerAt?.toIso8601String(),
        'created_at': createdAt,
        'updated_at': updatedAt,
      };

  factory AlarmItem.fromMap(Map<String, dynamic> map) {
    final id = map['id']?.toString() ??
        DateTime.now().millisecondsSinceEpoch.toString();
    List<int> days = const [];
    try {
      final raw = map['repeat_days_json']?.toString();
      if (raw != null && raw.isNotEmpty) {
        days = (jsonDecode(raw) as List<dynamic>)
            .map((e) => (e as num).toInt())
            .toList();
      }
    } catch (_) {}
    return AlarmItem(
      id: id,
      notifId: (map['notif_id'] as int?) ?? stableAlarmNotifId(id),
      label: map['label']?.toString() ?? 'Study Alarm',
      hour: ((map['hour'] as int?) ?? 6).clamp(0, 23),
      minute: ((map['minute'] as int?) ?? 0).clamp(0, 59),
      isEnabled: (map['is_enabled'] as int? ?? 1) == 1,
      repeatDays: days,
      ringtoneUri: map['ringtone_uri']?.toString() ?? 'default',
      ringtoneTitle:
          map['ringtone_title']?.toString() ?? 'Default System Alarm',
      volume: ((map['volume'] as num?)?.toDouble() ?? 0.85).clamp(0.1, 1.0),
      vibrate: (map['vibrate'] as int? ?? 1) == 1,
      snoozeMinutes: ((map['snooze_minutes'] as int?) ?? 5).clamp(1, 60),
      snoozeCount: (map['snooze_count'] as int?) ?? 0,
      snoozedUntil: DateTime.tryParse(map['snoozed_until']?.toString() ?? ''),
      nextTriggerAt:
          DateTime.tryParse(map['next_trigger_at']?.toString() ?? ''),
      createdAt:
          (map['created_at'] as int?) ?? DateTime.now().millisecondsSinceEpoch,
      updatedAt:
          (map['updated_at'] as int?) ?? DateTime.now().millisecondsSinceEpoch,
    );
  }
}
