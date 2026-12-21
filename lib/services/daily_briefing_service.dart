import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'notification_service.dart';

class DailyBriefingEntry {
  final String id;
  final String type; // 'quote' | 'gk'
  final String topic;
  final String text;
  final String subtitle;
  final bool isCustom;

  const DailyBriefingEntry({
    required this.id,
    required this.type,
    required this.topic,
    required this.text,
    this.subtitle = '',
    this.isCustom = false,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'topic': topic,
        'text': text,
        'subtitle': subtitle,
        'isCustom': isCustom,
      };

  factory DailyBriefingEntry.fromJson(Map<String, dynamic> json) =>
      DailyBriefingEntry(
        id: (json['id'] as String?) ?? '',
        type: (json['type'] as String?) ?? 'gk',
        topic: (json['topic'] as String?) ?? 'General',
        text: (json['text'] as String?) ?? '',
        subtitle: (json['subtitle'] as String?) ?? '',
        isCustom: (json['isCustom'] as bool?) ?? false,
      );
}

class DailyGoalItem {
  final String id;
  final String title;
  final bool isCompleted;
  final String dateKey;

  const DailyGoalItem({
    required this.id,
    required this.title,
    this.isCompleted = false,
    required this.dateKey,
  });

  DailyGoalItem copyWith({String? title, bool? isCompleted, String? dateKey}) =>
      DailyGoalItem(
        id: id,
        title: title ?? this.title,
        isCompleted: isCompleted ?? this.isCompleted,
        dateKey: dateKey ?? this.dateKey,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'isCompleted': isCompleted,
        'dateKey': dateKey,
      };

  factory DailyGoalItem.fromJson(Map<String, dynamic> json) => DailyGoalItem(
        id: (json['id'] as String?) ?? '',
        title: (json['title'] as String?) ?? '',
        isCompleted: (json['isCompleted'] as bool?) ?? false,
        dateKey: (json['dateKey'] as String?) ?? '',
      );
}

class DailyBriefingService extends ChangeNotifier {
  DailyBriefingService._();
  static final DailyBriefingService instance = DailyBriefingService._();

  static const String _enabledKey = 'daily_briefing_enabled_v1';
  static const String _freqKey =
      'daily_briefing_freq_v1'; // 'every_open' | 'once_per_day'
  static const String _lastShownDateKey = 'daily_briefing_last_date_v1';
  static const String _topicsKey = 'daily_briefing_topics_v1';
  static const String _customItemsKey = 'daily_briefing_custom_items_v1';
  static const String _goalsKey = 'daily_briefing_goals_v1';
  static const String _bookmarksKey = 'daily_briefing_bookmarks_v1';
  static const String _notifyEnabledKey = 'daily_quote_notify_enabled_v1';
  static const String _notifyContentModeKey =
      'daily_quote_notify_content_v1'; // 'quote' | 'gk' | 'both'
  static const String _notifyScheduleModeKey =
      'daily_quote_notify_schedule_v1'; // 'on_open' | 'daily' | 'both'
  static const String _notifyHourKey = 'daily_quote_notify_hour_v1';
  static const String _notifyMinuteKey = 'daily_quote_notify_minute_v1';
  static const String _lastNotifyDateKey = 'daily_quote_last_notify_date_v1';

  static const List<String> allTopics = [
    'Motivation',
    'Indian Polity',
    'Science & Tech',
    'History & Culture',
    'Geography & Economy',
    'Computer & IT',
  ];

