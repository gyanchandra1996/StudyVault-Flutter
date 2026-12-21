import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/pdf_document.dart';
import '../l10n/l10n_ext.dart';
import '../providers/study_provider.dart';
import '../providers/settings_provider.dart';
import '../database/exam_reminder_repo.dart';
import '../widgets/reading_tracker_card.dart';
import '../widgets/exam_countdown_widget.dart';
import '../widgets/ai_quiz_modal.dart';
import '../widgets/audio_recorder_sheet.dart';
import '../widgets/master_control_section.dart';
import '../widgets/task_reminder_sheet.dart';
import '../widgets/study_calendar_sheet.dart';
import '../widgets/syllabus_tracker_modal.dart';
import '../widgets/study_utility_tools_dialogs.dart';
import '../widgets/cloudy_hero_banner.dart';
import '../services/alarm_service.dart';
import '../services/continue_reading_service.dart';
import '../services/task_reminder_service.dart';
import '../services/weather_service.dart';
import '../theme/app_design.dart';
import 'continue_reading_screen.dart';
import 'document_vault_screen.dart';
import 'ebook_library_screen.dart';
import 'brain_games/brain_games_hub_screen.dart';
import 'brain_games/reasoning_zone_screen.dart';
import 'stopwatch_screen.dart';
import 'flashcards_screen.dart';
import 'digi_profile_screen.dart';
import 'all_in_one_file_viewer_screen.dart';
import 'qr_scanner_screen.dart';

class DigiHomeScreen extends StatefulWidget {
  final Function(int)? onNavigateToTab;
  final VoidCallback? onTriggerPip;
  final VoidCallback? onOpenDrawer;

  const DigiHomeScreen({
    super.key,
    this.onNavigateToTab,
    this.onTriggerPip,
    this.onOpenDrawer,
  });

  @override
  State<DigiHomeScreen> createState() => _DigiHomeScreenState();
}

