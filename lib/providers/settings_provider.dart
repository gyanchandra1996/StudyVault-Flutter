import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/ai_service.dart';
import '../services/gamification_service.dart';
import '../services/gk_progress_service.dart';
import '../services/reasoning_progress_service.dart';
import '../services/task_reminder_service.dart';
import '../services/alarm_service.dart';
import '../database/app_database.dart';
import '../models/user_profile.dart';
import '../database/user_profile_repo.dart';

class SettingsProvider extends ChangeNotifier {
  static String get defaultGeminiApiKey {
    try {
      return utf8.decode(base64.decode(
          'QVEuQWI4Uk42SXZaNmpCajZGTVIyY3NMYWhFQnpwNWJPLUdyX3FsUHNPazhJMUJHaTFvbFE='));
    } catch (_) {
      return '';
    }
  }

  bool _isAiEnabled = true;
  String _aiProvider =
      AiService.providerGemini; // 'gemini', 'openai', 'claude', 'deepseek'
  String _geminiApiKey = defaultGeminiApiKey;
  String _openaiApiKey = '';
  String _claudeApiKey = '';
  String _deepseekApiKey = '';
  String _aiModel = AiService.getDefaultModel(AiService.providerGemini);
  bool _isAiQuizEnabled = true;
  bool _isAiFlashcardsEnabled = true;
  bool _isAiTutorEnabled = true;
  bool _isAiPdfNotesEnabled = true;
  bool _isStudyFolderAndImportEnabled = true;
  bool _allowEditActions = true;
  bool _allowFileControls = true;
  bool _allowFolderControls = true;
  int _aiFlashcardCount = 5;
  bool _hasCompletedAppTour = false;
  String _targetExamName = '';
  String _targetExamDate = ''; // 'YYYY-MM-DD'
  bool _showDeleteActions = false; // Default OFF for safety
  String _themeStyle = 'light'; // 'light', 'dark', 'amoled', 'sepia'
  String _accentName = 'indigo'; // 'indigo', 'emerald', 'amethyst', 'amber'
  String _readerFilter = 'original'; // 'original', 'sepia', 'night'
  String _scrollDirection = 'vertical'; // 'vertical', 'horizontal'
  bool _isLockEnabled = false;
  bool _isBiometricEnabled = false;
  String _lockPin = '';
  bool _isAppUnlocked = false;
  String _categoryViewMode = 'grid'; // 'grid', 'list'
  bool _isTestingApiKey = false;
  String? _apiTestResult;
  UserProfile _userProfile = UserProfile();
  List<UserProfile> _allProfiles = [];
  final String _assistantName = 'Aarna';
  bool _isEditMode = true;
  bool _isInitialized = false;
  double _ttsSpeechRate = 0.50;
  String _ttsPreferredLocale =
      'auto'; // 'auto', 'en-IN', 'en-US', 'en-GB', 'hi-IN'
  String _ttsPreferredVoiceName = '';
  double _fontScale = 1.0;
  bool _fontScaleModified = false;
  String _appLocaleCode = 'en';

  UserProfile get userProfile => _userProfile;
  List<UserProfile> get allProfiles => List.unmodifiable(_allProfiles);
  String get assistantName => _assistantName;
  bool get isEditMode => _isEditMode;
  bool get isInitialized => _isInitialized;
  bool get isRegistered => _userProfile.isRegistered;
  double get ttsSpeechRate => _ttsSpeechRate;
  String get ttsPreferredLocale => _ttsPreferredLocale;
  String get ttsPreferredVoiceName => _ttsPreferredVoiceName;
  double get fontScale => _fontScale;
  String get appLocaleCode => _appLocaleCode;
  Locale get appLocale => Locale(_appLocaleCode);
  bool get isHindi => _appLocaleCode == 'hi';

