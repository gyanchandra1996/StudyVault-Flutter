import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/pomodoro_provider.dart';
import '../providers/settings_provider.dart';
import '../services/pip_service.dart';
import '../services/task_reminder_service.dart';
import '../widgets/pomodoro_settings_sheet.dart';
import '../widgets/task_reminder_sheet.dart';
import '../widgets/study_utility_tools_dialogs.dart';
import '../widgets/quick_revision_handbook_modal.dart';
import '../widgets/syllabus_tracker_modal.dart';
import '../widgets/exam_analytics_modal.dart';
import '../widgets/backup_restore_modal.dart';
import '../widgets/pdf_tools_modal.dart';
import '../widgets/ai_notes_generator_modal.dart';
import '../database/ebook_repo.dart';
import 'all_in_one_file_viewer_screen.dart';
import 'document_vault_screen.dart';
import 'ebook_library_screen.dart';
import 'brain_games/brain_games_hub_screen.dart';
import 'flashcards_screen.dart';
import 'tools_hub_screen.dart';
import 'camera_to_pdf_screen.dart';
import 'notes_screen.dart';
import 'digi_profile_screen.dart';

class UtilityHubScreen extends StatefulWidget {
  final VoidCallback? onTriggerPip;
  final VoidCallback? onOpenDrawer;

  const UtilityHubScreen({Key? key, this.onTriggerPip, this.onOpenDrawer}) : super(key: key);

  @override
  State<UtilityHubScreen> createState() => _UtilityHubScreenState();
}

