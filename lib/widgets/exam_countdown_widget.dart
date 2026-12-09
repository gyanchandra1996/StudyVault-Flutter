import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../providers/settings_provider.dart';
import '../models/target_exam_reminder.dart';
import '../models/gamification_data.dart';
import '../services/gamification_service.dart';
import '../database/exam_reminder_repo.dart';
import '../services/notification_service.dart';
import '../theme/app_design.dart';
import 'gamification_badges_dialog.dart';

class ExamCountdownWidget extends StatefulWidget {
  final bool compact;

  const ExamCountdownWidget({
    Key? key,
    this.compact = false,
  }) : super(key: key);

  @override
  State<ExamCountdownWidget> createState() => _ExamCountdownWidgetState();
}

class _ExamCountdownWidgetState extends State<ExamCountdownWidget> {
  final ExamReminderRepo _repo = ExamReminderRepo();
  final PageController _pageController = PageController();
  List<TargetExamReminder> _reminders = [];
  GamificationData? _gamificationData;
  int _currentPage = 0;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadReminders();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _loadReminders() async {
    final list = await _repo.getAllReminders();
    final gData = await GamificationService.getData();
    final settings = Provider.of<SettingsProvider>(context, listen: false);

    // Auto-migrate legacy single target exam if list is empty
    if (list.isEmpty && settings.targetExamDate.isNotEmpty) {
      final legacy = TargetExamReminder(
        title: settings.targetExamName.isNotEmpty ? settings.targetExamName : 'Target Exam',
        examDate: settings.targetExamDate,
        category: 'General',
        isNotificationEnabled: true,
      );
      await _repo.insertReminder(legacy);
      list.add(legacy);
    }

    if (mounted) {
      setState(() {
        _reminders = list;
        _gamificationData = gData;
        _isLoading = false;
        if (_currentPage >= list.length && list.isNotEmpty) {
          _currentPage = list.length - 1;
        }
      });
    }
  }