  bool get isAiEnabled => _isAiEnabled;
  String get aiProvider => _aiProvider;
  String get geminiApiKey => _geminiApiKey;
  String get openaiApiKey => _openaiApiKey;
  String get claudeApiKey => _claudeApiKey;
  String get deepseekApiKey => _deepseekApiKey;
  String get aiModel => _aiModel;
  bool get isAiQuizEnabled => _isAiQuizEnabled;
  bool get isAiFlashcardsEnabled => _isAiFlashcardsEnabled;
  bool get isAiTutorEnabled => _isAiTutorEnabled;
  bool get isAiPdfNotesEnabled => _isAiPdfNotesEnabled;
  bool get isStudyFolderAndImportEnabled =>
      _allowFileControls && _allowFolderControls;
  bool get allowEditActions => _allowEditActions;
  bool get allowFileControls => _allowFileControls;
  bool get allowFolderControls => _allowFolderControls;
  bool get isViewOnlyMode => !_isEditMode;
  bool get canEdit => _isEditMode && _allowEditActions;
  bool get canDelete => _isEditMode && _showDeleteActions;
  bool get canManageFiles => _isEditMode && _allowFileControls;
  bool get canManageFolders => _isEditMode && _allowFolderControls;
  bool get canCreateContent =>
      _isEditMode &&
      (_allowEditActions || _allowFileControls || _allowFolderControls);
  int get aiFlashcardCount => _aiFlashcardCount;
  bool get hasCompletedAppTour => _hasCompletedAppTour;
  String get targetExamName => _targetExamName;
  String get targetExamDate => _targetExamDate;

  int? get daysUntilTargetExam {
    if (_targetExamDate.isEmpty) return null;
    try {
      final parts = _targetExamDate.split('-');
      if (parts.length != 3) return null;
      final target = DateTime(
          int.parse(parts[0]), int.parse(parts[1]), int.parse(parts[2]));
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      return target.difference(today).inDays;
    } catch (_) {
      return null;
    }
  }

  String getApiKeyForProvider(String provider) {
    switch (provider) {
      case AiService.providerOpenAi:
        return _openaiApiKey;
      case AiService.providerClaude:
        return _claudeApiKey;
      case AiService.providerDeepSeek:
        return _deepseekApiKey;
      case AiService.providerGemini:
      default:
        return _geminiApiKey;
    }
  }

  String get activeApiKey => getApiKeyForProvider(_aiProvider);

  String get activeProviderDisplayName {
    switch (_aiProvider) {
      case AiService.providerOpenAi:
        return 'OpenAI ChatGPT';
      case AiService.providerClaude:
        return 'Anthropic Claude';
      case AiService.providerDeepSeek:
        return 'DeepSeek AI';
      case AiService.providerGemini:
      default:
        return 'Google Gemini';
    }
  }

  bool get showDeleteActions => _showDeleteActions;
  String get themeStyle => _themeStyle;
  String get accentName => _accentName;
  String get readerFilter => _readerFilter;
  String get scrollDirection => _scrollDirection;
  bool get isLockEnabled => _isLockEnabled;
  bool get isBiometricEnabled => _isBiometricEnabled;
  bool get hasAnyLock => _isLockEnabled || _isBiometricEnabled;
  String get lockPin => _lockPin;
  bool get isAppUnlocked => _isAppUnlocked;
  String get categoryViewMode => _categoryViewMode;
  bool get isCategoryGridView => _categoryViewMode == 'grid';
  bool get isDarkMode =>
      _themeStyle == 'dark' ||
      _themeStyle == 'amoled' ||
      _themeStyle == 'midnight' ||
      _themeStyle == 'twilight';
  bool get isAmoled => _themeStyle == 'amoled';
  bool get isSepia => _themeStyle == 'sepia';
  bool get isTestingApiKey => _isTestingApiKey;
  String? get apiTestResult => _apiTestResult;