  static const List<DailyBriefingEntry> builtInBank = [
    DailyBriefingEntry(
      id: 'q1',
      type: 'quote',
      topic: 'Motivation',
      text:
          'Discipline is choosing between what you want now and what you want most.',
      subtitle: 'Daily Study Mindset',
    ),
    DailyBriefingEntry(
      id: 'q2',
      type: 'quote',
      topic: 'Motivation',
      text:
          'Small daily improvements over time lead to extraordinary exam results.',
      subtitle: 'Consistency Rule',
    ),
    DailyBriefingEntry(
      id: 'q3',
      type: 'quote',
      topic: 'Motivation',
      text:
          'उत्तिष्ठत जाग्रत प्राप्य वरान्निबोधत — Arise, awake, and stop not till the goal is reached.',
      subtitle: 'Swami Vivekananda',
    ),
    DailyBriefingEntry(
      id: 'q4',
      type: 'quote',
      topic: 'Motivation',
      text:
          'Revision turns short-term reading into unshakeable exam-hall confidence.',
      subtitle: 'Smart Revision Principle',
    ),
    DailyBriefingEntry(
      id: 'gk_pol1',
      type: 'gk',
      topic: 'Indian Polity',
      text:
          'Article 21A (86th Constitutional Amendment, 2002) guarantees free and compulsory education for children aged 6–14 years.',
      subtitle: 'Fundamental Rights • Constitution of India',
    ),
    DailyBriefingEntry(
      id: 'gk_pol2',
      type: 'gk',
      topic: 'Indian Polity',
      text:
          'Article 32 is called the "Heart and Soul of the Constitution" by Dr. B.R. Ambedkar (Right to Constitutional Remedies).',
      subtitle:
          '5 Writs: Habeas Corpus, Mandamus, Prohibition, Certiorari, Quo Warranto',
    ),
    DailyBriefingEntry(
      id: 'gk_pol3',
      type: 'gk',
      topic: 'Indian Polity',
      text:
          'The 73rd Amendment Act (1992) added Part IX and the 11th Schedule (29 subjects) for Panchayati Raj Institutions.',
      subtitle: 'Local Self-Government',
    ),
    DailyBriefingEntry(
      id: 'gk_sci1',
      type: 'gk',
      topic: 'Science & Tech',
      text:
          'Vitamin C (Ascorbic Acid) and Vitamin B-Complex are water-soluble, while Vitamins A, D, E, and K are fat-soluble.',
      subtitle: 'Biology • Nutrition',
    ),
    DailyBriefingEntry(
      id: 'gk_sci2',
      type: 'gk',
      topic: 'Science & Tech',
      text:
          'ISRO’s Aditya-L1 is India’s first solar observatory placed at Lagrange Point L1 (~1.5 million km from Earth).',
      subtitle: 'Space Technology',
    ),
    DailyBriefingEntry(
      id: 'gk_sci3',
      type: 'gk',
      topic: 'Science & Tech',
      text:
          'SI Unit of Electric Capacitance is Farad (F), Magnetic Flux is Weber (Wb), and Inductance is Henry (H).',
      subtitle: 'Physics • SI Units',
    ),
    DailyBriefingEntry(
      id: 'gk_his1',
      type: 'gk',
      topic: 'History & Culture',
      text:
          'The Champaran Satyagraha (1917) in Bihar was Mahatma Gandhi’s first active Civil Disobedience movement in India.',
      subtitle: 'Modern Indian History',
    ),
    DailyBriefingEntry(
      id: 'gk_his2',
      type: 'gk',
      topic: 'History & Culture',
      text:
          'Dholavira (Gujarat) is a UNESCO World Heritage Indus Valley site famous for its sophisticated water conservation system.',
      subtitle: 'Ancient History • Harappan Civilization',
    ),
    DailyBriefingEntry(
      id: 'gk_geo1',
      type: 'gk',
      topic: 'Geography & Economy',
      text:
          'The Tropic of Cancer (23.5° N) passes through 8 Indian states: GJ, RJ, MP, CG, JH, WB, TR, and MZ.',
      subtitle: 'Indian Geography',
    ),
    DailyBriefingEntry(
      id: 'gk_geo2',
      type: 'gk',
      topic: 'Geography & Economy',
      text:
          'Repo Rate is the rate at which RBI lends short-term funds to commercial banks; Reverse Repo is where RBI absorbs liquidity.',
      subtitle: 'Monetary Policy • Economics',
    ),
    DailyBriefingEntry(
      id: 'gk_cs1',
      type: 'gk',
      topic: 'Computer & IT',
      text:
          'OSI Model has 7 layers: Physical, Data Link, Network, Transport, Session, Presentation, Application (Please Do Not Throw Sausage Pizza Away).',
      subtitle: 'Computer Networks',
    ),
    DailyBriefingEntry(
      id: 'gk_cs2',
      type: 'gk',
      topic: 'Computer & IT',
      text:
          'Time complexity of Binary Search is O(log n), QuickSort average case is O(n log n), and Hash Table lookup is O(1) average.',
      subtitle: 'Data Structures & Algorithms',
    ),
  ];

  bool _loaded = false;
  bool _enabled = true;
  String _frequency = 'every_open';
  String _lastShownDate = '';
  List<String> _selectedTopics = [
    'Motivation',
    'Indian Polity',
    'Science & Tech'
  ];
  List<DailyBriefingEntry> _customItems = [];
  List<DailyGoalItem> _goals = [];
  Set<String> _bookmarkedIds = {};
  bool _notifyQuotesEnabled = true;
  String _notifyContentMode = 'both';
  String _notifyScheduleMode = 'both';
  int _notifyHour = 8;
  int _notifyMinute = 0;
  String _lastNotifyDate = '';

