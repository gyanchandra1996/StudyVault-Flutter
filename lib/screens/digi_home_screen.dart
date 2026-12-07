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
import '../services/weather_service.dart';
import '../theme/app_design.dart';
import 'all_in_one_file_viewer_screen.dart';
import 'pdf_reader_screen.dart';
import 'quiz_runner_screen.dart';
import 'document_vault_screen.dart';
import 'ebook_library_screen.dart';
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
  WeatherSnapshot? _weather;
  bool _isWeatherLoading = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      Provider.of<StudyProvider>(context, listen: false).loadInitialData();
      _loadAssessmentData();
      _loadWeather();
    });
  }

  Future<void> _loadWeather({bool forceRefresh = false}) async {
    final cached = await WeatherService.getCachedWeather();
    if (cached != null && mounted && _weather == null) {
      setState(() => _weather = cached);
    }
    if (mounted) setState(() => _isWeatherLoading = true);
    final fresh = await WeatherService.loadWeather(forceRefresh: forceRefresh);
    if (mounted) {
      setState(() {
        if (fresh != null) _weather = fresh;
        _isWeatherLoading = false;
      });
    }
  }

  void _showWeatherCityDialog() {
    final searchCtrl = TextEditingController();
    List<WeatherCityMatch> results = [];
    bool searching = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) {
          final w = _weather;
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            title: Row(
              children: [
                Icon(w?.iconData ?? Icons.wb_sunny_rounded, color: w?.iconColor ?? Colors.amber),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text('Weather & Location', style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.bold)),
                ),
                IconButton(
                  tooltip: 'Refresh Weather',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.refresh_rounded, color: AppDesign.primary),
                  onPressed: () async {
                    Navigator.pop(ctx);
                    await _loadWeather(forceRefresh: true);
                  },
                ),
              ],
            ),
            content: SizedBox(
              width: 310,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (w != null)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppDesign.primarySoft,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          Icon(w.iconData, size: 32, color: w.iconColor),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${w.temperatureC.round()}°C • ${w.conditionLabel}',
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF1E293B)),
                                ),
                                Text(
                                  w.city,
                                  style: const TextStyle(fontSize: 12, color: Color(0xFF475569)),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: searchCtrl,
                    decoration: InputDecoration(
                      labelText: 'Change City',
                      hintText: 'e.g. Lucknow, Mumbai, Patna',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      isDense: true,
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.search_rounded),
                        onPressed: () async {
                          setDlgState(() => searching = true);
                          final list = await WeatherService.searchCities(searchCtrl.text);
                          setDlgState(() {
                            results = list;
                            searching = false;
                          });
                        },
                      ),
                    ),
                    onSubmitted: (val) async {
                      setDlgState(() => searching = true);
                      final list = await WeatherService.searchCities(val);
                      setDlgState(() {
                        results = list;
                        searching = false;
                      });
                    },
                  ),
                  if (searching)
                    const Padding(
                      padding: EdgeInsets.all(12),
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  else if (results.isNotEmpty)
                    Container(
                      constraints: const BoxConstraints(maxHeight: 180),
                      margin: const EdgeInsets.only(top: 8),
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: results.length,
                        itemBuilder: (_, i) {
                          final city = results[i];
                          return ListTile(
                            dense: true,
                            leading: const Icon(Icons.location_on_outlined, size: 18, color: AppDesign.primary),
                            title: Text(city.displayLabel, style: const TextStyle(fontSize: 12.5)),
                            onTap: () async {
                              Navigator.pop(ctx);
                              if (mounted) setState(() => _isWeatherLoading = true);
                              final updated = await WeatherService.fetchAndSaveForLocation(
                                city: city.name,
                                latitude: city.latitude,
                                longitude: city.longitude,
                                saveAsDefault: true,
                              );
                              if (mounted) {
                                setState(() {
                                  if (updated != null) _weather = updated;
                                  _isWeatherLoading = false;
                                });
                              }
                            },
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
            ],
          );
        },
      ),
    );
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

    final userName = settingsState.name.isNotEmpty ? settingsState.name : 'Scholar';

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF6F5FF),
      body: RefreshIndicator(
        onRefresh: () async {
          await Provider.of<StudyProvider>(context, listen: false).loadInitialData();
          await _loadAssessmentData();
          _loadWeather(forceRefresh: true);
          if (mounted) setState(() => _readingRefreshSignal++);
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ==================== 1. TOP BAR + PURPLE HERO BANNER (Matches Image 1) ====================
              SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                  child: Row(
                    children: [
                      if (widget.onOpenDrawer != null) ...[
                        InkWell(
                          onTap: widget.onOpenDrawer,
                          borderRadius: BorderRadius.circular(10),
                          child: Padding(
                            padding: const EdgeInsets.all(5),
                            child: Icon(
                              Icons.menu_rounded,
                              color: isDark ? Colors.white : AppDesign.textPrimaryLight,
                              size: 22,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                      Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF312E81) : AppDesign.primarySoft,
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: const Icon(Icons.school_rounded, color: AppDesign.primary, size: 20),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Medhavi',
                              style: AppDesign.appTitle(isDark),
                              overflow: TextOverflow.ellipsis,
                            ),
                            const Text(
                              'SMART EXAM VAULT',
                              style: AppDesign.appSubtitle,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      // Compact Top Weather Pill
                      InkWell(
                        onTap: _showWeatherCityDialog,
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                          decoration: BoxDecoration(
                            color: isDark ? AppDesign.cardDark : Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isDark ? Colors.white10 : AppDesign.borderLight,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (_isWeatherLoading && _weather == null)
                                const SizedBox(
                                  width: 13,
                                  height: 13,
                                  child: CircularProgressIndicator(strokeWidth: 1.8, color: AppDesign.primary),
                                )
                              else
                                Icon(
                                  _weather?.iconData ?? Icons.wb_sunny_rounded,
                                  size: 15,
                                  color: _weather?.iconColor ?? const Color(0xFFF59E0B),
                                ),
                              const SizedBox(width: 4),
                              ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 74),
                                child: Text(
                                  _weather != null
                                      ? '${_weather!.temperatureC.round()}° ${_weather!.city}'
                                      : '--°',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: isDark ? Colors.white : AppDesign.textPrimaryLight,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 7),
                      // Notification Bell with Live Reminder Badge
                      AnimatedBuilder(
                        animation: TaskReminderService.instance,
                        builder: (context, _) {
                          final count = TaskReminderService.instance.activeCount;
                          return InkWell(
                            onTap: () => showTaskReminderSheet(context),
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              padding: const EdgeInsets.all(7),
                              decoration: BoxDecoration(
                                color: isDark ? AppDesign.cardDark : Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: isDark ? Colors.white10 : AppDesign.borderLight,
                                ),
                              ),
                              child: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  Icon(
                                    Icons.notifications_none_rounded,
                                    color: isDark ? Colors.white : AppDesign.textPrimaryLight,
                                    size: 20,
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
                                          fontSize: 9,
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
                      const SizedBox(width: 9),
                      // Profile Avatar
                      InkWell(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const DigiProfileScreen()),
                          );
                        },
                        child: CircleAvatar(
                          radius: 17,
                          backgroundColor: AppDesign.primarySoft,
                          child: (settingsState.pic.isNotEmpty && !kIsWeb)
                              ? ClipOval(
                                  child: Image.file(
                                    File(settingsState.pic),
                                    width: 34,
                                    height: 34,
                                    fit: BoxFit.cover,
                                    cacheWidth: 96,
                                    errorBuilder: (_, __, ___) => Text(
                                      userName.isNotEmpty ? userName[0].toUpperCase() : 'M',
                                      style: const TextStyle(
                                        color: AppDesign.primary,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                )
                              : Text(
                                  userName.isNotEmpty ? userName[0].toUpperCase() : 'M',
                                  style: const TextStyle(
                                    color: AppDesign.primary,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Hero Greeting Card (Compact height matching Image 1)
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                padding: const EdgeInsets.fromLTRB(16, 13, 14, 13),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppDesign.primary, AppDesign.primaryLight],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: AppDesign.primary.withOpacity(0.24),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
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
                  borderRadius: BorderRadius.circular(16),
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
                                fontSize: 16.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Ready for today\'s session? Medhavi Vault ke saath apni preparation ko aur aage badhaye!',
                              style: TextStyle(
                                color: Colors.white.withOpacity(0.92),
                                fontSize: 10.8,
                                height: 1.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      // Compact Vault & Books Badge
                      Container(
                        width: 58,
                        height: 58,
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.18),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Stack(
                          alignment: Alignment.center,
                          children: [
                            Icon(Icons.lock_person_rounded, color: Colors.white, size: 30),
                            Positioned(
                              bottom: 5,
                              right: 5,
                              child: Icon(Icons.menu_book_rounded, color: Colors.amberAccent, size: 17),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 11),

              // ==================== 2. SET TARGET EXAM CARD ====================
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                decoration: AppDesign.cardDecoration(isDark),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.track_changes_rounded, color: AppDesign.primary, size: 18),
                            const SizedBox(width: 7),
                            Text(
                              'Set Target Exam',
                              style: AppDesign.sectionTitle(isDark),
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
                              Text('See All', style: AppDesign.seeAllStyle),
                              SizedBox(width: 2),
                              Icon(Icons.arrow_forward_rounded, size: 13, color: AppDesign.primary),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 9),
                    const ExamCountdownWidget(),
                  ],
                ),
              ),

              const SizedBox(height: 11),

              // ==================== 3. REMINDER CARD ====================
              AnimatedBuilder(
                animation: TaskReminderService.instance,
                builder: (context, _) {
                  final active = TaskReminderService.instance.reminders.where((r) => !r.isCompleted).toList();
                  final first = active.isNotEmpty ? active.first : null;
                  final badgeDate = first?.scheduledAt ?? DateTime.now();
                  return Container(
                    margin: const EdgeInsets.symmetric(horizontal: 16),
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                    decoration: AppDesign.cardDecoration(isDark),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.notifications_rounded, color: AppDesign.primary, size: 18),
                            const SizedBox(width: 7),
                            Text(
                              'Reminder',
                              style: AppDesign.sectionTitle(isDark),
                            ),
                            const Spacer(),
                            InkWell(
                              onTap: () => showTaskReminderSheet(context),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text('See All', style: AppDesign.seeAllStyle),
                                  SizedBox(width: 2),
                                  Icon(Icons.arrow_forward_rounded, size: 13, color: AppDesign.primary),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 9),
                        InkWell(
                          onTap: () => showTaskReminderSheet(context),
                          borderRadius: BorderRadius.circular(AppDesign.innerRadius),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            decoration: AppDesign.innerBoxDecoration(isDark),
                            child: Row(
                              children: [
                                Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: isDark ? const Color(0xFF312E81) : AppDesign.primarySoft,
                                    borderRadius: BorderRadius.circular(AppDesign.badgeRadius),
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        DateFormat('MMM').format(badgeDate).toUpperCase(),
                                        style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: AppDesign.primary),
                                      ),
                                      Text(
                                        DateFormat('dd').format(badgeDate),
                                        style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: AppDesign.primary, height: 1.1),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        first != null ? first.title : 'Set Task Reminder & AI Alarm',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppDesign.cardTitle(isDark).copyWith(fontSize: 12.5),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        first != null
                                            ? '${DateFormat('dd MMM • hh:mm a').format(first.scheduledAt)}${active.length > 1 ? "  (+${active.length - 1} more)" : ""}'
                                            : 'Tap to schedule your study task with alarm',
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppDesign.cardSubtitle.copyWith(fontSize: 10, height: 1.25),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                                  decoration: BoxDecoration(
                                    color: AppDesign.primary,
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.notifications_active_rounded, color: Colors.white, size: 13),
                                      SizedBox(width: 4),
                                      Text(
                                        'Set Alarm',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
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

              const SizedBox(height: 11),

              // ==================== 4. WEEKLY READING REPORT ====================
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: ReadingTrackerCard(refreshSignal: _readingRefreshSignal),
              ),

              const SizedBox(height: 11),

              // ==================== 5. VAULT, E BOOK, BRAIN GAMES, STUDY ANALYTICS (Exact 2x2) ====================
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _buildHomeFeaturePill(
                            icon: Icons.lock_rounded,
                            bgColor: AppDesign.purpleBg,
                            iconColor: AppDesign.primary,
                            title: 'Vault',
                            subtitle: 'Your Study Locker',
                            isDark: isDark,
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(builder: (_) => const DocumentVaultScreen()),
                              ).then((_) => _loadAssessmentData());
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _buildHomeFeaturePill(
                            icon: Icons.menu_book_rounded,
                            bgColor: const Color(0xFFE8FBF0),
                            iconColor: const Color(0xFF059669),
                            title: 'E Book',
                            subtitle: 'Read & Learn',
                            isDark: isDark,
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(builder: (_) => const EbookLibraryScreen()),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _buildHomeFeaturePill(
                            icon: Icons.sports_esports_rounded,
                            bgColor: const Color(0xFFFFF2E6),
                            iconColor: const Color(0xFFEA580C),
                            title: 'Brain Games',
                            subtitle: 'Play & Boost',
                            isDark: isDark,
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(builder: (_) => const BrainGamesHubScreen()),
                              );
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _buildHomeFeaturePill(
                            icon: Icons.style_rounded,
                            bgColor: const Color(0xFFEAF2FF),
                            iconColor: const Color(0xFF2563EB),
                            title: 'Flashcards',
                            subtitle: 'Revise & Memorize',
                            isDark: isDark,
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(builder: (_) => const FlashcardsScreen()),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 11),

              // ==================== 6. INSTANT STUDY ACTIONS (4-Column Single Row) ====================
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                decoration: AppDesign.cardDecoration(isDark),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.bolt_rounded, color: Colors.amber, size: 19),
                        const SizedBox(width: 6),
                        Text(
                          'Instant Study Actions',
                          style: AppDesign.sectionTitle(isDark),
                        ),
                      ],
                    ),
                    const SizedBox(height: 9),
                    Row(
                      children: [
                        Expanded(
                          child: _buildHomeActionSquare(
                            icon: Icons.play_arrow_rounded,
                            bgColor: const Color(0xFFE8FBF0),
                            iconColor: const Color(0xFF059669),
                            title: 'Practice Quiz',
                            subtitle: '10Q Mock Test',
                            isDark: isDark,
                            onTap: _allQuestions.isEmpty ? null : _showStartQuizDialog,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _buildHomeActionSquare(
                            icon: Icons.auto_awesome_rounded,
                            bgColor: AppDesign.purpleBg,
                            iconColor: AppDesign.primary,
                            title: 'AI Create Quiz',
                            subtitle: settingsState.canEdit ? 'Topic to Quiz' : 'Locked',
                            isDark: isDark,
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
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _buildHomeActionSquare(
                            icon: Icons.table_chart_rounded,
                            bgColor: const Color(0xFFEAF2FF),
                            iconColor: const Color(0xFF2563EB),
                            title: 'Import CSV',
                            subtitle: 'Question Bank',
                            isDark: isDark,
                            onTap: () {
                              Provider.of<StudyProvider>(context, listen: false).requestEduSpaceTab(1);
                              if (widget.onNavigateToTab != null) widget.onNavigateToTab!(1);
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _buildHomeActionSquare(
                            icon: Icons.chat_bubble_rounded,
                            bgColor: const Color(0xFFEFF6FF),
                            iconColor: const Color(0xFF2563EB),
                            title: 'Ask AI Tutor',
                            subtitle: 'Instant Doubts',
                            isDark: isDark,
                            onTap: () {
                              showDialog(
                                context: context,
                                builder: (_) => const AiAssistantModal(),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHomeFeaturePill({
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
      borderRadius: BorderRadius.circular(AppDesign.tileRadius),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
        decoration: BoxDecoration(
          color: isDark ? AppDesign.cardDark : bgColor,
          borderRadius: BorderRadius.circular(AppDesign.tileRadius),
          border: Border.all(
            color: isDark ? iconColor.withOpacity(0.25) : iconColor.withOpacity(0.14),
            width: 0.9,
          ),
          boxShadow: [
            BoxShadow(
              color: isDark ? Colors.black.withOpacity(0.18) : iconColor.withOpacity(0.06),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: iconColor.withOpacity(0.15),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, color: iconColor, size: 18),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppDesign.cardTitle(isDark).copyWith(fontSize: 12.5),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppDesign.cardSubtitle.copyWith(fontSize: 9.8),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, size: 17, color: iconColor),
          ],
        ),
      ),
    );
  }

  Widget _buildHomeActionSquare({
    required IconData icon,
    required Color bgColor,
    required Color iconColor,
    required String title,
    required String subtitle,
    required bool isDark,
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppDesign.innerRadius),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 9),
        decoration: BoxDecoration(
          color: isDark ? AppDesign.scaffoldDark : bgColor,
          borderRadius: BorderRadius.circular(AppDesign.innerRadius),
          border: Border.all(
            color: isDark ? iconColor.withOpacity(0.22) : iconColor.withOpacity(0.12),
            width: 0.9,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircleAvatar(
              radius: 14,
              backgroundColor: iconColor.withOpacity(0.15),
              child: Icon(icon, color: iconColor, size: 16),
            ),
            const SizedBox(height: 6),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: AppDesign.cardTitle(isDark).copyWith(fontSize: 10.2),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: AppDesign.cardSubtitle.copyWith(fontSize: 8.6),
            ),
          ],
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