  Color get activeAccentColor {
    switch (_accentName) {
      case 'emerald':
        return const Color(0xFF10B981);
      case 'amethyst':
        return const Color(0xFF8B5CF6);
      case 'amber':
        return const Color(0xFFF59E0B);
      case 'crimson':
        return const Color(0xFFEF4444);
      case 'cyan':
        return const Color(0xFF06B6D4);
      case 'coral':
        return const Color(0xFFF43F5E);
      case 'cobalt':
        return const Color(0xFF2563EB);
      case 'teal':
        return const Color(0xFF0D9488);
      case 'magenta':
        return const Color(0xFFD946EF);
      case 'lime':
        return const Color(0xFF65A30D);
      case 'slate':
        return const Color(0xFF475569);
      case 'indigo':
      default:
        return const Color(0xFF5B3DF5);
    }
  }

  SettingsProvider() {
    _loadFromPrefs();
  }

  Future<void> _loadFromPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    _isAiEnabled = prefs.getBool('isAiEnabled') ?? true;
    _aiProvider = prefs.getString('aiProvider') ?? AiService.providerGemini;

    final savedGemini = prefs.getString('geminiApiKey');
    if (prefs.containsKey('geminiApiKey')) {
      _geminiApiKey = (savedGemini ?? '').trim();
    } else {
      _geminiApiKey = defaultGeminiApiKey;
    }

    final savedOpenai = prefs.getString('openaiApiKey');
    if (prefs.containsKey('openaiApiKey')) {
      _openaiApiKey = (savedOpenai ?? '').trim();
    } else {
      try {
        _openaiApiKey = utf8.decode(base64.decode(
            'c2stcHJvai1EVDdFOGpnaktsUTEzZ2JJM0ZpSUlvS1JyQmZqWTdTUHp5NHlDeUFQRk5SWGtYbEZ0eWJ2ZVhwSWhmcXloajZwMGJ6TGpkejY4alQzQmxia0ZKTS1leEVscERjanRfY3JMejFlUnpoWnU1Wmo1UUpUYWZmbjY5Um03d1BfbnJ6R3dPY0otcmQzV3JIeHJlNDJvby12UjRWV2pna0E='));
      } catch (_) {
        _openaiApiKey = '';
      }
    }

    _claudeApiKey = prefs.getString('claudeApiKey') ?? '';

    final savedDeepseek = prefs.getString('deepseekApiKey');
    if (prefs.containsKey('deepseekApiKey')) {
      _deepseekApiKey = (savedDeepseek ?? '').trim();
    } else {
      try {
        _deepseekApiKey = utf8.decode(
            base64.decode('c2stYmI3YWE2NzgwNzUxNDIxZDhiYzI3ZWQxZDdlZGJkZDM='));
      } catch (_) {
        _deepseekApiKey = '';
      }
    }