  bool get enabled => _enabled;
  String get frequency => _frequency;
  List<String> get selectedTopics => List.unmodifiable(_selectedTopics);
  List<DailyBriefingEntry> get customItems => List.unmodifiable(_customItems);
  List<DailyGoalItem> get goals => List.unmodifiable(_goals);
  Set<String> get bookmarkedIds => Set.unmodifiable(_bookmarkedIds);
  bool get notifyQuotesEnabled => _notifyQuotesEnabled;
  String get notifyContentMode => _notifyContentMode;
  String get notifyScheduleMode => _notifyScheduleMode;
  int get notifyHour => _notifyHour;
  int get notifyMinute => _notifyMinute;

  static String get todayKey => DateFormat('yyyy-MM-dd').format(DateTime.now());

  Future<void> initialize() async {
    if (_loaded) return;
    final prefs = await SharedPreferences.getInstance();
    _enabled = prefs.getBool(_enabledKey) ?? true;
    _frequency = prefs.getString(_freqKey) ?? 'every_open';
    _lastShownDate = prefs.getString(_lastShownDateKey) ?? '';
    _selectedTopics = prefs.getStringList(_topicsKey) ??
        ['Motivation', 'Indian Polity', 'Science & Tech'];
    if (_selectedTopics.isEmpty) {
      _selectedTopics = ['Motivation', 'Indian Polity'];
    }
    _bookmarkedIds = (prefs.getStringList(_bookmarksKey) ?? []).toSet();
    _notifyQuotesEnabled = prefs.getBool(_notifyEnabledKey) ?? true;
    _notifyContentMode = prefs.getString(_notifyContentModeKey) ?? 'both';
    _notifyScheduleMode = prefs.getString(_notifyScheduleModeKey) ?? 'both';
    _notifyHour = prefs.getInt(_notifyHourKey) ?? 8;
    _notifyMinute = prefs.getInt(_notifyMinuteKey) ?? 0;
    _lastNotifyDate = prefs.getString(_lastNotifyDateKey) ?? '';

    try {
      final rawCustom = prefs.getString(_customItemsKey);
      if (rawCustom != null && rawCustom.isNotEmpty) {
        final decoded = jsonDecode(rawCustom) as List<dynamic>;
        _customItems = decoded
            .map((e) => DailyBriefingEntry.fromJson(e as Map<String, dynamic>))
            .toList();
      }
    } catch (_) {}

    try {
      final rawGoals = prefs.getString(_goalsKey);
      if (rawGoals != null && rawGoals.isNotEmpty) {
        final decoded = jsonDecode(rawGoals) as List<dynamic>;
        _goals = decoded
            .map((e) => DailyGoalItem.fromJson(e as Map<String, dynamic>))
            .toList();
        // Reset completed status for recurring daily goals from previous days, keeping pending ones
        final today = todayKey;
        bool changed = false;
        _goals = _goals.map((g) {
          if (g.dateKey != today && g.isCompleted) {
            changed = true;
            return g.copyWith(isCompleted: false, dateKey: today);
          }
          if (g.dateKey != today) {
            changed = true;
            return g.copyWith(dateKey: today);
          }
          return g;
        }).toList();
        if (changed) {
          await prefs.setString(
              _goalsKey, jsonEncode(_goals.map((g) => g.toJson()).toList()));
        }
      } else {
        _goals = [
          DailyGoalItem(
              id: 'g_default_1',
              title: 'Revise 1 Topic / PDF Notes',
              dateKey: todayKey),
          DailyGoalItem(
              id: 'g_default_2',
              title: 'Complete 1 Practice Quiz',
              dateKey: todayKey),
        ];
        await prefs.setString(
            _goalsKey, jsonEncode(_goals.map((g) => g.toJson()).toList()));
      }
    } catch (_) {}

    _loaded = true;
    notifyListeners();
  }

  Future<bool> shouldShowOnOpen() async {
    await initialize();
    if (!_enabled) return false;
    if (_frequency == 'once_per_day' && _lastShownDate == todayKey) {
      return false;
    }
    return true;
  }

  Future<void> markShownToday() async {
    _lastShownDate = todayKey;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_lastShownDateKey, _lastShownDate);
  }

  List<DailyBriefingEntry> getFilteredFeed() {
    final activeTopics = _selectedTopics.toSet();
    final combined = <DailyBriefingEntry>[
      ..._customItems,
      ...builtInBank.where((e) => activeTopics.contains(e.topic)),
    ];
    if (combined.isEmpty) return builtInBank;
    return combined;
  }

