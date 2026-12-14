import 'dart:async';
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
import '../database/exam_reminder_repo.dart';
import '../widgets/reading_tracker_card.dart';
import '../widgets/exam_countdown_widget.dart';
import '../widgets/ai_quiz_modal.dart';
import '../widgets/master_control_section.dart';
import '../widgets/task_reminder_sheet.dart';
import '../widgets/app_logo.dart';
import '../services/task_reminder_service.dart';
import '../services/weather_service.dart';
import '../theme/app_design.dart';
import 'quiz_runner_screen.dart';
import 'document_vault_screen.dart';
import 'ebook_library_screen.dart';
import 'brain_games/brain_games_hub_screen.dart';
import 'flashcards_screen.dart';
import 'digi_profile_screen.dart';
import 'all_in_one_file_viewer_screen.dart';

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

class _DigiHomeScreenState extends State<DigiHomeScreen>
    with AutomaticKeepAliveClientMixin, WidgetsBindingObserver {
  final QuizRepo _quizRepo = QuizRepo();
  final ExamReminderRepo _examReminderRepo = ExamReminderRepo();

  List<QuizQuestion> _allQuestions = [];
  int _readingRefreshSignal = 0;
  WeatherSnapshot? _weather;
  bool _isWeatherLoading = false;
  DateTime? _lastWeatherResumeCheck;
  Timer? _clockTimer;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _clockTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      Provider.of<StudyProvider>(context, listen: false).loadInitialData();
      _loadAssessmentData();
      _loadWeather();
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      final now = DateTime.now();
      if (_lastWeatherResumeCheck == null ||
          now.difference(_lastWeatherResumeCheck!).inMinutes >= 2) {
        _lastWeatherResumeCheck = now;
        _loadWeather();
      }
    }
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

  void _showWeatherCityDialog() async {
    final searchCtrl = TextEditingController();
    final savedToken = await WeatherService.getWaqiToken();
    final tokenCtrl = TextEditingController(text: savedToken);
    if (!mounted) return;
    List<WeatherCityMatch> results = [];
    bool searching = false;
    bool showAqiApiConfig = false;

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
                  child: Text('Area Weather & AQI', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ),
                IconButton(
                  tooltip: 'Auto-detect Current Area',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.my_location_rounded, color: AppDesign.primary, size: 20),
                  onPressed: () async {
                    Navigator.pop(ctx);
                    if (mounted) setState(() => _isWeatherLoading = true);
                    final detected = await WeatherService.autoDetectAndReload();
                    if (mounted) {
                      setState(() {
                        if (detected != null) _weather = detected;
                        _isWeatherLoading = false;
                      });
                    }
                  },
                ),
                IconButton(
                  tooltip: 'Refresh',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.refresh_rounded, color: AppDesign.primary, size: 21),
                  onPressed: () async {
                    Navigator.pop(ctx);
                    await _loadWeather(forceRefresh: true);
                  },
                ),
              ],
            ),
            content: SizedBox(
              width: 315,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (w != null)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF5B3DF5), Color(0xFF7C3AED)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Icon(w.iconData, size: 34, color: Colors.amberAccent),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${w.temperatureC.round()}°C • ${w.conditionLabel}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15,
                                          color: Colors.white,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Row(
                                        children: [
                                          const Icon(Icons.location_on_rounded, size: 12, color: Colors.white70),
                                          const SizedBox(width: 3),
                                          Expanded(
                                            child: Text(
                                              w.city,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(fontSize: 11.5, color: Colors.white70),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.16),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Column(
                                    children: [
                                      Text(
                                        'AQI ${w.aqi ?? "--"}',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 13,
                                        ),
                                      ),
                                      Text(
                                        w.aqiStandard,
                                        style: const TextStyle(
                                          color: Colors.white70,
                                          fontSize: 8.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1.5),
                                        decoration: BoxDecoration(
                                          color: w.aqiColor,
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          w.aqiLabel,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.13),
                                borderRadius: BorderRadius.circular(11),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceAround,
                                children: [
                                  _buildWeatherStat('Feels', w.feelsLikeC != null ? '${w.feelsLikeC!.round()}°C' : '--'),
                                  _buildWeatherStat('Humidity', w.humidity != null ? '${w.humidity}%' : '--'),
                                  _buildWeatherStat('Wind', w.windSpeedKmh != null ? '${w.windSpeedKmh!.round()} km/h' : '--'),
                                  _buildWeatherStat('PM2.5', w.pm25 != null ? w.pm25!.toStringAsFixed(0) : '--'),
                                  _buildWeatherStat('PM10', w.pm10 != null ? w.pm10!.toStringAsFixed(0) : '--'),
                                ],
                              ),
                            ),
                            if (w.aqiSource.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  'Source: ${w.aqiSource}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 9.5, color: Colors.white70, fontWeight: FontWeight.w500),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    const SizedBox(height: 8),
                    InkWell(
                      onTap: () => setDlgState(() => showAqiApiConfig = !showAqiApiConfig),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                        decoration: BoxDecoration(
                          color: AppDesign.primary.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.air_rounded, size: 16, color: AppDesign.primary),
                            const SizedBox(width: 6),
                            const Expanded(
                              child: Text(
                                'Ground-Station AQI API (WAQI Token)',
                                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppDesign.primary),
                              ),
                            ),
                            Icon(
                              showAqiApiConfig ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                              size: 18,
                              color: AppDesign.primary,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (showAqiApiConfig) ...[
                      const SizedBox(height: 8),
                      TextField(
                        controller: tokenCtrl,
                        decoration: InputDecoration(
                          labelText: 'WAQI API Token (aqicn.org)',
                          hintText: 'Paste free token for live CPCB station AQI',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          isDense: true,
                          helperText: 'Leave blank for 24h-averaged Open-Meteo AQI',
                          helperStyle: const TextStyle(fontSize: 10),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Align(
                        alignment: Alignment.centerRight,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppDesign.primary,
                            foregroundColor: Colors.white,
                            visualDensity: VisualDensity.compact,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          icon: const Icon(Icons.save_rounded, size: 14),
                          label: const Text('Save & Refresh AQI', style: TextStyle(fontSize: 11.5)),
                          onPressed: () async {
                            await WeatherService.setWaqiToken(tokenCtrl.text);
                            if (ctx.mounted) Navigator.pop(ctx);
                            await _loadWeather(forceRefresh: true);
                          },
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppDesign.primary,
                          side: BorderSide(color: AppDesign.primary.withOpacity(0.35)),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                        ),
                        icon: const Icon(Icons.my_location_rounded, size: 16),
                        label: const Text(
                          'Auto-Detect Current Location',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                        ),
                        onPressed: () async {
                          Navigator.pop(ctx);
                          if (mounted) setState(() => _isWeatherLoading = true);
                          final detected = await WeatherService.autoDetectAndReload();
                          if (mounted) {
                            setState(() {
                              if (detected != null) _weather = detected;
                              _isWeatherLoading = false;
                            });
                          }
                        },
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: searchCtrl,
                      decoration: InputDecoration(
                        labelText: 'Search Area / City',
                        hintText: 'e.g. Delhi, Lucknow, Mumbai, Patna',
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
                        constraints: const BoxConstraints(maxHeight: 160),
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
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
            ],
          );
        },
      ),
    );
  }

  Widget _buildWeatherStat(String label, String value) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 9.5, color: Colors.white70, fontWeight: FontWeight.w500),
        ),
        const SizedBox(height: 1),
        Text(
          value,
          style: const TextStyle(fontSize: 11.5, color: Colors.white, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }

  Future<void> _loadAssessmentData() async {
    final questions = await _quizRepo.getAllQuestions();
    if (mounted) {
      setState(() {
        _allQuestions = questions;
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
    final hour = DateTime.now().hour;
    final greetingPrefix = hour < 12
        ? 'Good Morning'
        : hour < 17
            ? 'Good Afternoon'
            : 'Good Evening';
    final w = _weather;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF3F1FF),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: isDark
                ? const [Color(0xFF0F172A), Color(0xFF141D33)]
                : const [Color(0xFFE7E4FF), Color(0xFFF2F0FF), Color(0xFFF8F7FF)],
          ),
        ),
        child: RefreshIndicator(
          onRefresh: () async {
            await Provider.of<StudyProvider>(context, listen: false).loadInitialData();
            await _loadAssessmentData();
            await _loadWeather(forceRefresh: true);
            if (mounted) setState(() => _readingRefreshSignal++);
          },
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 4, 14, 6),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SizedBox(height: 4),
                          // ==================== 1. TOP HEADER BAR ====================
                          MediaQuery.withClampedTextScaling(
                            minScaleFactor: 0.90,
                            maxScaleFactor: 1.05,
                            child: Row(
                            children: [
                              if (widget.onOpenDrawer != null) ...[
                                InkWell(
                                  onTap: widget.onOpenDrawer,
                                  borderRadius: BorderRadius.circular(10),
                                  child: Padding(
                                    padding: const EdgeInsets.all(4),
                                    child: Icon(
                                      Icons.menu_rounded,
                                      color: isDark ? Colors.white : AppDesign.textPrimaryLight,
                                      size: 21,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 5),
                              ],
                              const AppLogo(size: 30),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'SmartDesk',
                                      style: AppDesign.appTitle(isDark).copyWith(fontSize: 16.5, height: 1.1),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const Text(
                                      'SMART STUDY WORKSPACE',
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
                              // Top Location Pill (e.g. 📍 Delhi)
                              InkWell(
                                onTap: _showWeatherCityDialog,
                                borderRadius: BorderRadius.circular(18),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: isDark ? AppDesign.cardDark : Colors.white,
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(
                                      color: isDark ? Colors.white10 : AppDesign.borderLight,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(0.04),
                                        blurRadius: 6,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (_isWeatherLoading && w == null)
                                        const SizedBox(
                                          width: 12,
                                          height: 12,
                                          child: CircularProgressIndicator(strokeWidth: 1.8, color: AppDesign.primary),
                                        )
                                      else
                                        const Icon(
                                          Icons.location_on_rounded,
                                          size: 14,
                                          color: AppDesign.primary,
                                        ),
                                      const SizedBox(width: 3),
                                      ConstrainedBox(
                                        constraints: const BoxConstraints(maxWidth: 74),
                                        child: Text(
                                          w?.city ?? 'Delhi',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11.2,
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
                                    borderRadius: BorderRadius.circular(16),
                                    child: Container(
                                      padding: const EdgeInsets.all(6.5),
                                      decoration: BoxDecoration(
                                        color: isDark ? AppDesign.cardDark : Colors.white,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: isDark ? Colors.white10 : AppDesign.borderLight,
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
                                            color: isDark ? Colors.white : AppDesign.textPrimaryLight,
                                            size: 19,
                                          ),
                                          if (count > 0)
                                            Positioned(
                                              top: -4,
                                              right: -4,
                                              child: Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0.5),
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
                              // Profile Avatar
                              InkWell(
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(builder: (_) => const DigiProfileScreen()),
                                  );
                                },
                                child: CircleAvatar(
                                  radius: 15.5,
                                  backgroundColor: AppDesign.primarySoft,
                                  child: (settingsState.pic.isNotEmpty && !kIsWeb)
                                      ? ClipOval(
                                          child: Image.file(
                                            File(settingsState.pic),
                                            width: 31,
                                            height: 31,
                                            fit: BoxFit.cover,
                                            cacheWidth: 96,
                                            errorBuilder: (_, __, ___) => Text(
                                              userName.isNotEmpty ? userName[0].toUpperCase() : 'M',
                                              style: const TextStyle(
                                                color: AppDesign.primary,
                                                fontWeight: FontWeight.bold,
                                                fontSize: 13,
                                              ),
                                            ),
                                          ),
                                        )
                                      : Text(
                                          userName.isNotEmpty ? userName[0].toUpperCase() : 'M',
                                          style: const TextStyle(
                                            color: AppDesign.primary,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13,
                                          ),
                                        ),
                                ),
                              ),
                            ],
                          ),
                          ),

                          const SizedBox(height: 5),

                          // ==================== 2. WEATHER + DATE/TIME + AQI + GREETING HERO BANNER ====================
                          MediaQuery.withClampedTextScaling(
                            minScaleFactor: 0.90,
                            maxScaleFactor: 1.05,
                            child: Container(
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [Color(0xFF4F46E5), Color(0xFF6D28D9), Color(0xFF8B5CF6)],
                                  begin: Alignment.centerLeft,
                                  end: Alignment.centerRight,
                                ),
                                borderRadius: BorderRadius.circular(16),
                                boxShadow: [
                                  BoxShadow(
                                    color: AppDesign.primary.withOpacity(0.24),
                                    blurRadius: 10,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(16),
                                child: Stack(
                                  children: [
                                    Positioned.fill(
                                      child: CustomPaint(painter: _HeroSkylinePainter()),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.fromLTRB(10, 7, 10, 7),
                                      child: Row(
                                        children: [
                                          // 1. Left: Weather Icon + Temp + Area
                                          InkWell(
                                            onTap: _showWeatherCityDialog,
                                            borderRadius: BorderRadius.circular(10),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                _buildBannerWeatherIcon(w),
                                                const SizedBox(width: 6),
                                                Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    FittedBox(
                                                      fit: BoxFit.scaleDown,
                                                      child: Text(
                                                        w != null ? '${w.temperatureC.round()}°C' : '--°C',
                                                        style: const TextStyle(
                                                          color: Colors.white,
                                                          fontSize: 17,
                                                          fontWeight: FontWeight.w800,
                                                          height: 1.05,
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(height: 2),
                                                    Row(
                                                      mainAxisSize: MainAxisSize.min,
                                                      children: [
                                                        const Icon(Icons.location_on_rounded, size: 9.5, color: Colors.white70),
                                                        const SizedBox(width: 2),
                                                        ConstrainedBox(
                                                          constraints: const BoxConstraints(maxWidth: 56),
                                                          child: Text(
                                                            w?.city ?? 'Delhi',
                                                            maxLines: 1,
                                                            overflow: TextOverflow.ellipsis,
                                                            style: const TextStyle(
                                                              color: Colors.white,
                                                              fontSize: 9.5,
                                                              fontWeight: FontWeight.w600,
                                                            ),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          ),

                                          Container(
                                            width: 1,
                                            height: 36,
                                            margin: const EdgeInsets.symmetric(horizontal: 7),
                                            color: Colors.white.withOpacity(0.24),
                                          ),

                                          // 2. Date + Live Time (Tap to open Study Calendar)
                                          InkWell(
                                            onTap: _showStudyCalendarSheet,
                                            borderRadius: BorderRadius.circular(10),
                                            child: Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
                                              decoration: BoxDecoration(
                                                color: Colors.white.withOpacity(0.10),
                                                borderRadius: BorderRadius.circular(10),
                                              ),
                                              child: FittedBox(
                                                fit: BoxFit.scaleDown,
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    Row(
                                                      mainAxisSize: MainAxisSize.min,
                                                      children: [
                                                        const Icon(Icons.calendar_today_rounded, size: 10.5, color: Colors.white70),
                                                        const SizedBox(width: 4),
                                                        Text(
                                                          DateFormat('MMM d, yyyy').format(DateTime.now()),
                                                          style: const TextStyle(
                                                            color: Colors.white,
                                                            fontSize: 9.5,
                                                            fontWeight: FontWeight.w600,
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                    const SizedBox(height: 4),
                                                    Row(
                                                      mainAxisSize: MainAxisSize.min,
                                                      children: [
                                                        const Icon(Icons.access_time_rounded, size: 10.5, color: Colors.white70),
                                                        const SizedBox(width: 4),
                                                        Text(
                                                          DateFormat('hh:mm a').format(DateTime.now()),
                                                          style: const TextStyle(
                                                            color: Colors.white,
                                                            fontSize: 10.5,
                                                            fontWeight: FontWeight.w700,
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),

                                          Container(
                                            width: 1,
                                            height: 36,
                                            margin: const EdgeInsets.symmetric(horizontal: 7),
                                            color: Colors.white.withOpacity(0.24),
                                          ),

                                          // 3. Area AQI + Status Badge
                                          InkWell(
                                            onTap: _showWeatherCityDialog,
                                            borderRadius: BorderRadius.circular(10),
                                            child: FittedBox(
                                              fit: BoxFit.scaleDown,
                                              child: Column(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  const Text(
                                                    'AQI',
                                                    style: TextStyle(
                                                      color: Colors.white70,
                                                      fontSize: 9.2,
                                                      fontWeight: FontWeight.w700,
                                                    ),
                                                  ),
                                                  Text(
                                                    w != null && w.aqi != null ? '${w.aqi}' : '--',
                                                    style: const TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 15.5,
                                                      fontWeight: FontWeight.w800,
                                                      height: 1.05,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Container(
                                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                                    decoration: BoxDecoration(
                                                      color: w?.aqiColor ?? const Color(0xFF22C55E),
                                                      borderRadius: BorderRadius.circular(9),
                                                    ),
                                                    child: Text(
                                                      w != null && w.aqi != null ? w.aqiLabel : '...',
                                                      style: const TextStyle(
                                                        color: Colors.white,
                                                        fontSize: 8.0,
                                                        fontWeight: FontWeight.w800,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),

                                          Container(
                                            width: 1,
                                            height: 36,
                                            margin: const EdgeInsets.symmetric(horizontal: 7),
                                            color: Colors.white.withOpacity(0.24),
                                          ),

                                          // 4. Right: Greeting + User Name
                                          Expanded(
                                            child: InkWell(
                                              onTap: () {
                                                Navigator.push(
                                                  context,
                                                  MaterialPageRoute(builder: (_) => const DigiProfileScreen()),
                                                );
                                              },
                                              borderRadius: BorderRadius.circular(10),
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Text(
                                                    '$greetingPrefix,',
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 10.8,
                                                      fontWeight: FontWeight.w600,
                                                      fontStyle: FontStyle.italic,
                                                      height: 1.15,
                                                    ),
                                                  ),
                                                  Text(
                                                    '$userName! 👋',
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 12.0,
                                                      fontWeight: FontWeight.w800,
                                                      fontStyle: FontStyle.italic,
                                                      height: 1.2,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(height: 5),

                          // ==================== 3. SET TARGET EXAM CARD ====================
                          Container(
                            padding: const EdgeInsets.fromLTRB(12, 7, 12, 7),
                            decoration: AppDesign.cardDecoration(isDark),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Row(
                                      children: [
                                        const Icon(Icons.track_changes_rounded, color: AppDesign.primary, size: 16),
                                        const SizedBox(width: 6),
                                        Text(
                                          'Set Target Exam',
                                          style: AppDesign.sectionTitle(isDark).copyWith(fontSize: 13.2),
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
                                          Text('See All', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: AppDesign.primary)),
                                          SizedBox(width: 2),
                                          Icon(Icons.arrow_forward_rounded, size: 12, color: AppDesign.primary),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 5),
                                const ExamCountdownWidget(compact: true),
                              ],
                            ),
                          ),

                          const SizedBox(height: 5),

                          // ==================== 5. REMINDER CARD ====================
                          AnimatedBuilder(
                            animation: TaskReminderService.instance,
                            builder: (context, _) {
                              final active = TaskReminderService.instance.reminders.where((r) => !r.isCompleted).toList();
                              final first = active.isNotEmpty ? active.first : null;
                              final badgeDate = first?.scheduledAt ?? DateTime.now();
                              return Container(
                                padding: const EdgeInsets.fromLTRB(12, 7, 12, 7),
                                decoration: AppDesign.cardDecoration(isDark),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Row(
                                      children: [
                                        const Icon(Icons.notifications_rounded, color: AppDesign.primary, size: 16),
                                        const SizedBox(width: 6),
                                        Text(
                                          'Reminder',
                                          style: AppDesign.sectionTitle(isDark).copyWith(fontSize: 13.2),
                                        ),
                                        const Spacer(),
                                        InkWell(
                                          onTap: () => showTaskReminderSheet(context),
                                          child: const Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text('See All', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: AppDesign.primary)),
                                              SizedBox(width: 2),
                                              Icon(Icons.arrow_forward_rounded, size: 12, color: AppDesign.primary),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 5),
                                    InkWell(
                                      onTap: () => showTaskReminderSheet(context),
                                      borderRadius: BorderRadius.circular(AppDesign.innerRadius),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                                        decoration: AppDesign.innerBoxDecoration(isDark),
                                        child: Row(
                                          children: [
                                            Container(
                                              width: 38,
                                              height: 38,
                                              decoration: BoxDecoration(
                                                color: isDark ? const Color(0xFF312E81) : AppDesign.primarySoft,
                                                borderRadius: BorderRadius.circular(10),
                                              ),
                                              child: Column(
                                                mainAxisAlignment: MainAxisAlignment.center,
                                                children: [
                                                  Text(
                                                    DateFormat('MMM').format(badgeDate).toUpperCase(),
                                                    style: const TextStyle(fontSize: 8.2, fontWeight: FontWeight.w700, color: AppDesign.primary),
                                                  ),
                                                  Text(
                                                    DateFormat('dd').format(badgeDate),
                                                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppDesign.primary, height: 1.05),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const SizedBox(width: 9),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Row(
                                                    children: [
                                                      const Icon(Icons.alarm_rounded, size: 12.5, color: AppDesign.textSecondary),
                                                      const SizedBox(width: 4),
                                                      Expanded(
                                                        child: Text(
                                                          first != null ? first.title : 'Set Task Reminder & AI Alarm',
                                                          maxLines: 1,
                                                          overflow: TextOverflow.ellipsis,
                                                          style: AppDesign.cardTitle(isDark).copyWith(fontSize: 12),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                  const SizedBox(height: 1.5),
                                                  Row(
                                                    children: [
                                                      const Icon(Icons.access_time_rounded, size: 10.5, color: AppDesign.textSecondary),
                                                      const SizedBox(width: 4),
                                                      Expanded(
                                                        child: Text(
                                                          first != null
                                                              ? '${DateFormat('dd MMM • hh:mm a').format(first.scheduledAt)}${active.length > 1 ? " (+${active.length - 1})" : ""}'
                                                              : 'Tap to schedule your study task with alarm',
                                                          maxLines: 1,
                                                          overflow: TextOverflow.ellipsis,
                                                          style: AppDesign.cardSubtitle.copyWith(fontSize: 9.5),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5.5),
                                              decoration: BoxDecoration(
                                                gradient: const LinearGradient(
                                                  colors: [AppDesign.primary, AppDesign.primaryLight],
                                                ),
                                                borderRadius: BorderRadius.circular(16),
                                              ),
                                              child: const Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(Icons.notifications_active_rounded, color: Colors.white, size: 12),
                                                  SizedBox(width: 4),
                                                  Text(
                                                    'Set Alarm',
                                                    style: TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 10,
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

                          const SizedBox(height: 5),

                          // ==================== 6. WEEKLY READING REPORT ====================
                          ReadingTrackerCard(
                            refreshSignal: _readingRefreshSignal,
                            showCurrentlyReading: false,
                            compact: true,
                          ),

                          const SizedBox(height: 5),

                          // ==================== 7. VAULT, E BOOK, BRAIN GAMES, FLASHCARDS (2x2) ====================
                          Column(
                            mainAxisSize: MainAxisSize.min,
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
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: _buildHomeFeaturePill(
                                      icon: Icons.menu_book_rounded,
                                      bgColor: AppDesign.greenBg,
                                      iconColor: AppDesign.greenAccent,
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
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  Expanded(
                                    child: _buildHomeFeaturePill(
                                      icon: Icons.sports_esports_rounded,
                                      bgColor: AppDesign.orangeBg,
                                      iconColor: AppDesign.orangeAccent,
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
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: _buildHomeFeaturePill(
                                      icon: Icons.style_rounded,
                                      bgColor: AppDesign.blueBg,
                                      iconColor: AppDesign.blueAccent,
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

                          const SizedBox(height: 5),

                          // ==================== 8. INSTANT STUDY ACTIONS (4-Column Single Row) ====================
                          Container(
                            padding: const EdgeInsets.fromLTRB(12, 7, 12, 7),
                            decoration: AppDesign.cardDecoration(isDark),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Row(
                                  children: [
                                    const Icon(Icons.bolt_rounded, color: Colors.amber, size: 17),
                                    const SizedBox(width: 5),
                                    Text(
                                      'Instant Study Actions',
                                      style: AppDesign.sectionTitle(isDark).copyWith(fontSize: 13.2),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    Expanded(
                                      child: _buildHomeActionSquare(
                                        icon: Icons.play_arrow_rounded,
                                        bgColor: AppDesign.greenBg,
                                        iconColor: AppDesign.greenAccent,
                                        title: 'Practice Quiz',
                                        subtitle: '10Q Mock Test',
                                        isDark: isDark,
                                        onTap: _allQuestions.isEmpty ? null : _showStartQuizDialog,
                                      ),
                                    ),
                                    const SizedBox(width: 7),
                                    Expanded(
                                      child: _buildHomeActionSquare(
                                        icon: Icons.auto_awesome_rounded,
                                        bgColor: AppDesign.purpleBg,
                                        iconColor: AppDesign.primary,
                                        title: 'AI Create Quiz',
                                        subtitle: settingsState.canEdit ? 'Topic to Quiz' : 'Locked',
                                        isDark: isDark,
                                        isLocked: !settingsState.canEdit,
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
                                    const SizedBox(width: 7),
                                    Expanded(
                                      child: _buildHomeActionSquare(
                                        icon: Icons.account_balance_rounded,
                                        bgColor: AppDesign.blueBg,
                                        iconColor: AppDesign.blueAccent,
                                        title: 'Import CSV',
                                        subtitle: 'Question Bank',
                                        isDark: isDark,
                                        onTap: () {
                                          Provider.of<StudyProvider>(context, listen: false).requestEduSpaceTab(1);
                                          if (widget.onNavigateToTab != null) widget.onNavigateToTab!(1);
                                        },
                                      ),
                                    ),
                                    const SizedBox(width: 7),
                                    Expanded(
                                      child: _buildHomeActionSquare(
                                        icon: Icons.file_present_rounded,
                                        bgColor: AppDesign.orangeBg,
                                        iconColor: AppDesign.orangeAccent,
                                        title: 'File Viewer',
                                        subtitle: 'PDF, XLS, PPT, DOC',
                                        isDark: isDark,
                                        customIconWidget: _buildFourFileFormatIcons(),
                                        onTap: () {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(builder: (_) => const AllInOneFileViewerScreen()),
                                          );
                                        },
                                      ),
                                    ),
                                  ],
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
            },
          ),
        ),
      ),
    );
  }

  Widget _buildBannerWeatherIcon(WeatherSnapshot? w) {
    if (w == null || (w.weatherCode <= 3 && w.isDay)) {
      return SizedBox(
        width: 32,
        height: 28,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            const Positioned(
              top: 0,
              left: 2,
              child: Icon(Icons.wb_sunny_rounded, color: Color(0xFFFBBF24), size: 22),
            ),
            Positioned(
              bottom: 0,
              right: 0,
              child: Icon(Icons.cloud_rounded, color: Colors.white.withOpacity(0.95), size: 19),
            ),
          ],
        ),
      );
    }
    return Icon(w.iconData, color: Colors.amberAccent, size: 26);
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
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6.5),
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
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: iconColor.withOpacity(0.16),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: iconColor, size: 16),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppDesign.cardTitle(isDark).copyWith(fontSize: 12),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppDesign.cardSubtitle.copyWith(fontSize: 9.2),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, size: 16, color: iconColor),
          ],
        ),
      ),
    );
  }

  Widget _buildFourFileFormatIcons() {
    Widget miniBadge(String label, Color color) {
      return Container(
        width: 12,
        height: 12,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(3.5),
        ),
        child: Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 6.2,
            fontWeight: FontWeight.w900,
            height: 1.0,
          ),
        ),
      );
    }

    return SizedBox(
      width: 26,
      height: 25,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              miniBadge('P', const Color(0xFFEF4444)), // PDF
              const SizedBox(width: 2),
              miniBadge('X', const Color(0xFF10B981)), // Excel
            ],
          ),
          const SizedBox(height: 1.5),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              miniBadge('S', const Color(0xFFF97316)), // PPT / Slides
              const SizedBox(width: 2),
              miniBadge('W', const Color(0xFF2563EB)), // Word / DOC
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _showStudyCalendarSheet() async {
    final exams = await _examReminderRepo.getAllReminders();
    if (!mounted) return;
    DateTime selectedDay = DateTime.now();

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final isDark = Theme.of(ctx).brightness == Brightness.dark;
          final reminders = TaskReminderService.instance.reminders;
          final selectedKey = DateFormat('yyyy-MM-dd').format(selectedDay);

          final dayReminders = reminders.where((r) {
            return DateFormat('yyyy-MM-dd').format(r.scheduledAt) == selectedKey;
          }).toList();
          final dayExams = exams.where((e) => e.examDate.trim() == selectedKey).toList();

          return Container(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.85),
            decoration: BoxDecoration(
              color: isDark ? AppDesign.cardDark : Colors.white,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            ),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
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
                const SizedBox(height: 12),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppDesign.primary.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.calendar_month_rounded, color: AppDesign.primary, size: 20),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Study Calendar',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                          ),
                          Text(
                            DateFormat('EEEE, dd MMM yyyy').format(selectedDay),
                            style: const TextStyle(fontSize: 11.5, color: AppDesign.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: () => setSheetState(() => selectedDay = DateTime.now()),
                      child: const Text('Today', style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            color: isDark ? AppDesign.scaffoldDark : AppDesign.scaffoldLight,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: isDark ? Colors.white10 : AppDesign.borderLight),
                          ),
                          child: CalendarDatePicker(
                            initialDate: selectedDay,
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2035),
                            onDateChanged: (d) => setSheetState(() => selectedDay = d),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Schedule on ${DateFormat('dd MMM').format(selectedDay)}',
                              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
                            ),
                            TextButton.icon(
                              onPressed: () {
                                Navigator.pop(ctx);
                                showTaskReminderSheet(context);
                              },
                              icon: const Icon(Icons.add_alarm_rounded, size: 16),
                              label: const Text('Manage Reminders', style: TextStyle(fontSize: 12)),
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
                              style: TextStyle(fontSize: 12, color: AppDesign.textSecondary),
                            ),
                          )
                        else ...[
                          ...dayExams.map((e) => ListTile(
                                dense: true,
                                leading: const CircleAvatar(
                                  radius: 15,
                                  backgroundColor: Color(0xFFEDE9FE),
                                  child: Icon(Icons.track_changes_rounded, size: 16, color: AppDesign.primary),
                                ),
                                title: Text(e.title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                                subtitle: Text('Target Exam • ${e.category}', style: const TextStyle(fontSize: 11)),
                              )),
                          ...dayReminders.map((r) => ListTile(
                                dense: true,
                                leading: const CircleAvatar(
                                  radius: 15,
                                  backgroundColor: Color(0xFFFFEDD5),
                                  child: Icon(Icons.alarm_rounded, size: 16, color: Color(0xFFEA580C)),
                                ),
                                title: Text(r.title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                                subtitle: Text(
                                  DateFormat('hh:mm a').format(r.scheduledAt),
                                  style: const TextStyle(fontSize: 11),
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
    bool isLocked = false,
    Widget? customIconWidget,
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppDesign.innerRadius),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 6),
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
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                customIconWidget ??
                    CircleAvatar(
                      radius: 12.5,
                      backgroundColor: iconColor.withOpacity(0.15),
                      child: Icon(icon, color: iconColor, size: 14),
                    ),
                if (isLocked)
                  Positioned(
                    right: -3,
                    bottom: -2,
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: AppDesign.primary,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 1),
                      ),
                      child: const Icon(Icons.lock_rounded, size: 7.5, color: Colors.white),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4.5),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: AppDesign.cardTitle(isDark).copyWith(fontSize: 9.8),
            ),
            const SizedBox(height: 1.5),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: AppDesign.cardSubtitle.copyWith(fontSize: 8.2),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroSkylinePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withOpacity(0.14)
      ..style = PaintingStyle.fill;

    // Subtle India Gate / Arch monument silhouette on right side
    final double w = size.width;
    final double h = size.height;
    final double monumentW = 46;
    final double left = w - monumentW - 10;

    final path = Path()
      ..moveTo(left, h)
      ..lineTo(left + 4, h * 0.25)
      ..lineTo(left + 10, h * 0.16)
      ..lineTo(left + monumentW - 10, h * 0.16)
      ..lineTo(left + monumentW - 4, h * 0.25)
      ..lineTo(left + monumentW, h)
      ..lineTo(left + monumentW * 0.68, h)
      ..lineTo(left + monumentW * 0.68, h * 0.58)
      ..arcToPoint(
        Offset(left + monumentW * 0.32, h * 0.58),
        radius: const Radius.circular(10),
        clockwise: false,
      )
      ..lineTo(left + monumentW * 0.32, h)
      ..close();

    canvas.drawPath(path, paint);

    // Subtle soft glow highlight at top-left
    canvas.drawCircle(
      Offset(w * 0.12, h * 0.15),
      26,
      Paint()..color = Colors.white.withOpacity(0.06),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
