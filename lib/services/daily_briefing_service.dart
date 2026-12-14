import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  factory DailyBriefingEntry.fromJson(Map<String, dynamic> json) => DailyBriefingEntry(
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

  DailyGoalItem copyWith({String? title, bool? isCompleted, String? dateKey}) => DailyGoalItem(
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
  static const String _freqKey = 'daily_briefing_freq_v1'; // 'every_open' | 'once_per_day'
  static const String _lastShownDateKey = 'daily_briefing_last_date_v1';
  static const String _topicsKey = 'daily_briefing_topics_v1';
  static const String _customItemsKey = 'daily_briefing_custom_items_v1';
  static const String _goalsKey = 'daily_briefing_goals_v1';
  static const String _bookmarksKey = 'daily_briefing_bookmarks_v1';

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
      text: 'Discipline is choosing between what you want now and what you want most.',
      subtitle: 'Daily Study Mindset',
    ),
    DailyBriefingEntry(
      id: 'q2',
      type: 'quote',
      topic: 'Motivation',
      text: 'Small daily improvements over time lead to extraordinary exam results.',
      subtitle: 'Consistency Rule',
    ),
    DailyBriefingEntry(
      id: 'q3',
      type: 'quote',
      topic: 'Motivation',
      text: 'उत्तिष्ठत जाग्रत प्राप्य वरान्निबोधत — Arise, awake, and stop not till the goal is reached.',
      subtitle: 'Swami Vivekananda',
    ),
    DailyBriefingEntry(
      id: 'q4',
      type: 'quote',
      topic: 'Motivation',
      text: 'Revision turns short-term reading into unshakeable exam-hall confidence.',
      subtitle: 'Smart Revision Principle',
    ),
    DailyBriefingEntry(
      id: 'gk_pol1',
      type: 'gk',
      topic: 'Indian Polity',
      text: 'Article 21A (86th Constitutional Amendment, 2002) guarantees free and compulsory education for children aged 6–14 years.',
      subtitle: 'Fundamental Rights • Constitution of India',
    ),
    DailyBriefingEntry(
      id: 'gk_pol2',
      type: 'gk',
      topic: 'Indian Polity',
      text: 'Article 32 is called the "Heart and Soul of the Constitution" by Dr. B.R. Ambedkar (Right to Constitutional Remedies).',
      subtitle: '5 Writs: Habeas Corpus, Mandamus, Prohibition, Certiorari, Quo Warranto',
    ),
    DailyBriefingEntry(
      id: 'gk_pol3',
      type: 'gk',
      topic: 'Indian Polity',
      text: 'The 73rd Amendment Act (1992) added Part IX and the 11th Schedule (29 subjects) for Panchayati Raj Institutions.',
      subtitle: 'Local Self-Government',
    ),
    DailyBriefingEntry(
      id: 'gk_sci1',
      type: 'gk',
      topic: 'Science & Tech',
      text: 'Vitamin C (Ascorbic Acid) and Vitamin B-Complex are water-soluble, while Vitamins A, D, E, and K are fat-soluble.',
      subtitle: 'Biology • Nutrition',
    ),
    DailyBriefingEntry(
      id: 'gk_sci2',
      type: 'gk',
      topic: 'Science & Tech',
      text: 'ISRO’s Aditya-L1 is India’s first solar observatory placed at Lagrange Point L1 (~1.5 million km from Earth).',
      subtitle: 'Space Technology',
    ),
    DailyBriefingEntry(
      id: 'gk_sci3',
      type: 'gk',
      topic: 'Science & Tech',
      text: 'SI Unit of Electric Capacitance is Farad (F), Magnetic Flux is Weber (Wb), and Inductance is Henry (H).',
      subtitle: 'Physics • SI Units',
    ),
    DailyBriefingEntry(
      id: 'gk_his1',
      type: 'gk',
      topic: 'History & Culture',
      text: 'The Champaran Satyagraha (1917) in Bihar was Mahatma Gandhi’s first active Civil Disobedience movement in India.',
      subtitle: 'Modern Indian History',
    ),
    DailyBriefingEntry(
      id: 'gk_his2',
      type: 'gk',
      topic: 'History & Culture',
      text: 'Dholavira (Gujarat) is a UNESCO World Heritage Indus Valley site famous for its sophisticated water conservation system.',
      subtitle: 'Ancient History • Harappan Civilization',
    ),
    DailyBriefingEntry(
      id: 'gk_geo1',
      type: 'gk',
      topic: 'Geography & Economy',
      text: 'The Tropic of Cancer (23.5° N) passes through 8 Indian states: GJ, RJ, MP, CG, JH, WB, TR, and MZ.',
      subtitle: 'Indian Geography',
    ),
    DailyBriefingEntry(
      id: 'gk_geo2',
      type: 'gk',
      topic: 'Geography & Economy',
      text: 'Repo Rate is the rate at which RBI lends short-term funds to commercial banks; Reverse Repo is where RBI absorbs liquidity.',
      subtitle: 'Monetary Policy • Economics',
    ),
    DailyBriefingEntry(
      id: 'gk_cs1',
      type: 'gk',
      topic: 'Computer & IT',
      text: 'OSI Model has 7 layers: Physical, Data Link, Network, Transport, Session, Presentation, Application (Please Do Not Throw Sausage Pizza Away).',
      subtitle: 'Computer Networks',
    ),
    DailyBriefingEntry(
      id: 'gk_cs2',
      type: 'gk',
      topic: 'Computer & IT',
      text: 'Time complexity of Binary Search is O(log n), QuickSort average case is O(n log n), and Hash Table lookup is O(1) average.',
      subtitle: 'Data Structures & Algorithms',
    ),
  ];

  bool _loaded = false;
  bool _enabled = true;
  String _frequency = 'every_open';
  String _lastShownDate = '';
  List<String> _selectedTopics = ['Motivation', 'Indian Polity', 'Science & Tech'];
  List<DailyBriefingEntry> _customItems = [];
  List<DailyGoalItem> _goals = [];
  Set<String> _bookmarkedIds = {};

  bool get enabled => _enabled;
  String get frequency => _frequency;
  List<String> get selectedTopics => List.unmodifiable(_selectedTopics);
  List<DailyBriefingEntry> get customItems => List.unmodifiable(_customItems);
  List<DailyGoalItem> get goals => List.unmodifiable(_goals);
  Set<String> get bookmarkedIds => Set.unmodifiable(_bookmarkedIds);

  static String get todayKey => DateFormat('yyyy-MM-dd').format(DateTime.now());

  Future<void> initialize() async {
    if (_loaded) return;
    final prefs = await SharedPreferences.getInstance();
    _enabled = prefs.getBool(_enabledKey) ?? true;
    _frequency = prefs.getString(_freqKey) ?? 'every_open';
    _lastShownDate = prefs.getString(_lastShownDateKey) ?? '';
    _selectedTopics = prefs.getStringList(_topicsKey) ?? ['Motivation', 'Indian Polity', 'Science & Tech'];
    if (_selectedTopics.isEmpty) {
      _selectedTopics = ['Motivation', 'Indian Polity'];
    }
    _bookmarkedIds = (prefs.getStringList(_bookmarksKey) ?? []).toSet();

    try {
      final rawCustom = prefs.getString(_customItemsKey);
      if (rawCustom != null && rawCustom.isNotEmpty) {
        final decoded = jsonDecode(rawCustom) as List<dynamic>;
        _customItems = decoded.map((e) => DailyBriefingEntry.fromJson(e as Map<String, dynamic>)).toList();
      }
    } catch (_) {}

    try {
      final rawGoals = prefs.getString(_goalsKey);
      if (rawGoals != null && rawGoals.isNotEmpty) {
        final decoded = jsonDecode(rawGoals) as List<dynamic>;
        _goals = decoded.map((e) => DailyGoalItem.fromJson(e as Map<String, dynamic>)).toList();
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
          await prefs.setString(_goalsKey, jsonEncode(_goals.map((g) => g.toJson()).toList()));
        }
      } else {
        _goals = [
          DailyGoalItem(id: 'g_default_1', title: 'Revise 1 Topic / PDF Notes', dateKey: todayKey),
          DailyGoalItem(id: 'g_default_2', title: 'Complete 1 Practice Quiz', dateKey: todayKey),
        ];
        await prefs.setString(_goalsKey, jsonEncode(_goals.map((g) => g.toJson()).toList()));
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
    await prefs.setString(_customItemsKey, jsonEncode(_customItems.map((e) => e.toJson()).toList()));
    notifyListeners();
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
    await prefs.setString(_goalsKey, jsonEncode(_goals.map((g) => g.toJson()).toList()));
  }
}