class _UtilityHubScreenState extends State<UtilityHubScreen>
    with AutomaticKeepAliveClientMixin {
  static const Color _purple = Color(0xFF5B3DF5);
  final EbookRepo _ebookRepo = EbookRepo();
  Map<String, int> _ebookStats = const {'total': 0, 'pdf': 0, 'image': 0};

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _loadEbookStats();
  }

  Future<void> _loadEbookStats() async {
    final stats = await _ebookRepo.getStats();
    if (mounted) {
      setState(() => _ebookStats = stats);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final settingsState = context.select<SettingsProvider, ({String name, String pic})>(
      (s) => (name: s.userProfile.name, pic: s.userProfile.profilePicturePath),
    );
    final userName = settingsState.name.isNotEmpty ? settingsState.name : 'S';

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF6F5FF),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _loadEbookStats,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ==================== 1. HEADER BAR ====================
                Row(
                  children: [
                    if (widget.onOpenDrawer != null) ...[
                      InkWell(
                        onTap: widget.onOpenDrawer,
                        borderRadius: BorderRadius.circular(10),
                        child: Padding(
                          padding: const EdgeInsets.all(6),
                          child: Icon(
                            Icons.menu_rounded,
                            color: isDark ? Colors.white : const Color(0xFF1E293B),
                            size: 24,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                    ],
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF312E81) : const Color(0xFFEDE9FE),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.school_rounded, color: _purple, size: 22),
                    ),
                    const SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'EduSpace',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.bold,
                            color: isDark ? Colors.white : const Color(0xFF1E293B),
                          ),
                        ),
                        const Text(
                          'Study • Learn • Grow',
                          style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                        ),
                      ],
                    ),
                    const Spacer(),
                    AnimatedBuilder(
                      animation: TaskReminderService.instance,
                      builder: (context, _) {
                        final count = TaskReminderService.instance.activeCount;
                        return InkWell(
                          onTap: () => showTaskReminderSheet(context),
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF1E293B) : Colors.white,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Icon(
                                  Icons.notifications_none_rounded,
                                  color: isDark ? Colors.white : const Color(0xFF1E293B),
                                  size: 22,
                                ),
                                Positioned(
                                  top: -4,
                                  right: -4,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 4.5, vertical: 1),
                                    decoration: const BoxDecoration(
                                      color: Color(0xFFEF4444),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Text(
                                      '${count > 0 ? count : 1}',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(width: 10),
                    InkWell(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const DigiProfileScreen()),
                        );
                      },
                      child: CircleAvatar(
                        radius: 19,
                        backgroundColor: const Color(0xFFEDE9FE),
                        child: (settingsState.pic.isNotEmpty && !kIsWeb)
                            ? ClipOval(
                                child: Image.file(
                                  File(settingsState.pic),
                                  width: 38,
                                  height: 38,
                                  fit: BoxFit.cover,
                                  cacheWidth: 96,
                                  errorBuilder: (_, __, ___) => Text(
                                    userName[0].toUpperCase(),
                                    style: const TextStyle(color: _purple, fontWeight: FontWeight.bold),
                                  ),
                                ),
                              )
                            : Text(
                                userName[0].toUpperCase(),
                                style: const TextStyle(color: _purple, fontWeight: FontWeight.bold),
                              ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // ==================== 2. PURPLE HERO BANNER ====================
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF4F3DF5), Color(0xFF8B5CF6)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(22),
                    boxShadow: [
                      BoxShadow(
                        color: _purple.withOpacity(0.26),
                        blurRadius: 14,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.18),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(Icons.handyman_rounded, color: Colors.white, size: 26),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Useful Tools at One Place',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 16.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'Enhance your study experience',
                              style: TextStyle(color: Colors.white.withOpacity(0.88), fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        width: 58,
                        height: 58,
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.16),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Stack(
                          alignment: Alignment.center,
                          children: [
                            Positioned(
                              bottom: 8,
                              child: Icon(Icons.laptop_mac_rounded, color: Colors.white, size: 28),
                            ),
                            Positioned(
                              top: 6,
                              right: 8,
                              child: Icon(Icons.school_rounded, color: Colors.amberAccent, size: 18),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // ==================== 3. STUDY TOOLS (Screenshot Row 1) ====================
                _buildSectionHeader(
                  icon: Icons.apps_rounded,
                  title: 'Study Tools',
                  isDark: isDark,
                  onSeeAll: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const ToolsHubScreen()),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _buildToolSquareTile(
                        title: 'Calculator',
                        subtitle: 'Sci, Age & BMI',
                        icon: Icons.calculate_rounded,
                        bgColor: const Color(0xFFFFE4EC),
                        iconColor: const Color(0xFFE11D48),
                        isDark: isDark,
                        onTap: () => showScientificCalculatorDialog(context),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildToolSquareTile(
                        title: 'Notes Maker',
                        subtitle: 'Create Notes',
                        icon: Icons.edit_note_rounded,
                        bgColor: const Color(0xFFE0ECFF),
                        iconColor: const Color(0xFF2563EB),
                        isDark: isDark,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const NotesScreen()),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildToolSquareTile(
                        title: 'Time Converter',
                        subtitle: 'Date & Time',
                        icon: Icons.schedule_rounded,
                        bgColor: const Color(0xFFDCFCE7),
                        iconColor: const Color(0xFF059669),
                        isDark: isDark,
                        onTap: () => showTimeConverterDialog(context),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildToolSquareTile(
                        title: 'QR Code',
                        subtitle: 'Scan & Generate',
                        icon: Icons.qr_code_2_rounded,
                        bgColor: const Color(0xFFFFEDD5),
                        iconColor: const Color(0xFFEA580C),
                        isDark: isDark,
                        onTap: () => showQrCodeToolDialog(context),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // ==================== 4. CONVERTERS (Screenshot Row 2) ====================
                _buildSectionHeader(
                  icon: Icons.swap_horiz_rounded,
                  title: 'Converters',
                  isDark: isDark,
                  onSeeAll: () => showUnitConverterDialog(context, initialTab: 0),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _buildToolSquareTile(
                        title: 'Length',
                        subtitle: 'Converter',
                        icon: Icons.straighten_rounded,
                        bgColor: const Color(0xFFEDE9FE),
                        iconColor: _purple,
                        isDark: isDark,
                        onTap: () => showUnitConverterDialog(context, initialTab: 0),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildToolSquareTile(
                        title: 'Weight',
                        subtitle: 'Converter',
                        icon: Icons.monitor_weight_rounded,
                        bgColor: const Color(0xFFDCFCE7),
                        iconColor: const Color(0xFF059669),
                        isDark: isDark,
                        onTap: () => showUnitConverterDialog(context, initialTab: 1),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildToolSquareTile(
                        title: 'Temperature',
                        subtitle: 'Converter',
                        icon: Icons.thermostat_rounded,
                        bgColor: const Color(0xFFE0ECFF),
                        iconColor: const Color(0xFF2563EB),
                        isDark: isDark,
                        onTap: () => showUnitConverterDialog(context, initialTab: 2),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildToolSquareTile(
                        title: 'Currency',
                        subtitle: 'Converter',
                        icon: Icons.currency_exchange_rounded,
                        bgColor: const Color(0xFFF3E8FF),
                        iconColor: const Color(0xFF9333EA),
                        isDark: isDark,
                        onTap: () => showUnitConverterDialog(context, initialTab: 3),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // ==================== 5. MORE UTILITIES (Screenshot Row 3) ====================
                _buildSectionHeader(
                  icon: Icons.star_rounded,
                  title: 'More Utilities',
                  isDark: isDark,
                  onSeeAll: () => _showMoreUtilitiesSheet(),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _buildToolSquareTile(
                        title: 'PDF Tools',
                        subtitle: 'Compress, Merge',
                        icon: Icons.picture_as_pdf_rounded,
                        bgColor: const Color(0xFFDCFCE7),
                        iconColor: const Color(0xFFE11D48),
                        isDark: isDark,
                        onTap: () => showDialog(
                          context: context,
                          builder: (_) => PdfToolsModal(onUpdated: _loadEbookStats),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildToolSquareTile(
                        title: 'File Viewer',
                        subtitle: 'PDF, PPT, XLS',
                        icon: Icons.file_present_rounded,
                        bgColor: const Color(0xFFFFEDD5),
                        iconColor: const Color(0xFFEA580C),
                        isDark: isDark,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const AllInOneFileViewerScreen()),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildToolSquareTile(
                        title: 'Text Tools',
                        subtitle: 'Case, Count',
                        icon: Icons.text_fields_rounded,
                        bgColor: const Color(0xFFEDE9FE),
                        iconColor: _purple,
                        isDark: isDark,
                        onTap: () => showTextToolsDialog(context),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildToolSquareTile(
                        title: 'Other Tools',
                        subtitle: 'More Tools',
                        icon: Icons.grid_view_rounded,
                        bgColor: const Color(0xFFE0ECFF),
                        iconColor: const Color(0xFF2563EB),
                        isDark: isDark,
                        onTap: () => _showMoreUtilitiesSheet(),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // ==================== 6. LIVE POMODORO FOCUS & TASK ALARM STRIP ====================
                Consumer<PomodoroProvider>(
                  builder: (context, pomodoro, _) => Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF1E293B) : Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: _purple.withOpacity(0.18)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.04),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: _purple.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            pomodoro.alarmEnabled ? Icons.alarm_on_rounded : Icons.timer_outlined,
                            color: _purple,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Focus Timer • ${pomodoro.formattedTime}',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                              ),
                              Text(
                                '${pomodoro.isWorkMode ? "Focus" : "Break"} • Alarm ${pomodoro.alarmEnabled ? "ON" : "OFF"}',
                                style: const TextStyle(fontSize: 11, color: Colors.grey),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Task Alarms',
                          icon: const Icon(Icons.notifications_active_outlined, color: Color(0xFFEA580C), size: 21),
                          onPressed: () => showTaskReminderSheet(context),
                        ),
                        IconButton(
                          tooltip: 'Start / Pause',
                          icon: Icon(
                            pomodoro.isRunning ? Icons.pause_circle_filled : Icons.play_circle_filled,
                            color: _purple,
                            size: 30,
                          ),
                          onPressed: () {
                            if (pomodoro.isRunning) {
                              pomodoro.pause();
                            } else {
                              pomodoro.start();
                            }
                          },
                        ),
                        IconButton(
                          tooltip: 'Pomodoro Alarm Settings',
                          icon: const Icon(Icons.tune_rounded, color: Color(0xFF64748B), size: 20),
                          onPressed: () => showPomodoroSettingsModal(context),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // ==================== 7. BOTTOM PROMO CARD ====================
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E293B) : Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.04),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF3C7),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(Icons.lightbulb_rounded, color: Color(0xFFF59E0B), size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Study Smarter with EduSpace',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13.5,
                                color: isDark ? Colors.white : const Color(0xFF1E293B),
                              ),
                            ),
                            const Text(
                              'Explore more tools to boost your productivity.',
                              style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _purple,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const ToolsHubScreen()),
                        ),
                        child: const Text('Explore Now →', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showMoreUtilitiesSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('More Study & File Utilities', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              ListTile(
                leading: const Icon(Icons.cake_rounded, color: Color(0xFFE11D48)),
                title: const Text('Age Calculator'),
                subtitle: const Text('Exact years, months, days & next birthday'),
                onTap: () {
                  Navigator.pop(ctx);
                  showScientificCalculatorDialog(context, initialTab: 1);
                },
              ),
              ListTile(
                leading: const Icon(Icons.monitor_weight_rounded, color: Color(0xFF059669)),
                title: const Text('BMI Calculator'),
                subtitle: const Text('Body Mass Index & healthy weight range'),
                onTap: () {
                  Navigator.pop(ctx);
                  showScientificCalculatorDialog(context, initialTab: 2);
                },
              ),
              ListTile(
                leading: const Icon(Icons.alarm_add_rounded, color: Color(0xFFEA580C)),
                title: const Text('Task Reminders & Alarms'),
                subtitle: const Text('Schedule tasks with alarm notification'),
                onTap: () {
                  Navigator.pop(ctx);
                  showTaskReminderSheet(context);
                },
              ),
              ListTile(
                leading: const Icon(Icons.timer_rounded, color: _purple),
                title: const Text('Pomodoro Focus Timer & Alarm'),
                subtitle: const Text('Floating timer & session alarm settings'),
                onTap: () {
                  Navigator.pop(ctx);
                  if (widget.onTriggerPip != null) {
                    widget.onTriggerPip!();
                  } else {
                    PipService.enterPip();
                  }
                },
              ),
              ListTile(
                leading: const Icon(Icons.menu_book_rounded, color: Color(0xFF059669)),
                title: Text('E-Book Library (${_ebookStats['total'] ?? 0} Books)'),
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const EbookLibraryScreen()))
                      .then((_) => _loadEbookStats());
                },
              ),
              ListTile(
                leading: const Icon(Icons.camera_alt_rounded, color: Colors.deepOrange),
                title: const Text('Camera to PDF Scanner'),
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const CameraToPdfScreen()));
                },
              ),
              ListTile(
                leading: const Icon(Icons.auto_awesome_rounded, color: _purple),
                title: const Text('AI Notes to PDF Generator'),
                onTap: () {
                  Navigator.pop(ctx);
                  showDialog(context: context, builder: (_) => AiNotesGeneratorModal(onGenerated: _loadEbookStats));
                },
              ),
              ListTile(
                leading: const Icon(Icons.style_rounded, color: Colors.blue),
                title: const Text('Flashcards'),
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const FlashcardsScreen()));
                },
              ),
              ListTile(
                leading: const Icon(Icons.psychology_rounded, color: Colors.purple),
                title: const Text('Brain Games & Focus'),
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const BrainGamesHubScreen()));
                },
              ),
              ListTile(
                leading: const Icon(Icons.shield_rounded, color: Colors.deepOrange),
                title: const Text('ID & Document Vault'),
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const DocumentVaultScreen()));
                },
              ),
              ListTile(
                leading: const Icon(Icons.checklist_rtl_rounded, color: Colors.indigo),
                title: const Text('Syllabus Tracker'),
                onTap: () {
                  Navigator.pop(ctx);
                  showDialog(context: context, builder: (_) => const SyllabusTrackerModal());
                },
              ),
              ListTile(
                leading: const Icon(Icons.insights_rounded, color: Colors.teal),
                title: const Text('Mock Test Analytics & Heatmap'),
                onTap: () {
                  Navigator.pop(ctx);
                  showDialog(context: context, builder: (_) => const ExamAnalyticsModal());
                },
              ),
              ListTile(
                leading: const Icon(Icons.auto_stories_rounded, color: Colors.amber),
                title: const Text('Quick Revision Handbook'),
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const QuickRevisionHandbookModal()));
                },
              ),
              ListTile(
                leading: const Icon(Icons.backup_rounded, color: _purple),
                title: const Text('Backup & Restore Vault'),
                onTap: () {
                  Navigator.pop(ctx);
                  showDialog(context: context, builder: (_) => const BackupRestoreModal());
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader({
    required IconData icon,
    required String title,
    required bool isDark,
    required VoidCallback onSeeAll,
  }) {
    return Row(
      children: [
        Icon(icon, color: _purple, size: 19),
        const SizedBox(width: 8),
        Text(
          title,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: isDark ? Colors.white : const Color(0xFF1E293B),
          ),
        ),
        const Spacer(),
        InkWell(
          onTap: onSeeAll,
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('See All', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: _purple)),
              SizedBox(width: 3),
              Icon(Icons.arrow_forward_rounded, size: 14, color: _purple),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildToolSquareTile({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color bgColor,
    required Color iconColor,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E293B) : bgColor,
          borderRadius: BorderRadius.circular(18),
          border: isDark ? Border.all(color: iconColor.withOpacity(0.25)) : null,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: isDark ? iconColor.withOpacity(0.15) : Colors.white.withOpacity(0.75),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: iconColor, size: 22),
            ),
            const SizedBox(height: 8),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11.2,
                fontWeight: FontWeight.bold,
                color: isDark ? Colors.white : const Color(0xFF1E293B),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 9.5, color: Color(0xFF64748B)),
            ),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: isDark ? Colors.white10 : Colors.white.withOpacity(0.85),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.arrow_forward_rounded, size: 12, color: iconColor),
            ),
          ],
        ),
      ),
    );
  }
}
