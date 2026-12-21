import 'package:flutter/material.dart';
import '../screens/alarm_reminder_hub_screen.dart';

void showTaskReminderSheet(
  BuildContext context, {
  DateTime? initialDate,
  bool openAddImmediately = false,
  int initialTab = 0,
}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => TaskReminderSheet(
      initialDate: initialDate,
      openAddImmediately: openAddImmediately,
      initialTab: initialTab,
    ),
  );
}

class TaskReminderSheet extends StatelessWidget {
  final DateTime? initialDate;
  final bool openAddImmediately;
  final int initialTab;

  const TaskReminderSheet({
    super.key,
    this.initialDate,
    this.openAddImmediately = false,
    this.initialTab = 0,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      constraints:
          BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.88),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 10),
          Container(
            width: 44,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.withOpacity(0.35),
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          Expanded(
            child: AlarmReminderManagerPanel(
              initialTab: initialTab,
              initialDate: initialDate,
              openAddImmediately: openAddImmediately,
              isSheet: true,
            ),
          ),
        ],
      ),
    );
  }
}