    _aiModel = (prefs.getString('aiModel') ?? '').trim();
    if (_aiModel.isEmpty) {
      _aiModel = AiService.getDefaultModel(_aiProvider);
    }
    _aiFlashcardCount = prefs.getInt('aiFlashcardCount') ?? 5;
    _isAiQuizEnabled = prefs.getBool('isAiQuizEnabled') ?? true;
    _isAiFlashcardsEnabled = prefs.getBool('isAiFlashcardsEnabled') ?? true;
    _isAiTutorEnabled = prefs.getBool('isAiTutorEnabled') ?? true;
    _isAiPdfNotesEnabled = prefs.getBool('isAiPdfNotesEnabled') ?? true;
    _isStudyFolderAndImportEnabled =
        prefs.getBool('isStudyFolderAndImportEnabled') ?? true;
    _allowEditActions = prefs.getBool('allowEditActions') ?? true;
    _allowFileControls =
        prefs.getBool('allowFileControls') ?? _isStudyFolderAndImportEnabled;
    _allowFolderControls =
        prefs.getBool('allowFolderControls') ?? _isStudyFolderAndImportEnabled;
    _hasCompletedAppTour = prefs.getBool('hasCompletedAppTour') ?? false;
    _targetExamName = prefs.getString('targetExamName') ?? '';
    _targetExamDate = prefs.getString('targetExamDate') ?? '';
    final migratedDeleteDefault =
        prefs.getBool('master_control_delete_off_v1') ?? false;
    if (!migratedDeleteDefault) {
      _showDeleteActions = false;
      await prefs.setBool('showDeleteActions', false);
      await prefs.setBool('master_control_delete_off_v1', true);
    } else {
      _showDeleteActions = prefs.getBool('showDeleteActions') ?? false;
    }
    _themeStyle = prefs.getString('themeStyle') ??
        (prefs.getBool('isDarkMode') == true ? 'dark' : 'light');
    _accentName = prefs.getString('accentName') ?? 'indigo';
    _readerFilter = prefs.getString('readerFilter') ?? 'original';
    _scrollDirection = prefs.getString('scrollDirection') ?? 'vertical';
    _isLockEnabled = prefs.getBool('isLockEnabled') ?? false;
    _isBiometricEnabled = prefs.getBool('isBiometricEnabled') ?? false;
    _lockPin = prefs.getString('lockPin') ?? '';
    _categoryViewMode = prefs.getString('categoryViewMode') ?? 'grid';
    try {
      final repo = UserProfileRepo();
      _allProfiles = await repo.getAllProfiles();
      _userProfile = await repo.getProfile();
      _lockPin = _userProfile.pin;
      _isLockEnabled = _userProfile.isLockEnabled;
      _isBiometricEnabled = _userProfile.isBiometricEnabled;
      await AppDatabase.instance.switchForProfile(_userProfile.id);
    } catch (_) {}
    _targetExamName =
        prefs.getString(AppDatabase.profileScopedKey('targetExamName')) ?? '';
    _targetExamDate =
        prefs.getString(AppDatabase.profileScopedKey('targetExamDate')) ?? '';
    _isAppUnlocked = !(_isLockEnabled || _isBiometricEnabled);
    final migratedEditDefault =
        prefs.getBool('master_control_edit_default_v2') ?? false;
    if (!migratedEditDefault) {
      _isEditMode = true;
      await prefs.setBool('isEditMode', true);
      await prefs.setBool('master_control_edit_default_v2', true);
    } else {
      _isEditMode = prefs.getBool('isEditMode') ?? true;
    }
    _ttsSpeechRate =
        (prefs.getDouble('ttsSpeechRate') ?? 0.50).clamp(0.35, 0.70);
    _ttsPreferredLocale = prefs.getString('ttsPreferredLocale') ?? 'auto';
    _ttsPreferredVoiceName = prefs.getString('ttsPreferredVoiceName') ?? '';
    if (!_fontScaleModified) {
      _fontScale = (prefs.getDouble('app_font_scale') ?? 1.0).clamp(0.85, 1.30);
    }
    final savedLocale =
        (prefs.getString('appLocaleCode') ?? 'en').trim().toLowerCase();
    _appLocaleCode = savedLocale == 'hi' ? 'hi' : 'en';
    _isInitialized = true;
    notifyListeners();
  }

  Future<void> reloadFromPrefs() => _loadFromPrefs();

  Future<void> setAppLocale(String code) async {
    final normalized = code.trim().toLowerCase() == 'hi' ? 'hi' : 'en';
    if (_appLocaleCode == normalized) return;
    _appLocaleCode = normalized;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('appLocaleCode', normalized);
    notifyListeners();
  }

  Future<void> setFontScale(double scale) async {
    final clamped = (scale.clamp(0.85, 1.30) * 20).round() / 20.0;
    if ((clamped - _fontScale).abs() < 0.001) return;
    _fontScaleModified = true;
    _fontScale = clamped;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('app_font_scale', _fontScale);
    notifyListeners();
  }

  Future<void> resetFontScale() async {
    await setFontScale(1.0);
  }

  Future<void> setTtsSpeechRate(double rate) async {
    _ttsSpeechRate = rate.clamp(0.35, 0.70);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('ttsSpeechRate', _ttsSpeechRate);
    notifyListeners();
  }

  Future<void> setTtsPreferredLocale(String locale) async {
    _ttsPreferredLocale = locale;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('ttsPreferredLocale', locale);
    notifyListeners();
  }

  Future<void> setTtsPreferredVoiceName(String voiceName) async {
    _ttsPreferredVoiceName = voiceName;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('ttsPreferredVoiceName', voiceName);
    notifyListeners();
  }

  Future<void> toggleEditMode() async {
    _isEditMode = !_isEditMode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isEditMode', _isEditMode);
    notifyListeners();
  }

  Future<void> setEditMode(bool value) async {
    _isEditMode = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isEditMode', _isEditMode);
    notifyListeners();
  }

  static const String masterPin = '1996';

  Future<void> _activateProfileStorage(String profileId) async {
    await AppDatabase.instance.switchForProfile(profileId);
    GamificationService.clearCache();
    try {
      await GkProgressService.instance.reload();
    } catch (_) {}
    try {
      await ReasoningProgressService.instance.reload();
    } catch (_) {}
    try {
      await TaskReminderService.instance.reloadFromDb();
    } catch (_) {}
    try {
      await AlarmService.instance.reloadFromDb();
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    _targetExamName =
        prefs.getString(AppDatabase.profileScopedKey('targetExamName')) ?? '';
    _targetExamDate =
        prefs.getString(AppDatabase.profileScopedKey('targetExamDate')) ?? '';
  }

  Future<void> _syncLockPrefsFromProfile(UserProfile profile) async {
    _lockPin = profile.pin;
    _isLockEnabled = profile.isLockEnabled;
    _isBiometricEnabled = profile.isBiometricEnabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('lockPin', profile.pin);
    await prefs.setBool('isLockEnabled', profile.isLockEnabled);
    await prefs.setBool('isBiometricEnabled', profile.isBiometricEnabled);
  }

  Future<void> registerUser({
    required String name,
    String email = '',
    String mobile = '',
    String gender = 'Male',
    String pin = masterPin,
    String? profilePicturePath,
    String? targetExam,
    bool createNew = false,
    bool? enablePinLock,
    bool? enableBiometric,
  }) async {
    final pinToSave = pin.trim().isNotEmpty ? pin.trim() : masterPin;
    final repo = UserProfileRepo();
    final shouldCreateNew = createNew;
    final profileId = shouldCreateNew
        ? 'profile_${DateTime.now().millisecondsSinceEpoch}'
        : (_userProfile.id.isNotEmpty ? _userProfile.id : 'default');

    final exams = targetExam != null && targetExam.trim().isNotEmpty
        ? (shouldCreateNew
            ? [targetExam.trim()]
            : [
                targetExam.trim(),
                ..._userProfile.targetExams.where((e) => e != targetExam.trim())
              ])
        : (shouldCreateNew
            ? const ['General Competitive Exams']
            : _userProfile.targetExams);

    final newProfile =
        (shouldCreateNew ? UserProfile() : _userProfile).copyWith(
      id: profileId,
      pin: pinToSave,
      isLockEnabled: enablePinLock ??
          (shouldCreateNew ? false : _userProfile.isLockEnabled),
      isBiometricEnabled: enableBiometric ??
          (shouldCreateNew ? false : _userProfile.isBiometricEnabled),
      name: name.trim().isNotEmpty ? name.trim() : 'Scholar',
      email: email.trim(),
      mobile: mobile.trim(),
      gender: gender.trim(),
      profilePicturePath: profilePicturePath ??
          (shouldCreateNew ? '' : _userProfile.profilePicturePath),
      isRegistered: true,
      targetExams: exams,
      lastUpdated: DateTime.now().millisecondsSinceEpoch,
    );

    await _activateProfileStorage(newProfile.id);
    await repo.upsertProfile(newProfile, makeActive: true);
    _allProfiles = await repo.getAllProfiles();
    _userProfile = newProfile;
    await _syncLockPrefsFromProfile(newProfile);
    _isAppUnlocked = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isRegistered', true);
    notifyListeners();
  }

  Future<void> switchProfile(String profileId,
      {bool keepLoggedOut = false}) async {
    final repo = UserProfileRepo();
    final next = await repo.setActiveProfile(
      profileId,
      isRegisteredOverride: keepLoggedOut ? false : null,
    );
    _allProfiles = await repo.getAllProfiles();
    _userProfile = next;
    await _syncLockPrefsFromProfile(next);
    if (!keepLoggedOut) {
      await _activateProfileStorage(next.id);
      _isAppUnlocked = !(next.isLockEnabled || next.isBiometricEnabled);
    } else {
      _isAppUnlocked = false;
    }
    notifyListeners();
  }

  Future<void> deleteProfile(String profileId) async {
    // Profile removal is intentionally disabled to prevent accidental data loss.
    return;
  }

  Future<void> updateProfilePicture(String path) async {
    final updated = _userProfile.copyWith(
      profilePicturePath: path,
      lastUpdated: DateTime.now().millisecondsSinceEpoch,
    );
    await updateUserProfile(updated);
  }

  Future<void> logout() async {
    await UserProfileRepo().logout();
    _userProfile = _userProfile.copyWith(isRegistered: false);
    _allProfiles = await UserProfileRepo().getAllProfiles();
    _isAppUnlocked = false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isRegistered', false);
    notifyListeners();
  }

  Future<void> clearRegistration() async {
    await UserProfileRepo().clearProfile();
    _userProfile = UserProfile(isRegistered: false);
    _allProfiles = [];
    _isAppUnlocked = false;
    notifyListeners();
  }

  Future<void> updateUserProfile(UserProfile newProfile) async {
    final repo = UserProfileRepo();
    _userProfile = newProfile;
    await repo.upsertProfile(newProfile, makeActive: true);
    _allProfiles = await repo.getAllProfiles();
    notifyListeners();
  }

  Future<void> setAiFlashcardCount(int count) async {
    _aiFlashcardCount = count;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('aiFlashcardCount', count);
    notifyListeners();
  }

  Future<void> setAiQuizEnabled(bool value) async {
    _isAiQuizEnabled = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isAiQuizEnabled', value);
    notifyListeners();
  }

  Future<void> setAiFlashcardsEnabled(bool value) async {
    _isAiFlashcardsEnabled = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isAiFlashcardsEnabled', value);
    notifyListeners();
  }

  Future<void> setAiTutorEnabled(bool value) async {
    _isAiTutorEnabled = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isAiTutorEnabled', value);
    notifyListeners();
  }

  Future<void> setAiPdfNotesEnabled(bool value) async {
    _isAiPdfNotesEnabled = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isAiPdfNotesEnabled', value);
    notifyListeners();
  }

  Future<void> setStudyFolderAndImportEnabled(bool value) async {
    _isStudyFolderAndImportEnabled = value;
    _allowFileControls = value;
    _allowFolderControls = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isStudyFolderAndImportEnabled', value);
    await prefs.setBool('allowFileControls', value);
    await prefs.setBool('allowFolderControls', value);
    notifyListeners();
  }

  Future<void> setAllowEditActions(bool value) async {
    _allowEditActions = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('allowEditActions', value);
    notifyListeners();
  }

  Future<void> setAllowFileControls(bool value) async {
    _allowFileControls = value;
    _isStudyFolderAndImportEnabled = _allowFileControls && _allowFolderControls;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('allowFileControls', value);
    await prefs.setBool(
        'isStudyFolderAndImportEnabled', _isStudyFolderAndImportEnabled);
    notifyListeners();
  }

  Future<void> setAllowFolderControls(bool value) async {
    _allowFolderControls = value;
    _isStudyFolderAndImportEnabled = _allowFileControls && _allowFolderControls;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('allowFolderControls', value);
    await prefs.setBool(
        'isStudyFolderAndImportEnabled', _isStudyFolderAndImportEnabled);
    notifyListeners();
  }

  /// Apply one of the Master Edit & View Control presets:
  /// - 'view_only': read-only mode across entire app
  /// - 'safe_edit': edit/files/folders ON, delete actions OFF
  /// - 'full_control': edit/files/folders/delete all ON
  Future<void> applyMasterControlPreset(String preset) async {
    final prefs = await SharedPreferences.getInstance();
    switch (preset) {
      case 'full_control':
        _isEditMode = true;
        _allowEditActions = true;
        _allowFileControls = true;
        _allowFolderControls = true;
        _showDeleteActions = true;
        break;
      case 'safe_edit':
        _isEditMode = true;
        _allowEditActions = true;
        _allowFileControls = true;
        _allowFolderControls = true;
        _showDeleteActions = false;
        break;
      case 'view_only':
      default:
        _isEditMode = false;
        break;
    }
    _isStudyFolderAndImportEnabled = _allowFileControls && _allowFolderControls;
    await prefs.setBool('isEditMode', _isEditMode);
    await prefs.setBool('allowEditActions', _allowEditActions);
    await prefs.setBool('allowFileControls', _allowFileControls);
    await prefs.setBool('allowFolderControls', _allowFolderControls);
    await prefs.setBool('showDeleteActions', _showDeleteActions);
    await prefs.setBool(
        'isStudyFolderAndImportEnabled', _isStudyFolderAndImportEnabled);
    notifyListeners();
  }

  Future<void> setCompletedAppTour(bool value) async {
    _hasCompletedAppTour = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('hasCompletedAppTour', value);
    notifyListeners();
  }

  Future<void> setTargetExam(String name, String dateStr) async {
    _targetExamName = name;
    _targetExamDate = dateStr;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppDatabase.profileScopedKey('targetExamName'), name);
    await prefs.setString(
        AppDatabase.profileScopedKey('targetExamDate'), dateStr);
    notifyListeners();
  }

  Future<void> clearTargetExam() async {
    _targetExamName = '';
    _targetExamDate = '';
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(AppDatabase.profileScopedKey('targetExamName'));
    await prefs.remove(AppDatabase.profileScopedKey('targetExamDate'));
    notifyListeners();
  }

  Future<void> toggleCategoryViewMode() async {
    _categoryViewMode = _categoryViewMode == 'grid' ? 'list' : 'grid';
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('categoryViewMode', _categoryViewMode);
    notifyListeners();
  }

  String get _effectivePin =>
      _userProfile.pin.isNotEmpty ? _userProfile.pin : _lockPin;

  bool _matchesActiveProfilePin(String pin) {
    final clean = pin.trim();
    if (clean.isEmpty) return false;
    final expected = _effectivePin.trim();
    if (expected.isNotEmpty) {
      return clean == expected;
    }
    return clean == masterPin;
  }

  bool unlockWithPin(String pin) {
    if (_matchesActiveProfilePin(pin)) {
      _isAppUnlocked = true;
      notifyListeners();
      return true;
    }
    return false;
  }

  Future<bool> loginWithPin(String pin) async {
    if (_matchesActiveProfilePin(pin)) {
      await _completeProfileLogin();
      return true;
    }
    return false;
  }

  Future<void> loginWithBiometric() async {
    await _completeProfileLogin();
  }

  Future<void> loginWithoutLock() async {
    await _completeProfileLogin();
  }

  Future<void> _completeProfileLogin() async {
    await _activateProfileStorage(_userProfile.id);
    _isAppUnlocked = true;
    final updated = _userProfile.copyWith(isRegistered: true);
    _userProfile = updated;
    await UserProfileRepo().upsertProfile(updated, makeActive: true);
    _allProfiles = await UserProfileRepo().getAllProfiles();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isRegistered', true);
    notifyListeners();
  }

  void unlockWithBiometric() {
    _isAppUnlocked = true;
    notifyListeners();
  }

  Future<void> setBiometricEnabled(bool enabled) async {
    _isBiometricEnabled = enabled;
    final updated = _userProfile.copyWith(isBiometricEnabled: enabled);
    _userProfile = updated;
    final repo = UserProfileRepo();
    await repo.upsertProfile(updated, makeActive: true);
    _allProfiles = await repo.getAllProfiles();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isBiometricEnabled', enabled);
    notifyListeners();
  }

  void lockApp() {
    if (hasAnyLock) {
      _isAppUnlocked = false;
      notifyListeners();
    }
  }

  Future<void> setLockPin(bool enabled, String pin) async {
    final cleanPin = pin.trim().isNotEmpty ? pin.trim() : _userProfile.pin;
    _isLockEnabled = enabled;
    _lockPin = cleanPin;
    _isAppUnlocked = true;
    final updated = _userProfile.copyWith(
      isLockEnabled: enabled,
      pin: cleanPin,
    );
    _userProfile = updated;
    final repo = UserProfileRepo();
    await repo.upsertProfile(updated, makeActive: true);
    _allProfiles = await repo.getAllProfiles();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isLockEnabled', enabled);
    await prefs.setString('lockPin', cleanPin);
    notifyListeners();
  }

  Future<void> setThemeStyle(String style) async {
    _themeStyle = style;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('themeStyle', style);
    await prefs.setBool(
        'isDarkMode',
        style == 'dark' ||
            style == 'amoled' ||
            style == 'midnight' ||
            style == 'twilight');
    notifyListeners();
  }

  Future<void> setAccentName(String accent) async {
    _accentName = accent;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('accentName', accent);
    notifyListeners();
  }

  Future<void> setReaderFilter(String filter) async {
    _readerFilter = filter;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('readerFilter', filter);
    notifyListeners();
  }

  Future<void> setScrollDirection(String direction) async {
    _scrollDirection = direction;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('scrollDirection', direction);
    notifyListeners();
  }

  Future<void> toggleDarkMode() async {
    final next = isDarkMode ? 'light' : 'dark';
    await setThemeStyle(next);
  }

  Future<void> setAiEnabled(bool value) async {
    _isAiEnabled = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isAiEnabled', value);
    notifyListeners();
  }

  Future<void> toggleAiEnabled() async {
    await setAiEnabled(!_isAiEnabled);
  }

  Future<void> setAiProvider(String provider) async {
    _aiProvider = provider;
    _aiModel = AiService.getDefaultModel(provider);
    _apiTestResult = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('aiProvider', provider);
    await prefs.setString('aiModel', _aiModel);
    notifyListeners();
  }

  Future<void> setProviderApiKey(String provider, String key) async {
    final cleanKey = key.trim();
    _apiTestResult = null;
    final prefs = await SharedPreferences.getInstance();
    switch (provider) {
      case AiService.providerOpenAi:
        _openaiApiKey = cleanKey;
        await prefs.setString('openaiApiKey', cleanKey);
        break;
      case AiService.providerClaude:
        _claudeApiKey = cleanKey;
        await prefs.setString('claudeApiKey', cleanKey);
        break;
      case AiService.providerDeepSeek:
        _deepseekApiKey = cleanKey;
        await prefs.setString('deepseekApiKey', cleanKey);
        break;
      case AiService.providerGemini:
      default:
        _geminiApiKey = cleanKey;
        await prefs.setString('geminiApiKey', cleanKey);
        break;
    }
    notifyListeners();
  }

  Future<void> setGeminiApiKey(String key) async {
    await setProviderApiKey(AiService.providerGemini, key);
  }

  Future<void> setAiModel(String model) async {
    _aiModel = model;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('aiModel', model);
    notifyListeners();
  }

  Future<void> setShowDeleteActions(bool value) async {
    _showDeleteActions = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('showDeleteActions', value);
    notifyListeners();
  }

  Future<bool> testApiKey() async {
    final key = activeApiKey;
    if (key.trim().isEmpty) {
      _apiTestResult =
          'Please enter an API key for $activeProviderDisplayName first.';
      notifyListeners();
      return false;
    }
    _isTestingApiKey = true;
    _apiTestResult = null;
    notifyListeners();

    final success = await AiService.testApiKey(
      provider: _aiProvider,
      apiKey: key,
      model: _aiModel,
    );
    _isTestingApiKey = false;
    _apiTestResult = success
        ? '✓ $activeProviderDisplayName connected & verified successfully!'
        : '✕ Connection failed. Please check key & internet.';
    notifyListeners();
    return success;
  }
}