  Future<void> setEnabled(bool val) async {
    _enabled = val;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledKey, val);
    notifyListeners();
  }

  Future<void> setFrequency(String freq) async {
    _frequency = freq;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_freqKey, freq);
    notifyListeners();
  }

  Future<void> setSelectedTopics(List<String> topics) async {
    _selectedTopics = topics.isEmpty ? ['Motivation'] : List.from(topics);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_topicsKey, _selectedTopics);
    notifyListeners();
  }

  Future<void> toggleTopic(String topic) async {
    final next = List<String>.from(_selectedTopics);
    if (next.contains(topic)) {
      if (next.length > 1) next.remove(topic);
    } else {
      next.add(topic);
    }
    await setSelectedTopics(next);
  }

  Future<void> addCustomEntry({
    required String type,
    required String topic,
    required String text,
    String subtitle = 'My Saved Highlight',
  }) async {
    final clean = text.trim();
    if (clean.isEmpty) return;
    final entry = DailyBriefingEntry(
      id: 'custom_${DateTime.now().millisecondsSinceEpoch}',
      type: type,
      topic: topic,
      text: clean,
      subtitle: subtitle,
      isCustom: true,
    );
    _customItems.insert(0, entry);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_customItemsKey,
        jsonEncode(_customItems.map((e) => e.toJson()).toList()));
    notifyListeners();
  }

  Future<void> updateCustomEntry({
    required String id,
    required String type,
    required String topic,
    required String text,
    String subtitle = '',
  }) async {
    final clean = text.trim();
    if (clean.isEmpty) return;
    final idx = _customItems.indexWhere((e) => e.id == id);
    if (idx == -1) return;
    _customItems[idx] = DailyBriefingEntry(
      id: id,
      type: type,
      topic: topic,
      text: clean,
      subtitle:
          subtitle.trim().isNotEmpty ? subtitle.trim() : 'My Saved Highlight',
      isCustom: true,
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_customItemsKey,
        jsonEncode(_customItems.map((e) => e.toJson()).toList()));
    notifyListeners();
  }

  Future<void> deleteCustomEntry(String id) async {
    _customItems.removeWhere((e) => e.id == id);
    _bookmarkedIds.remove(id);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_customItemsKey,
        jsonEncode(_customItems.map((e) => e.toJson()).toList()));
    await prefs.setStringList(_bookmarksKey, _bookmarkedIds.toList());
    notifyListeners();
  }

  /// Imports multiple custom quotes/GK entries from multi-line text.
  /// Optional author/source can be separated with `|` (e.g. `Quote text | Author`).
  Future<int> addBulkCustomEntries({
    required String rawText,
    required String type,
    required String topic,
  }) async {
    final lines = rawText
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    if (lines.isEmpty) return 0;
    final existingTexts = _customItems.map((e) => e.text.toLowerCase()).toSet();
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    int added = 0;
    for (int i = 0; i < lines.length; i++) {
      final line = lines[i];
      final parts = line.split('|');
      final quoteText = parts.first.trim();
      if (quoteText.isEmpty ||
          existingTexts.contains(quoteText.toLowerCase())) {
        continue;
      }
      final author = parts.length > 1
          ? parts.sublist(1).join('|').trim()
          : 'My Saved Highlight';
      _customItems.insert(
        0,
        DailyBriefingEntry(
          id: 'custom_${nowMs}_$i',
          type: type,
          topic: topic,
          text: quoteText,
          subtitle: author.isNotEmpty ? author : 'My Saved Highlight',
          isCustom: true,
        ),
      );
      existingTexts.add(quoteText.toLowerCase());
      added++;
    }
    if (added > 0) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_customItemsKey,
          jsonEncode(_customItems.map((e) => e.toJson()).toList()));
      notifyListeners();
    }
    return added;
  }

  Future<void> reloadFromPrefs() async {
    _loaded = false;
    await initialize();
  }

  Future<void> toggleBookmark(String id) async {
    if (_bookmarkedIds.contains(id)) {
      _bookmarkedIds.remove(id);
    } else {
      _bookmarkedIds.add(id);
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_bookmarksKey, _bookmarkedIds.toList());
    notifyListeners();
  }

  Future<void> addGoal(String title) async {
    final clean = title.trim();
    if (clean.isEmpty) return;
    _goals.add(
      DailyGoalItem(
        id: 'goal_${DateTime.now().millisecondsSinceEpoch}',
        title: clean,
        dateKey: todayKey,
      ),
    );
    await _persistGoals();
    notifyListeners();
  }

  Future<void> toggleGoal(String id) async {
    _goals = _goals
        .map((g) => g.id == id ? g.copyWith(isCompleted: !g.isCompleted) : g)
        .toList();
    await _persistGoals();
    notifyListeners();
  }

  Future<void> deleteGoal(String id) async {
    _goals.removeWhere((g) => g.id == id);
    await _persistGoals();
    notifyListeners();
  }

  Future<void> _persistGoals() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _goalsKey, jsonEncode(_goals.map((g) => g.toJson()).toList()));
  }

  DailyBriefingEntry pickEntryForNotification() {
    final feed = getFilteredFeed();
    List<DailyBriefingEntry> pool = feed;
    if (_notifyContentMode == 'quote') {
      final quotes = feed.where((e) => e.type == 'quote').toList();
      if (quotes.isNotEmpty) {
        pool = quotes;
      } else {
        pool = builtInBank.where((e) => e.type == 'quote').toList();
      }
    } else if (_notifyContentMode == 'gk') {
      final gks = feed.where((e) => e.type == 'gk').toList();
      if (gks.isNotEmpty) {
        pool = gks;
      } else {
        pool = builtInBank.where((e) => e.type == 'gk').toList();
      }
    }
    if (pool.isEmpty) pool = builtInBank;
    final daySeed =
        DateTime.now().difference(DateTime(2025, 1, 1)).inDays.abs();
    return pool[daySeed % pool.length];
  }

  ({String title, String body}) formatEntryNotification(
      DailyBriefingEntry entry) {
    final prefix = entry.type == 'quote' ? '✨ Daily Quote' : '📚 Daily GK';
    final title = '$prefix • ${entry.topic}';
    final body = entry.subtitle.isNotEmpty
        ? '"${entry.text}"\n— ${entry.subtitle}'
        : entry.text;
    return (title: title, body: body);
  }

  Future<void> sendQuoteNotificationNow({DailyBriefingEntry? entry}) async {
    await initialize();
    final target = entry ?? pickEntryForNotification();
    final formatted = formatEntryNotification(target);
    await NotificationService.instance.showQuoteOrGkNotification(
      title: formatted.title,
      body: formatted.body,
    );
  }

  Future<void> syncQuoteNotificationSchedule() async {
    await initialize();
    if (!_notifyQuotesEnabled) {
      await NotificationService.instance.cancelDailyQuoteNotification();
      return;
    }
    if (_notifyScheduleMode == 'daily' || _notifyScheduleMode == 'both') {
      final formatted = formatEntryNotification(pickEntryForNotification());
      await NotificationService.instance.scheduleDailyQuoteNotification(
        title: formatted.title,
        body: formatted.body,
        hour: _notifyHour,
        minute: _notifyMinute,
      );
    } else {
      await NotificationService.instance.cancelDailyQuoteNotification();
    }
  }

  Future<void> triggerStartupQuoteNotificationIfNeeded() async {
    await initialize();
    await syncQuoteNotificationSchedule();
    if (!_notifyQuotesEnabled) return;
    if (_notifyScheduleMode != 'on_open' && _notifyScheduleMode != 'both') {
      return;
    }
    if (_lastNotifyDate == todayKey && _notifyScheduleMode == 'both') return;
    await sendQuoteNotificationNow();
    _lastNotifyDate = todayKey;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_lastNotifyDateKey, _lastNotifyDate);
  }

  Future<void> setNotifyQuotesEnabled(bool val) async {
    _notifyQuotesEnabled = val;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_notifyEnabledKey, val);
    await syncQuoteNotificationSchedule();
    notifyListeners();
  }

  Future<void> setNotifyContentMode(String mode) async {
    _notifyContentMode = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_notifyContentModeKey, mode);
    await syncQuoteNotificationSchedule();
    notifyListeners();
  }

  Future<void> setNotifyScheduleMode(String mode) async {
    _notifyScheduleMode = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_notifyScheduleModeKey, mode);
    await syncQuoteNotificationSchedule();
    notifyListeners();
  }

  Future<void> setNotifyTime(int hour, int minute) async {
    _notifyHour = hour.clamp(0, 23);
    _notifyMinute = minute.clamp(0, 59);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_notifyHourKey, _notifyHour);
    await prefs.setInt(_notifyMinuteKey, _notifyMinute);
    await syncQuoteNotificationSchedule();
    notifyListeners();
  }
}