class _DigiHomeScreenState extends State<DigiHomeScreen>
    with AutomaticKeepAliveClientMixin, WidgetsBindingObserver {
  final ExamReminderRepo _examReminderRepo = ExamReminderRepo();

  int _readingRefreshSignal = 0;
  WeatherSnapshot? _weather;
  bool _isWeatherLoading = false;
  DateTime? _lastWeatherResumeCheck;
  Timer? _clockTimer;
  final ValueNotifier<int> _clockTick = ValueNotifier<int>(0);

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _clockTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) _clockTick.value++;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      Provider.of<StudyProvider>(context, listen: false).loadInitialData();
      TaskReminderService.instance.initialize();
      AlarmService.instance.initialize();
      ContinueReadingService.instance.refresh();
      _loadWeather();
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _clockTick.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      ContinueReadingService.instance.refresh();
      TaskReminderService.instance.reloadFromDb();
      AlarmService.instance.reloadFromDb();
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
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            title: Row(
              children: [
                Icon(w?.iconData ?? Icons.wb_sunny_rounded,
                    color: w?.iconColor ?? Colors.amber),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text('Area Weather & AQI',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ),
                IconButton(
                  tooltip: 'Auto-detect Current Area',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.my_location_rounded,
                      color: AppDesign.primary, size: 20),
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
                  icon: const Icon(Icons.refresh_rounded,
                      color: AppDesign.primary, size: 21),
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
                                Icon(w.iconData,
                                    size: 34, color: Colors.amberAccent),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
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
                                          const Icon(Icons.location_on_rounded,
                                              size: 12, color: Colors.white70),
                                          const SizedBox(width: 3),
                                          Expanded(
                                            child: Text(
                                              w.city,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                  fontSize: 11.5,
                                                  color: Colors.white70),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 6),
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
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 7, vertical: 1.5),
                                        decoration: BoxDecoration(
                                          color: w.aqiColor,
                                          borderRadius:
                                              BorderRadius.circular(8),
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
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 7),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.13),
                                borderRadius: BorderRadius.circular(11),
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceAround,
                                children: [
                                  _buildWeatherStat(
                                      'Feels',
                                      w.feelsLikeC != null
                                          ? '${w.feelsLikeC!.round()}°C'
                                          : '--'),
                                  _buildWeatherStat(
                                      'Humidity',
                                      w.humidity != null
                                          ? '${w.humidity}%'
                                          : '--'),
                                  _buildWeatherStat(
                                      'Wind',
                                      w.windSpeedKmh != null
                                          ? '${w.windSpeedKmh!.round()} km/h'
                                          : '--'),
                                  _buildWeatherStat(
                                      'PM2.5',
                                      w.pm25 != null
                                          ? w.pm25!.toStringAsFixed(0)
                                          : '--'),
                                  _buildWeatherStat(
                                      'PM10',
                                      w.pm10 != null
                                          ? w.pm10!.toStringAsFixed(0)
                                          : '--'),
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
                                  style: const TextStyle(
                                      fontSize: 9.5,
                                      color: Colors.white70,
                                      fontWeight: FontWeight.w500),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    const SizedBox(height: 8),
                    InkWell(
                      onTap: () => setDlgState(
                          () => showAqiApiConfig = !showAqiApiConfig),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 7),
                        decoration: BoxDecoration(
                          color: AppDesign.primary.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.air_rounded,
                                size: 16, color: AppDesign.primary),
                            const SizedBox(width: 6),
                            const Expanded(
                              child: Text(
                                'Ground-Station AQI API (WAQI Token)',
                                style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppDesign.primary),
                              ),
                            ),
                            Icon(
                              showAqiApiConfig
                                  ? Icons.expand_less_rounded
                                  : Icons.expand_more_rounded,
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
                          hintText:
                              'Paste free token for live CPCB station AQI',
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12)),
                          isDense: true,
                          helperText:
                              'Leave blank for 24h-averaged Open-Meteo AQI',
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
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10)),
                          ),
                          icon: const Icon(Icons.save_rounded, size: 14),
                          label: const Text('Save & Refresh AQI',
                              style: TextStyle(fontSize: 11.5)),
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
                          side: BorderSide(
                              color: AppDesign.primary.withOpacity(0.35)),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                        ),
                        icon: const Icon(Icons.my_location_rounded, size: 16),
                        label: const Text(
                          'Auto-Detect Current Location',
                          style: TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w700),
                        ),
                        onPressed: () async {
                          Navigator.pop(ctx);
                          if (mounted) setState(() => _isWeatherLoading = true);
                          final detected =
                              await WeatherService.autoDetectAndReload();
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
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                        isDense: true,
                        suffixIcon: IconButton(
                          icon: const Icon(Icons.search_rounded),
                          onPressed: () async {
                            setDlgState(() => searching = true);
                            final list = await WeatherService.searchCities(
                                searchCtrl.text);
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
                              leading: const Icon(Icons.location_on_outlined,
                                  size: 18, color: AppDesign.primary),
                              title: Text(city.displayLabel,
                                  style: const TextStyle(fontSize: 12.5)),
                              onTap: () async {
                                Navigator.pop(ctx);
                                if (mounted) {
                                  setState(() => _isWeatherLoading = true);
                                }
                                final updated = await WeatherService
                                    .fetchAndSaveForLocation(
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
              TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Close')),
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
          style: const TextStyle(
              fontSize: 9.5,
              color: Colors.white70,
              fontWeight: FontWeight.w500),
        ),
        const SizedBox(height: 1),
        Text(
          value,
          style: const TextStyle(
              fontSize: 11.5, color: Colors.white, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }

  Future<void> _loadAssessmentData() async {
    await Provider.of<StudyProvider>(context, listen: false).loadInitialData();
    await ContinueReadingService.instance.refresh();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l10n = context.l10n;
    final studyState = context.select<StudyProvider,
        ({List<PdfDocument> recentPdfs, int? selectedExamId})>(
      (s) => (recentPdfs: s.recentPdfs, selectedExamId: s.selectedExam?.id),
    );
    final settingsState = context.select<
        SettingsProvider,
        ({
          String name,
          String pic,
          bool isEditMode,
          bool canEdit,
          String appLocaleCode
        })>(
      (s) => (
        name: s.userProfile.name,
        pic: s.userProfile.profilePicturePath,
        isEditMode: s.isEditMode,
        canEdit: s.canEdit,
        appLocaleCode: s.appLocaleCode,
      ),
    );
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final userName =
        settingsState.name.isNotEmpty ? settingsState.name : 'Scholar';
    final hour = DateTime.now().hour;
    final greetingPrefix = hour < 12
        ? l10n.goodMorning
        : hour < 17
            ? l10n.goodAfternoon
            : l10n.goodEvening;
    final w = _weather;

    return Scaffold(
      backgroundColor:
          isDark ? AppDesign.scaffoldDark : AppDesign.scaffoldLight,
      body: SmartDeskBackdrop(
        forceDark: isDark,
        child: RefreshIndicator(
          onRefresh: () async {
            await Provider.of<StudyProvider>(context, listen: false)
                .loadInitialData();
            await ContinueReadingService.instance.refresh();
            await TaskReminderService.instance.reloadFromDb();
            await AlarmService.instance.reloadFromDb();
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
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // ==================== 1. TOP HEADER BAR ====================
                        Padding(
                          padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
                          child: MediaQuery.withClampedTextScaling(
                            minScaleFactor: 0.90,
                            maxScaleFactor: 1.02,
                            child: Row(
                              children: [
                                if (widget.onOpenDrawer != null) ...[
                                  InkWell(
                                    onTap: widget.onOpenDrawer,
                                    borderRadius: BorderRadius.circular(10),
                                    child: Padding(
                                      padding: const EdgeInsets.all(2),
                                      child: Icon(
                                        Icons.menu_rounded,
                                        color: isDark
                                            ? Colors.white
                                            : const Color(0xFF1E1B4B),
                                        size: 21,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                ],
                                SmartDeskBooksCapIcon(size: 32, isDark: isDark),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        l10n.appTitle,
                                        maxLines: 1,
                                        softWrap: false,
                                        style:
                                            AppDesign.appTitle(isDark).copyWith(
                                          fontSize: 15.6,
                                          height: 1.08,
                                          color: isDark
                                              ? Colors.white
                                              : const Color(0xFF171636),
                                        ),
                                      ),
                                      Text(
                                        l10n.appSubtitle,
                                        maxLines: 1,
                                        softWrap: false,
                                        style: TextStyle(
                                          fontSize: 6.8,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 0.25,
                                          color: isDark
                                              ? Colors.white60
                                              : const Color(0xFF64748B),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 4),
                                // Compact Top Language Switcher Circle (EN / हिं)
                                PopupMenuButton<String>(
                                  tooltip: l10n.switchLanguage,
                                  onSelected: (code) {
                                    Provider.of<SettingsProvider>(context,
                                            listen: false)
                                        .setAppLocale(code);
                                  },
                                  itemBuilder: (_) => [
                                    PopupMenuItem(
                                      value: 'en',
                                      child: Row(
                                        children: [
                                          Icon(
                                            settingsState.appLocaleCode == 'en'
                                                ? Icons
                                                    .radio_button_checked_rounded
                                                : Icons
                                                    .radio_button_off_rounded,
                                            size: 16,
                                            color: AppDesign.primary,
                                          ),
                                          const SizedBox(width: 8),
                                          const Text('English (EN)',
                                              style: TextStyle(
                                                  fontWeight: FontWeight.w600)),
                                        ],
                                      ),
                                    ),
                                    PopupMenuItem(
                                      value: 'hi',
                                      child: Row(
                                        children: [
                                          Icon(
                                            settingsState.appLocaleCode == 'hi'
                                                ? Icons
                                                    .radio_button_checked_rounded
                                                : Icons
                                                    .radio_button_off_rounded,
                                            size: 16,
                                            color: AppDesign.primary,
                                          ),
                                          const SizedBox(width: 8),
                                          const Text('हिन्दी (HI)',
                                              style: TextStyle(
                                                  fontWeight: FontWeight.w600)),
                                        ],
                                      ),
                                    ),
                                  ],
                                  child: Container(
                                    width: 26,
                                    height: 26,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? AppDesign.cardDark
                                          : Colors.white,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: isDark
                                            ? Colors.white.withOpacity(0.14)
                                            : AppDesign.primary
                                                .withOpacity(0.28),
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: const Color(0xFF5B3DF5)
                                              .withOpacity(0.08),
                                          blurRadius: 6,
                                          offset: const Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                    child: Text(
                                      settingsState.appLocaleCode == 'hi'
                                          ? 'हिं'
                                          : 'EN',
                                      style: TextStyle(
                                        fontSize: 9.0,
                                        fontWeight: FontWeight.w800,
                                        color: isDark
                                            ? Colors.white
                                            : AppDesign.primary,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                // Top Location Pill (e.g. 📍 New Delhi)
                                InkWell(
                                  onTap: _showWeatherCityDialog,
                                  borderRadius: BorderRadius.circular(20),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 6.5, vertical: 5),
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? AppDesign.cardDark
                                          : Colors.white,
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: isDark
                                            ? Colors.white10
                                            : const Color(0xFFECEAF8),
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: const Color(0xFF5B3DF5)
                                              .withOpacity(0.08),
                                          blurRadius: 8,
                                          offset: const Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (_isWeatherLoading && w == null)
                                          const SizedBox(
                                            width: 11,
                                            height: 11,
                                            child: CircularProgressIndicator(
                                                strokeWidth: 1.8,
                                                color: AppDesign.primary),
                                          )
                                        else
                                          const Icon(
                                            Icons.location_on_rounded,
                                            size: 13.5,
                                            color: Color(0xFF6D3DF5),
                                          ),
                                        const SizedBox(width: 2),
                                        ConstrainedBox(
                                          constraints: const BoxConstraints(
                                              maxWidth: 66),
                                          child: Text(
                                            w?.city ?? 'Delhi',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 10.1,
                                              fontWeight: FontWeight.w700,
                                              color: isDark
                                                  ? Colors.white
                                                  : const Color(0xFF171636),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                // Notification Bell with Live Reminder Badge
                                AnimatedBuilder(
                                  animation: TaskReminderService.instance,
                                  builder: (context, _) {
                                    final count = TaskReminderService
                                        .instance.activeCount;
                                    return InkWell(
                                      onTap: () =>
                                          showTaskReminderSheet(context),
                                      borderRadius: BorderRadius.circular(18),
                                      child: Container(
                                        padding: const EdgeInsets.all(5.5),
                                        decoration: BoxDecoration(
                                          color: isDark
                                              ? AppDesign.cardDark
                                              : Colors.white,
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: isDark
                                                ? Colors.white10
                                                : const Color(0xFFECEAF8),
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: const Color(0xFF5B3DF5)
                                                  .withOpacity(0.08),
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
                                              color: isDark
                                                  ? Colors.white
                                                  : const Color(0xFF171636),
                                              size: 18,
                                            ),
                                            if (count > 0)
                                              Positioned(
                                                top: -4,
                                                right: -4,
                                                child: Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                      horizontal: 4,
                                                      vertical: 0.5),
                                                  decoration:
                                                      const BoxDecoration(
                                                    color: Color(0xFFEF4444),
                                                    shape: BoxShape.circle,
                                                  ),
                                                  child: Text(
                                                    '$count',
                                                    style: const TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 8.5,
                                                      fontWeight:
                                                          FontWeight.bold,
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
                                const SizedBox(width: 4),
                                // Profile Avatar
                                InkWell(
                                  onTap: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                          builder: (_) =>
                                              const DigiProfileScreen()),
                                    );
                                  },
                                  child: CircleAvatar(
                                    radius: 14.5,
                                    backgroundColor: isDark
                                        ? AppDesign.primary.withOpacity(0.28)
                                        : const Color(0xFFDDD2FE),
                                    child: (settingsState.pic.isNotEmpty &&
                                            !kIsWeb)
                                        ? ClipOval(
                                            child: Image.file(
                                              File(settingsState.pic),
                                              width: 29,
                                              height: 29,
                                              fit: BoxFit.cover,
                                              cacheWidth: 96,
                                              errorBuilder: (_, __, ___) =>
                                                  Text(
                                                userName.isNotEmpty
                                                    ? userName[0].toUpperCase()
                                                    : 'M',
                                                style: TextStyle(
                                                  color: isDark
                                                      ? Colors.white
                                                      : const Color(0xFF311B92),
                                                  fontWeight: FontWeight.w800,
                                                  fontSize: 13,
                                                ),
                                              ),
                                            ),
                                          )
                                        : Text(
                                            userName.isNotEmpty
                                                ? userName[0].toUpperCase()
                                                : 'M',
                                            style: TextStyle(
                                              color: isDark
                                                  ? Colors.white
                                                  : const Color(0xFF311B92),
                                              fontWeight: FontWeight.w800,
                                              fontSize: 13,
                                            ),
                                          ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        const SizedBox(height: 1),

                        // ==================== 2. CLOUDY WAVY WEATHER + DATE/TIME + AQI + GREETING HERO BANNER ====================
                        ValueListenableBuilder<int>(
                          valueListenable: _clockTick,
                          builder: (context, _, __) => AnimatedBuilder(
                            animation: TaskReminderService.instance,
                            builder: (context, _) {
                              final todayStr = DateFormat('yyyy-MM-dd', 'en_US')
                                  .format(DateTime.now());
                              final hasTodayReminder =
                                  TaskReminderService.instance.reminders.any(
                                (r) =>
                                    !r.isCompleted &&
                                    DateFormat('yyyy-MM-dd', 'en_US')
                                            .format(r.scheduledAt) ==
                                        todayStr,
                              );
                              return SmartDeskCloudyHeroBanner(
                                weather: w,
                                greetingPrefix: greetingPrefix,
                                userName: userName,
                                hasTodayReminder: hasTodayReminder,
                                isDark: isDark,
                                onWeatherTap: _showWeatherCityDialog,
                                onDateTimeTap: _showStudyCalendarSheet,
                                onAqiTap: _showWeatherCityDialog,
                                onGreetingTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                        builder: (_) =>
                                            const DigiProfileScreen()),
                                  );
                                },
                              );
                            },
                          ),
                        ),

                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 1, 14, 6),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // ==================== 3. SET TARGET EXAM CARD ====================
                              Container(
                                padding:
                                    const EdgeInsets.fromLTRB(13, 10, 13, 10),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? AppDesign.cardDark
                                      : Colors.white,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: isDark
                                        ? Colors.white.withOpacity(0.08)
                                        : const Color(0xFFECEAF8),
                                    width: 0.9,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: isDark
                                          ? Colors.black.withOpacity(0.24)
                                          : const Color(0xFF5B3DF5)
                                              .withOpacity(0.08),
                                      blurRadius: 14,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Row(
                                          children: [
                                            const TargetDartIcon(size: 20),
                                            const SizedBox(width: 8),
                                            Text(
                                              l10n.setTargetExam,
                                              style:
                                                  AppDesign.sectionTitle(isDark)
                                                      .copyWith(
                                                fontSize: 13.8,
                                                fontWeight: FontWeight.w800,
                                                color: isDark
                                                    ? Colors.white
                                                    : const Color(0xFF171636),
                                              ),
                                            ),
                                          ],
                                        ),
                                        InkWell(
                                          onTap: () {
                                            if (widget.onNavigateToTab !=
                                                null) {
                                              widget.onNavigateToTab!(1);
                                            }
                                          },
                                          borderRadius:
                                              BorderRadius.circular(8),
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 2, vertical: 2),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Text(
                                                  l10n.seeAll,
                                                  style: TextStyle(
                                                    fontSize: 10.8,
                                                    fontWeight: FontWeight.w700,
                                                    color: isDark
                                                        ? AppDesign
                                                            .primaryTextDark
                                                        : const Color(
                                                            0xFF3F4BF5),
                                                  ),
                                                ),
                                                const SizedBox(width: 2.5),
                                                Icon(
                                                    Icons.arrow_forward_rounded,
                                                    size: 12.5,
                                                    color: isDark
                                                        ? AppDesign
                                                            .primaryTextDark
                                                        : const Color(
                                                            0xFF3F4BF5)),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    const ExamCountdownWidget(compact: true),
                                  ],
                                ),
                              ),

                              const SizedBox(height: 5),

                              // ==================== 4. INSTANT STUDY ACTIONS (Horizontally Scrollable) ====================
                              Container(
                                padding:
                                    const EdgeInsets.fromLTRB(12, 8, 12, 9),
                                decoration: AppDesign.cardDecoration(isDark),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Row(
                                      children: [
                                        const Icon(Icons.bolt_rounded,
                                            color: Colors.amber, size: 17),
                                        const SizedBox(width: 5),
                                        Expanded(
                                          child: Text(
                                            l10n.instantStudyActions,
                                            style:
                                                AppDesign.sectionTitle(isDark)
                                                    .copyWith(fontSize: 13.2),
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 7, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: Theme.of(context)
                                                .colorScheme
                                                .primary
                                                .withOpacity(0.10),
                                            borderRadius:
                                                BorderRadius.circular(10),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                'Swipe',
                                                style: TextStyle(
                                                  fontSize: 9.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: Theme.of(context)
                                                      .colorScheme
                                                      .primary,
                                                ),
                                              ),
                                              const SizedBox(width: 2),
                                              Icon(
                                                Icons.arrow_forward_rounded,
                                                size: 11,
                                                color: Theme.of(context)
                                                    .colorScheme
                                                    .primary,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 7),
                                    LayoutBuilder(
                                      builder: (context, constraints) {
                                        final visibleCount =
                                            constraints.maxWidth < 280 ? 3 : 4;
                                        const gap = 8.0;
                                        final tileW = (constraints.maxWidth -
                                                gap * (visibleCount - 1)) /
                                            visibleCount;
                                        final actionTiles = <Widget>[
                                          SizedBox(
                                            width: tileW,
                                            child: _buildHomeActionSquare(
                                              icon: Icons.file_present_rounded,
                                              bgColor: AppDesign.orangeBg,
                                              iconColor: AppDesign.orangeAccent,
                                              title: l10n.actionFileViewer,
                                              subtitle:
                                                  l10n.actionFileViewerSub,
                                              isDark: isDark,
                                              customIconWidget:
                                                  _buildFourFileFormatIcons(),
                                              onTap: () {
                                                Navigator.push(
                                                  context,
                                                  MaterialPageRoute(
                                                      builder: (_) =>
                                                          const AllInOneFileViewerScreen()),
                                                ).then((_) =>
                                                    ContinueReadingService
                                                        .instance
                                                        .refresh());
                                              },
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          SizedBox(
                                            width: tileW,
                                            child: _buildHomeActionSquare(
                                              icon: Icons.mic_rounded,
                                              bgColor: AppDesign.greenBg,
                                              iconColor: AppDesign.greenAccent,
                                              title: l10n.actionAudioRecorder,
                                              subtitle:
                                                  l10n.actionAudioRecorderSub,
                                              isDark: isDark,
                                              onTap: () =>
                                                  showAudioRecorderSheet(
                                                      context),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          SizedBox(
                                            width: tileW,
                                            child: _buildHomeActionSquare(
                                              icon:
                                                  Icons.qr_code_scanner_rounded,
                                              bgColor: const Color(0xFFE0F2FE),
                                              iconColor:
                                                  const Color(0xFF0284C7),
                                              title:
                                                  settingsState.appLocaleCode ==
                                                          'hi'
                                                      ? 'QR स्कैनर'
                                                      : 'QR Scanner',
                                              subtitle:
                                                  settingsState.appLocaleCode ==
                                                          'hi'
                                                      ? 'स्कैन करें'
                                                      : 'Scan & Open',
                                              isDark: isDark,
                                              onTap: () {
                                                Navigator.push(
                                                  context,
                                                  MaterialPageRoute(
                                                      builder: (_) =>
                                                          const QrScannerScreen()),
                                                );
                                              },
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          SizedBox(
                                            width: tileW,
                                            child: _buildHomeActionSquare(
                                              icon: Icons.auto_awesome_rounded,
                                              bgColor: AppDesign.purpleBg,
                                              iconColor: AppDesign.primary,
                                              title: l10n.actionAiCreateQuiz,
                                              subtitle: settingsState.canEdit
                                                  ? l10n.actionAiCreateQuizSub
                                                  : (settingsState
                                                              .appLocaleCode ==
                                                          'hi'
                                                      ? 'लॉक्ड'
                                                      : 'Locked'),
                                              isDark: isDark,
                                              isLocked: !settingsState.canEdit,
                                              onTap: () {
                                                if (!settingsState.canEdit) {
                                                  ScaffoldMessenger.of(context)
                                                      .showSnackBar(
                                                    SnackBar(
                                                      content: Text(
                                                        settingsState
                                                                    .appLocaleCode ==
                                                                'hi'
                                                            ? 'व्यू-ओनली मोड: क्विज़ बनाने के लिए मास्टर कंट्रोल में एडिट मोड चालू करें।'
                                                            : 'View-Only Mode: Enable Edit Mode in Master Control to create quizzes.',
                                                      ),
                                                      action: SnackBarAction(
                                                        label: settingsState
                                                                    .appLocaleCode ==
                                                                'hi'
                                                            ? 'कंट्रोल'
                                                            : 'Controls',
                                                        onPressed: () =>
                                                            showMasterControlModal(
                                                                context),
                                                      ),
                                                    ),
                                                  );
                                                  return;
                                                }
                                                showDialog(
                                                  context: context,
                                                  builder: (_) => AiQuizModal(
                                                    examId: studyState
                                                        .selectedExamId,
                                                    onGenerated:
                                                        _loadAssessmentData,
                                                  ),
                                                );
                                              },
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          SizedBox(
                                            width: tileW,
                                            child: _buildHomeActionSquare(
                                              icon:
                                                  Icons.account_balance_rounded,
                                              bgColor: AppDesign.blueBg,
                                              iconColor: AppDesign.blueAccent,
                                              title: l10n.actionImportCsv,
                                              subtitle: l10n.actionImportCsvSub,
                                              isDark: isDark,
                                              onTap: () {
                                                Provider.of<StudyProvider>(
                                                        context,
                                                        listen: false)
                                                    .requestEduSpaceTab(1);
                                                if (widget.onNavigateToTab !=
                                                    null) {
                                                  widget.onNavigateToTab!(1);
                                                }
                                              },
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          SizedBox(
                                            width: tileW,
                                            child: _buildHomeActionSquare(
                                              icon: Icons.qr_code_2_rounded,
                                              bgColor: const Color(0xFFEDE9FE),
                                              iconColor: AppDesign.primary,
                                              title:
                                                  settingsState.appLocaleCode ==
                                                          'hi'
                                                      ? 'QR जनरेटर'
                                                      : 'QR Generator',
                                              subtitle:
                                                  settingsState.appLocaleCode ==
                                                          'hi'
                                                      ? 'QR बनाएं'
                                                      : 'Create QR',
                                              isDark: isDark,
                                              onTap: () =>
                                                  showQrCodeToolDialog(context),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          SizedBox(
                                            width: tileW,
                                            child: _buildHomeActionSquare(
                                              icon: Icons.checklist_rtl_rounded,
                                              bgColor: AppDesign.blueBg,
                                              iconColor: AppDesign.blueAccent,
                                              title:
                                                  settingsState.appLocaleCode ==
                                                          'hi'
                                                      ? 'सिलेबस'
                                                      : 'Syllabus',
                                              subtitle:
                                                  settingsState.appLocaleCode ==
                                                          'hi'
                                                      ? 'टॉपिक ट्रैक'
                                                      : 'Track Topics',
                                              isDark: isDark,
                                              onTap: () {
                                                showDialog(
                                                  context: context,
                                                  builder: (_) =>
                                                      const SyllabusTrackerModal(),
                                                );
                                              },
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          SizedBox(
                                            width: tileW,
                                            child: _buildHomeActionSquare(
                                              icon: Icons.extension_rounded,
                                              bgColor: const Color(0xFFF3E8FF),
                                              iconColor:
                                                  const Color(0xFF7E22CE),
                                              title:
                                                  settingsState.appLocaleCode ==
                                                          'hi'
                                                      ? 'रीज़निंग'
                                                      : 'Reasoning',
                                              subtitle:
                                                  settingsState.appLocaleCode ==
                                                          'hi'
                                                      ? 'गेम खेलें'
                                                      : 'Play Games',
                                              isDark: isDark,
                                              onTap: () {
                                                Navigator.push(
                                                  context,
                                                  MaterialPageRoute(
                                                      builder: (_) =>
                                                          const ReasoningZoneScreen()),
                                                );
                                              },
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          SizedBox(
                                            width: tileW,
                                            child: _buildHomeActionSquare(
                                              icon: Icons.timer_rounded,
                                              bgColor: AppDesign.orangeBg,
                                              iconColor: AppDesign.orangeAccent,
                                              title:
                                                  settingsState.appLocaleCode ==
                                                          'hi'
                                                      ? 'स्टॉपवॉच'
                                                      : 'Stopwatch',
                                              subtitle:
                                                  settingsState.appLocaleCode ==
                                                          'hi'
                                                      ? 'लैप और समय'
                                                      : 'Laps & Time',
                                              isDark: isDark,
                                              onTap: () {
                                                Navigator.push(
                                                  context,
                                                  MaterialPageRoute(
                                                      builder: (_) =>
                                                          const StopwatchScreen()),
                                                );
                                              },
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          SizedBox(
                                            width: tileW,
                                            child: _buildHomeActionSquare(
                                              icon: Icons.cake_rounded,
                                              bgColor: const Color(0xFFFFE4E6),
                                              iconColor:
                                                  const Color(0xFFE11D48),
                                              title:
                                                  settingsState.appLocaleCode ==
                                                          'hi'
                                                      ? 'उम्र गणना'
                                                      : 'Age Calc',
                                              subtitle:
                                                  settingsState.appLocaleCode ==
                                                          'hi'
                                                      ? 'सटीक उम्र'
                                                      : 'Exact Age',
                                              isDark: isDark,
                                              onTap: () =>
                                                  showScientificCalculatorDialog(
                                                      context,
                                                      initialTab: 1),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          SizedBox(
                                            width: tileW,
                                            child: _buildHomeActionSquare(
                                              icon: Icons
                                                  .currency_exchange_rounded,
                                              bgColor: AppDesign.greenBg,
                                              iconColor: AppDesign.greenAccent,
                                              title:
                                                  settingsState.appLocaleCode ==
                                                          'hi'
                                                      ? 'मुद्रा'
                                                      : 'Currency',
                                              subtitle:
                                                  settingsState.appLocaleCode ==
                                                          'hi'
                                                      ? 'FX कन्वर्ट'
                                                      : 'Convert FX',
                                              isDark: isDark,
                                              onTap: () =>
                                                  showUnitConverterDialog(
                                                      context,
                                                      initialTab: 3),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          SizedBox(
                                            width: tileW,
                                            child: _buildHomeActionSquare(
                                              icon: Icons.style_rounded,
                                              bgColor: AppDesign.purpleBg,
                                              iconColor: AppDesign.primaryMid,
                                              title: l10n.flashcardsTitle,
                                              subtitle:
                                                  settingsState.appLocaleCode ==
                                                          'hi'
                                                      ? 'त्वरित दोहराव'
                                                      : 'Quick Revise',
                                              isDark: isDark,
                                              onTap: () {
                                                Navigator.push(
                                                  context,
                                                  MaterialPageRoute(
                                                      builder: (_) =>
                                                          const FlashcardsScreen()),
                                                );
                                              },
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          SizedBox(
                                            width: tileW,
                                            child: _buildHomeActionSquare(
                                              icon: Icons.shield_rounded,
                                              bgColor: const Color(0xFFEDE9FE),
                                              iconColor: AppDesign.primaryDeep,
                                              title:
                                                  settingsState.appLocaleCode ==
                                                          'hi'
                                                      ? 'ID वॉल्ट'
                                                      : 'ID Vault',
                                              subtitle:
                                                  settingsState.appLocaleCode ==
                                                          'hi'
                                                      ? 'डिजीलॉकर'
                                                      : 'DigiLocker',
                                              isDark: isDark,
                                              onTap: () {
                                                Navigator.push(
                                                  context,
                                                  MaterialPageRoute(
                                                      builder: (_) =>
                                                          const DocumentVaultScreen()),
                                                );
                                              },
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          SizedBox(
                                            width: tileW,
                                            child: _buildHomeActionSquare(
                                              icon: Icons.menu_book_rounded,
                                              bgColor: AppDesign.greenBg,
                                              iconColor:
                                                  const Color(0xFF0D9488),
                                              title:
                                                  settingsState.appLocaleCode ==
                                                          'hi'
                                                      ? 'ई-बुक्स'
                                                      : 'E-Books',
                                              subtitle:
                                                  settingsState.appLocaleCode ==
                                                          'hi'
                                                      ? 'लाइब्रेरी पढ़ें'
                                                      : 'Read Library',
                                              isDark: isDark,
                                              onTap: () {
                                                Navigator.push(
                                                  context,
                                                  MaterialPageRoute(
                                                      builder: (_) =>
                                                          const EbookLibraryScreen()),
                                                );
                                              },
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          SizedBox(
                                            width: tileW,
                                            child: _buildHomeActionSquare(
                                              icon: Icons.psychology_rounded,
                                              bgColor: const Color(0xFFFEF3C7),
                                              iconColor:
                                                  const Color(0xFFD97706),
                                              title: l10n.brainGamesTitle,
                                              subtitle:
                                                  settingsState.appLocaleCode ==
                                                          'hi'
                                                      ? 'फोकस व स्पीड'
                                                      : 'Focus & Speed',
                                              isDark: isDark,
                                              onTap: () {
                                                Navigator.push(
                                                  context,
                                                  MaterialPageRoute(
                                                      builder: (_) =>
                                                          const BrainGamesHubScreen()),
                                                );
                                              },
                                            ),
                                          ),
                                        ];
                                        return SingleChildScrollView(
                                          scrollDirection: Axis.horizontal,
                                          physics:
                                              const BouncingScrollPhysics(),
                                          child: Row(
                                            children: actionTiles,
                                          ),
                                        );
                                      },
                                    ),
                                  ],
                                ),
                              ),

                              const SizedBox(height: 5),

                              // ==================== 5. WEEKLY READING REPORT ====================
                              ReadingTrackerCard(
                                refreshSignal: _readingRefreshSignal,
                                showCurrentlyReading: false,
                                compact: true,
                              ),

                              const SizedBox(height: 5),

                              // ==================== 6. VAULT, E BOOK, BRAIN GAMES, FLASHCARDS (2x2) ====================
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: _buildHomeFeaturePill(
                                          icon: Icons.lock_rounded,
                                          bgColor: AppDesign.purpleBg,
                                          bgEndColor: AppDesign.purpleBgEnd,
                                          iconColor: AppDesign.primary,
                                          title: l10n.vaultTitle,
                                          subtitle: l10n.vaultSubtitle,
                                          isDark: isDark,
                                          onTap: () {
                                            Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                  builder: (_) =>
                                                      const DocumentVaultScreen()),
                                            ).then(
                                                (_) => _loadAssessmentData());
                                          },
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: _buildHomeFeaturePill(
                                          icon: Icons.menu_book_rounded,
                                          bgColor: AppDesign.greenBg,
                                          bgEndColor: AppDesign.greenBgEnd,
                                          iconColor: AppDesign.greenAccent,
                                          title: l10n.ebookTitle,
                                          subtitle: l10n.ebookSubtitle,
                                          isDark: isDark,
                                          onTap: () {
                                            Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                  builder: (_) =>
                                                      const EbookLibraryScreen()),
                                            ).then((_) => ContinueReadingService
                                                .instance
                                                .refresh());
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
                                          bgEndColor: AppDesign.orangeBgEnd,
                                          iconColor: AppDesign.orangeAccent,
                                          title: l10n.brainGamesTitle,
                                          subtitle: l10n.brainGamesSubtitle,
                                          isDark: isDark,
                                          onTap: () {
                                            Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                  builder: (_) =>
                                                      const BrainGamesHubScreen()),
                                            );
                                          },
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: _buildHomeFeaturePill(
                                          icon: Icons.style_rounded,
                                          bgColor: AppDesign.blueBg,
                                          bgEndColor: AppDesign.blueBgEnd,
                                          iconColor: AppDesign.blueAccent,
                                          title: l10n.flashcardsTitle,
                                          subtitle: l10n.flashcardsSubtitle,
                                          isDark: isDark,
                                          onTap: () {
                                            Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                  builder: (_) =>
                                                      const FlashcardsScreen()),
                                            );
                                          },
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),

                              const SizedBox(height: 5),

                              // ==================== 7. REMINDER CARD (Fresh Mint Green Reference Style) ====================
                              AnimatedBuilder(
                                animation: TaskReminderService.instance,
                                builder: (context, _) {
                                  final active = TaskReminderService
                                      .instance.reminders
                                      .where((r) => !r.isCompleted)
                                      .toList();
                                  final first =
                                      active.isNotEmpty ? active.first : null;
                                  final badgeDate =
                                      first?.scheduledAt ?? DateTime.now();
                                  return Container(
                                    padding:
                                        const EdgeInsets.fromLTRB(12, 7, 12, 8),
                                    decoration:
                                        AppDesign.cardDecoration(isDark),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Row(
                                          children: [
                                            Icon(
                                              Icons.notifications_rounded,
                                              color: isDark
                                                  ? Colors.white
                                                  : const Color(0xFF1E1B4B),
                                              size: 16,
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              l10n.reminderSectionTitle,
                                              style:
                                                  AppDesign.sectionTitle(isDark)
                                                      .copyWith(fontSize: 13.2),
                                            ),
                                            const Spacer(),
                                            InkWell(
                                              onTap: () =>
                                                  showTaskReminderSheet(
                                                      context),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Text(l10n.seeAll,
                                                      style: TextStyle(
                                                          fontSize: 10.5,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          color: AppDesign
                                                              .accentFor(
                                                                  isDark))),
                                                  const SizedBox(width: 2),
                                                  Icon(
                                                      Icons
                                                          .arrow_forward_rounded,
                                                      size: 12,
                                                      color:
                                                          AppDesign.accentFor(
                                                              isDark)),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        InkWell(
                                          onTap: () =>
                                              showTaskReminderSheet(context),
                                          borderRadius: BorderRadius.circular(
                                              AppDesign.innerRadius),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 9, vertical: 7),
                                            decoration: BoxDecoration(
                                              gradient: isDark
                                                  ? const LinearGradient(
                                                      colors: [
                                                        Color(0xFF112622),
                                                        Color(0xFF162F29)
                                                      ],
                                                    )
                                                  : const LinearGradient(
                                                      begin:
                                                          Alignment.centerLeft,
                                                      end:
                                                          Alignment.centerRight,
                                                      colors: [
                                                        Color(0xFFE7FBEF),
                                                        Color(0xFFD1F7E2)
                                                      ],
                                                    ),
                                              borderRadius:
                                                  BorderRadius.circular(
                                                      AppDesign.innerRadius),
                                              border: Border.all(
                                                color: isDark
                                                    ? AppDesign.greenVivid
                                                        .withOpacity(0.24)
                                                    : AppDesign.greenVivid
                                                        .withOpacity(0.18),
                                                width: 0.9,
                                              ),
                                            ),
                                            child: Row(
                                              children: [
                                                Container(
                                                  width: 39,
                                                  height: 39,
                                                  decoration: BoxDecoration(
                                                    color: isDark
                                                        ? const Color(
                                                            0xFF065F46)
                                                        : const Color(
                                                            0xFFA7F3D0),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            11),
                                                  ),
                                                  child: Column(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment
                                                            .center,
                                                    children: [
                                                      Text(
                                                        DateFormat('MMM')
                                                            .format(badgeDate)
                                                            .toUpperCase(),
                                                        style: TextStyle(
                                                          fontSize: 8.2,
                                                          fontWeight:
                                                              FontWeight.w800,
                                                          color: isDark
                                                              ? const Color(
                                                                  0xFFA7F3D0)
                                                              : const Color(
                                                                  0xFF065F46),
                                                        ),
                                                      ),
                                                      Text(
                                                        DateFormat('dd')
                                                            .format(badgeDate),
                                                        style: TextStyle(
                                                          fontSize: 13.5,
                                                          fontWeight:
                                                              FontWeight.w800,
                                                          color: isDark
                                                              ? Colors.white
                                                              : const Color(
                                                                  0xFF064E3B),
                                                          height: 1.05,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                const SizedBox(width: 9),
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      Text(
                                                        first != null
                                                            ? first.title
                                                            : 'Set Task Reminder & AI Alarm',
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style:
                                                            AppDesign.cardTitle(
                                                                    isDark)
                                                                .copyWith(
                                                                    fontSize:
                                                                        11.8),
                                                      ),
                                                      const SizedBox(height: 2),
                                                      Row(
                                                        children: [
                                                          Icon(
                                                            Icons
                                                                .access_time_rounded,
                                                            size: 10.5,
                                                            color: isDark
                                                                ? Colors.white60
                                                                : const Color(
                                                                    0xFF475569),
                                                          ),
                                                          const SizedBox(
                                                              width: 4),
                                                          Expanded(
                                                            child: Text(
                                                              first != null
                                                                  ? '${DateFormat('dd MMM • hh:mm a').format(first.scheduledAt)}${active.length > 1 ? " (+${active.length - 1})" : ""}'
                                                                  : 'Tap to schedule your study task with alarm',
                                                              maxLines: 1,
                                                              overflow:
                                                                  TextOverflow
                                                                      .ellipsis,
                                                              style: TextStyle(
                                                                fontSize: 9.4,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w500,
                                                                color: isDark
                                                                    ? Colors
                                                                        .white60
                                                                    : const Color(
                                                                        0xFF475569),
                                                              ),
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                InkWell(
                                                  onTap: () =>
                                                      showTaskReminderSheet(
                                                          context,
                                                          initialTab: 1),
                                                  borderRadius:
                                                      BorderRadius.circular(20),
                                                  child: Container(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                        horizontal: 10,
                                                        vertical: 6.5),
                                                    decoration: BoxDecoration(
                                                      gradient:
                                                          const LinearGradient(
                                                        colors: [
                                                          Color(0xFF10B981),
                                                          Color(0xFF059669)
                                                        ],
                                                      ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              20),
                                                      boxShadow: [
                                                        BoxShadow(
                                                          color: const Color(
                                                                  0xFF059669)
                                                              .withOpacity(
                                                                  0.28),
                                                          blurRadius: 6,
                                                          offset: const Offset(
                                                              0, 2),
                                                        ),
                                                      ],
                                                    ),
                                                    child: Row(
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      children: [
                                                        const Icon(
                                                            Icons.alarm_rounded,
                                                            color: Colors.white,
                                                            size: 13),
                                                        const SizedBox(
                                                            width: 4),
                                                        Text(
                                                          l10n.setAlarm,
                                                          style:
                                                              const TextStyle(
                                                            color: Colors.white,
                                                            fontSize: 10,
                                                            fontWeight:
                                                                FontWeight.w700,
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
                                        AnimatedBuilder(
                                          animation: AlarmService.instance,
                                          builder: (context, _) {
                                            final enabledAlarms = AlarmService
                                                .instance.enabledAlarms;
                                            final nextAlarm = AlarmService
                                                .instance.nextUpcomingAlarm;
                                            final nextTrigger =
                                                nextAlarm?.computeNextTrigger();
                                            return Padding(
                                              padding:
                                                  const EdgeInsets.only(top: 6),
                                              child: InkWell(
                                                onTap: () =>
                                                    showTaskReminderSheet(
                                                        context,
                                                        initialTab: 1),
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                                child: Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                      horizontal: 10,
                                                      vertical: 6),
                                                  decoration: BoxDecoration(
                                                    color: isDark
                                                        ? Colors.white
                                                            .withOpacity(0.05)
                                                        : AppDesign.purpleBg
                                                            .withOpacity(0.55),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            10),
                                                    border: Border.all(
                                                      color: AppDesign.primary
                                                          .withOpacity(isDark
                                                              ? 0.25
                                                              : 0.16),
                                                      width: 0.8,
                                                    ),
                                                  ),
                                                  child: Row(
                                                    children: [
                                                      Icon(
                                                        nextAlarm != null
                                                            ? Icons
                                                                .alarm_on_rounded
                                                            : Icons
                                                                .alarm_add_rounded,
                                                        size: 14,
                                                        color:
                                                            AppDesign.primary,
                                                      ),
                                                      const SizedBox(width: 6),
                                                      Expanded(
                                                        child: Text(
                                                          nextAlarm != null &&
                                                                  nextTrigger !=
                                                                      null
                                                              ? '${l10n.nextAlarm}: ${DateFormat('hh:mm a', 'en_US').format(nextTrigger)} • ${nextAlarm.label}${enabledAlarms.length > 1 ? ' (+${enabledAlarms.length - 1})' : ''}'
                                                              : l10n
                                                                  .noActiveAlarms,
                                                          maxLines: 1,
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                          style: TextStyle(
                                                            fontSize: 10.5,
                                                            fontWeight:
                                                                FontWeight.w600,
                                                            color: isDark
                                                                ? Colors.white70
                                                                : const Color(
                                                                    0xFF312E81),
                                                          ),
                                                        ),
                                                      ),
                                                      if (enabledAlarms
                                                          .isNotEmpty)
                                                        Container(
                                                          padding:
                                                              const EdgeInsets
                                                                  .symmetric(
                                                                  horizontal: 6,
                                                                  vertical:
                                                                      1.5),
                                                          decoration:
                                                              BoxDecoration(
                                                            color: AppDesign
                                                                .primary
                                                                .withOpacity(
                                                                    0.14),
                                                            borderRadius:
                                                                BorderRadius
                                                                    .circular(
                                                                        8),
                                                          ),
                                                          child: Text(
                                                            '${enabledAlarms.length} ${l10n.activeAlarmsTitle.split(' ').first}',
                                                            style:
                                                                const TextStyle(
                                                              fontSize: 9,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w700,
                                                              color: AppDesign
                                                                  .primary,
                                                            ),
                                                          ),
                                                        )
                                                      else
                                                        const Icon(
                                                            Icons
                                                                .chevron_right_rounded,
                                                            size: 15,
                                                            color: AppDesign
                                                                .primary),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            );
                                          },
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),

                              const SizedBox(height: 6),

                              // ==================== 8. CONTINUE READING ====================
                              AnimatedBuilder(
                                animation: ContinueReadingService.instance,
                                builder: (context, _) {
                                  final items =
                                      ContinueReadingService.instance.items;
                                  final preview = items.take(3).toList();
                                  return Container(
                                    padding: const EdgeInsets.fromLTRB(
                                        12, 8, 12, 10),
                                    decoration:
                                        AppDesign.cardDecoration(isDark),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Row(
                                          children: [
                                            const Icon(Icons.menu_book_rounded,
                                                color: AppDesign.primary,
                                                size: 17),
                                            const SizedBox(width: 6),
                                            Expanded(
                                              child: Text(
                                                l10n.continueReadingTitle,
                                                style: AppDesign.sectionTitle(
                                                        isDark)
                                                    .copyWith(fontSize: 13.2),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                            InkWell(
                                              onTap: () {
                                                Navigator.push(
                                                  context,
                                                  MaterialPageRoute(
                                                      builder: (_) =>
                                                          const ContinueReadingScreen()),
                                                ).then((_) =>
                                                    ContinueReadingService
                                                        .instance
                                                        .refresh());
                                              },
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Text(
                                                    l10n.seeAll,
                                                    style: TextStyle(
                                                        fontSize: 10.5,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color:
                                                            AppDesign.accentFor(
                                                                isDark)),
                                                  ),
                                                  const SizedBox(width: 2),
                                                  Icon(
                                                      Icons
                                                          .arrow_forward_rounded,
                                                      size: 12,
                                                      color:
                                                          AppDesign.accentFor(
                                                              isDark)),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 7),
                                        if (preview.isEmpty)
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 12, vertical: 10),
                                            decoration: BoxDecoration(
                                              color: isDark
                                                  ? Colors.white
                                                      .withOpacity(0.04)
                                                  : AppDesign.purpleBg
                                                      .withOpacity(0.45),
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            child: Row(
                                              children: [
                                                const Icon(
                                                    Icons.auto_stories_outlined,
                                                    size: 18,
                                                    color: AppDesign.primary),
                                                const SizedBox(width: 10),
                                                Expanded(
                                                  child: Text(
                                                    l10n.noRecentReading,
                                                    style: const TextStyle(
                                                        fontSize: 11.5,
                                                        color: Colors.grey,
                                                        fontWeight:
                                                            FontWeight.w500),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          )
                                        else
                                          Column(
                                            children: [
                                              for (int i = 0;
                                                  i < preview.length;
                                                  i++) ...[
                                                ContinueReadingCardTile(
                                                  item: preview[i],
                                                  isDark: isDark,
                                                  onOpen: () =>
                                                      openContinueReadingItem(
                                                          context, preview[i]),
                                                  onRemove: () =>
                                                      ContinueReadingService
                                                          .instance
                                                          .removeItem(
                                                              preview[i]),
                                                ),
                                                if (i < preview.length - 1)
                                                  const SizedBox(height: 7),
                                              ],
                                            ],
                                          ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                      ],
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

  Widget _buildHomeFeaturePill({
    required IconData icon,
    required Color bgColor,
    required Color bgEndColor,
    required Color iconColor,
    required String title,
    required String subtitle,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    final brightIcon = AppDesign.brightenForDark(iconColor, isDark, 0.36);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppDesign.tileRadius),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: AppDesign.pastelGradientDecoration(
          isDark: isDark,
          startColor: bgColor,
          endColor: bgEndColor,
          accentColor: iconColor,
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6.5),
              decoration: BoxDecoration(
                color: iconColor.withOpacity(isDark ? 0.24 : 0.16),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, color: brightIcon, size: 16.5),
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
                    style: AppDesign.cardSubtitleStyle(isDark)
                        .copyWith(fontSize: 9.2),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, size: 16, color: brightIcon),
          ],
        ),
      ),
    );
  }

  Widget _buildFourFileFormatIcons() {
    Widget miniBadge(String label, Color color) {
      return Container(
        width: 13,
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
            fontSize: 5.5,
            fontWeight: FontWeight.w900,
            height: 1.0,
          ),
        ),
      );
    }

    return SizedBox(
      width: 28,
      height: 26,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              miniBadge('PDF', const Color(0xFFEF4444)),
              const SizedBox(width: 2),
              miniBadge('X', const Color(0xFF10B981)),
            ],
          ),
          const SizedBox(height: 1.8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              miniBadge('P', const Color(0xFFF97316)),
              const SizedBox(width: 2),
              miniBadge('W', const Color(0xFF2563EB)),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _showStudyCalendarSheet() async {
    final exams = await _examReminderRepo.getAllReminders();
    if (!mounted) return;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => StudyCalendarSheet(exams: exams),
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
    final brightIcon = AppDesign.brightenForDark(iconColor, isDark, 0.36);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppDesign.innerRadius),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 6.5),
        decoration: BoxDecoration(
          gradient: isDark
              ? LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color.lerp(const Color(0xFF141D33), iconColor, 0.18) ??
                        const Color(0xFF141D33),
                    const Color(0xFF111A30),
                  ],
                )
              : null,
          color: isDark ? null : bgColor,
          borderRadius: BorderRadius.circular(AppDesign.innerRadius),
          border: Border.all(
            color: isDark
                ? brightIcon.withOpacity(0.38)
                : iconColor.withOpacity(0.14),
            width: isDark ? 1.0 : 0.9,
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
                      radius: 13,
                      backgroundColor:
                          iconColor.withOpacity(isDark ? 0.24 : 0.18),
                      child: Icon(icon, color: brightIcon, size: 15),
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
                      child: const Icon(Icons.lock_rounded,
                          size: 7.5, color: Colors.white),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4.5),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                title,
                maxLines: 1,
                textAlign: TextAlign.center,
                style: AppDesign.cardTitle(isDark).copyWith(fontSize: 9.6),
              ),
            ),
            const SizedBox(height: 1.5),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                subtitle,
                maxLines: 1,
                textAlign: TextAlign.center,
                style:
                    AppDesign.cardSubtitleStyle(isDark).copyWith(fontSize: 8.0),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
