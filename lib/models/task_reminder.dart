class TaskReminder {
  final String id;
  final String title;
  final String note;
  final DateTime scheduledAt;
  final bool isAlarmEnabled;
  final bool isCompleted;
  final bool repeatDaily;

  const TaskReminder({
    required this.id,
    required this.title,
    this.note = '',
    required this.scheduledAt,
    this.isAlarmEnabled = true,
    this.isCompleted = false,
    this.repeatDaily = false,
  });

  TaskReminder copyWith({
    String? id,
    String? title,
    String? note,
    DateTime? scheduledAt,
    bool? isAlarmEnabled,
    bool? isCompleted,
    bool? repeatDaily,
  }) {
    return TaskReminder(
      id: id ?? this.id,
      title: title ?? this.title,
      note: note ?? this.note,
      scheduledAt: scheduledAt ?? this.scheduledAt,
      isAlarmEnabled: isAlarmEnabled ?? this.isAlarmEnabled,
      isCompleted: isCompleted ?? this.isCompleted,
      repeatDaily: repeatDaily ?? this.repeatDaily,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'note': note,
        'scheduledAt': scheduledAt.toIso8601String(),
        'isAlarmEnabled': isAlarmEnabled,
        'isCompleted': isCompleted,
        'repeatDaily': repeatDaily,
      };

  factory TaskReminder.fromJson(Map<String, dynamic> json) {
    return TaskReminder(
      id: json['id']?.toString() ?? DateTime.now().millisecondsSinceEpoch.toString(),
      title: json['title']?.toString() ?? 'Study Task',
      note: json['note']?.toString() ?? '',
      scheduledAt: DateTime.tryParse(json['scheduledAt']?.toString() ?? '') ??
          DateTime.now().add(const Duration(minutes: 10)),
      isAlarmEnabled: json['isAlarmEnabled'] as bool? ?? true,
      isCompleted: json['isCompleted'] as bool? ?? false,
      repeatDaily: json['repeatDaily'] as bool? ?? false,
    );
  }
}
