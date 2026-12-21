import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../l10n/l10n_ext.dart';
import '../models/alarm_item.dart';
import '../models/task_reminder.dart';
import '../services/alarm_service.dart';
import '../services/alarm_sound_service.dart';
import '../services/notification_service.dart';
import '../services/task_reminder_service.dart';
import '../theme/app_design.dart';

class AlarmReminderHubScreen extends StatelessWidget {
  final int
      initialTab; // 0: Upcoming Reminders, 1: Alarms, 2: Completed/Missed, 3: History
  final DateTime? initialDate;
  final bool openAddImmediately;

  const AlarmReminderHubScreen({
    super.key,
    this.initialTab = 0,
    this.initialDate,
    this.openAddImmediately = false,
  });

  @override
  Widget build(BuildContext context) {
    final isHi = context.isHindi;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          initialTab == 1
              ? (isHi ? 'अलार्म और टाइमर' : 'Study Alarms & Ringtone')
              : (isHi ? 'रिमाइंडर और अलार्म हब' : 'Reminders & Alarms Hub'),
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16.5),
        ),
        backgroundColor: AppDesign.primary,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: SmartDeskBackdrop(
        child: AlarmReminderManagerPanel(
          initialTab: initialTab,
          initialDate: initialDate,
          openAddImmediately: openAddImmediately,
          isSheet: false,
        ),
      ),
    );
  }
}

class AlarmReminderManagerPanel extends StatefulWidget {
  final int initialTab;
  final DateTime? initialDate;
  final bool openAddImmediately;
  final bool isSheet;

  const AlarmReminderManagerPanel({
    super.key,
    this.initialTab = 0,
    this.initialDate,
    this.openAddImmediately = false,
    this.isSheet = false,
  });

  @override
  State<AlarmReminderManagerPanel> createState() =>
      _AlarmReminderManagerPanelState();
}

