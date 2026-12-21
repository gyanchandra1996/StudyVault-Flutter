import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/target_exam_reminder.dart';
import '../models/task_reminder.dart';
import '../services/task_reminder_service.dart';
import '../theme/app_design.dart';
import 'task_reminder_sheet.dart';

class StudyCalendarSheet extends StatefulWidget {
  final List<TargetExamReminder> exams;
  final DateTime? initialDate;

  const StudyCalendarSheet({
    super.key,
    required this.exams,
    this.initialDate,
  });

  @override
  State<StudyCalendarSheet> createState() => _StudyCalendarSheetState();
}

class _StudyCalendarSheetState extends State<StudyCalendarSheet> {
  late DateTime _selectedDay;
  late DateTime _focusedMonth;

  @override
  void initState() {
    super.initState();
    final base = widget.initialDate ?? DateTime.now();
    _selectedDay = DateTime(base.year, base.month, base.day);
    _focusedMonth = DateTime(base.year, base.month, 1);
  }

  static String _dateKey(DateTime dt) => DateFormat('yyyy-MM-dd').format(dt);

  void _shiftMonth(int delta) {
    setState(() {
      _focusedMonth =
          DateTime(_focusedMonth.year, _focusedMonth.month + delta, 1);
    });
  }

  void _jumpToToday() {
    final now = DateTime.now();
    setState(() {
      _selectedDay = DateTime(now.year, now.month, now.day);
      _focusedMonth = DateTime(now.year, now.month, 1);
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final today = DateTime.now();
    final todayKey = _dateKey(today);
    final selectedKey = _dateKey(_selectedDay);

    return AnimatedBuilder(
      animation: TaskReminderService.instance,
      builder: (ctx, _) {
        final reminders = TaskReminderService.instance.reminders;

        // Build lookup maps by YYYY-MM-DD
        final Map<String, List<TargetExamReminder>> examsByDay = {};
        for (final e in widget.exams) {
          final k = e.examDate.trim();
          if (k.isNotEmpty) {
            examsByDay.putIfAbsent(k, () => []).add(e);
          }
        }

        final Map<String, List<TaskReminder>> activeByDay = {};
        final Map<String, List<TaskReminder>> completedByDay = {};
        for (final r in reminders) {
          final k = _dateKey(r.scheduledAt);
          if (r.isCompleted) {
            completedByDay.putIfAbsent(k, () => []).add(r);
          } else {
            activeByDay.putIfAbsent(k, () => []).add(r);
          }
        }

        final dayExams =
            examsByDay[selectedKey] ?? const <TargetExamReminder>[];
        final dayActive = activeByDay[selectedKey] ?? const <TaskReminder>[];
        final dayCompleted =
            completedByDay[selectedKey] ?? const <TaskReminder>[];
        final dayReminders = [...dayActive, ...dayCompleted];

        // Compute month calendar cells (Sunday-Saturday)
        final firstOfMonth =
            DateTime(_focusedMonth.year, _focusedMonth.month, 1);
        final daysInMonth =
            DateTime(_focusedMonth.year, _focusedMonth.month + 1, 0).day;
        final leadingEmpty = firstOfMonth.weekday % 7; // Sunday=0 .. Saturday=6
        final totalCells = ((leadingEmpty + daysInMonth + 6) ~/ 7) * 7;

        return Container(
          constraints:
              BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.88),
          decoration: BoxDecoration(
            color: isDark ? AppDesign.cardDark : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade400,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppDesign.primary.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.calendar_month_rounded,
                        color: AppDesign.primary, size: 20),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Study Calendar',
                          style: TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w800),
                        ),
                        Text(
                          DateFormat('EEEE, dd MMM yyyy').format(_selectedDay),
                          style: const TextStyle(
                              fontSize: 11.5, color: AppDesign.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: _jumpToToday,
                    child: const Text('Today',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Custom Month Grid with Event Highlighting
                      Container(
                        padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppDesign.scaffoldDark
                              : AppDesign.scaffoldLight,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color:
                                isDark ? Colors.white10 : AppDesign.borderLight,
                          ),
                        ),
                        child: Column(
                          children: [
                            // Month Header Navigation
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  tooltip: 'Previous Month',
                                  icon: const Icon(Icons.chevron_left_rounded),
                                  onPressed: () => _shiftMonth(-1),
                                ),
                                Text(
                                  DateFormat('MMMM yyyy').format(_focusedMonth),
                                  style: const TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  tooltip: 'Next Month',
                                  icon: const Icon(Icons.chevron_right_rounded),
                                  onPressed: () => _shiftMonth(1),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            // Weekday Headers
                            const Row(
                              children: [
                                _WeekdayLabel('Sun'),
                                _WeekdayLabel('Mon'),
                                _WeekdayLabel('Tue'),
                                _WeekdayLabel('Wed'),
                                _WeekdayLabel('Thu'),
                                _WeekdayLabel('Fri'),
                                _WeekdayLabel('Sat'),
                              ],
                            ),
                            const SizedBox(height: 6),
                            // Days Grid
                            GridView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: totalCells,
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 7,
                                mainAxisSpacing: 4,
                                crossAxisSpacing: 4,
                                childAspectRatio: 1.0,
                              ),
                              itemBuilder: (cellCtx, idx) {
                                final dayNum = idx - leadingEmpty + 1;
                                if (dayNum < 1 || dayNum > daysInMonth) {
                                  return const SizedBox.shrink();
                                }
                                final cellDate = DateTime(_focusedMonth.year,
                                    _focusedMonth.month, dayNum);
                                final key = _dateKey(cellDate);
                                final hasExam = examsByDay.containsKey(key);
                                final hasActive = activeByDay.containsKey(key);
                                final hasCompleted =
                                    completedByDay.containsKey(key);
                                final isSelected = key == selectedKey;
                                final isToday = key == todayKey;

                                Color? cellBg;
                                if (isSelected) {
                                  cellBg = AppDesign.primary;
                                } else if (hasExam) {
                                  cellBg = AppDesign.primary
                                      .withOpacity(isDark ? 0.25 : 0.12);
                                } else if (hasActive) {
                                  cellBg = const Color(0xFFF97316)
                                      .withOpacity(isDark ? 0.22 : 0.12);
                                } else if (hasCompleted) {
                                  cellBg = const Color(0xFF10B981)
                                      .withOpacity(isDark ? 0.16 : 0.09);
                                }

                                Border? cellBorder;
                                if (isToday && !isSelected) {
                                  cellBorder = Border.all(
                                      color: AppDesign.primary, width: 1.4);
                                } else if (!isSelected && hasExam) {
                                  cellBorder = Border.all(
                                      color:
                                          AppDesign.primary.withOpacity(0.45),
                                      width: 1);
                                } else if (!isSelected && hasActive) {
                                  cellBorder = Border.all(
                                      color: const Color(0xFFF97316)
                                          .withOpacity(0.45),
                                      width: 1);
                                }

                                return InkWell(
                                  borderRadius: BorderRadius.circular(10),
                                  onTap: () =>
                                      setState(() => _selectedDay = cellDate),
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: cellBg,
                                      borderRadius: BorderRadius.circular(10),
                                      border: cellBorder,
                                    ),
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          '$dayNum',
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: (isSelected ||
                                                    isToday ||
                                                    hasExam ||
                                                    hasActive)
                                                ? FontWeight.w800
                                                : FontWeight.w500,
                                            color: isSelected
                                                ? Colors.white
                                                : (isToday
                                                    ? AppDesign.primary
                                                    : null),
                                          ),
                                        ),
                                        if (hasExam ||
                                            hasActive ||
                                            hasCompleted) ...[
                                          const SizedBox(height: 2),
                                          Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              if (hasExam)
                                                _EventDot(
                                                  color: isSelected
                                                      ? Colors.white
                                                      : AppDesign.primary,
                                                ),
                                              if (hasActive)
                                                _EventDot(
                                                  color: isSelected
                                                      ? Colors.amberAccent
                                                      : const Color(0xFFEA580C),
                                                ),
                                              if (hasCompleted && !hasActive)
                                                _EventDot(
                                                  color: isSelected
                                                      ? Colors.white70
                                                      : const Color(0xFF10B981),
                                                ),
                                            ],
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                            const SizedBox(height: 10),
                            // Legend
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: const [
                                _LegendChip(
                                    color: AppDesign.primary,
                                    label: 'Target Exam'),
                                SizedBox(width: 12),
                                _LegendChip(
                                    color: Color(0xFFEA580C),
                                    label: 'Active Reminder'),
                                SizedBox(width: 12),
                                _LegendChip(
                                    color: Color(0xFF10B981),
                                    label: 'Completed'),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Selected Date Header + Quick Actions
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Schedule on ${DateFormat('dd MMM').format(_selectedDay)}',
                              style: const TextStyle(
                                  fontSize: 13.5, fontWeight: FontWeight.w800),
                            ),
                          ),
                          TextButton.icon(
                            onPressed: () {
                              showTaskReminderSheet(
                                context,
                                initialDate: _selectedDay,
                                openAddImmediately: true,
                              );
                            },
                            icon: const Icon(Icons.add_alarm_rounded, size: 16),
                            label: const Text('Add Reminder',
                                style: TextStyle(fontSize: 12)),
                          ),
                        ],
                      ),

                      if (dayExams.isEmpty && dayReminders.isEmpty)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: AppDesign.innerBoxDecoration(isDark),
                          child: const Text(
                            'No exams or reminders scheduled on this date.',
                            style: TextStyle(
                                fontSize: 12, color: AppDesign.textSecondary),
                          ),
                        )
                      else ...[
                        ...dayExams.map((e) => ListTile(
                              dense: true,
                              leading: const CircleAvatar(
                                radius: 15,
                                backgroundColor: Color(0xFFEDE9FE),
                                child: Icon(Icons.track_changes_rounded,
                                    size: 16, color: AppDesign.primary),
                              ),
                              title: Text(e.title,
                                  style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700)),
                              subtitle: Text(
                                'Target Exam • ${e.category}${e.targetScore.isNotEmpty ? " • Target: ${e.targetScore}" : ""}',
                                style: const TextStyle(fontSize: 11),
                              ),
                            )),
                        ...dayReminders.map((r) => ListTile(
                              dense: true,
                              leading: CircleAvatar(
                                radius: 15,
                                backgroundColor: r.isCompleted
                                    ? const Color(0xFFD1FAE5)
                                    : const Color(0xFFFFEDD5),
                                child: Icon(
                                  r.isCompleted
                                      ? Icons.check_rounded
                                      : Icons.alarm_rounded,
                                  size: 16,
                                  color: r.isCompleted
                                      ? const Color(0xFF059669)
                                      : const Color(0xFFEA580C),
                                ),
                              ),
                              title: Text(
                                r.title,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  decoration: r.isCompleted
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                              ),
                              subtitle: Text(
                                '${DateFormat('hh:mm a').format(r.scheduledAt)}${r.note.isNotEmpty ? " • ${r.note}" : ""}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 11),
                              ),
                              trailing: IconButton(
                                icon: Icon(
                                  r.isCompleted
                                      ? Icons.replay_rounded
                                      : Icons.check_circle_outline_rounded,
                                  size: 18,
                                  color: r.isCompleted
                                      ? Colors.grey
                                      : const Color(0xFF059669),
                                ),
                                tooltip: r.isCompleted
                                    ? 'Mark Pending'
                                    : 'Mark Completed',
                                onPressed: () => TaskReminderService.instance
                                    .toggleComplete(r.id),
                              ),
                            )),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _WeekdayLabel extends StatelessWidget {
  final String text;
  const _WeekdayLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Center(
        child: Text(
          text,
          style: const TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            color: AppDesign.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _EventDot extends StatelessWidget {
  final Color color;
  const _EventDot({required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 4.5,
      height: 4.5,
      margin: const EdgeInsets.symmetric(horizontal: 1),
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

class _LegendChip extends StatelessWidget {
  final Color color;
  final String label;
  const _LegendChip({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: AppDesign.textSecondary),
        ),
      ],
    );
  }
}
