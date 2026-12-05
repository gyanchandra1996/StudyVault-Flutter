import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/question.dart';
import '../models/pdf_document.dart';
import '../providers/study_provider.dart';
import '../providers/settings_provider.dart';
import '../database/quiz_repo.dart';
import '../database/document_repo.dart';
import '../services/pip_service.dart';
import '../widgets/reading_tracker_card.dart';
import '../widgets/exam_countdown_widget.dart';
import '../widgets/ai_assistant_modal.dart';
import '../widgets/ai_quiz_modal.dart';
import '../widgets/quick_revision_handbook_modal.dart';
import '../widgets/exam_revision_spotlight_card.dart';
import '../widgets/master_control_section.dart';
import '../widgets/task_reminder_sheet.dart';
import '../widgets/exam_analytics_modal.dart';
import '../services/task_reminder_service.dart';
import 'all_in_one_file_viewer_screen.dart';
import 'pdf_reader_screen.dart';
import 'quiz_runner_screen.dart';
import 'document_vault_screen.dart';
import 'brain_games/brain_games_hub_screen.dart';
import 'flashcards_screen.dart';
import 'tools_hub_screen.dart';
import 'digi_profile_screen.dart';

class DigiHomeScreen extends StatefulWidget {
  final Function(int)? onNavigateToTab;
  final VoidCallback? onTriggerPip;
  final VoidCallback? onOpenDrawer;

  const DigiHomeScreen({
    Key? key,
    this.onNavigateToTab,
    this.onTriggerPip,
    this.onOpenDrawer,
  }) : super(key: key);

  @override
  State<DigiHomeScreen> createState() => _DigiHomeScreenState();
}

class _DigiHomeScreenState extends State<DigiHomeScreen> with AutomaticKeepAliveClientMixin {
  final QuizRepo _quizRepo = QuizRepo();
  final DocumentRepo _docRepo = DocumentRepo();