  void _showAddEditExamDialog([TargetExamReminder? existing]) {
    final settings = Provider.of<SettingsProvider>(context, listen: false);
    final isEditing = existing != null;

    final nameController = TextEditingController(text: existing?.title ?? '');
    final scoreController = TextEditingController(text: existing?.targetScore ?? '');
    String category = existing?.category ?? 'General';
    bool isNotification = existing?.isNotificationEnabled ?? true;

    DateTime selectedDate = existing != null
        ? (DateTime.tryParse(existing.examDate) ?? DateTime.now().add(const Duration(days: 60)))
        : DateTime.now().add(const Duration(days: 60));

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogCtx, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: settings.activeAccentColor.withOpacity(0.15),
                    child: Icon(Icons.timer_outlined, color: settings.activeAccentColor),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    isEditing ? 'Edit Target Exam' : 'Add Target Exam',
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: nameController,
                      decoration: const InputDecoration(
                        labelText: 'Exam Name',
                        hintText: 'e.g. SSC CGL 2026, UPSC Prelims, BPSC',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: scoreController,
                      decoration: const InputDecoration(
                        labelText: 'Target Score (Optional)',
                        hintText: 'e.g. 165/200 or Cutoff + 20',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text('Target Exam Date:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    const SizedBox(height: 6),
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: selectedDate,
                          firstDate: DateTime.now().subtract(const Duration(days: 30)),
                          lastDate: DateTime.now().add(const Duration(days: 365 * 4)),
                        );
                        if (picked != null) {
                          setDialogState(() => selectedDate = picked);
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey.withOpacity(0.4)),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              DateFormat('EEEE, dd MMMM yyyy').format(selectedDate),
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                            ),
                            const Icon(Icons.calendar_today, size: 18, color: Colors.indigo),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      children: [
                        ActionChip(
                          label: const Text('+30 Days', style: TextStyle(fontSize: 11)),
                          onPressed: () => setDialogState(() => selectedDate = DateTime.now().add(const Duration(days: 30))),
                        ),
                        ActionChip(
                          label: const Text('+60 Days', style: TextStyle(fontSize: 11)),
                          onPressed: () => setDialogState(() => selectedDate = DateTime.now().add(const Duration(days: 60))),
                        ),
                        ActionChip(
                          label: const Text('+90 Days', style: TextStyle(fontSize: 11)),
                          onPressed: () => setDialogState(() => selectedDate = DateTime.now().add(const Duration(days: 90))),
                        ),
                        ActionChip(
                          label: const Text('+180 Days', style: TextStyle(fontSize: 11)),
                          onPressed: () => setDialogState(() => selectedDate = DateTime.now().add(const Duration(days: 180))),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Daily Morning Reminder Alert', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                      subtitle: const Text('Sends a study countdown notification every morning', style: TextStyle(fontSize: 11)),
                      value: isNotification,
                      onChanged: (val) => setDialogState(() => isNotification = val),
                    ),
                  ],
                ),
              ),
              actions: [
                if (isEditing)
                  TextButton(
                    style: TextButton.styleFrom(foregroundColor: Colors.red),
                    child: const Text('Delete Exam'),
                    onPressed: () async {
                      if (existing.id != null) {
                        await _repo.deleteReminder(existing.id!);
                        await NotificationService.instance.cancelExamReminder(existing.id!);
                      }
                      Navigator.pop(dialogCtx);
                      _loadReminders();
                    },
                  ),
                TextButton(
                  child: const Text('Cancel'),
                  onPressed: () => Navigator.pop(dialogCtx),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: settings.activeAccentColor,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Save Exam'),
                  onPressed: () async {
                    final name = nameController.text.trim().isNotEmpty
                        ? nameController.text.trim()
                        : 'Target Exam';
                    final dateStr = DateFormat('yyyy-MM-dd').format(selectedDate);

                    final item = TargetExamReminder(
                      id: existing?.id,
                      title: name,
                      examDate: dateStr,
                      category: category,
                      targetScore: scoreController.text.trim(),
                      isNotificationEnabled: isNotification,
                      colorHex: '#6366F1',
                    );

                    if (isEditing) {
                      await _repo.updateReminder(item);
                    } else {
                      final newId = await _repo.insertReminder(item);
                      // Update settings provider primary target as well
                      settings.setTargetExam(name, dateStr);
                    }

                    if (isNotification) {
                      await NotificationService.instance.scheduleExamReminder(item);
                    }

                    Navigator.pop(dialogCtx);
                    _loadReminders();
                  },
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showAllRemindersSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (sheetCtx) {
        return Container(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('All Target Exam Reminders', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
                  if (Provider.of<SettingsProvider>(context, listen: false).canEdit)
                    IconButton(
                      icon: const Icon(Icons.add_circle, color: Colors.indigo, size: 28),
                      tooltip: 'Add Target Exam',
                      onPressed: () {
                        Navigator.pop(sheetCtx);
                        _showAddEditExamDialog();
                      },
                    ),
                ],
              ),
              const Divider(),
              if (_reminders.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: Text('No target exams configured yet.')),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: _reminders.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (ctx, idx) {
                      final item = _reminders[idx];
                      final days = item.daysRemaining;
                      return ListTile(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        tileColor: Colors.grey.withOpacity(0.08),
                        leading: CircleAvatar(
                          backgroundColor: Colors.indigo.withOpacity(0.15),
                          child: Text(
                            days >= 0 ? '$days' : '✓',
                            style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.indigo),
                          ),
                        ),
                        title: Text(item.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text('${item.examDate} • ${days >= 0 ? "$days days left" : "Concluded"}'),
                        trailing: Provider.of<SettingsProvider>(context, listen: false).canEdit
                            ? IconButton(
                                icon: const Icon(Icons.edit, size: 20),
                                onPressed: () {
                                  Navigator.pop(sheetCtx);
                                  _showAddEditExamDialog(item);
                                },
                              )
                            : null,
                      );
                    },
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<SettingsProvider>(context);
    final accent = settings.activeAccentColor;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (_isLoading) {
      return const SizedBox.shrink();
    }

    if (_reminders.isEmpty) {
      // Empty state matching compact reference inner card
      final isCompact = widget.compact;
      return InkWell(
        onTap: settings.canEdit ? () => _showAddEditExamDialog() : null,
        borderRadius: BorderRadius.circular(AppDesign.innerRadius),
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 10, vertical: isCompact ? 6.5 : 10),
          decoration: AppDesign.innerBoxDecoration(isDark),
          child: Row(
            children: [
              Container(
                width: isCompact ? 36 : 44,
                height: isCompact ? 36 : 44,
                decoration: BoxDecoration(
                  color: AppDesign.primarySoft,
                  borderRadius: BorderRadius.circular(AppDesign.badgeRadius),
                ),
                child: Icon(Icons.flag_rounded, color: AppDesign.primary, size: isCompact ? 19 : 22),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Set Target Exam',
                      style: AppDesign.cardTitle(isDark).copyWith(fontSize: isCompact ? 12.2 : 13),
                    ),
                    SizedBox(height: isCompact ? 1 : 2),
                    Text(
                      'Tap to add your exam date & countdown',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppDesign.cardSubtitle.copyWith(fontSize: isCompact ? 9.8 : 10.5),
                    ),
                  ],
                ),
              ),
              if (isCompact)
                Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: settings.canEdit ? AppDesign.primary : AppDesign.textSecondary,
                )
              else if (settings.canEdit)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppDesign.primary,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.add, size: 14, color: Colors.white),
                      SizedBox(width: 3),
                      Text('Add', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      );
    }

