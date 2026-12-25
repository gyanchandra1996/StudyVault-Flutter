import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../l10n/l10n_ext.dart';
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
import '../widgets/audio_recorder_sheet.dart';
import '../database/ebook_repo.dart';
import '../theme/app_design.dart';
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

  const UtilityHubScreen({super.key, this.onTriggerPip, this.onOpenDrawer});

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
    try {
      final stats = await _ebookRepo.getStats();
      if (mounted) {
        setState(() => _ebookStats = stats);
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final settingsState =
        context.select<SettingsProvider, ({String name, String pic})>(
      (s) => (name: s.userProfile.name, pic: s.userProfile.profilePicturePath),
    );
    final userName = settingsState.name.isNotEmpty ? settingsState.name : 'S';

    return Scaffold(
      backgroundColor:
          isDark ? AppDesign.scaffoldDark : AppDesign.scaffoldLight,
      body: SmartDeskBackdrop(
        forceDark: isDark,
        child: SafeArea(
          bottom: false,
          child: RefreshIndicator(
            onRefresh: _loadEbookStats,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 16),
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
                            padding: const EdgeInsets.all(4),
                            child: Icon(
                              Icons.menu_rounded,
                              color: isDark
                                  ? Colors.white
                                  : AppDesign.textPrimaryLight,
                              size: 21,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                      Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF312E81)
                              : AppDesign.primarySoft,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(Icons.handyman_rounded,
                            color: AppDesign.accentFor(isDark), size: 18),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              context.l10n.navUtility,
                              style: AppDesign.appTitle(isDark)
                                  .copyWith(fontSize: 16.5, height: 1.1),
                              overflow: TextOverflow.ellipsis,
                            ),
                            const Text(
                              'SMARTDESK WORKSPACE',
                              style: TextStyle(
                                fontSize: 8.2,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.85,
                                color: AppDesign.textSecondary,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      AnimatedBuilder(
                        animation: TaskReminderService.instance,
                        builder: (context, _) {
                          final count =
                              TaskReminderService.instance.activeCount;
                          return InkWell(
                            onTap: () => showTaskReminderSheet(context),
                            borderRadius: BorderRadius.circular(16),
                            child: Container(
                              padding: const EdgeInsets.all(6.5),
                              decoration: BoxDecoration(
                                color:
                                    isDark ? AppDesign.cardDark : Colors.white,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: isDark
                                      ? Colors.white10
                                      : AppDesign.borderLight,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.04),
                                    blurRadius: 6,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  Icon(
                                    Icons.notifications_none_rounded,
                                    color: isDark
                                        ? Colors.white
                                        : AppDesign.textPrimaryLight,
                                    size: 19,
                                  ),
                                  if (count > 0)
                                    Positioned(
                                      top: -4,
                                      right: -4,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 4, vertical: 0.5),
                                        decoration: const BoxDecoration(
                                          color: Color(0xFFEF4444),
                                          shape: BoxShape.circle,
                                        ),
                                        child: Text(
                                          '$count',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 8.5,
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
                      const SizedBox(width: 7),
                      InkWell(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const DigiProfileScreen()),
                          );
                        },
                        child: CircleAvatar(
                          radius: 15.5,
                          backgroundColor: const Color(0xFFEDE9FE),
                          child: (settingsState.pic.isNotEmpty && !kIsWeb)
                              ? ClipOval(
                                  child: Image.file(
                                    File(settingsState.pic),
                                    width: 31,
                                    height: 31,
                                    fit: BoxFit.cover,
                                    cacheWidth: 96,
                                    errorBuilder: (_, __, ___) => Text(
                                      userName[0].toUpperCase(),
                                      style: TextStyle(
                                          color: AppDesign.accentFor(isDark),
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13),
                                    ),
                                  ),
                                )
                              : Text(
                                  userName[0].toUpperCase(),
                                  style: TextStyle(
                                      color: AppDesign.accentFor(isDark),
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13),
                                ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // ==================== 2. PURPLE HERO BANNER (Image 2 Design) ====================
                  InkWell(
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const ToolsHubScreen()),
                    ),
                    borderRadius: BorderRadius.circular(AppDesign.cardRadius),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: AppDesign.heroGradient,
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                        ),
                        borderRadius:
                            BorderRadius.circular(AppDesign.cardRadius),
                        boxShadow: [
                          BoxShadow(
                            color: AppDesign.primary.withOpacity(0.24),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.92),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.track_changes_rounded,
                                color: _purple, size: 24),
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  Localizations.localeOf(context)
                                              .languageCode ==
                                          'hi'
                                      ? 'सभी उपयोगी टूल्स एक जगह'
                                      : 'Useful Tools at One Place',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  Localizations.localeOf(context)
                                              .languageCode ==
                                          'hi'
                                      ? 'अपनी पढ़ाई को और स्मार्ट बनाएं'
                                      : 'Enhance your study experience',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white.withOpacity(0.88),
                                    fontSize: 9.8,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          _buildStackedBooksBadge(),
                          const SizedBox(width: 6),
                          Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.22),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.chevron_right_rounded,
                                color: Colors.white, size: 17),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // ==================== 3. STUDY TOOLS (Image 2 Row 1) ====================
                  _buildSectionHeader(
                    icon: Icons.apps_rounded,
                    title: Localizations.localeOf(context).languageCode == 'hi'
                        ? 'स्टडी टूल्स'
                        : 'Study Tools',
                    isDark: isDark,
                    onSeeAll: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const ToolsHubScreen()),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _buildToolSquareTile(
                          title: 'Calculator',
                          subtitle: 'Sci, Age & BMI',
                          icon: Icons.calculate_rounded,
                          bgColor: const Color(0xFFFCE7F3),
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
                          bgColor: const Color(0xFFEAF2FF),
                          iconColor: const Color(0xFF2563EB),
                          isDark: isDark,
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const NotesScreen()),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _buildToolSquareTile(
                          title: 'Time Converter',
                          subtitle: 'Date & Time',
                          icon: Icons.schedule_rounded,
                          bgColor: const Color(0xFFE8FBF0),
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
                          bgColor: const Color(0xFFFFF2E6),
                          iconColor: const Color(0xFFEA580C),
                          isDark: isDark,
                          onTap: () => showQrCodeToolDialog(context),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // ==================== 4. CONVERTERS (Image 2 Row 2) ====================
                  _buildSectionHeader(
                    icon: Icons.swap_horiz_rounded,
                    title: Localizations.localeOf(context).languageCode == 'hi'
                        ? 'कन्वर्टर'
                        : 'Converters',
                    isDark: isDark,
                    onSeeAll: () =>
                        showUnitConverterDialog(context, initialTab: 0),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _buildToolSquareTile(
                          title: 'Length',
                          subtitle: 'Converter',
                          icon: Icons.straighten_rounded,
                          bgColor: const Color(0xFFF3EFFF),
                          iconColor: _purple,
                          isDark: isDark,
                          onTap: () =>
                              showUnitConverterDialog(context, initialTab: 0),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _buildToolSquareTile(
                          title: 'Weight',
                          subtitle: 'Converter',
                          icon: Icons.monitor_weight_rounded,
                          bgColor: const Color(0xFFE8FBF0),
                          iconColor: const Color(0xFF059669),
                          isDark: isDark,
                          onTap: () =>
                              showUnitConverterDialog(context, initialTab: 1),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _buildToolSquareTile(
                          title: 'Temperature',
                          subtitle: 'Converter',
                          icon: Icons.thermostat_rounded,
                          bgColor: const Color(0xFFEAF2FF),
                          iconColor: const Color(0xFF2563EB),
                          isDark: isDark,
                          onTap: () =>
                              showUnitConverterDialog(context, initialTab: 2),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _buildToolSquareTile(
                          title: 'Currency',
                          subtitle: 'Converter',
                          icon: Icons.currency_exchange_rounded,
                          bgColor: const Color(0xFFFFF2E6),
                          iconColor: AppDesign.orangeAccent,
                          isDark: isDark,
                          onTap: () =>
                              showUnitConverterDialog(context, initialTab: 3),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // ==================== 5. MORE UTILITIES (Image 2 Row 3) ====================
                  _buildSectionHeader(
                    icon: Icons.star_rounded,
                    title: Localizations.localeOf(context).languageCode == 'hi'
                        ? 'अन्य यूटिलिटीज़'
                        : 'More Utilities',
                    isDark: isDark,
                    onSeeAll: () => _showMoreUtilitiesSheet(),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _buildToolSquareTile(
                          title: 'PDF Tools',
                          subtitle: 'Compress, Merge',
                          icon: Icons.picture_as_pdf_rounded,
                          bgColor: const Color(0xFFE8FBF0),
                          iconColor: AppDesign.greenAccent,
                          isDark: isDark,
                          onTap: () => showDialog(
                            context: context,
                            builder: (_) =>
                                PdfToolsModal(onUpdated: _loadEbookStats),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _buildToolSquareTile(
                          title: 'File Viewer',
                          subtitle: 'PDF, PPT, XLS',
                          icon: Icons.file_present_rounded,
                          bgColor: const Color(0xFFFFF2E6),
                          iconColor: const Color(0xFFEA580C),
                          isDark: isDark,
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) =>
                                    const AllInOneFileViewerScreen()),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _buildToolSquareTile(
                          title: 'Text Tools',
                          subtitle: 'Case, Count',
                          icon: Icons.text_fields_rounded,
                          bgColor: const Color(0xFFF3EFFF),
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
                          bgColor: const Color(0xFFEAF2FF),
                          iconColor: const Color(0xFF2563EB),
                          isDark: isDark,
                          onTap: () => _showMoreUtilitiesSheet(),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // ==================== 5B. VOICE & EXAM UTILITIES (NEW ROW) ====================
                  _buildSectionHeader(
                    icon: Icons.mic_rounded,
                    title: Localizations.localeOf(context).languageCode == 'hi'
                        ? 'वॉयस और परीक्षा टूल्स'
                        : 'Voice & Exam Utilities',
                    isDark: isDark,
                    onSeeAll: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const ToolsHubScreen()),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _buildToolSquareTile(
                          title: context.l10n.menuAudioRecorder,
                          subtitle: 'Record & Memos',
                          icon: Icons.mic_rounded,
                          bgColor: const Color(0xFFF3EFFF),
                          iconColor: _purple,
                          isDark: isDark,
                          onTap: () => showAudioRecorderSheet(context),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _buildToolSquareTile(
                          title: 'Cam Scanner',
                          subtitle: 'Photo to PDF',
                          icon: Icons.document_scanner_rounded,
                          bgColor: const Color(0xFFFFF2E6),
                          iconColor: const Color(0xFFEA580C),
                          isDark: isDark,
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const CameraToPdfScreen()),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _buildToolSquareTile(
                          title: 'Photo & Resize',
                          subtitle: 'Passport & KB',
                          icon: Icons.portrait_rounded,
                          bgColor: const Color(0xFFE8FBF0),
                          iconColor: const Color(0xFF059669),
                          isDark: isDark,
                          onTap: () => _showPhotoToolsPicker(),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _buildToolSquareTile(
                          title: context.l10n.menuStopwatch,
                          subtitle: 'Laps & Log',
                          icon: Icons.timer_rounded,
                          bgColor: const Color(0xFFEAF2FF),
                          iconColor: const Color(0xFF2563EB),
                          isDark: isDark,
                          onTap: () => showStopwatchStudyLogDialog(context),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // ==================== 6. FOCUS TIMER BAR (Image 2 Bottom Strip) ====================
                  Consumer<PomodoroProvider>(
                    builder: (context, pomodoro, _) => Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      decoration: AppDesign.cardDecoration(isDark),
                      child: Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF312E81)
                                  : AppDesign.purpleBg,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              pomodoro.alarmEnabled
                                  ? Icons.timer_outlined
                                  : Icons.timer_off_outlined,
                              color: AppDesign.accentFor(isDark),
                              size: 19,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Focus Timer • ${pomodoro.formattedTime}',
                                  style: AppDesign.cardTitle(isDark)
                                      .copyWith(fontSize: 12.5),
                                ),
                                const SizedBox(height: 1),
                                Text(
                                  '${pomodoro.isWorkMode ? "Focus" : "Break"} • Alarm ${pomodoro.alarmEnabled ? "ON" : "OFF"}',
                                  style: AppDesign.cardSubtitleStyle(isDark)
                                      .copyWith(fontSize: 9.5),
                                ),
                              ],
                            ),
                          ),
                          InkWell(
                            onTap: () => showTaskReminderSheet(context),
                            borderRadius: BorderRadius.circular(18),
                            child: Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: isDark
                                    ? Colors.white10
                                    : const Color(0xFFFFF7ED),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.notifications_active_rounded,
                                color: Color(0xFFF59E0B),
                                size: 17,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          InkWell(
                            onTap: () {
                              if (pomodoro.isRunning) {
                                pomodoro.pause();
                              } else {
                                pomodoro.start();
                              }
                            },
                            borderRadius: BorderRadius.circular(20),
                            child: Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [
                                    Color(0xFF5B3DF5),
                                    Color(0xFF7C3AED)
                                  ],
                                ),
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: _purple.withOpacity(0.28),
                                    blurRadius: 6,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Icon(
                                pomodoro.isRunning
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                                color: Colors.white,
                                size: 21,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          InkWell(
                            onTap: () => showPomodoroSettingsModal(context),
                            borderRadius: BorderRadius.circular(18),
                            child: Padding(
                              padding: const EdgeInsets.all(6),
                              child: Icon(
                                Icons.tune_rounded,
                                color: isDark
                                    ? Colors.white70
                                    : AppDesign.textSecondary,
                                size: 19,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStackedBooksBadge() {
    return SizedBox(
      width: 42,
      height: 30,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            bottom: 0,
            child: Container(
              width: 34,
              height: 7,
              decoration: BoxDecoration(
                color: const Color(0xFF34D399),
                borderRadius: BorderRadius.circular(3.5),
              ),
            ),
          ),
          Positioned(
            bottom: 7,
            child: Container(
              width: 30,
              height: 7,
              decoration: BoxDecoration(
                color: const Color(0xFFFB923C),
                borderRadius: BorderRadius.circular(3.5),
              ),
            ),
          ),
          Positioned(
            bottom: 14,
            child: Container(
              width: 28,
              height: 7,
              decoration: BoxDecoration(
                color: const Color(0xFFF472B6),
                borderRadius: BorderRadius.circular(3.5),
              ),
            ),
          ),
          const Positioned(
            top: 0,
            child:
                Icon(Icons.school_rounded, color: Color(0xFF1E293B), size: 16),
          ),
        ],
      ),
    );
  }

  void _showPhotoToolsPicker() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Exam Photo & Resize Tools',
                  style:
                      TextStyle(fontSize: 16.5, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFE0F2FE),
                  child: Icon(Icons.portrait_rounded, color: Color(0xFF0284C7)),
                ),
                title: const Text('Passport Photo Studio (SSC/UPSC)'),
                subtitle:
                    const Text('3.5x4.5cm crop, DOP stamp & printable sheet'),
                onTap: () {
                  Navigator.pop(ctx);
                  showPassportPhotoDialog(context);
                },
              ),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFCCFBF1),
                  child: Icon(Icons.photo_size_select_large_rounded,
                      color: Colors.teal),
                ),
                title: const Text('Image Resizer & KB Compressor'),
                subtitle: const Text(
                    'Compress photo/signature to <20KB, <50KB, <100KB'),
                onTap: () {
                  Navigator.pop(ctx);
                  showCustomImageResizerDialog(context);
                },
              ),
            ],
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
      builder: (ctx) {
        final isSheetDark = Theme.of(ctx).brightness == Brightness.dark;
        final sheetAccent = AppDesign.accentFor(isSheetDark);
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'More Study & File Utilities',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color:
                        isSheetDark ? Colors.white : AppDesign.textPrimaryLight,
                  ),
                ),
                const SizedBox(height: 10),
                ListTile(
                  leading: Icon(Icons.mic_rounded, color: sheetAccent),
                  title: const Text('Audio Recorder & Voice Memos'),
                  subtitle: const Text(
                      'Record lectures, pause/resume, play & share audio notes'),
                  onTap: () {
                    Navigator.pop(ctx);
                    showAudioRecorderSheet(context);
                  },
                ),
              ListTile(
                leading:
                    const Icon(Icons.cake_rounded, color: Color(0xFFE11D48)),
                title: const Text('Age Calculator'),
                subtitle:
                    const Text('Exact years, months, days & next birthday'),
                onTap: () {
                  Navigator.pop(ctx);
                  showScientificCalculatorDialog(context, initialTab: 1);
                },
              ),
              ListTile(
                leading: const Icon(Icons.monitor_weight_rounded,
                    color: Color(0xFF059669)),
                title: const Text('BMI Calculator'),
                subtitle: const Text('Body Mass Index & healthy weight range'),
                onTap: () {
                  Navigator.pop(ctx);
                  showScientificCalculatorDialog(context, initialTab: 2);
                },
              ),
              ListTile(
                leading: const Icon(Icons.alarm_add_rounded,
                    color: Color(0xFFEA580C)),
                title: const Text('Task Reminders & Alarms'),
                subtitle: const Text('Schedule tasks with alarm notification'),
                onTap: () {
                  Navigator.pop(ctx);
                  showTaskReminderSheet(context);
                },
              ),
              ListTile(
                leading: Icon(Icons.timer_rounded, color: sheetAccent),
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
                leading: const Icon(Icons.menu_book_rounded,
                    color: Color(0xFF059669)),
                title:
                    Text('E-Book Library (${_ebookStats['total'] ?? 0} Books)'),
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const EbookLibraryScreen()))
                      .then((_) => _loadEbookStats());
                },
              ),
              ListTile(
                leading: const Icon(Icons.camera_alt_rounded,
                    color: AppDesign.orangeAccent),
                title: const Text('Camera to PDF Scanner'),
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const CameraToPdfScreen()));
                },
              ),
              ListTile(
                leading: Icon(Icons.auto_awesome_rounded, color: sheetAccent),
                title: const Text('AI Notes to PDF Generator'),
                onTap: () {
                  Navigator.pop(ctx);
                  showDialog(
                      context: context,
                      builder: (_) =>
                          AiNotesGeneratorModal(onGenerated: _loadEbookStats));
                },
              ),
              ListTile(
                leading: const Icon(Icons.style_rounded,
                    color: AppDesign.blueAccent),
                title: const Text('Flashcards'),
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const FlashcardsScreen()));
                },
              ),
              ListTile(
                leading: const Icon(Icons.psychology_rounded,
                    color: AppDesign.orangeAccent),
                title: const Text('Brain Games & Focus'),
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const BrainGamesHubScreen()));
                },
              ),
              ListTile(
                leading: Icon(Icons.shield_rounded, color: sheetAccent),
                title: const Text('ID & Document Vault'),
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const DocumentVaultScreen()));
                },
              ),
              ListTile(
                leading: Icon(Icons.checklist_rtl_rounded, color: sheetAccent),
                title: const Text('Syllabus Tracker'),
                onTap: () {
                  Navigator.pop(ctx);
                  showDialog(
                      context: context,
                      builder: (_) => const SyllabusTrackerModal());
                },
              ),
              ListTile(
                leading: Icon(Icons.insights_rounded,
                    color: AppDesign.brightenForDark(
                        AppDesign.greenAccent, isSheetDark, 0.3)),
                title: const Text('Mock Test Analytics & Heatmap'),
                onTap: () {
                  Navigator.pop(ctx);
                  showDialog(
                      context: context,
                      builder: (_) => const ExamAnalyticsModal());
                },
              ),
              ListTile(
                leading: Icon(Icons.auto_stories_rounded,
                    color: AppDesign.brightenForDark(
                        AppDesign.amberAccent, isSheetDark, 0.25)),
                title: const Text('Quick Revision Handbook'),
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const QuickRevisionHandbookModal()));
                },
              ),
              ListTile(
                leading: Icon(Icons.backup_rounded, color: sheetAccent),
                title: const Text('Backup & Restore Vault'),
                onTap: () {
                  Navigator.pop(ctx);
                  showDialog(
                      context: context,
                      builder: (_) => const BackupRestoreModal());
                },
              ),
            ],
          ),
        ),
        );
      },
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
        Icon(icon, color: AppDesign.accentFor(isDark), size: 17),
        const SizedBox(width: 6),
        Text(
          title,
          style: AppDesign.sectionTitle(isDark).copyWith(fontSize: 13.2),
        ),
        const Spacer(),
        InkWell(
          onTap: onSeeAll,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('See All',
                  style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: AppDesign.accentFor(isDark))),
              const SizedBox(width: 2),
              Icon(Icons.arrow_forward_rounded,
                  size: 12, color: AppDesign.accentFor(isDark)),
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
    final brightIcon = AppDesign.brightenForDark(iconColor, isDark, 0.36);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppDesign.tileRadius),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 9),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isDark
                ? [
                    Color.lerp(AppDesign.cardDark, iconColor, 0.18) ??
                        AppDesign.cardDark,
                    AppDesign.cardDark,
                  ]
                : [bgColor, Color.lerp(bgColor, iconColor, 0.08) ?? bgColor],
          ),
          borderRadius: BorderRadius.circular(AppDesign.tileRadius),
          border: Border.all(
            color: isDark
                ? brightIcon.withOpacity(0.42)
                : iconColor.withOpacity(0.14),
            width: isDark ? 1.0 : 0.9,
          ),
          boxShadow: [
            BoxShadow(
              color: isDark
                  ? Colors.black.withOpacity(0.28)
                  : iconColor.withOpacity(0.06),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: brightIcon, size: 24),
            const SizedBox(height: 6),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: AppDesign.cardTitle(isDark).copyWith(fontSize: 10.5),
            ),
            const SizedBox(height: 1.5),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style:
                  AppDesign.cardSubtitleStyle(isDark).copyWith(fontSize: 8.6),
            ),
            const SizedBox(height: 6),
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: isDark
                    ? brightIcon.withOpacity(0.20)
                    : Colors.white.withOpacity(0.92),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.chevron_right_rounded,
                  size: 14, color: brightIcon),
            ),
          ],
        ),
      ),
    );
  }
}