  List<QuizQuestion> _allQuestions = [];
  int _docVaultCount = 0;
  int _readingRefreshSignal = 0;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      Provider.of<StudyProvider>(context, listen: false).loadInitialData();
      _loadAssessmentData();
    });
  }

  Future<void> _loadAssessmentData() async {
    final results = await Future.wait([
      _quizRepo.getAllQuestions(),
      _docRepo.getDocumentCount(),
    ]);
    if (mounted) {
      setState(() {
        _allQuestions = results[0] as List<QuizQuestion>;
        _docVaultCount = results[1] as int;
      });
    }
  }

  void _showStartQuizDialog() {
    final study = Provider.of<StudyProvider>(context, listen: false);
    final defaultTitle = study.selectedExam != null
        ? '${study.selectedExam!.title} Mock Test'
        : 'Practice Assessment';

    final titleController = TextEditingController(text: defaultTitle);
    final maxCount = _allQuestions.length;
    int questionCount = maxCount > 5 ? 5 : (maxCount > 0 ? maxCount : 5);
    final customCountController = TextEditingController(text: '$questionCount');
    int durationMinutes = 10;
    bool isUntimed = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final countPresets = [3, 5, 10, 15, 20, maxCount]
              .where((c) => c <= maxCount && c > 0)
              .toSet()
              .toList()..sort();

          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Row(
              children: const [
                Icon(Icons.quiz, color: Color(0xFF5B3DF5)),
                SizedBox(width: 8),
                Text('Start Assessment', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Quiz Name:', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  TextField(
                    controller: titleController,
                    decoration: const InputDecoration(
                      hintText: 'e.g. Reasoning Mock 1',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Question Count
                  const Text('Number of Questions:', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    children: countPresets.map((c) {
                      final isSel = questionCount == c;
                      return ChoiceChip(
                        label: Text(c == maxCount ? 'All ($c)' : '$c Qs',
                            style: TextStyle(fontSize: 11, color: isSel ? Colors.white : null)),
                        selected: isSel,
                        selectedColor: const Color(0xFF5B3DF5),
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) {
                          setDialogState(() {
                            questionCount = c;
                            customCountController.text = '$c';
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),

                  // Time Duration
                  Row(
                    children: [
                      const Icon(Icons.timer_outlined, size: 16, color: Color(0xFF5B3DF5)),
                      const SizedBox(width: 4),
                      const Text('Time Duration:', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                      const Spacer(),
                      InkWell(
                        onTap: () => setDialogState(() => isUntimed = !isUntimed),
                        child: Row(
                          children: [
                            Checkbox(
                              value: isUntimed,
                              activeColor: const Color(0xFF5B3DF5),
                              visualDensity: VisualDensity.compact,
                              onChanged: (val) => setDialogState(() => isUntimed = val ?? false),
                            ),
                            const Text('Untimed', style: TextStyle(fontSize: 12)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (!isUntimed) ...[
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      children: [5, 10, 15, 20, 30].map((m) {
                        final isSel = durationMinutes == m;
                        return ChoiceChip(
                          label: Text('${m}m', style: TextStyle(fontSize: 11, color: isSel ? Colors.white : null)),
                          selected: isSel,
                          selectedColor: const Color(0xFF5B3DF5),
                          visualDensity: VisualDensity.compact,
                          onSelected: (_) => setDialogState(() => durationMinutes = m),
                        );
                      }).toList(),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF5B3DF5),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                icon: const Icon(Icons.play_arrow, size: 18),
                label: const Text('Begin Quiz', style: TextStyle(fontWeight: FontWeight.bold)),
                onPressed: () {
                  final title = titleController.text.trim().isEmpty ? defaultTitle : titleController.text.trim();
                  Navigator.pop(ctx);
                  final selectedList = List<QuizQuestion>.from(_allQuestions)..shuffle();
                  final testList = selectedList.take(questionCount).toList();

                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => QuizRunnerScreen(
                        quizTitle: title,
                        questions: testList,
                        durationMinutes: isUntimed ? null : durationMinutes,
                      ),
                    ),
                  ).then((_) => _loadAssessmentData());
                },
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final studyState = context.select<StudyProvider, ({List<PdfDocument> recentPdfs, int? selectedExamId})>(
      (s) => (recentPdfs: s.recentPdfs, selectedExamId: s.selectedExam?.id),
    );
    final settingsState = context.select<SettingsProvider,
        ({String name, String pic, bool isEditMode, bool canEdit})>(
      (s) => (
        name: s.userProfile.name,
        pic: s.userProfile.profilePicturePath,
        isEditMode: s.isEditMode,
        canEdit: s.canEdit,
      ),
    );
    final isDark = Theme.of(context).brightness == Brightness.dark;

    const primaryBlue = Color(0xFF5B3DF5); // New Medhavi Purple-Indigo
    const brightBlue = Color(0xFF8B5CF6);

    final userName = settingsState.name.isNotEmpty ? settingsState.name : 'Scholar';

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF6F5FF),
      body: RefreshIndicator(
        onRefresh: () async {
          await Provider.of<StudyProvider>(context, listen: false).loadInitialData();
          await _loadAssessmentData();
          if (mounted) setState(() => _readingRefreshSignal++);
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ==================== 1. TOP BAR + PURPLE HERO BANNER (Matches Image 2) ====================
              SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                  child: Row(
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
                        const SizedBox(width: 8),
                      ],
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF312E81) : const Color(0xFFEDE9FE),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.school_rounded, color: primaryBlue, size: 22),
                      ),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Medhavi',
                            style: TextStyle(
                              color: isDark ? Colors.white : const Color(0xFF1E293B),
                              fontWeight: FontWeight.bold,
                              fontSize: 19,
                              letterSpacing: 0.2,
                            ),
                          ),
                          const Text(
                            'SMART EXAM VAULT',
                            style: TextStyle(
                              color: Color(0xFF64748B),
                              fontWeight: FontWeight.w700,
                              fontSize: 9.5,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ],
                      ),
                      const Spacer(),
                      // Notification Bell with Live Reminder Badge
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
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.04),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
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
                      // Profile Avatar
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
                                      userName.isNotEmpty ? userName[0].toUpperCase() : 'M',
                                      style: const TextStyle(
                                        color: primaryBlue,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                      ),
                                    ),
                                  ),
                                )
                              : Text(
                                  userName.isNotEmpty ? userName[0].toUpperCase() : 'M',
                                  style: const TextStyle(
                                    color: primaryBlue,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Hero Greeting Card
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [primaryBlue, brightBlue],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: primaryBlue.withOpacity(0.28),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: InkWell(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const DigiProfileScreen()),
                    );
                  },
                  borderRadius: BorderRadius.circular(20),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${DateTime.now().hour < 12 ? "Good Morning" : DateTime.now().hour < 17 ? "Good Afternoon" : "Good Evening"}, $userName! 👋',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Ready for today\'s session? Medhavi Vault documents are at par with physical certificates as per IT ACT 2000.',
                              style: TextStyle(
                                color: Colors.white.withOpacity(0.90),
                                fontSize: 11.5,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      // Stacked Books & Cap Illustration
                      Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.16),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Stack(
                          alignment: Alignment.center,
                          children: [
                            Positioned(
                              bottom: 10,
                              child: Icon(Icons.menu_book_rounded, color: Colors.amberAccent, size: 36),
                            ),
                            Positioned(
                              top: 10,
                              child: Icon(Icons.school_rounded, color: Colors.white, size: 34),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // ==================== 2. SET TARGET EXAM & PRIMARY STUDY DESK ====================
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E293B) : Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: [
                    BoxShadow(
                      color: primaryBlue.withOpacity(0.06),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.track_changes_rounded, color: primaryBlue, size: 20),
                            const SizedBox(width: 8),
                            Text(
                              'Set Target Exam',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: isDark ? Colors.white : const Color(0xFF1E293B),
                              ),
                            ),
                          ],
                        ),
                        InkWell(
                          onTap: () {
                            if (widget.onNavigateToTab != null) widget.onNavigateToTab!(1);
                          },
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'See All Subjects',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: primaryBlue,
                                ),
                              ),
                              SizedBox(width: 3),
                              Icon(Icons.arrow_forward_rounded, size: 14, color: primaryBlue),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    const ExamCountdownWidget(),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              // ==================== 3. EXAM & STUDY UTILITY (Matches Image 3: 2x3 Pastel Grid + Quick Pills) ====================
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E293B) : Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: [
                    BoxShadow(
                      color: primaryBlue.withOpacity(0.06),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.grid_view_rounded,
                          color: isDark ? Colors.purple.shade200 : primaryBlue,
                          size: 19,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Exam & Study Utility',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: isDark ? Colors.white : const Color(0xFF1E293B),
                          ),
                        ),
                        const Spacer(),
                        InkWell(
                          onTap: () {
                            if (widget.onNavigateToTab != null) widget.onNavigateToTab!(2);
                          },
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text('See All', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: primaryBlue)),
                              SizedBox(width: 2),
                              Icon(Icons.arrow_forward_rounded, size: 14, color: primaryBlue),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    GridView.count(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisCount: 3,
                      crossAxisSpacing: 8,
                      mainAxisSpacing: 8,
                      childAspectRatio: 0.96,
                      children: [
                        _buildImage3UtilityTile(
                          icon: Icons.shield_rounded,
                          bgColor: const Color(0xFFFFF0F3),
                          iconColor: const Color(0xFFEA580C),
                          title: 'ID Vault',
                          subtitle: '$_docVaultCount Docs',
                          isDark: isDark,
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => const DocumentVaultScreen()),
                            ).then((_) => _loadAssessmentData());
                          },
                        ),
                        _buildImage3UtilityTile(
                          icon: Icons.psychology_rounded,
                          bgColor: const Color(0xFFFFF6EB),
                          iconColor: const Color(0xFFD97706),
                          title: 'Brain Games',
                          subtitle: '12 Cognitive Games',
                          isDark: isDark,
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => const BrainGamesHubScreen()),
                            );
                          },
                        ),
                        _buildImage3UtilityTile(
                          icon: Icons.style_rounded,
                          bgColor: const Color(0xFFF5EEFF),
                          iconColor: primaryBlue,
                          title: 'Flashcards',
                          subtitle: 'Spaced Memory',
                          isDark: isDark,
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => const FlashcardsScreen()),
                            );
                          },
                        ),
                        _buildImage3UtilityTile(
                          icon: Icons.timer_rounded,
                          bgColor: const Color(0xFFEFF6FF),
                          iconColor: const Color(0xFF2563EB),
                          title: 'Focus Timer',
                          subtitle: 'Study & Alarm',
                          isDark: isDark,
                          onTap: () {
                            if (widget.onTriggerPip != null) {
                              widget.onTriggerPip!();
                            } else {
                              PipService.enterPip();
                            }
                          },
                        ),
                        _buildImage3UtilityTile(
                          icon: Icons.handyman_rounded,
                          bgColor: const Color(0xFFECFDF5),
                          iconColor: const Color(0xFF059669),
                          title: 'All Tools',
                          subtitle: 'PDF & Study Suite',
                          isDark: isDark,
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => const ToolsHubScreen()),
                            );
                          },
                        ),
                        _buildImage3UtilityTile(
                          icon: Icons.auto_stories_rounded,
                          bgColor: const Color(0xFFFFF7ED),
                          iconColor: const Color(0xFFEA580C),
                          title: 'Exam Revision',
                          subtitle: 'Handbook & Formulas',
                          isDark: isDark,
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => const QuickRevisionHandbookModal()),
                            );
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _buildPastelQuickTile(
                            icon: Icons.school_rounded,
                            bgColor: const Color(0xFFE0ECFF),
                            iconColor: const Color(0xFF2563EB),
                            title: 'Prepare\nfor Exam',
                            isDark: isDark,
                            onTap: () {
                              Provider.of<StudyProvider>(context, listen: false).requestEduSpaceTab(1);
                              if (widget.onNavigateToTab != null) widget.onNavigateToTab!(1);
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _buildPastelQuickTile(
                            icon: Icons.picture_as_pdf_rounded,
                            bgColor: const Color(0xFFDCFCE7),
                            iconColor: const Color(0xFF059669),
                            title: 'View PDF\nNotes',
                            isDark: isDark,
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(builder: (_) => const AllInOneFileViewerScreen()),
                              );
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _buildPastelQuickTile(
                            icon: Icons.bar_chart_rounded,
                            bgColor: const Color(0xFFFFEDD5),
                            iconColor: const Color(0xFFEA580C),
                            title: 'Study\nAnalytics',
                            isDark: isDark,
                            onTap: () {
                              showDialog(
                                context: context,
                                builder: (_) => ExamAnalyticsModal(onRefresh: _loadAssessmentData),
                              );
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _buildPastelQuickTile(
                            icon: Icons.handyman_rounded,
                            bgColor: const Color(0xFFEDE9FE),
                            iconColor: primaryBlue,
                            title: 'More\nTools',
                            isDark: isDark,
                            onTap: () {
                              if (widget.onNavigateToTab != null) widget.onNavigateToTab!(2);
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              // ==================== 4. INSTANT STUDY ACTIONS (Matches Image 3 Pill Cards) ====================
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E293B) : Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: [
                    BoxShadow(
                      color: primaryBlue.withOpacity(0.06),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.bolt_rounded, color: Colors.amber, size: 20),
                        const SizedBox(width: 6),
                        Text(
                          'Instant Study Actions',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: isDark ? Colors.white : const Color(0xFF1E293B),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    GridView.count(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisCount: 2,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                      childAspectRatio: 2.35,
                      children: [
                        _buildInstantActionCard(
                          icon: Icons.play_arrow_rounded,
                          color: const Color(0xFF059669),
                          title: 'Practice Quiz',
                          subtitle: '10Q Mock Test',
                          onTap: _allQuestions.isEmpty ? null : _showStartQuizDialog,
                        ),
                        _buildInstantActionCard(
                          icon: Icons.auto_awesome,
                          color: primaryBlue,
                          title: 'AI Create Quiz',
                          subtitle: settingsState.canEdit ? 'Topic to Quiz' : 'View Mode Locked',
                          onTap: () {
                            if (!settingsState.canEdit) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: const Text('View-Only Mode: Enable Edit Mode in Master Control to create quizzes.'),
                                  action: SnackBarAction(
                                    label: 'Controls',
                                    onPressed: () => showMasterControlModal(context),
                                  ),
                                ),
                              );
                              return;
                            }
                            showDialog(
                              context: context,
                              builder: (_) => AiQuizModal(
                                examId: studyState.selectedExamId,
                                onGenerated: _loadAssessmentData,
                              ),
                            );
                          },
                        ),
                        _buildInstantActionCard(
                          icon: Icons.table_chart_rounded,
                          color: Colors.teal,
                          title: 'Import CSV',
                          subtitle: 'Question Bank',
                          onTap: () {
                            Provider.of<StudyProvider>(context, listen: false).requestEduSpaceTab(1);
                            if (widget.onNavigateToTab != null) widget.onNavigateToTab!(1);
                          },
                        ),
                        _buildInstantActionCard(
                          icon: Icons.chat_bubble_rounded,
                          color: const Color(0xFF2563EB),
                          title: 'Ask AI Tutor',
                          subtitle: 'Instant Doubts',
                          onTap: () {
                            showDialog(
                              context: context,
                              builder: (_) => const AiAssistantModal(),
                            );
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              // ==================== 5. REMINDER CARD (Matches Image 3 Date Badge + View All) ====================
              AnimatedBuilder(
                animation: TaskReminderService.instance,
                builder: (context, _) {
                  final active = TaskReminderService.instance.reminders.where((r) => !r.isCompleted).toList();
                  final first = active.isNotEmpty ? active.first : null;
                  final badgeDate = first?.scheduledAt ?? DateTime.now();
                  return Container(
                    margin: const EdgeInsets.symmetric(horizontal: 16),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF1E293B) : Colors.white,
                      borderRadius: BorderRadius.circular(22),
                      boxShadow: [
                        BoxShadow(
                          color: primaryBlue.withOpacity(0.06),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.notifications_rounded, color: primaryBlue, size: 19),
                            const SizedBox(width: 8),
                            Text(
                              'Reminder',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: isDark ? Colors.white : const Color(0xFF1E293B),
                              ),
                            ),
                            const Spacer(),
                            InkWell(
                              onTap: () => showTaskReminderSheet(context),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text('See All', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: primaryBlue)),
                                  SizedBox(width: 2),
                                  Icon(Icons.arrow_forward_rounded, size: 14, color: primaryBlue),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        InkWell(
                          onTap: () => showTaskReminderSheet(context),
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF6F5FF),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: primaryBlue.withOpacity(0.15)),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 44,
                                  padding: const EdgeInsets.symmetric(vertical: 5),
                                  decoration: BoxDecoration(
                                    color: isDark ? const Color(0xFF312E81) : const Color(0xFFEDE9FE),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Column(
                                    children: [
                                      Text(
                                        DateFormat('MMM').format(badgeDate).toUpperCase(),
                                        style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: primaryBlue),
                                      ),
                                      Text(
                                        DateFormat('dd').format(badgeDate),
                                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: primaryBlue),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        first != null ? first.title : 'Set Task Reminder & Alarm',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13.5,
                                          color: isDark ? Colors.white : const Color(0xFF1E293B),
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        first != null
                                            ? '${DateFormat('dd MMM • hh:mm a').format(first.scheduledAt)}${active.length > 1 ? "  (+${active.length - 1} more)" : ""}'
                                            : 'Tap to schedule any study task with alarm',
                                        style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                                  decoration: BoxDecoration(
                                    color: primaryBlue,
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: Text(
                                    first != null ? 'View All' : 'Set Alarm',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),

              const SizedBox(height: 14),

              // ==================== 6. WEEKLY READING REPORT ====================
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: ReadingTrackerCard(refreshSignal: _readingRefreshSignal),
              ),

              const SizedBox(height: 20),

              // ==================== 6. RECENT STUDY MATERIALS ====================
              if (studyState.recentPdfs.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Recent Notes & Documents',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: isDark ? Colors.white : const Color(0xFF1E293B),
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          if (widget.onNavigateToTab != null) widget.onNavigateToTab!(1);
                        },
                        child: const Text('View All'),
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  height: 120,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    cacheExtent: 300,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: studyState.recentPdfs.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 10),
                    itemBuilder: (ctx, idx) {
                      final pdf = studyState.recentPdfs[idx];
                      return InkWell(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => PdfReaderScreen(pdf: pdf)),
                          ).then((_) {
                            if (mounted) {
                              Provider.of<StudyProvider>(context, listen: false).refreshRecentPdfs();
                            }
                          });
                        },
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          width: 180,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF1E293B) : Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isDark ? Colors.white12 : const Color(0xFFE2E8F0),
                            ),
                            boxShadow: [
                              BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 6),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  CircleAvatar(
                                    radius: 14,
                                    backgroundColor: Colors.red.withOpacity(0.12),
                                    child: const Icon(Icons.picture_as_pdf, color: Colors.red, size: 16),
                                  ),
                                  const Spacer(),
                                  Text(
                                    'P. ${pdf.lastPage}/${pdf.totalPages}',
                                    style: const TextStyle(fontSize: 11, color: Colors.grey),
                                  ),
                                ],
                              ),
                              Text(
                                pdf.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],

              const SizedBox(height: 18),

              // ==================== 7. EXAM REVISION & HANDBOOK (LAST SECTION) ====================
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: ExamRevisionSpotlightCard(),
              ),

              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildImage3UtilityTile({
    required IconData icon,
    required Color bgColor,
    required Color iconColor,
    required String title,
    required String subtitle,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF0F172A) : bgColor,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isDark ? iconColor.withOpacity(0.25) : iconColor.withOpacity(0.10),
          ),
        ),
        child: Stack(
          children: [
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircleAvatar(
                    radius: 17,
                    backgroundColor: iconColor.withOpacity(0.14),
                    child: Icon(icon, color: iconColor, size: 18),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 11.5,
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
                ],
              ),
            ),
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.all(2.5),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white10 : Colors.white.withOpacity(0.85),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.arrow_forward_rounded, size: 11, color: iconColor),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPastelQuickTile({
    required IconData icon,
    required Color bgColor,
    required Color iconColor,
    required String title,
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
                color: isDark ? iconColor.withOpacity(0.15) : Colors.white.withOpacity(0.7),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: iconColor, size: 22),
            ),
            const SizedBox(height: 8),
            Text(
              title,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                height: 1.2,
                color: isDark ? Colors.white : const Color(0xFF1E293B),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUtilityCard({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E293B) : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isDark ? Colors.white10 : const Color(0xFFE2E8F0),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withOpacity(0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(height: 8),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 10, color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInstantActionCard({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback? onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF0F172A) : color.withOpacity(0.10),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: color.withOpacity(0.22),
              width: 1.0,
            ),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 15,
                backgroundColor: color.withOpacity(0.18),
                child: Icon(icon, color: color, size: 17),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 9.5, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, size: 16, color: color),
            ],
          ),
        ),
      ),
    );
  }
}