    final isCompact = widget.compact;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: isCompact ? 54 : 66,
          child: PageView.builder(
            controller: _pageController,
            itemCount: _reminders.length,
            onPageChanged: (idx) => setState(() => _currentPage = idx),
            itemBuilder: (ctx, idx) {
              final item = _reminders[idx];
              final days = item.daysRemaining;

              final Color badgeColor;
              if (days == 0) {
                badgeColor = Colors.orange;
              } else if (days < 0) {
                badgeColor = Colors.grey;
              } else if (days <= 14) {
                badgeColor = const Color(0xFFDC2626);
              } else if (days <= 60) {
                badgeColor = const Color(0xFFD97706);
              } else {
                badgeColor = const Color(0xFF059669); // Emerald green like Image 1
              }

              final DateTime? dateObj = DateTime.tryParse(item.examDate);

              return InkWell(
                onTap: _showAllRemindersSheet,
                borderRadius: BorderRadius.circular(AppDesign.innerRadius),
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 10, vertical: isCompact ? 5.5 : 8),
                  decoration: AppDesign.innerBoxDecoration(isDark),
                  child: Row(
                    children: [
                      // Compact Green/Colored Days Box
                      Container(
                        width: isCompact ? 40 : 46,
                        height: isCompact ? 40 : 46,
                        decoration: BoxDecoration(
                          color: badgeColor,
                          borderRadius: BorderRadius.circular(AppDesign.badgeRadius),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              days >= 0 ? '$days' : 'Done',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: isCompact ? 14 : 16,
                                fontWeight: FontWeight.w800,
                                height: 1.05,
                              ),
                            ),
                            Text(
                              days >= 0 ? 'DAYS' : 'PAST',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: isCompact ? 7.5 : 8,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),

                      // Exam Title & Date
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              item.title,
                              style: AppDesign.cardTitle(isDark).copyWith(fontSize: isCompact ? 12.5 : 13.5),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            if (dateObj != null)
                              Row(
                                children: [
                                  const Icon(Icons.calendar_today_outlined, size: 10.5, color: AppDesign.textSecondary),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      DateFormat('EEE, dd MMM yyyy').format(dateObj),
                                      style: AppDesign.cardSubtitle.copyWith(fontSize: isCompact ? 9.8 : 10.5),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ),

                      // Vertical Divider + Streak Pill + Chevron (Exact Image 1)
                      if (_gamificationData != null) ...[
                        Container(
                          width: 1,
                          height: isCompact ? 24 : 28,
                          margin: const EdgeInsets.symmetric(horizontal: 6),
                          color: isDark ? Colors.white12 : const Color(0xFFE2E0F0),
                        ),
                        InkWell(
                          onTap: () async {
                            await showDialog(
                              context: context,
                              builder: (_) => const GamificationBadgesDialog(),
                            );
                            final d = await GamificationService.getData();
                            if (mounted) setState(() => _gamificationData = d);
                          },
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            padding: EdgeInsets.symmetric(horizontal: isCompact ? 6 : 8, vertical: isCompact ? 3 : 4),
                            decoration: BoxDecoration(
                              color: isDark ? Colors.orange.withOpacity(0.16) : AppDesign.orangeBg,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Text('🔥', style: TextStyle(fontSize: 10)),
                                const SizedBox(width: 3),
                                Text(
                                  '${_gamificationData!.streakDays}d (L${_gamificationData!.level})',
                                  style: const TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppDesign.orangeAccent,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(width: 3),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: isDark ? Colors.white60 : const Color(0xFF475569),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),

        // Page Dot Indicators (if > 1 exam)
        if (_reminders.length > 1) ...[
          SizedBox(height: isCompact ? 3 : 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(_reminders.length, (idx) {
              final isSelected = _currentPage == idx;
              return Container(
                margin: const EdgeInsets.symmetric(horizontal: 2.5),
                width: isSelected ? 14 : 5,
                height: 4.5,
                decoration: BoxDecoration(
                  color: isSelected ? accent : Colors.grey.withOpacity(0.3),
                  borderRadius: BorderRadius.circular(3),
                ),
              );
            }),
          ),
        ],
      ],
    );
  }
}
