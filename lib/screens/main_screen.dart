import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../l10n/l10n_ext.dart';
import '../providers/settings_provider.dart';
import '../providers/study_provider.dart';
import '../providers/pomodoro_provider.dart';
import 'digi_home_screen.dart';
import 'digi_profile_screen.dart';
import 'study_hub_screen.dart';
import 'quiz_hub_screen.dart';
import 'utility_hub_screen.dart';
import 'settings_screen.dart';
import 'notes_screen.dart';
import 'flashcards_screen.dart';
import 'ebook_library_screen.dart';
import 'document_vault_screen.dart';
import 'tools_hub_screen.dart';
import 'recent_screen.dart';
import 'favorites_screen.dart';
import 'storage_screen.dart';
import 'recycle_bin_screen.dart';
import 'brain_games/gk_zone_screen.dart';
import 'brain_games/reasoning_zone_screen.dart';
import 'alarm_reminder_hub_screen.dart';
import 'continue_reading_screen.dart';
import 'stopwatch_screen.dart';
import 'pdf_edit_library_screen.dart';
import 'word_to_pdf_screen.dart';
import 'markdown_viewer_screen.dart';
import 'user_manual_screen.dart';
import 'registration_screen.dart';
import 'pin_login_screen.dart';
import 'lock_screen.dart';
import '../widgets/floating_pip_overlay.dart';
import '../widgets/ai_assistant_modal.dart';
import '../widgets/ai_quiz_modal.dart';
import '../widgets/pomodoro_settings_sheet.dart';
import '../widgets/quick_revision_handbook_modal.dart';
import '../widgets/reading_tracker_card.dart';
import '../widgets/study_utility_tools_dialogs.dart';
import '../widgets/syllabus_tracker_modal.dart';
import '../widgets/exam_analytics_modal.dart';
import '../widgets/backup_restore_modal.dart';
import '../widgets/master_control_section.dart';
import '../widgets/app_logo.dart';
import '../widgets/audio_recorder_sheet.dart';
import '../widgets/daily_briefing_dialog.dart';
import '../widgets/task_reminder_sheet.dart';
import '../services/alarm_service.dart';
import '../services/alarm_sound_service.dart';
import '../services/audio_recorder_service.dart';
import '../services/backup_service.dart';
import '../services/continue_reading_service.dart';
import '../services/daily_briefing_service.dart';
import '../services/notification_service.dart';
import '../services/task_reminder_service.dart';
import '../models/task_reminder.dart';
import '../theme/app_design.dart';
import 'all_in_one_file_viewer_screen.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> with WidgetsBindingObserver {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  int _currentIndex = 0;
  final Set<int> _visitedTabs = {0};
  bool _isAlarmShowing = false;
  bool _isTaskAlarmShowing = false;
  bool _isExitDialogShowing = false;
  bool _showPipOverlay = false;
  static const MethodChannel _fileIntentChannel =
      MethodChannel('com.studyvault.app/file_intent');
  String? _pendingIncomingFilePath;
  bool _pendingOpenBackup = false;
  bool _hasHandledStartupBriefing = false;
  bool _hasCheckedAutoRestore = false;
  final TextEditingController _drawerSearchCtrl = TextEditingController();
  final Set<String> _expandedDrawerGroups = {'home', 'study'};
  String _activeDrawerItemKey = 'home_dashboard';
  String? _lastSyncedProfileId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    TaskReminderService.instance.initialize();
    AlarmService.instance.initialize();
    AudioRecorderService.instance.syncFromNative();
    TaskReminderService.instance.addListener(_onTaskReminderChanged);
    DailyBriefingService.instance.initialize();
    NotificationService.instance.onDailyQuoteNotificationTap = () {
      if (!mounted) return;
      showDailyBriefingDialog(context);
    };
    NotificationService.instance.onTaskReminderNotificationTap = (_) {
      if (!mounted) return;
      showTaskReminderSheet(context);
    };
    NotificationService.instance.onAlarmNotificationTap = (_) {
      if (!mounted) return;
      showTaskReminderSheet(context, initialTab: 1);
    };
    NotificationService.instance.onActionPerformedForeground = (_, __) {
      TaskReminderService.instance.reloadFromDb();
      AlarmService.instance.reloadFromDb();
    };
    AlarmSoundService.instance.onNativeStateChanged = (_, __, ___) {
      TaskReminderService.instance.reloadFromDb();
      AlarmService.instance.reloadFromDb();
    };
    _initFileIntentChannel();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      TaskReminderService.instance.reloadFromDb();
      AlarmService.instance.reloadFromDb();
      AudioRecorderService.instance.syncFromNative();
    } else if (state == AppLifecycleState.paused) {
      final settings = Provider.of<SettingsProvider>(context, listen: false);
      if (settings.isRegistered) {
        // Keep a rolling SmartDesk backup in Documents/SmartDesk/ so it survives uninstall.
        BackupService.saveRollingAutoBackup();
      }
    }
  }

  Future<void> _initFileIntentChannel() async {
    _fileIntentChannel.setMethodCallHandler((call) async {
      if (call.method == 'onIncomingFile' && call.arguments is String) {
        final path = call.arguments as String;
        if (path.isNotEmpty && mounted) {
          _pendingIncomingFilePath = path;
          _tryOpenPendingIncomingFile();
        }
      } else if (call.method == 'onOpenBackup') {
        _pendingOpenBackup = true;
        _tryOpenPendingIncomingFile();
      }
    });
    if (!kIsWeb && Platform.isAndroid) {
      try {
        final initialPath =
            await _fileIntentChannel.invokeMethod<String>('getInitialFile');
        if (initialPath != null && initialPath.isNotEmpty && mounted) {
          _pendingIncomingFilePath = initialPath;
          _tryOpenPendingIncomingFile();
        }
        final openBackup =
            await _fileIntentChannel.invokeMethod<bool>('getPendingOpenBackup');
        if (openBackup == true && mounted) {
          _pendingOpenBackup = true;
          _tryOpenPendingIncomingFile();
        }
      } catch (_) {}
    }
  }

  void _tryOpenPendingIncomingFile() {
    if (!mounted) return;
    final settings = Provider.of<SettingsProvider>(context, listen: false);
    if (!settings.isInitialized || !settings.isRegistered) return;
    if (settings.hasAnyLock && !settings.isAppUnlocked) return;

    if (_pendingOpenBackup) {
      _pendingOpenBackup = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        showDialog(
          context: context,
          builder: (_) => const BackupRestoreModal(),
        );
      });
      return;
    }

    final path = _pendingIncomingFilePath;
    if (path == null || path.isEmpty) return;
    _pendingIncomingFilePath = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => AllInOneFileViewerScreen(initialFilePath: path)),
      );
    });
  }

  void _scheduleStartupFlowsIfReady() {
    if (_pendingIncomingFilePath != null) {
      _tryOpenPendingIncomingFile();
      return;
    }
    if (_hasHandledStartupBriefing) return;
    _hasHandledStartupBriefing = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await DailyBriefingService.instance
          .triggerStartupQuoteNotificationIfNeeded();
      final launchedFromQuote = await NotificationService.instance
          .launchedFromDailyQuoteNotification();
      final shouldShow = launchedFromQuote ||
          await DailyBriefingService.instance.shouldShowOnOpen();
      if (shouldShow && mounted) {
        await showDailyBriefingDialog(context);
      }
    });
  }

  @override
  void dispose() {
    _drawerSearchCtrl.dispose();
    WidgetsBinding.instance.removeObserver(this);
    TaskReminderService.instance.removeListener(_onTaskReminderChanged);
    super.dispose();
  }

  Future<void> _checkForAutoRestoreBackup() async {
    final found = await BackupService.findPublicAutoBackup();
    if (found == null || !mounted) return;
    final settings = Provider.of<SettingsProvider>(context, listen: false);
    if (settings.isRegistered) return;
    final isHi = settings.appLocaleCode == 'hi';
    final info = found.inspection;
    final total = info.totalRecords;
    final dateStr =
        info.exportedAt.isNotEmpty ? info.exportedAt.split('T').first : '';

    final shouldRestore = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(Icons.restore_rounded, color: Color(0xFF5B3DF5)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                isHi ? 'SmartDesk बैकअप मिला!' : 'SmartDesk Backup Found!',
                style: const TextStyle(
                    fontSize: 16.5, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        content: Text(
          isHi
              ? 'पुराना डेटा ${found.location} में सुरक्षित मिला है'
                  '${dateStr.isNotEmpty ? ' ($dateStr' : ''}'
                  '${total > 0 ? ', $total रिकॉर्ड' : ''}'
                  '${dateStr.isNotEmpty ? ')' : ''}।\n\nक्या आप अभी अपना पूरा डेटा रिस्टोर करना चाहते हैं?'
              : 'Found a saved SmartDesk backup at ${found.location}'
                  '${dateStr.isNotEmpty ? ' ($dateStr' : ''}'
                  '${total > 0 ? ', $total records' : ''}'
                  '${dateStr.isNotEmpty ? ')' : ''}.\n\nWould you like to restore your data now?',
          style: const TextStyle(fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(isHi ? 'बाद में' : 'Skip'),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF5B3DF5),
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.restore_rounded, size: 17),
            label: Text(isHi ? 'रिस्टोर करें' : 'Restore Now'),
            onPressed: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );

    if (shouldRestore == true && mounted) {
      try {
        await BackupService.restoreBackup(found.path, replaceExisting: true);
        if (!mounted) return;
        await Provider.of<SettingsProvider>(context, listen: false)
            .reloadFromPrefs();
        if (!mounted) return;
        await Provider.of<StudyProvider>(context, listen: false)
            .loadInitialData(force: true);
        await ContinueReadingService.instance.refresh();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                isHi
                    ? 'SmartDesk डेटा सफलतापूर्वक रिस्टोर हो गया!'
                    : 'SmartDesk data restored successfully!',
              ),
              backgroundColor: const Color(0xFF059669),
            ),
          );
          setState(() {});
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(isHi ? 'रिस्टोर विफल: $e' : 'Restore failed: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  void _onTaskReminderChanged() {
    final pending = TaskReminderService.instance.pendingTriggeredReminder;
    if (pending != null && !_isTaskAlarmShowing && mounted) {
      _isTaskAlarmShowing = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _showTaskAlarmDialog(pending);
      });
    }
  }

  void _showTaskAlarmDialog(TaskReminder reminder) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Row(
          children: [
            CircleAvatar(
              backgroundColor: const Color(0xFF5B3DF5).withOpacity(0.15),
              child:
                  const Icon(Icons.alarm_on_rounded, color: Color(0xFF5B3DF5)),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                'Task Reminder Alarm!',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              reminder.title,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            if (reminder.note.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(reminder.note,
                  style: const TextStyle(fontSize: 13.5, color: Colors.grey)),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              _isTaskAlarmShowing = false;
              TaskReminderService.instance.snoozeReminder(reminder, minutes: 5);
              Navigator.pop(ctx);
            },
            child: const Text('Snooze 5m'),
          ),
          TextButton(
            onPressed: () {
              _isTaskAlarmShowing = false;
              TaskReminderService.instance.clearPendingTriggered();
              Navigator.pop(ctx);
            },
            child: const Text('Dismiss'),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF5B3DF5),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            icon: const Icon(Icons.check_rounded, size: 18),
            label: const Text('Mark Done'),
            onPressed: () {
              _isTaskAlarmShowing = false;
              TaskReminderService.instance.clearPendingTriggered();
              TaskReminderService.instance.toggleComplete(reminder.id);
              Navigator.pop(ctx);
            },
          ),
        ],
      ),
    ).then((_) => _isTaskAlarmShowing = false);
  }

  void _openDrawer() {
    _scaffoldKey.currentState?.openDrawer();
  }

  void _selectTab(int idx) {
    if (_currentIndex == idx && _visitedTabs.contains(idx)) return;
    setState(() {
      _visitedTabs.add(idx);
      _currentIndex = idx;
    });
  }

  void _checkAndShowAlarm(PomodoroProvider pomodoro) {
    if (pomodoro.pendingAlarmMessage != null && !_isAlarmShowing) {
      _isAlarmShowing = true;
      final msg = pomodoro.pendingAlarmMessage!;

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        pomodoro.clearPendingAlarm();
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Row(
              children: [
                CircleAvatar(
                  backgroundColor: pomodoro.isWorkMode
                      ? AppDesign.primary.withOpacity(0.15)
                      : AppDesign.greenVivid.withOpacity(0.15),
                  child: Icon(
                    pomodoro.isWorkMode ? Icons.timer : Icons.coffee,
                    color: pomodoro.isWorkMode
                        ? AppDesign.primary
                        : AppDesign.greenAccent,
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  pomodoro.isWorkMode ? 'Focus Time!' : 'Break Time! ☕',
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 18),
                ),
              ],
            ),
            content: Text(
              msg,
              style: const TextStyle(fontSize: 14, height: 1.4),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  _isAlarmShowing = false;
                  Navigator.pop(ctx);
                },
                child: const Text('Dismiss',
                    style: TextStyle(fontWeight: FontWeight.bold)),
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: pomodoro.isWorkMode
                      ? AppDesign.primary
                      : AppDesign.greenAccent,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                icon: const Icon(Icons.play_arrow, size: 18),
                label: Text(
                    pomodoro.isWorkMode ? 'Start Study Focus' : 'Start Break'),
                onPressed: () {
                  _isAlarmShowing = false;
                  Navigator.pop(ctx);
                  pomodoro.start();
                },
              ),
            ],
          ),
        ).then((_) => _isAlarmShowing = false);
      });
    }
  }

  Future<void> _showExitConfirmation(BuildContext context) async {
    if (_isExitDialogShowing) return;
    _isExitDialogShowing = true;
    final lastBackup = await BackupService.getLastExternalBackupInfo();
    if (!context.mounted) {
      _isExitDialogShowing = false;
      return;
    }
    final isHi = Localizations.localeOf(context).languageCode == 'hi';
    final isDark = Theme.of(context).brightness == Brightness.dark;
    String backupHint;
    bool needsBackup = false;
    if (lastBackup == null) {
      needsBackup = true;
      backupHint = isHi
          ? '⚠️ अभी तक बाहरी फ़ोल्डर (Documents/SmartDesk/) में कोई बैकअप सेव नहीं है।'
          : '⚠️ No external backup saved yet in Documents/SmartDesk/.';
    } else {
      final dt = DateTime.fromMillisecondsSinceEpoch(lastBackup.timestampMs);
      final ageDays = DateTime.now().difference(dt).inDays;
      needsBackup = ageDays >= 3;
      final dateLabel =
          '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
      backupHint = needsBackup
          ? (isHi
              ? '⚠️ आखिरी बैकअप $ageDays दिन पुराना है ($dateLabel)। अनइंस्टॉल से पहले एक्सपोर्ट कर लें।'
              : '⚠️ Last external backup is $ageDays day(s) old ($dateLabel). Export before uninstalling.')
          : (isHi
              ? '✓ आखिरी बाहरी बैकअप सुरक्षित है ($dateLabel)'
              : '✓ Last external backup saved ($dateLabel)');
    }

    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.red.withOpacity(0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.exit_to_app, color: Colors.red, size: 22),
            ),
            const SizedBox(width: 12),
            Text(
              isHi ? 'SmartDesk बंद करें?' : 'Exit SmartDesk?',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isHi
                  ? 'क्या आप ऐप बंद करना चाहते हैं?\nआपके अध्ययन सत्र, टेस्ट परिणाम और वॉल्ट डेटा सुरक्षित हैं।'
                  : 'Are you sure you want to exit the app?\nYour study sessions, test results, and vault data are safely preserved.',
              style: const TextStyle(fontSize: 13, height: 1.4),
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: (needsBackup
                        ? const Color(0xFFD97706)
                        : const Color(0xFF059669))
                    .withOpacity(isDark ? 0.18 : 0.10),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: (needsBackup
                          ? const Color(0xFFD97706)
                          : const Color(0xFF059669))
                      .withOpacity(0.35),
                ),
              ),
              child: Text(
                backupHint,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: isDark
                      ? Colors.white
                      : (needsBackup
                          ? const Color(0xFF92400E)
                          : const Color(0xFF065F46)),
                  height: 1.3,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'stay'),
            child: Text(
              isHi ? 'रुकें' : 'Stay',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          OutlinedButton.icon(
            icon: const Icon(Icons.cloud_upload_outlined, size: 16),
            label: Text(
              isHi ? 'बैकअप' : 'Backup',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            onPressed: () => Navigator.pop(ctx, 'backup'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => Navigator.pop(ctx, 'exit'),
            child: Text(
              isHi ? 'बंद करें' : 'Exit App',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
    _isExitDialogShowing = false;

    if (action == 'backup' && context.mounted) {
      await showDialog(
        context: context,
        builder: (_) => const BackupRestoreModal(),
      );
    } else if (action == 'exit') {
      SystemNavigator.pop();
    }
  }

  Widget _buildTopFocusInfoBar(PomodoroProvider pomodoro, Color accent) {
    final isWork = pomodoro.isWorkMode;
    final color = isWork ? accent : Colors.green;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return SafeArea(
      bottom: false,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E293B) : Colors.white,
          borderRadius: BorderRadius.circular(25),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.08),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
          border: Border.all(color: color.withOpacity(0.35), width: 1.2),
        ),
        child: Row(
          children: [
            Icon(isWork ? Icons.timer : Icons.coffee, size: 16, color: color),
            const SizedBox(width: 6),
            Text(
              isWork ? 'Study Focus' : 'Short Break',
              style: TextStyle(
                  fontSize: 11, fontWeight: FontWeight.bold, color: color),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: color.withOpacity(0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                pomodoro.formattedTime,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'monospace',
                  color: color,
                ),
              ),
            ),
            const Spacer(),
            InkWell(
              borderRadius: BorderRadius.circular(15),
              onTap: () {
                if (pomodoro.isRunning) {
                  pomodoro.pause();
                } else {
                  pomodoro.start();
                }
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      pomodoro.isRunning ? Icons.pause : Icons.play_arrow,
                      size: 16,
                      color: color,
                    ),
                    const SizedBox(width: 2),
                    Text(
                      pomodoro.isRunning ? 'Pause' : 'Resume',
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: color),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 4),
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.fullscreen,
                  size: 16, color: Color(0xFF2563EB)),
              tooltip: 'Floating Timer',
              onPressed: () =>
                  setState(() => _showPipOverlay = !_showPipOverlay),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.tune, size: 16, color: Color(0xFF64748B)),
              tooltip: 'Set Focus Time',
              onPressed: () => showPomodoroSettingsModal(context),
            ),
            InkWell(
              borderRadius: BorderRadius.circular(15),
              onTap: pomodoro.reset,
              child: const Padding(
                padding: EdgeInsets.all(2),
                child: Icon(Icons.refresh, size: 15, color: Colors.grey),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final gateState = context.select<
        SettingsProvider,
        ({
          bool isInitialized,
          bool isRegistered,
          bool hasAnyProfile,
          bool hasAnyLock,
          bool isAppUnlocked,
          String profileId,
        })>(
      (s) => (
        isInitialized: s.isInitialized,
        isRegistered: s.isRegistered,
        hasAnyProfile: s.allProfiles.any((p) => p.name.trim().isNotEmpty) ||
            s.userProfile.name.trim().isNotEmpty,
        hasAnyLock: s.hasAnyLock,
        isAppUnlocked: s.isAppUnlocked,
        profileId: s.userProfile.id,
      ),
    );
    const primaryBlue = Color(0xFF5B3DF5);

    // 0. Wait for initial settings & profile to load from local storage
    if (!gateState.isInitialized) {
      return const Scaffold(
        backgroundColor: primaryBlue,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppLogo(size: 74),
              SizedBox(height: 16),
              Text(
                'SmartDesk',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.5,
                ),
              ),
              SizedBox(height: 20),
              CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
            ],
          ),
        ),
      );
    }

    // 1. Mandatory First Time Registration / Logout Profile Login
    if (!gateState.isRegistered) {
      if (gateState.hasAnyProfile) {
        return PinLoginScreen(
          onLoggedIn: () => setState(() {}),
        );
      }
      if (!_hasCheckedAutoRestore) {
        _hasCheckedAutoRestore = true;
        WidgetsBinding.instance
            .addPostFrameCallback((_) => _checkForAutoRestoreBackup());
      }
      return RegistrationScreen(
        onRegistered: () => setState(() {}),
      );
    }

    // 2. Per-profile lock screen check (shown ONLY when PIN or Biometric is enabled for active profile)
    if (gateState.hasAnyLock && !gateState.isAppUnlocked) {
      return const LockScreen();
    }

    if (_lastSyncedProfileId != gateState.profileId) {
      final previous = _lastSyncedProfileId;
      _lastSyncedProfileId = gateState.profileId;
      if (previous != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          Provider.of<StudyProvider>(context, listen: false)
              .resetAndReloadForProfile();
        });
      }
    }

    _scheduleStartupFlowsIfReady();

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        if (_showPipOverlay) {
          setState(() => _showPipOverlay = false);
          return;
        }
        if (_currentIndex != 0) {
          _selectTab(0);
          return;
        }
        _showExitConfirmation(context);
      },
      child: Scaffold(
        key: _scaffoldKey,
        drawer: _buildNavigationDrawer(context),
        body: Stack(
          children: [
            Column(
              children: [
                Consumer<PomodoroProvider>(
                  builder: (context, pomodoro, _) {
                    _checkAndShowAlarm(pomodoro);
                    final showTopTimer = pomodoro.isRunning ||
                        pomodoro.remainingSeconds !=
                            (pomodoro.isWorkMode
                                    ? pomodoro.workMinutes
                                    : pomodoro.breakMinutes) *
                                60;
                    if (!showTopTimer) return const SizedBox.shrink();
                    return _buildTopFocusInfoBar(pomodoro, primaryBlue);
                  },
                ),
                Expanded(
                  child: RepaintBoundary(
                    child: IndexedStack(
                      index: _currentIndex,
                      children: [
                        DigiHomeScreen(
                          onNavigateToTab: _selectTab,
                          onTriggerPip: () => setState(
                              () => _showPipOverlay = !_showPipOverlay),
                          onOpenDrawer: _openDrawer,
                        ),
                        _visitedTabs.contains(1)
                            ? StudyHubScreen(onOpenDrawer: _openDrawer)
                            : const SizedBox.shrink(),
                        _visitedTabs.contains(2)
                            ? UtilityHubScreen(
                                onTriggerPip: () => setState(
                                    () => _showPipOverlay = !_showPipOverlay),
                                onOpenDrawer: _openDrawer,
                              )
                            : const SizedBox.shrink(),
                        _visitedTabs.contains(3)
                            ? QuizHubScreen(onOpenDrawer: _openDrawer)
                            : const SizedBox.shrink(),
                        _visitedTabs.contains(4)
                            ? SettingsScreen(onOpenDrawer: _openDrawer)
                            : const SizedBox.shrink(),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            // Floating Study Timer Overlay
            if (_showPipOverlay)
              Consumer<PomodoroProvider>(
                builder: (context, pomodoro, _) {
                  return FloatingPipOverlay(
                    onClose: () => setState(() => _showPipOverlay = false),
                    onReturnFullScreen: () =>
                        setState(() => _showPipOverlay = false),
                    currentSubject:
                        'SmartDesk • ${pomodoro.isWorkMode ? "Focus Mode" : "Break Mode"}',
                  );
                },
              ),
          ],
        ),
        bottomNavigationBar: _buildCustomBottomBar(context, primaryBlue),
      ),
    );
  }

  Widget _buildCustomBottomBar(BuildContext context, Color primaryBlue) {
    final l10n = context.l10n;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const activeColor = AppDesign.primary;
    final inactiveColor =
        isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569);

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: isDark
              ? const [
                  Color(0xFF1E293B),
                  Color(0xFF212842),
                  Color(0xFF1E293B),
                ]
              : const [
                  Color(0xFFF3EEFF),
                  Color(0xFFFCFBFF),
                  Color(0xFFF1EBFF),
                ],
        ),
        border: Border(
          top: BorderSide(
            color: isDark ? Colors.white10 : const Color(0xFFE3DCFF),
            width: 0.9,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? Colors.black.withOpacity(0.28)
                : AppDesign.primary.withOpacity(0.10),
            blurRadius: 14,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: CustomPaint(
        painter: _BottomBarWavesPainter(isDark: isDark),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: SafeArea(
            top: false,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                // 0: Home
                _buildNavItem(
                  index: 0,
                  icon: Icons.home_rounded,
                  label: l10n.navHome,
                  isActive: _currentIndex == 0,
                  activeColor: activeColor,
                  inactiveColor: inactiveColor,
                ),

                // 1: Study
                _buildNavItem(
                  index: 1,
                  icon: Icons.school_rounded,
                  label: l10n.navStudy,
                  isActive: _currentIndex == 1,
                  activeColor: activeColor,
                  inactiveColor: inactiveColor,
                ),

                // 2: AI Tutor (Raised Glowing Circular Purple Orb with Robot Icon matching Screenshot)
                InkWell(
                  onTap: () {
                    showDialog(
                      context: context,
                      builder: (_) => const AiAssistantModal(),
                    );
                  },
                  borderRadius: BorderRadius.circular(28),
                  child: Transform.translate(
                    offset: const Offset(0, -10),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF7C3AED), Color(0xFF5B3DF5)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: isDark
                                  ? AppDesign.cardDark
                                  : const Color(0xFFEDE9FE),
                              width: 3,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: AppDesign.primary.withOpacity(0.42),
                                blurRadius: 14,
                                spreadRadius: 1,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.smart_toy_rounded,
                            color: Colors.white,
                            size: 25,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          l10n.navAiTutor,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: AppDesign.accentFor(isDark),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // 3: Utility Tools
                _buildNavItem(
                  index: 2,
                  icon: Icons.handyman_rounded,
                  label: l10n.navUtility,
                  isActive: _currentIndex == 2,
                  activeColor: activeColor,
                  inactiveColor: inactiveColor,
                ),

                // 4: Settings
                _buildNavItem(
                  index: 4,
                  icon: Icons.settings_rounded,
                  label: l10n.navSettings,
                  isActive: _currentIndex == 4,
                  activeColor: activeColor,
                  inactiveColor: inactiveColor,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required int index,
    required IconData icon,
    required String label,
    required bool isActive,
    required Color activeColor,
    required Color inactiveColor,
  }) {
    return InkWell(
      onTap: () => _selectTab(index),
      borderRadius: BorderRadius.circular(24),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        padding:
            EdgeInsets.symmetric(horizontal: isActive ? 15 : 10, vertical: 6),
        decoration: isActive
            ? BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF5B3DF5), Color(0xFF6D28D9)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: AppDesign.primary.withOpacity(0.28),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              )
            : null,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 22,
              color: isActive ? Colors.white : inactiveColor,
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: isActive ? FontWeight.w700 : FontWeight.w600,
                color: isActive ? Colors.white : inactiveColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNavigationDrawer(BuildContext context) {
    final settings = Provider.of<SettingsProvider>(context);
    final l10n = context.l10n;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const primaryBlue = Color(0xFF5B3DF5);
    const brightBlue = Color(0xFF8B5CF6);
    final profile = settings.userProfile;
    final userName =
        profile.name.trim().isNotEmpty ? profile.name.trim() : 'Scholar';
    final hasPic = profile.profilePicturePath.isNotEmpty &&
        !kIsWeb &&
        File(profile.profilePicturePath).existsSync();
    final targetLabel = profile.targetExams.isNotEmpty
        ? profile.targetExams.join(', ')
        : 'Smart Exam Vault';

    void closeAndRun(String itemKey, VoidCallback action) {
      setState(() => _activeDrawerItemKey = itemKey);
      Navigator.pop(context);
      action();
    }

    final query = _drawerSearchCtrl.text.trim().toLowerCase();

    final groups = <({
      String id,
      String title,
      IconData icon,
      Color color,
      List<
          ({
            String key,
            IconData icon,
            Color color,
            String title,
            VoidCallback onTap
          })> items,
    })>[
      (
        id: 'home',
        title: l10n.sidebarGroupHome,
        icon: Icons.home_rounded,
        color: primaryBlue,
        items: [
          (
            key: 'home_dashboard',
            icon: Icons.dashboard_rounded,
            color: primaryBlue,
            title: l10n.menuHomeDashboard,
            onTap: () => _selectTab(0),
          ),
          (
            key: 'continue_reading',
            icon: Icons.menu_book_rounded,
            color: AppDesign.greenAccent,
            title: l10n.menuContinueReading,
            onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => const ContinueReadingScreen())),
          ),
          (
            key: 'weekly_report',
            icon: Icons.bar_chart_rounded,
            color: AppDesign.blueAccent,
            title: l10n.menuWeeklyReport,
            onTap: () => showDialog(
                  context: context,
                  builder: (_) => const Dialog(
                      child: Padding(
                          padding: EdgeInsets.all(12),
                          child: ReadingTrackerCard())),
                ),
          ),
        ],
      ),
      (
        id: 'study',
        title: l10n.sidebarGroupStudyExams,
        icon: Icons.school_rounded,
        color: AppDesign.blueAccent,
        items: [
          (
            key: 'study_dashboard',
            icon: Icons.school_rounded,
            color: AppDesign.blueAccent,
            title: l10n.menuStudyDashboard,
            onTap: () => _selectTab(1),
          ),
          (
            key: 'target_exam',
            icon: Icons.track_changes_rounded,
            color: primaryBlue,
            title: l10n.menuTargetExam,
            onTap: () => showDialog(
                context: context, builder: (_) => const ExamAnalyticsModal()),
          ),
          (
            key: 'syllabus_tracker',
            icon: Icons.checklist_rtl_rounded,
            color: AppDesign.greenAccent,
            title: l10n.menuSyllabusTracker,
            onTap: () => showDialog(
                context: context, builder: (_) => const SyllabusTrackerModal()),
          ),
          (
            key: 'practice_quiz',
            icon: Icons.quiz_rounded,
            color: AppDesign.primary,
            title: l10n.menuPracticeQuiz,
            onTap: () => _selectTab(3),
          ),
          (
            key: 'ai_create_quiz',
            icon: Icons.auto_awesome_rounded,
            color: brightBlue,
            title: l10n.menuAiCreateQuiz,
            onTap: () {
              final study = Provider.of<StudyProvider>(context, listen: false);
              showDialog(
                context: context,
                builder: (_) => AiQuizModal(
                  examId: study.selectedExam?.id,
                  onGenerated: () => study.loadCategoriesForSelectedExam(),
                ),
              );
            },
          ),
          (
            key: 'question_bank',
            icon: Icons.account_balance_rounded,
            color: AppDesign.blueAccent,
            title: l10n.menuQuestionBank,
            onTap: () {
              _selectTab(1);
            },
          ),
          (
            key: 'flashcards',
            icon: Icons.style_rounded,
            color: AppDesign.blueAccent,
            title: l10n.menuFlashcards,
            onTap: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const FlashcardsScreen())),
          ),
          (
            key: 'ebook_library',
            icon: Icons.local_library_rounded,
            color: AppDesign.greenAccent,
            title: l10n.menuEbookLibrary,
            onTap: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const EbookLibraryScreen())),
          ),
          (
            key: 'gk_games',
            icon: Icons.public_rounded,
            color: const Color(0xFF059669),
            title: l10n.menuGkGames,
            onTap: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const GkZoneScreen())),
          ),
          (
            key: 'reasoning_games',
            icon: Icons.psychology_rounded,
            color: AppDesign.orangeAccent,
            title: l10n.menuReasoningGames,
            onTap: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const ReasoningZoneScreen())),
          ),
        ],
      ),
      (
        id: 'study_tools',
        title: l10n.sidebarGroupStudyTools,
        icon: Icons.auto_stories_rounded,
        color: AppDesign.primary,
        items: [
          (
            key: 'audio_recorder',
            icon: Icons.mic_rounded,
            color: primaryBlue,
            title: l10n.menuAudioRecorder,
            onTap: () => showAudioRecorderSheet(context),
          ),
          (
            key: 'reading_history',
            icon: Icons.history_rounded,
            color: AppDesign.blueAccent,
            title: l10n.menuReadingHistory,
            onTap: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const RecentScreen())),
          ),
          (
            key: 'stopwatch',
            icon: Icons.timer_rounded,
            color: AppDesign.orangeAccent,
            title: l10n.menuStopwatch,
            onTap: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const StopwatchScreen())),
          ),
          (
            key: 'study_timer',
            icon: Icons.hourglass_bottom_rounded,
            color: primaryBlue,
            title: l10n.menuStudyTimer,
            onTap: () => showPomodoroSettingsModal(context),
          ),
          (
            key: 'study_notes',
            icon: Icons.edit_note_rounded,
            color: Colors.amber.shade800,
            title: 'Study Notes & Handbook',
            onTap: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const NotesScreen())),
          ),
        ],
      ),
      (
        id: 'utilities',
        title: l10n.sidebarGroupUtilities,
        icon: Icons.handyman_rounded,
        color: AppDesign.greenAccent,
        items: [
          (
            key: 'currency_converter',
            icon: Icons.currency_exchange_rounded,
            color: AppDesign.greenAccent,
            title: l10n.menuCurrencyConverter,
            onTap: () => showUnitConverterDialog(context, initialTab: 3),
          ),
          (
            key: 'qr_generator',
            icon: Icons.qr_code_2_rounded,
            color: primaryBlue,
            title: l10n.menuQrGenerator,
            onTap: () => showQrCodeToolDialog(context),
          ),
          (
            key: 'age_calculator',
            icon: Icons.cake_rounded,
            color: AppDesign.orangeAccent,
            title: l10n.menuAgeCalculator,
            onTap: () => showScientificCalculatorDialog(context, initialTab: 1),
          ),
          (
            key: 'bmi_calculator',
            icon: Icons.monitor_weight_rounded,
            color: AppDesign.blueAccent,
            title: l10n.menuBmiCalculator,
            onTap: () => showScientificCalculatorDialog(context, initialTab: 2),
          ),
          (
            key: 'calculator',
            icon: Icons.calculate_rounded,
            color: AppDesign.primary,
            title: l10n.menuCalculator,
            onTap: () => showScientificCalculatorDialog(context, initialTab: 0),
          ),
          (
            key: 'all_utilities',
            icon: Icons.grid_view_rounded,
            color: AppDesign.greenAccent,
            title: l10n.navUtility,
            onTap: () => _selectTab(2),
          ),
        ],
      ),
      (
        id: 'documents',
        title: l10n.sidebarGroupDocuments,
        icon: Icons.folder_copy_rounded,
        color: AppDesign.orangeAccent,
        items: [
          (
            key: 'file_viewer',
            icon: Icons.file_present_rounded,
            color: AppDesign.orangeAccent,
            title: l10n.menuFileViewer,
            onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => const AllInOneFileViewerScreen())),
          ),
          (
            key: 'pdf_viewer',
            icon: Icons.picture_as_pdf_rounded,
            color: AppDesign.roseAccent,
            title: l10n.menuPdfViewer,
            onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => const AllInOneFileViewerScreen())),
          ),
          (
            key: 'pdf_edit_library',
            icon: Icons.edit_document,
            color: primaryBlue,
            title: l10n.menuPdfEditLibrary,
            onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => const PdfEditLibraryScreen())),
          ),
          (
            key: 'word_viewer',
            icon: Icons.description_rounded,
            color: AppDesign.blueAccent,
            title: l10n.menuWordViewer,
            onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => const AllInOneFileViewerScreen())),
          ),
          (
            key: 'excel_viewer',
            icon: Icons.table_chart_rounded,
            color: AppDesign.greenAccent,
            title: l10n.menuExcelViewer,
            onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => const AllInOneFileViewerScreen())),
          ),
          (
            key: 'ppt_viewer',
            icon: Icons.slideshow_rounded,
            color: AppDesign.orangeAccent,
            title: l10n.menuPptViewer,
            onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => const AllInOneFileViewerScreen())),
          ),
          (
            key: 'markdown_viewer',
            icon: Icons.article_rounded,
            color: primaryBlue,
            title: l10n.menuMarkdownViewer,
            onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => const MarkdownViewerScreen())),
          ),
          (
            key: 'word_to_pdf',
            icon: Icons.transform_rounded,
            color: AppDesign.primary,
            title: l10n.menuWordToPdf,
            onTap: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const WordToPdfScreen())),
          ),
          (
            key: 'import_csv',
            icon: Icons.upload_file_rounded,
            color: AppDesign.blueAccent,
            title: l10n.menuImportCsv,
            onTap: () => _selectTab(3),
          ),
          (
            key: 'tools_hub',
            icon: Icons.build_rounded,
            color: AppDesign.textSecondary,
            title: 'PDF & Image Tools',
            onTap: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const ToolsHubScreen())),
          ),
        ],
      ),
      (
        id: 'reminders',
        title: l10n.sidebarGroupReminders,
        icon: Icons.alarm_rounded,
        color: AppDesign.greenAccent,
        items: [
          (
            key: 'reminders',
            icon: Icons.notifications_active_rounded,
            color: primaryBlue,
            title: l10n.menuReminders,
            onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) =>
                        const AlarmReminderHubScreen(initialTab: 0))),
          ),
          (
            key: 'alarms',
            icon: Icons.alarm_rounded,
            color: AppDesign.greenAccent,
            title: l10n.menuAlarms,
            onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) =>
                        const AlarmReminderHubScreen(initialTab: 1))),
          ),
          (
            key: 'notifications',
            icon: Icons.notifications_rounded,
            color: AppDesign.orangeAccent,
            title: l10n.menuNotifications,
            onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) =>
                        const AlarmReminderHubScreen(initialTab: 3))),
          ),
          (
            key: 'study_planner',
            icon: Icons.auto_stories_outlined,
            color: AppDesign.primary,
            title: l10n.menuStudyPlanner,
            onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => const QuickRevisionHandbookModal())),
          ),
        ],
      ),
      (
        id: 'security',
        title: l10n.sidebarGroupSecurity,
        icon: Icons.shield_rounded,
        color: AppDesign.primary,
        items: [
          (
            key: 'vault',
            icon: Icons.lock_rounded,
            color: primaryBlue,
            title: l10n.menuVault,
            onTap: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const DocumentVaultScreen())),
          ),
          (
            key: 'biometric_auth',
            icon: Icons.fingerprint_rounded,
            color: AppDesign.blueAccent,
            title: l10n.menuBiometricAuth,
            onTap: () => _selectTab(4),
          ),
          (
            key: 'backup_restore',
            icon: Icons.cloud_sync_rounded,
            color: AppDesign.greenAccent,
            title: l10n.menuBackupRestore,
            onTap: () => showDialog(
                context: context, builder: (_) => const BackupRestoreModal()),
          ),
          (
            key: 'favorites',
            icon: Icons.star_rounded,
            color: AppDesign.amberAccent,
            title: 'Favorites & Storage',
            onTap: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const FavoritesScreen())),
          ),
          (
            key: 'storage_bin',
            icon: Icons.pie_chart_outline_rounded,
            color: AppDesign.roseAccent,
            title: 'Storage & Recycle Bin',
            onTap: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const StorageScreen())),
          ),
        ],
      ),
      (
        id: 'help',
        title: l10n.sidebarGroupHelp,
        icon: Icons.help_outline_rounded,
        color: AppDesign.blueAccent,
        items: [
          (
            key: 'user_manual',
            icon: Icons.menu_book_rounded,
            color: primaryBlue,
            title: l10n.menuUserManual,
            onTap: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const UserManualScreen())),
          ),
          (
            key: 'hindi_manual',
            icon: Icons.translate_rounded,
            color: AppDesign.orangeAccent,
            title: l10n.menuHindiManual,
            onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) =>
                          const UserManualScreen(initialLanguageCode: 'hi')),
                ),
          ),
          (
            key: 'english_manual',
            icon: Icons.language_rounded,
            color: AppDesign.blueAccent,
            title: l10n.menuEnglishManual,
            onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) =>
                          const UserManualScreen(initialLanguageCode: 'en')),
                ),
          ),
          (
            key: 'about_app',
            icon: Icons.info_outline_rounded,
            color: AppDesign.textSecondary,
            title: l10n.menuAboutApp,
            onTap: () => _selectTab(4),
          ),
          (
            key: 'help_support',
            icon: Icons.wb_sunny_rounded,
            color: Colors.amber,
            title: l10n.menuHelpSupport,
            onTap: () => showDailyBriefingDialog(context),
          ),
        ],
      ),
      (
        id: 'settings',
        title: l10n.sidebarGroupSettings,
        icon: Icons.settings_rounded,
        color: AppDesign.textSecondary,
        items: [
          (
            key: 'language',
            icon: Icons.translate_rounded,
            color: primaryBlue,
            title:
                '${l10n.menuLanguage} (${settings.appLocaleCode == "hi" ? "हिन्दी" : "EN"})',
            onTap: () {
              settings
                  .setAppLocale(settings.appLocaleCode == 'hi' ? 'en' : 'hi');
            },
          ),
          (
            key: 'theme_mode',
            icon: settings.isDarkMode
                ? Icons.dark_mode_rounded
                : Icons.light_mode_rounded,
            color: AppDesign.orangeAccent,
            title: l10n.menuDarkLightMode,
            onTap: () => settings.toggleDarkMode(),
          ),
          (
            key: 'notif_settings',
            icon: Icons.notifications_paused_rounded,
            color: AppDesign.blueAccent,
            title: l10n.menuNotificationSettings,
            onTap: () => _selectTab(4),
          ),
          (
            key: 'privacy_settings',
            icon: Icons.admin_panel_settings_rounded,
            color: AppDesign.greenAccent,
            title: l10n.menuPrivacySettings,
            onTap: () => showMasterControlModal(context),
          ),
          (
            key: 'app_lock',
            icon: Icons.phonelink_lock_rounded,
            color: AppDesign.roseAccent,
            title: l10n.menuAppLock,
            onTap: () => _selectTab(4),
          ),
          (
            key: 'data_management',
            icon: Icons.delete_sweep_rounded,
            color: AppDesign.textSecondary,
            title: l10n.menuDataManagement,
            onTap: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const RecycleBinScreen())),
          ),
        ],
      ),
    ];

    return Drawer(
      child: Column(
        children: [
          // Drawer Header
          InkWell(
            onTap: () => closeAndRun('profile', () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const DigiProfileScreen()),
              );
            }),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 44, 16, 16),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [primaryBlue, brightBlue],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: Colors.white,
                    backgroundImage: hasPic
                        ? FileImage(File(profile.profilePicturePath))
                        : null,
                    child: !hasPic
                        ? Text(
                            userName[0].toUpperCase(),
                            style: const TextStyle(
                              color: primaryBlue,
                              fontWeight: FontWeight.bold,
                              fontSize: 21,
                            ),
                          )
                        : null,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          userName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 16.5,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          targetLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: Colors.white70, fontSize: 11.5),
                        ),
                        const SizedBox(height: 5),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.18),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${l10n.appTitle} • ${settings.appLocaleCode == "hi" ? "हिन्दी" : "EN"}',
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right, color: Colors.white70),
                ],
              ),
            ),
          ),

          // Search Box
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
            child: StatefulBuilder(
              builder: (ctx, _) => TextField(
                controller: _drawerSearchCtrl,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: l10n.sidebarSearchHint,
                  hintStyle: const TextStyle(fontSize: 12),
                  prefixIcon: const Icon(Icons.search_rounded, size: 18),
                  suffixIcon: query.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.clear_rounded, size: 16),
                          onPressed: () {
                            _drawerSearchCtrl.clear();
                            setState(() {});
                          },
                        ),
                  isDense: true,
                  contentPadding:
                      const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          ),

          // 9 Expandable & Collapsible Navigation Groups
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 4),
              children: groups.map((g) {
                final visibleItems = query.isEmpty
                    ? g.items
                    : g.items
                        .where((it) =>
                            it.title.toLowerCase().contains(query) ||
                            g.title.toLowerCase().contains(query))
                        .toList();
                if (visibleItems.isEmpty) return const SizedBox.shrink();
                final isExpanded =
                    query.isNotEmpty || _expandedDrawerGroups.contains(g.id);

                return ExpansionTile(
                  key: PageStorageKey('drawer_grp_${g.id}_${query.isNotEmpty}'),
                  initiallyExpanded: isExpanded,
                  onExpansionChanged: (exp) {
                    if (query.isNotEmpty) return;
                    setState(() {
                      if (exp) {
                        _expandedDrawerGroups.add(g.id);
                      } else {
                        _expandedDrawerGroups.remove(g.id);
                      }
                    });
                  },
                  tilePadding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 0),
                  childrenPadding: const EdgeInsets.only(bottom: 4),
                  leading: Icon(g.icon, color: g.color, size: 19),
                  title: Text(
                    g.title,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                      color: isDark ? Colors.white70 : const Color(0xFF334155),
                    ),
                  ),
                  children: visibleItems.map((it) {
                    final selected = _activeDrawerItemKey == it.key ||
                        (it.key == 'home_dashboard' &&
                            _currentIndex == 0 &&
                            _activeDrawerItemKey == 'home_dashboard');
                    return Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 1),
                      child: ListTile(
                        dense: true,
                        visualDensity: VisualDensity.compact,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(11)),
                        selected: selected,
                        selectedTileColor:
                            primaryBlue.withOpacity(isDark ? 0.25 : 0.10),
                        leading: Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: it.color.withOpacity(0.13),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(it.icon, color: it.color, size: 17),
                        ),
                        title: Text(
                          it.title,
                          style: TextStyle(
                            fontWeight:
                                selected ? FontWeight.w800 : FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                        trailing: selected
                            ? const Icon(Icons.check_circle,
                                size: 15, color: primaryBlue)
                            : null,
                        onTap: () => closeAndRun(it.key, it.onTap),
                      ),
                    );
                  }).toList(),
                );
              }).toList(),
            ),
          ),

          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              children: [
                Icon(
                  settings.isDarkMode ? Icons.dark_mode : Icons.light_mode,
                  size: 18,
                  color: primaryBlue,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    settings.isDarkMode ? l10n.darkMode : l10n.lightMode,
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ),
                Switch(
                  value: settings.isDarkMode,
                  activeColor: Colors.white,
                  activeTrackColor: primaryBlue,
                  onChanged: (_) => settings.toggleDarkMode(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BottomBarWavesPainter extends CustomPainter {
  final bool isDark;
  const _BottomBarWavesPainter({required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final leftWave = Path()
      ..moveTo(0, h * 0.16)
      ..cubicTo(w * 0.16, h * 0.04, w * 0.28, h * 0.62, w * 0.44, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      leftWave,
      Paint()
        ..color = (isDark ? AppDesign.primary : const Color(0xFFBFA9FE))
            .withOpacity(isDark ? 0.18 : 0.34),
    );

    final rightWave = Path()
      ..moveTo(w, h * 0.12)
      ..cubicTo(w * 0.84, h * 0.02, w * 0.72, h * 0.58, w * 0.58, h)
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(
      rightWave,
      Paint()
        ..color = (isDark ? AppDesign.primaryLight : const Color(0xFFCBB9FE))
            .withOpacity(isDark ? 0.16 : 0.34),
    );

    final softRibbon = Path()
      ..moveTo(0, h * 0.66)
      ..cubicTo(w * 0.30, h * 0.32, w * 0.68, h * 0.92, w, h * 0.48)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      softRibbon,
      Paint()
        ..color = (isDark ? const Color(0xFF4F46E5) : const Color(0xFFA78BFA))
            .withOpacity(isDark ? 0.12 : 0.18),
    );
  }

  @override
  bool shouldRepaint(covariant _BottomBarWavesPainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}