class _AlarmReminderManagerPanelState extends State<AlarmReminderManagerPanel>
    with SingleTickerProviderStateMixin {
  final TaskReminderService _reminderService = TaskReminderService.instance;
  final AlarmService _alarmService = AlarmService.instance;
  late TabController _tabController;
  String _selectedCategoryFilter = 'All';
  NotificationPermissionStatus _permStatus = const NotificationPermissionStatus(
    notificationsGranted: true,
    exactAlarmsGranted: true,
  );
  List<DeviceRingtone> _ringtones = const [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 4,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, 3),
    );
    _reminderService.initialize();
    _alarmService.initialize();
    _reminderService.addListener(_onChanged);
    _alarmService.addListener(_onChanged);
    _loadPermissionsAndRingtones();

    if (widget.openAddImmediately) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (_tabController.index == 1) {
          _showAddEditAlarmDialog();
        } else {
          showAddEditReminderDialog(initialDate: widget.initialDate);
        }
      });
    }
  }

  Future<void> _loadPermissionsAndRingtones() async {
    final perms = await NotificationService.instance.checkPermissions();
    final tones = await AlarmSoundService.instance.getDeviceRingtones();
    if (mounted) {
      setState(() {
        _permStatus = perms;
        _ringtones = tones;
      });
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _reminderService.removeListener(_onChanged);
    _alarmService.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  Future<void> showAddEditReminderDialog(
      {TaskReminder? existing, DateTime? initialDate}) async {
    final isHi = context.isHindi;
    final isEditing = existing != null;
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final noteCtrl = TextEditingController(text: existing?.note ?? '');
    final customCatCtrl =
        TextEditingController(text: existing?.customCategory ?? '');

    final baseNow = DateTime.now();
    DateTime selectedDateTime = existing?.scheduledAt ??
        (initialDate != null
            ? DateTime(
                initialDate.year,
                initialDate.month,
                initialDate.day,
                baseNow.hour,
                baseNow.minute,
              ).add(const Duration(minutes: 15))
            : baseNow.add(const Duration(minutes: 15)));

    bool isAlarmEnabled = existing?.isAlarmEnabled ?? true;
    ReminderRecurrence recurrence =
        existing?.recurrenceType ?? ReminderRecurrence.none;
    List<int> recurrenceDays =
        List<int>.from(existing?.recurrenceDays ?? const <int>[]);
    String category = existing?.category ?? 'Study';
    String soundKey = existing?.soundKey ?? 'default';
    int snoozeMins = existing?.snoozeMinutes ?? 5;
    String? titleError;

    await showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) {
          return AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppDesign.primary.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    isEditing
                        ? Icons.edit_calendar_rounded
                        : Icons.alarm_add_rounded,
                    color: AppDesign.primary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    isEditing
                        ? (isHi ? 'रिमाइंडर संपादित करें' : 'Edit Reminder')
                        : (isHi ? 'नया रिमाइंडर' : 'New Task Reminder'),
                    style: const TextStyle(
                        fontSize: 16.5, fontWeight: FontWeight.bold),
                  ),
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
                    onChanged: (_) {
                      if (titleError != null) {
                        setDialogState(() => titleError = null);
                      }
                    },
                    decoration: InputDecoration(
                      labelText: isHi ? 'शीर्षक *' : 'Reminder Title *',
                      hintText: isHi
                          ? 'जैसे: संविधान के अनुच्छेद दोहराएं'
                          : 'e.g. Revise Polity Notes',
                      errorText: titleError,
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: noteCtrl,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText:
                          isHi ? 'विवरण (वैकल्पिक)' : 'Description (Optional)',
                      hintText: isHi
                          ? 'अध्याय या लक्ष्य विवरण...'
                          : 'Chapter details or target...',
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    isHi ? 'श्रेणी (Category)' : 'Category',
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: TaskReminder.defaultCategories.map((c) {
                      final selected = category == c;
                      return ChoiceChip(
                        label: Text(
                          _localizedCategory(c, isHi),
                          style: TextStyle(
                            fontSize: 11.5,
                            color: selected ? Colors.white : null,
                          ),
                        ),
                        selected: selected,
                        selectedColor: AppDesign.primary,
                        onSelected: (_) => setDialogState(() => category = c),
                      );
                    }).toList(),
                  ),
                  if (category == 'Custom') ...[
                    const SizedBox(height: 8),
                    TextField(
                      controller: customCatCtrl,
                      decoration: InputDecoration(
                        labelText:
                            isHi ? 'कस्टम श्रेणी नाम' : 'Custom Category Name',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                        isDense: true,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      _presetChip(isHi ? '5 मि. में' : 'In 5 min', () {
                        setDialogState(() {
                          selectedDateTime =
                              DateTime.now().add(const Duration(minutes: 5));
                        });
                      }),
                      _presetChip(isHi ? '15 मि. में' : 'In 15 min', () {
                        setDialogState(() {
                          selectedDateTime =
                              DateTime.now().add(const Duration(minutes: 15));
                        });
                      }),
                      _presetChip(isHi ? '1 घंटे में' : 'In 1 hr', () {
                        setDialogState(() {
                          selectedDateTime =
                              DateTime.now().add(const Duration(hours: 1));
                        });
                      }),
                      _presetChip(isHi ? 'कल 7 AM' : 'Tomorrow 7 AM', () {
                        final tmr = DateTime.now().add(const Duration(days: 1));
                        setDialogState(() {
                          selectedDateTime =
                              DateTime(tmr.year, tmr.month, tmr.day, 7, 0);
                        });
                      }),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.calendar_today, size: 15),
                          label: Text(
                            DateFormat('dd MMM yyyy', 'en_US')
                                .format(selectedDateTime),
                            style: const TextStyle(fontSize: 12),
                          ),
                          onPressed: () async {
                            final picked = await showDatePicker(
                              context: dialogCtx,
                              initialDate:
                                  selectedDateTime.isBefore(DateTime.now())
                                      ? DateTime.now()
                                      : selectedDateTime,
                              firstDate: DateTime.now()
                                  .subtract(const Duration(days: 1)),
                              lastDate: DateTime.now()
                                  .add(const Duration(days: 365 * 3)),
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
                            DateFormat('hh:mm a', 'en_US')
                                .format(selectedDateTime),
                            style: const TextStyle(fontSize: 12),
                          ),
                          onPressed: () async {
                            final picked = await showTimePicker(
                              context: dialogCtx,
                              initialTime:
                                  TimeOfDay.fromDateTime(selectedDateTime),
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
                  const SizedBox(height: 10),
                  DropdownButtonFormField<ReminderRecurrence>(
                    value: recurrence,
                    decoration: InputDecoration(
                      labelText:
                          isHi ? 'दोहराव (Recurrence)' : 'Repeat Schedule',
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)),
                      isDense: true,
                    ),
                    items: ReminderRecurrence.values.map((r) {
                      return DropdownMenuItem(
                        value: r,
                        child: Text(_localizedRecurrence(r, isHi)),
                      );
                    }).toList(),
                    onChanged: (v) {
                      if (v == null) return;
                      setDialogState(() {
                        recurrence = v;
                        if (v == ReminderRecurrence.customDays &&
                            recurrenceDays.isEmpty) {
                          recurrenceDays = [selectedDateTime.weekday];
                        }
                      });
                    },
                  ),
                  if (recurrence == ReminderRecurrence.customDays) ...[
                    const SizedBox(height: 8),
                    _weekdayPickerRow(
                      selectedDays: recurrenceDays,
                      isHi: isHi,
                      onChanged: (next) =>
                          setDialogState(() => recurrenceDays = next),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: _ringtones.any((t) => t.uri == soundKey)
                              ? soundKey
                              : 'default',
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText:
                                isHi ? 'सूचना ध्वनि' : 'Notification Sound',
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12)),
                            isDense: true,
                          ),
                          items: (_ringtones.isEmpty
                                  ? [
                                      const DeviceRingtone(
                                        title: 'Default System Sound',
                                        uri: 'default',
                                        type: 'notification',
                                      )
                                    ]
                                  : _ringtones)
                              .map(
                                (t) => DropdownMenuItem(
                                  value: t.uri,
                                  child: Text(t.title,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 12)),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setDialogState(() => soundKey = v);
                          },
                        ),
                      ),
                      const SizedBox(width: 6),
                      IconButton(
                        tooltip: isHi ? 'सुनें' : 'Preview',
                        icon: const Icon(Icons.volume_up_rounded,
                            color: AppDesign.primary),
                        onPressed: () => AlarmSoundService.instance
                            .previewRingtone(ringtoneUri: soundKey),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<int>(
                    value: snoozeMins,
                    decoration: InputDecoration(
                      labelText: isHi ? 'स्नूज़ समय' : 'Snooze Duration',
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)),
                      isDense: true,
                    ),
                    items: [5, 10, 15, 20, 30].map((m) {
                      return DropdownMenuItem(
                        value: m,
                        child: Text(isHi ? '$m मिनट' : '$m minutes'),
                      );
                    }).toList(),
                    onChanged: (v) {
                      if (v != null) setDialogState(() => snoozeMins = v);
                    },
                  ),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      isHi ? 'अलार्म ध्वनि और कंपन' : 'Alarm Sound & Vibration',
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                    activeColor: AppDesign.primary,
                    value: isAlarmEnabled,
                    onChanged: (v) => setDialogState(() => isAlarmEnabled = v),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  AlarmSoundService.instance.stopAlarm();
                  Navigator.pop(dialogCtx);
                },
                child: Text(context.l10n.commonCancel),
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppDesign.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                icon: const Icon(Icons.notifications_active_rounded, size: 17),
                label: Text(isEditing
                    ? context.l10n.commonSave
                    : (isHi ? 'रिमाइंडर सेट करें' : 'Set Reminder')),
                onPressed: () async {
                  AlarmSoundService.instance.stopAlarm();
                  final title = titleCtrl.text.trim();
                  if (title.isEmpty) {
                    setDialogState(() => titleError =
                        isHi ? 'शीर्षक दर्ज करें' : 'Please enter a title');
                    return;
                  }
                  final item = TaskReminder(
                    id: existing?.id ??
                        DateTime.now().microsecondsSinceEpoch.toString(),
                    title: title,
                    note: noteCtrl.text.trim(),
                    scheduledAt: selectedDateTime,
                    isAlarmEnabled: isAlarmEnabled,
                    isCompleted: existing?.isCompleted ?? false,
                    isMissed: false,
                    repeatDaily: recurrence == ReminderRecurrence.daily,
                    recurrenceType: recurrence,
                    recurrenceDays: recurrence == ReminderRecurrence.customDays
                        ? recurrenceDays
                        : const [],
                    category: category,
                    customCategory: customCatCtrl.text.trim(),
                    soundKey: soundKey,
                    snoozeMinutes: snoozeMins,
                    createdAt: existing?.createdAt,
                  );
                  if (isEditing) {
                    await _reminderService.updateReminder(item);
                  } else {
                    await _reminderService.addReminder(item);
                  }
                  if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          '⏰ ${DateFormat('dd MMM, hh:mm a', 'en_US').format(item.effectiveTriggerAt)}',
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

  Future<void> _showAddEditAlarmDialog([AlarmItem? existing]) async {
    final isHi = context.isHindi;
    final isEditing = existing != null;
    final labelCtrl = TextEditingController(
      text: existing?.label ?? (isHi ? 'पढ़ाई अलार्म' : 'Study Alarm'),
    );
    TimeOfDay time = existing != null
        ? TimeOfDay(hour: existing.hour, minute: existing.minute)
        : TimeOfDay.fromDateTime(
            DateTime.now().add(const Duration(minutes: 10)));
    List<int> repeatDays =
        List<int>.from(existing?.repeatDays ?? const <int>[]);
    String ringtoneUri = existing?.ringtoneUri ?? 'default';
    String ringtoneTitle = existing?.ringtoneTitle ?? 'Default System Alarm';
    double volume = existing?.volume ?? 0.85;
    bool vibrate = existing?.vibrate ?? true;
    int snoozeMins = existing?.snoozeMinutes ?? 5;

    await showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) {
          return AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppDesign.greenBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.alarm_rounded,
                      color: AppDesign.greenAccent),
                ),
                const SizedBox(width: 10),
                Text(
                  isEditing
                      ? (isHi ? 'अलार्म संपादित करें' : 'Edit Alarm')
                      : (isHi ? 'नया अलार्म सेट करें' : 'New Study Alarm'),
                  style: const TextStyle(
                      fontSize: 16.5, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () async {
                        final picked = await showTimePicker(
                            context: dialogCtx, initialTime: time);
                        if (picked != null) setDialogState(() => time = picked);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 22, vertical: 12),
                        decoration: BoxDecoration(
                          color: AppDesign.purpleBg,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                              color: AppDesign.primary.withOpacity(0.25)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.access_time_filled_rounded,
                                color: AppDesign.primary),
                            const SizedBox(width: 10),
                            Text(
                              time.format(dialogCtx),
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w800,
                                color: AppDesign.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: labelCtrl,
                    decoration: InputDecoration(
                      labelText: isHi ? 'अलार्म लेबल' : 'Alarm Label',
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    isHi
                        ? 'दोहराव दिन (खाली = एक बार)'
                        : 'Repeat Days (Empty = Once)',
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  _weekdayPickerRow(
                    selectedDays: repeatDays,
                    isHi: isHi,
                    onChanged: (next) =>
                        setDialogState(() => repeatDays = next),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: _ringtones.any((r) => r.uri == ringtoneUri)
                              ? ringtoneUri
                              : 'default',
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: isHi ? 'रिंगटोन' : 'Alarm Ringtone',
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12)),
                            isDense: true,
                          ),
                          items: (_ringtones.isEmpty
                                  ? [
                                      const DeviceRingtone(
                                        title: 'Default System Alarm',
                                        uri: 'default',
                                        type: 'alarm',
                                      )
                                    ]
                                  : _ringtones)
                              .map(
                                (t) => DropdownMenuItem(
                                  value: t.uri,
                                  child: Text(t.title,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 12)),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v == null) return;
                            final match =
                                _ringtones.where((t) => t.uri == v).toList();
                            setDialogState(() {
                              ringtoneUri = v;
                              ringtoneTitle = match.isNotEmpty
                                  ? match.first.title
                                  : 'Default Alarm';
                            });
                          },
                        ),
                      ),
                      const SizedBox(width: 6),
                      IconButton(
                        tooltip: isHi ? 'रिंगटोन सुनें' : 'Preview',
                        icon: const Icon(Icons.play_circle_fill_rounded,
                            color: AppDesign.primary),
                        onPressed: () =>
                            AlarmSoundService.instance.previewRingtone(
                          ringtoneUri: ringtoneUri,
                          volume: volume,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Icon(Icons.volume_up_rounded,
                          size: 18, color: AppDesign.primary),
                      const SizedBox(width: 6),
                      Text(
                        '${isHi ? 'वॉल्यूम' : 'Volume'}: ${(volume * 100).round()}%',
                        style: const TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                  Slider(
                    value: volume,
                    min: 0.1,
                    max: 1.0,
                    divisions: 9,
                    activeColor: AppDesign.primary,
                    onChanged: (v) => setDialogState(() => volume = v),
                  ),
                  DropdownButtonFormField<int>(
                    value: snoozeMins,
                    decoration: InputDecoration(
                      labelText: isHi ? 'स्नूज़ अंतराल' : 'Snooze Duration',
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)),
                      isDense: true,
                    ),
                    items: [5, 10, 15, 20, 30].map((m) {
                      return DropdownMenuItem(
                          value: m,
                          child: Text(isHi ? '$m मिनट' : '$m minutes'));
                    }).toList(),
                    onChanged: (v) {
                      if (v != null) setDialogState(() => snoozeMins = v);
                    },
                  ),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: Text(isHi ? 'कंपन (Vibrate)' : 'Vibrate',
                        style: const TextStyle(fontSize: 13)),
                    activeColor: AppDesign.primary,
                    value: vibrate,
                    onChanged: (v) => setDialogState(() => vibrate = v),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  AlarmSoundService.instance.stopAlarm();
                  Navigator.pop(dialogCtx);
                },
                child: Text(context.l10n.commonCancel),
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppDesign.greenAccent,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                icon: const Icon(Icons.alarm_on_rounded, size: 17),
                label: Text(isEditing
                    ? context.l10n.commonSave
                    : (isHi ? 'अलार्म सहेजें' : 'Save Alarm')),
                onPressed: () async {
                  AlarmSoundService.instance.stopAlarm();
                  final item = AlarmItem(
                    id: existing?.id ??
                        'alm_${DateTime.now().microsecondsSinceEpoch}',
                    label: labelCtrl.text.trim().isNotEmpty
                        ? labelCtrl.text.trim()
                        : (isHi ? 'पढ़ाई अलार्म' : 'Study Alarm'),
                    hour: time.hour,
                    minute: time.minute,
                    isEnabled: true,
                    repeatDays: repeatDays,
                    ringtoneUri: ringtoneUri,
                    ringtoneTitle: ringtoneTitle,
                    volume: volume,
                    vibrate: vibrate,
                    snoozeMinutes: snoozeMins,
                    createdAt: existing?.createdAt,
                  );
                  await _alarmService.addOrUpdateAlarm(item);
                  if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                },
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _weekdayPickerRow({
    required List<int> selectedDays,
    required bool isHi,
    required void Function(List<int>) onChanged,
  }) {
    const labelsEn = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    const labelsHi = ['सो', 'मं', 'बु', 'गु', 'शु', 'श', 'र'];
    final labels = isHi ? labelsHi : labelsEn;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: List.generate(7, (i) {
        final day = i + 1;
        final sel = selectedDays.contains(day);
        return InkWell(
          onTap: () {
            final next = List<int>.from(selectedDays);
            if (sel) {
              next.remove(day);
            } else {
              next.add(day);
            }
            onChanged(next);
          },
          borderRadius: BorderRadius.circular(18),
          child: CircleAvatar(
            radius: 16,
            backgroundColor:
                sel ? AppDesign.primary : Colors.grey.withOpacity(0.15),
            child: Text(
              labels[i],
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: sel ? Colors.white : Colors.grey.shade700,
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _presetChip(String label, VoidCallback onTap) {
    return ActionChip(
      label: Text(label,
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
      backgroundColor: AppDesign.primary.withOpacity(0.08),
      side: BorderSide(color: AppDesign.primary.withOpacity(0.25)),
      onPressed: onTap,
    );
  }

  String _localizedCategory(String c, bool isHi) {
    if (!isHi) return c;
    switch (c) {
      case 'Study':
        return 'अध्ययन';
      case 'Exam':
        return 'परीक्षा';
      case 'Revision':
        return 'रिवीज़न';
      case 'Personal':
        return 'व्यक्तिगत';
      case 'Custom':
        return 'कस्टम';
      default:
        return c;
    }
  }

  String _localizedRecurrence(ReminderRecurrence r, bool isHi) {
    switch (r) {
      case ReminderRecurrence.daily:
        return isHi ? 'दैनिक' : 'Daily';
      case ReminderRecurrence.weekly:
        return isHi ? 'साप्ताहिक' : 'Weekly';
      case ReminderRecurrence.monthly:
        return isHi ? 'मासिक' : 'Monthly';
      case ReminderRecurrence.customDays:
        return isHi ? 'कस्टम दिन' : 'Custom Days';
      case ReminderRecurrence.none:
        return isHi ? 'एक बार' : 'Once';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isHi = context.isHindi;
    final l10n = context.l10n;

    return Column(
      mainAxisSize: widget.isSheet ? MainAxisSize.min : MainAxisSize.max,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
              widget.isSheet ? 16 : 16, widget.isSheet ? 10 : 12, 16, 6),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: AppDesign.primary.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(Icons.notifications_active_rounded,
                    color: AppDesign.primary, size: 22),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isHi ? 'रिमाइंडर और अलार्म' : 'Task Reminders & Alarms',
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    Text(
                      isHi
                          ? 'बैकग्राउंड अलार्म, दोहराव और नोटिफिकेशन कंट्रोल'
                          : 'Recurring schedules & background notification actions',
                      style: const TextStyle(fontSize: 11, color: Colors.grey),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: isHi ? 'ध्वनि टेस्ट करें' : 'Test Ring',
                icon: const Icon(Icons.volume_up_rounded,
                    color: AppDesign.primary),
                onPressed: () {
                  _reminderService.startAlarmRing(repeatCount: 2);
                  NotificationService.instance.showTaskAlarmNotification(
                    id: NotificationService.testTaskAlarmNotifId,
                    title: 'Test Study Alarm',
                    body: 'Stop, Snooze, or Dismiss right from notifications!',
                  );
                },
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _tabController.index == 1
                      ? AppDesign.greenAccent
                      : AppDesign.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                ),
                icon: const Icon(Icons.add, size: 17),
                label: Text(
                  _tabController.index == 1
                      ? (isHi ? 'अलार्म' : 'Alarm')
                      : (isHi ? 'जोड़ें' : 'Add'),
                  style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.bold),
                ),
                onPressed: () {
                  if (_tabController.index == 1) {
                    _showAddEditAlarmDialog();
                  } else {
                    showAddEditReminderDialog();
                  }
                },
              ),
            ],
          ),
        ),
        if (!_permStatus.allGranted)
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.amber.withOpacity(0.14),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.amber.withOpacity(0.5)),
            ),
            child: Row(
              children: [
                const Icon(Icons.warning_amber_rounded,
                    color: Colors.orange, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isHi
                        ? 'सटीक अलार्म और सूचना अनुमति आवश्यक है'
                        : 'Grant Notifications & Exact Alarm permissions for reliable alarms.',
                    style: const TextStyle(
                        fontSize: 11.5, fontWeight: FontWeight.w600),
                  ),
                ),
                TextButton(
                  onPressed: () async {
                    if (!_permStatus.notificationsGranted) {
                      await NotificationService.instance
                          .requestPermission(force: true);
                    }
                    if (!_permStatus.exactAlarmsGranted) {
                      await AlarmSoundService.instance.openExactAlarmSettings();
                    }
                    await _loadPermissionsAndRingtones();
                  },
                  child: Text(isHi ? 'अनुमति दें' : 'Allow',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),
        TabBar(
          controller: _tabController,
          onTap: (_) => setState(() {}),
          labelColor: AppDesign.primary,
          unselectedLabelColor: Colors.grey,
          indicatorColor: AppDesign.primary,
          labelStyle:
              const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold),
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: [
            Tab(
                text:
                    '${l10n.remindersUpcoming} (${_reminderService.upcomingReminders.length})'),
            Tab(
                text:
                    '${l10n.menuAlarms} (${_alarmService.enabledAlarms.length}/${_alarmService.alarms.length})'),
            Tab(text: '${l10n.remindersCompleted}/${l10n.remindersMissed}'),
            Tab(
                text:
                    '${l10n.remindersHistory} (${_reminderService.history.length})'),
          ],
        ),
        const SizedBox(height: 6),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildUpcomingRemindersTab(isDark, isHi),
              _buildAlarmsTab(isDark, isHi),
              _buildCompletedAndMissedTab(isDark, isHi),
              _buildHistoryTab(isDark, isHi),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildUpcomingRemindersTab(bool isDark, bool isHi) {
    final upcoming = _reminderService.upcomingReminders;
    final cats = ['All', ...TaskReminder.defaultCategories];
    final filtered = _selectedCategoryFilter == 'All'
        ? upcoming
        : upcoming.where((r) => r.category == _selectedCategoryFilter).toList();

    return Column(
      children: [
        SizedBox(
          height: 36,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: cats.length,
            separatorBuilder: (_, __) => const SizedBox(width: 6),
            itemBuilder: (_, idx) {
              final c = cats[idx];
              final sel = _selectedCategoryFilter == c;
              return ChoiceChip(
                label: Text(
                  c == 'All'
                      ? (isHi ? 'सभी' : 'All')
                      : _localizedCategory(c, isHi),
                  style:
                      TextStyle(fontSize: 11, color: sel ? Colors.white : null),
                ),
                selected: sel,
                selectedColor: AppDesign.primary,
                onSelected: (_) => setState(() => _selectedCategoryFilter = c),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Text(
                    isHi
                        ? 'कोई आगामी रिमाइंडर नहीं है'
                        : 'No upcoming reminders',
                    style: const TextStyle(color: Colors.grey),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                  itemCount: filtered.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, idx) =>
                      _buildReminderCard(filtered[idx], isDark, isHi),
                ),
        ),
      ],
    );
  }

  Widget _buildReminderCard(TaskReminder r, bool isDark, bool isHi) {
    final isPast =
        !r.effectiveTriggerAt.isAfter(DateTime.now()) && !r.isCompleted;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? AppDesign.scaffoldDark : AppDesign.innerTintLight,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isPast
              ? Colors.orange.withOpacity(0.55)
              : AppDesign.primary.withOpacity(0.16),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Checkbox(
                value: r.isCompleted,
                activeColor: AppDesign.primary,
                onChanged: (_) => _reminderService.toggleComplete(r.id),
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
                        decoration:
                            r.isCompleted ? TextDecoration.lineThrough : null,
                      ),
                    ),
                    if (r.note.isNotEmpty)
                      Text(r.note,
                          style: const TextStyle(
                              fontSize: 11.5, color: Colors.grey)),
                  ],
                ),
              ),
              IconButton(
                tooltip: context.l10n.commonEdit,
                icon: const Icon(Icons.edit_outlined,
                    size: 18, color: AppDesign.primary),
                onPressed: () => showAddEditReminderDialog(existing: r),
              ),
              IconButton(
                tooltip: context.l10n.commonDelete,
                icon: const Icon(Icons.delete_outline_rounded,
                    size: 19, color: Colors.redAccent),
                onPressed: () => _reminderService.deleteReminder(r.id),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Chip(
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                padding: EdgeInsets.zero,
                visualDensity: VisualDensity.compact,
                label: Text(
                  _localizedCategory(r.displayCategory, isHi),
                  style: const TextStyle(
                      fontSize: 10, fontWeight: FontWeight.bold),
                ),
                backgroundColor: AppDesign.purpleBg,
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    r.isAlarmEnabled
                        ? Icons.alarm_on_rounded
                        : Icons.notifications_off_outlined,
                    size: 13,
                    color: isPast ? Colors.orange : AppDesign.primary,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    DateFormat('dd MMM, hh:mm a', 'en_US')
                        .format(r.effectiveTriggerAt),
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: isPast ? Colors.orange : AppDesign.primary,
                    ),
                  ),
                ],
              ),
              if (r.isRecurring)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppDesign.greenBg,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    _localizedRecurrence(r.recurrenceType, isHi),
                    style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: AppDesign.greenAccent),
                  ),
                ),
              if (!r.isCompleted)
                TextButton.icon(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  icon: const Icon(Icons.snooze_rounded, size: 14),
                  label: Text('${r.snoozeMinutes}m',
                      style: const TextStyle(fontSize: 11)),
                  onPressed: () => _reminderService.snoozeReminder(r),
                ),
              if (!r.isCompleted && r.isAlarmEnabled)
                TextButton.icon(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  icon:
                      const Icon(Icons.notifications_paused_outlined, size: 14),
                  label: Text(isHi ? 'बंद करें' : 'Turn Off',
                      style: const TextStyle(fontSize: 11)),
                  onPressed: () => _reminderService.turnOffReminder(r.id),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAlarmsTab(bool isDark, bool isHi) {
    final alarms = _alarmService.alarms;
    final nextAlarm = _alarmService.nextUpcomingAlarm;
    final nextAt =
        nextAlarm != null ? _alarmService.nextTriggerFor(nextAlarm) : null;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      children: [
        if (nextAlarm != null && nextAt != null)
          Container(
            padding: const EdgeInsets.all(14),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: AppDesign.heroGradient),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                const Icon(Icons.alarm_on_rounded,
                    color: Colors.white, size: 28),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isHi ? 'अगला सक्रिय अलार्म' : 'Next Upcoming Alarm',
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 11),
                      ),
                      Text(
                        '${nextAlarm.formattedTime12h} • ${nextAlarm.label}',
                        style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 15),
                      ),
                      Text(
                        DateFormat('EEE, dd MMM hh:mm a', 'en_US')
                            .format(nextAt),
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white54),
                  ),
                  onPressed: () => _alarmService.snoozeAlarm(nextAlarm),
                  child: Text(isHi ? 'स्नूज़' : 'Snooze'),
                ),
              ],
            ),
          ),
        if (alarms.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: Column(
              children: [
                const Icon(Icons.alarm_add_rounded,
                    size: 48, color: Colors.grey),
                const SizedBox(height: 10),
                Text(
                  isHi
                      ? 'अभी कोई अलार्म सेट नहीं है'
                      : 'No study alarms created yet',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppDesign.greenAccent,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.add),
                  label: Text(isHi ? 'पहला अलार्म जोड़ें' : 'Add Study Alarm'),
                  onPressed: () => _showAddEditAlarmDialog(),
                ),
              ],
            ),
          )
        else
          ...alarms.map((a) {
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isDark ? AppDesign.cardDark : Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: a.isEnabled
                      ? AppDesign.primary.withOpacity(0.28)
                      : Colors.grey.withOpacity(0.2),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () => _showAddEditAlarmDialog(a),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            a.formattedTime12h,
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color:
                                  a.isEnabled ? AppDesign.primary : Colors.grey,
                            ),
                          ),
                          Text(
                            '${a.label} • ${a.repeatSummary(hindi: isHi)}',
                            style: const TextStyle(
                                fontSize: 12.5, fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '🔔 ${a.ringtoneTitle} • ${(a.volume * 100).round()}% • Snooze ${a.snoozeMinutes}m',
                            style: const TextStyle(
                                fontSize: 10.5, color: Colors.grey),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Switch.adaptive(
                    activeColor: Colors.white,
                    activeTrackColor: AppDesign.primary,
                    value: a.isEnabled,
                    onChanged: (val) => _alarmService.toggleAlarm(a.id, val),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline,
                        color: Colors.redAccent, size: 20),
                    onPressed: () => _alarmService.deleteAlarm(a.id),
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }

  Widget _buildCompletedAndMissedTab(bool isDark, bool isHi) {
    final missed = _reminderService.missedReminders;
    final completed = _reminderService.completedReminders;
    if (missed.isEmpty && completed.isEmpty) {
      return Center(
        child: Text(
          isHi
              ? 'कोई पूर्ण या छूटा हुआ रिमाइंडर नहीं'
              : 'No completed or missed reminders',
          style: const TextStyle(color: Colors.grey),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
      children: [
        if (missed.isNotEmpty) ...[
          Text(
            '${isHi ? 'छूटे हुए रिमाइंडर' : 'Missed Reminders'} (${missed.length})',
            style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.orange,
                fontSize: 13),
          ),
          const SizedBox(height: 8),
          ...missed.map((r) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _buildReminderCard(r, isDark, isHi),
              )),
          const SizedBox(height: 12),
        ],
        if (completed.isNotEmpty) ...[
          Text(
            '${isHi ? 'पूर्ण रिमाइंडर' : 'Completed Reminders'} (${completed.length})',
            style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: AppDesign.greenAccent,
                fontSize: 13),
          ),
          const SizedBox(height: 8),
          ...completed.map((r) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _buildReminderCard(r, isDark, isHi),
              )),
        ],
      ],
    );
  }

  Widget _buildHistoryTab(bool isDark, bool isHi) {
    final hist = _reminderService.history;
    if (hist.isEmpty) {
      return Center(
        child: Text(
          isHi
              ? 'अभी तक कोई इतिहास नहीं है'
              : 'No reminder history recorded yet',
          style: const TextStyle(color: Colors.grey),
        ),
      );
    }
    return Column(
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: _reminderService.clearHistory,
            icon: const Icon(Icons.clear_all_rounded, size: 16),
            label: Text(isHi ? 'इतिहास साफ करें' : 'Clear History',
                style: const TextStyle(fontSize: 12)),
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
            itemCount: hist.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (_, idx) {
              final h = hist[idx];
              return ListTile(
                dense: true,
                leading: CircleAvatar(
                  radius: 15,
                  backgroundColor: AppDesign.purpleBg,
                  child: Text(
                    h.action.isNotEmpty ? h.action[0].toUpperCase() : 'R',
                    style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: AppDesign.primary),
                  ),
                ),
                title: Text(h.title,
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 13)),
                subtitle: Text(
                  '${h.action.toUpperCase()} • ${h.category} • ${DateFormat('dd MMM, hh:mm a', 'en_US').format(h.occurredAt)}',
                  style: const TextStyle(fontSize: 11),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
