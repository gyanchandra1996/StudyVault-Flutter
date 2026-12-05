import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/task_reminder.dart';
import '../services/notification_service.dart';
import '../services/task_reminder_service.dart';

void showTaskReminderSheet(BuildContext context) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => const TaskReminderSheet(),
  );
}

class TaskReminderSheet extends StatefulWidget {
  const TaskReminderSheet({Key? key}) : super(key: key);

  @override
  State<TaskReminderSheet> createState() => _TaskReminderSheetState();
}

class _TaskReminderSheetState extends State<TaskReminderSheet> {
  final TaskReminderService _service = TaskReminderService.instance;

  @override
  void initState() {
    super.initState();
    _service.initialize();
    _service.addListener(_onChanged);
  }

  @override
  void dispose() {
    _service.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _showAddReminderDialog() async {
    final titleCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    DateTime selectedDateTime = DateTime.now().add(const Duration(minutes: 15));
    bool isAlarmEnabled = true;
    bool repeatDaily = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) {
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF5B3DF5).withOpacity(0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.alarm_add_rounded, color: Color(0xFF5B3DF5)),
                ),
                const SizedBox(width: 10),
                const Text(
                  'New Task Reminder',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: titleCtrl,
                    decoration: InputDecoration(
                      labelText: 'Task Title',
                      hintText: 'e.g. Revise Polity Notes, Solve 50 MCQs',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: noteCtrl,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: 'Details (Optional)',
                      hintText: 'Chapter name or target goal...',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Quick Time Presets',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.grey),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      _presetChip('In 5 min', () {
                        setDialogState(() {
                          selectedDateTime = DateTime.now().add(const Duration(minutes: 5));
                        });
                      }),
                      _presetChip('In 15 min', () {
                        setDialogState(() {
                          selectedDateTime = DateTime.now().add(const Duration(minutes: 15));
                        });
                      }),
                      _presetChip('In 1 hr', () {
                        setDialogState(() {
                          selectedDateTime = DateTime.now().add(const Duration(hours: 1));
                        });
                      }),
                      _presetChip('Tomorrow 7 AM', () {
                        final tmr = DateTime.now().add(const Duration(days: 1));
                        setDialogState(() {
                          selectedDateTime = DateTime(tmr.year, tmr.month, tmr.day, 7, 0);
                        });
                      }),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.calendar_today, size: 15),
                          label: Text(
                            DateFormat('dd MMM yyyy').format(selectedDateTime),
                            style: const TextStyle(fontSize: 12),
                          ),
                          onPressed: () async {
                            final picked = await showDatePicker(
                              context: dialogCtx,
                              initialDate: selectedDateTime,
                              firstDate: DateTime.now(),
                              lastDate: DateTime.now().add(const Duration(days: 365 * 2)),
                            );
                            if (picked != null) {
                              setDialogState(() {
                                selectedDateTime = DateTime(
                                  picked.year,
                                  picked.month,
                                  picked.day,
                                  selectedDateTime.hour,
                                  selectedDateTime.minute,
                                );
                              });
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.access_time, size: 15),
                          label: Text(
                            DateFormat('hh:mm a').format(selectedDateTime),
                            style: const TextStyle(fontSize: 12),
                          ),
                          onPressed: () async {
                            final picked = await showTimePicker(
                              context: dialogCtx,
                              initialTime: TimeOfDay.fromDateTime(selectedDateTime),
                            );
                            if (picked != null) {
                              setDialogState(() {
                                selectedDateTime = DateTime(
                                  selectedDateTime.year,
                                  selectedDateTime.month,
                                  selectedDateTime.day,
                                  picked.hour,
                                  picked.minute,
                                );
                              });
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Alarm Sound & Vibration', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    subtitle: const Text('Ring alarm + show notification alert', style: TextStyle(fontSize: 11)),
                    activeColor: const Color(0xFF5B3DF5),
                    value: isAlarmEnabled,
                    onChanged: (v) => setDialogState(() => isAlarmEnabled = v),
                  ),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Repeat Daily', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    subtitle: const Text('Remind every day at this time', style: TextStyle(fontSize: 11)),
                    activeColor: const Color(0xFF5B3DF5),
                    value: repeatDaily,
                    onChanged: (v) => setDialogState(() => repeatDaily = v),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogCtx),
                child: const Text('Cancel'),
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF5B3DF5),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                icon: const Icon(Icons.notifications_active_rounded, size: 17),
                label: const Text('Set Reminder'),
                onPressed: () async {
                  final title = titleCtrl.text.trim();
                  if (title.isEmpty) return;
                  final reminder = TaskReminder(
                    id: DateTime.now().microsecondsSinceEpoch.toString(),
                    title: title,
                    note: noteCtrl.text.trim(),
                    scheduledAt: selectedDateTime,
                    isAlarmEnabled: isAlarmEnabled,
                    repeatDaily: repeatDaily,
                  );
                  await _service.addReminder(reminder);
                  if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          '⏰ Alarm set for ${DateFormat('dd MMM, hh:mm a').format(selectedDateTime)}',
                        ),
                      ),
                    );
                  }
                },
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _presetChip(String label, VoidCallback onTap) {
    return ActionChip(
      label: Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
      backgroundColor: const Color(0xFF5B3DF5).withOpacity(0.08),
      side: BorderSide(color: const Color(0xFF5B3DF5).withOpacity(0.25)),
      onPressed: onTap,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final reminders = _service.reminders;
    const purple = Color(0xFF5B3DF5);

    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 44,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.withOpacity(0.35),
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: purple.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.notifications_active_rounded, color: purple, size: 24),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Task Reminders & Alarms',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
                    ),
                    Text(
                      'Set task alarms that trigger notification alerts',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Test Notification',
                icon: const Icon(Icons.volume_up_rounded, color: purple),
                onPressed: () async {
                  _service.startAlarmRing(repeatCount: 2);
                  await NotificationService.instance.showTaskAlarmNotification(
                    id: 77777,
                    title: 'Test Study Alarm',
                    body: 'Your task reminders & alarm notifications are working!',
                  );
                },
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: purple,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                ),
                icon: const Icon(Icons.add, size: 17),
                label: const Text('Add', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
                onPressed: _showAddReminderDialog,
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (reminders.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Column(
                children: [
                  Icon(Icons.alarm_off_rounded, size: 48, color: Colors.grey.shade400),
                  const SizedBox(height: 10),
                  const Text(
                    'No task reminders scheduled yet',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Tap "Add" to schedule any study task with an alarm & notification.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ],
              ),
            )
          else
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: reminders.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (ctx, idx) {
                  final r = reminders[idx];
                  final isPast = r.scheduledAt.isBefore(DateTime.now()) && !r.isCompleted;
                  return Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8F7FF),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isPast
                            ? Colors.orange.withOpacity(0.5)
                            : purple.withOpacity(0.15),
                      ),
                    ),
                    child: Row(
                      children: [
                        Checkbox(
                          value: r.isCompleted,
                          activeColor: purple,
                          onChanged: (_) => _service.toggleComplete(r.id),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                r.title,
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                  decoration: r.isCompleted ? TextDecoration.lineThrough : null,
                                  color: r.isCompleted ? Colors.grey : null,
                                ),
                              ),
                              if (r.note.isNotEmpty)
                                Text(
                                  r.note,
                                  style: const TextStyle(fontSize: 11.5, color: Colors.grey),
                                ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Icon(
                                    r.isAlarmEnabled ? Icons.alarm_on_rounded : Icons.notifications_none,
                                    size: 13,
                                    color: isPast ? Colors.orange : purple,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    DateFormat('dd MMM, hh:mm a').format(r.scheduledAt),
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: isPast ? Colors.orange : purple,
                                    ),
                                  ),
                                  if (r.repeatDaily) ...[
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                      decoration: BoxDecoration(
                                        color: purple.withOpacity(0.12),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: const Text(
                                        'Daily',
                                        style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: purple),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 20),
                          onPressed: () => _service.deleteReminder(r.id),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
