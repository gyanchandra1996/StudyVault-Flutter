import 'dart:convert';
import 'package:flutter/material.dart';
import '../theme/app_design.dart';

enum GkDifficulty { easy, medium, hard }

extension GkDifficultyExt on GkDifficulty {
  String get label {
    switch (this) {
      case GkDifficulty.easy:
        return 'Easy';
      case GkDifficulty.medium:
        return 'Medium';
      case GkDifficulty.hard:
        return 'Hard';
    }
  }

  String get labelHi {
    switch (this) {
      case GkDifficulty.easy:
        return 'आसान';
      case GkDifficulty.medium:
        return 'मध्यम';
      case GkDifficulty.hard:
        return 'कठिन';
    }
  }

  String localizedLabel(bool hi) => hi ? labelHi : label;

  int get defaultSeconds {
    switch (this) {
      case GkDifficulty.easy:
        return 35;
      case GkDifficulty.medium:
        return 30;
      case GkDifficulty.hard:
        return 25;
    }
  }

  int get xpMultiplier {
    switch (this) {
      case GkDifficulty.easy:
        return 10;
      case GkDifficulty.medium:
        return 16;
      case GkDifficulty.hard:
        return 24;
    }
  }

  Color get color {
    switch (this) {
      case GkDifficulty.easy:
        return AppDesign.greenAccent;
      case GkDifficulty.medium:
        return AppDesign.blueAccent;
      case GkDifficulty.hard:
        return AppDesign.orangeAccent;
    }
  }
}

enum GkCategory {
  history,
  geography,
  science,
  constitution,
  sports,
  currentAffairs,
  generalKnowledge,
  importantDays,
}

class GkCategoryMeta {
  final GkCategory category;
  final String titleEn;
  final String titleHi;
  final String subtitleEn;
  final String subtitleHi;
  final IconData icon;
  final Color color;
  final Color bgColor;

  const GkCategoryMeta({
    required this.category,
    required this.titleEn,
    required this.titleHi,
    required this.subtitleEn,
    required this.subtitleHi,
    required this.icon,
    required this.color,
    required this.bgColor,
  });

  String title(bool isHindi) => isHindi ? titleHi : titleEn;
  String subtitle(bool isHindi) => isHindi ? subtitleHi : subtitleEn;
}

const List<GkCategoryMeta> kGkCategories = [
  GkCategoryMeta(
    category: GkCategory.history,
    titleEn: 'History',
    titleHi: 'इतिहास',
    subtitleEn: 'Ancient, Medieval & Modern India',
    subtitleHi: 'प्राचीन, मध्यकालीन व आधुनिक इतिहास',
    icon: Icons.account_balance_rounded,
    color: AppDesign.orangeAccent,
    bgColor: AppDesign.orangeBg,
  ),
  GkCategoryMeta(
    category: GkCategory.geography,
    titleEn: 'Geography',
    titleHi: 'भूगोल',
    subtitleEn: 'Rivers, Mountains, Climate & States',
    subtitleHi: 'नदियाँ, पर्वत, जलवायु व राज्य',
    icon: Icons.public_rounded,
    color: AppDesign.greenAccent,
    bgColor: AppDesign.greenBg,
  ),
  GkCategoryMeta(
    category: GkCategory.science,
    titleEn: 'Science',
    titleHi: 'विज्ञान',
    subtitleEn: 'Physics, Chemistry & Biology',
    subtitleHi: 'भौतिकी, रसायन व जीव विज्ञान',
    icon: Icons.science_rounded,
    color: AppDesign.blueAccent,
    bgColor: AppDesign.blueBg,
  ),
  GkCategoryMeta(
    category: GkCategory.constitution,
    titleEn: 'Indian Constitution',
    titleHi: 'भारतीय संविधान',
    subtitleEn: 'Articles, Amendments & Parliament',
    subtitleHi: 'अनुच्छेद, संशोधन व संसद',
    icon: Icons.gavel_rounded,
    color: AppDesign.primary,
    bgColor: AppDesign.purpleBg,
  ),
  GkCategoryMeta(
    category: GkCategory.sports,
    titleEn: 'Sports',
    titleHi: 'खेल',
    subtitleEn: 'Olympics, Cricket & Trophies',
    subtitleHi: 'ओलंपिक, क्रिकेट व प्रमुख ट्रॉफियाँ',
    icon: Icons.sports_cricket_rounded,
    color: AppDesign.roseAccent,
    bgColor: AppDesign.roseBg,
  ),
  GkCategoryMeta(
    category: GkCategory.currentAffairs,
    titleEn: 'Current Affairs',
    titleHi: 'करेंट अफेयर्स',
    subtitleEn: 'National Missions, ISRO & Summits',
    subtitleHi: 'राष्ट्रीय मिशन, इसरो व सम्मेलन',
    icon: Icons.newspaper_rounded,
    color: Color(0xFF0D9488),
    bgColor: Color(0xFFCCFBF1),
  ),
  GkCategoryMeta(
    category: GkCategory.generalKnowledge,
    titleEn: 'General Knowledge',
    titleHi: 'सामान्य ज्ञान',
    subtitleEn: 'Awards, Firsts, Books & Culture',
    subtitleHi: 'पुरस्कार, प्रथम, पुस्तकें व संस्कृति',
    icon: Icons.lightbulb_rounded,
    color: Color(0xFFD97706),
    bgColor: Color(0xFFFEF3C7),
  ),
  GkCategoryMeta(
    category: GkCategory.importantDays,
    titleEn: 'Important Days',
    titleHi: 'महत्वपूर्ण दिवस',
    subtitleEn: 'National & International Dates',
    subtitleHi: 'राष्ट्रीय व अंतर्राष्ट्रीय दिवस',
    icon: Icons.event_available_rounded,
    color: Color(0xFF7C3AED),
    bgColor: Color(0xFFF3EFFF),
  ),
];

GkCategoryMeta getGkCategoryMeta(GkCategory cat) {
  return kGkCategories.firstWhere((m) => m.category == cat);
}

GkCategory parseGkCategory(String raw) {
  final s = raw.trim().toLowerCase();
  if (s.contains('history') || s.contains('इतिहास') || s.contains('itihaas')) {
    return GkCategory.history;
  }
  if (s.contains('geograph') || s.contains('भूगोल') || s == 'geo') {
    return GkCategory.geography;
  }
  if (s.contains('science') ||
      s.contains('विज्ञान') ||
      s.contains('physics') ||
      s.contains('chem') ||
      s.contains('bio')) {
    return GkCategory.science;
  }
  if (s.contains('constitut') ||
      s.contains('polity') ||
      s.contains('संविधान') ||
      s.contains('राजव्यवस्था')) {
    return GkCategory.constitution;
  }
  if (s.contains('sport') ||
      s.contains('खेल') ||
      s.contains('cricket') ||
      s.contains('olympic')) {
    return GkCategory.sports;
  }
  if (s.contains('current') ||
      s.contains('affair') ||
      s.contains('करेंट') ||
      s.contains('समसामयिकी')) {
    return GkCategory.currentAffairs;
  }
  if (s.contains('day') ||
      s.contains('date') ||
      s.contains('दिवस') ||
      s.contains('important')) {
    return GkCategory.importantDays;
  }
  return GkCategory.generalKnowledge;
}

class GkQuestion {
  final String id;
  final String questionEn;
  final String questionHi;
  final List<String> optionsEn;
  final List<String> optionsHi;
  final int correctIndex;
  final String explanationEn;
  final String explanationHi;
  final GkCategory category;
  final GkDifficulty difficulty;
  final String language; // 'both', 'en', 'hi'
  final bool isImported;
  final int createdAt;

  const GkQuestion({
    required this.id,
    required this.questionEn,
    this.questionHi = '',
    required this.optionsEn,
    this.optionsHi = const [],
    required this.correctIndex,
    this.explanationEn = '',
    this.explanationHi = '',
    required this.category,
    this.difficulty = GkDifficulty.medium,
    this.language = 'both',
    this.isImported = false,
    this.createdAt = 0,
  });

  String localizedQuestion(bool useHindi) {
    if (useHindi && questionHi.trim().isNotEmpty) return questionHi;
    if (questionEn.trim().isNotEmpty) return questionEn;
    return questionHi;
  }

  List<String> localizedOptions(bool useHindi) {
    if (useHindi &&
        optionsHi.length == 4 &&
        optionsHi.every((o) => o.trim().isNotEmpty)) {
      return optionsHi;
    }
    if (optionsEn.length == 4 && optionsEn.every((o) => o.trim().isNotEmpty)) {
      return optionsEn;
    }
    return optionsHi.length == 4 ? optionsHi : optionsEn;
  }

  String localizedExplanation(bool useHindi) {
    if (useHindi && explanationHi.trim().isNotEmpty) return explanationHi;
    if (explanationEn.trim().isNotEmpty) return explanationEn;
    return explanationHi;
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'question_en': questionEn,
        'question_hi': questionHi,
        'options_en_json': jsonEncode(optionsEn),
        'options_hi_json': jsonEncode(optionsHi),
        'correct_index': correctIndex.clamp(0, 3),
        'explanation_en': explanationEn,
        'explanation_hi': explanationHi,
        'category': category.name,
        'difficulty': difficulty.name,
        'language': language,
        'is_imported': isImported ? 1 : 0,
        'created_at':
            createdAt > 0 ? createdAt : DateTime.now().millisecondsSinceEpoch,
      };

  factory GkQuestion.fromMap(Map<String, dynamic> map) {
    List<String> decodeOpts(dynamic raw) {
      try {
        final decoded = jsonDecode(raw as String? ?? '[]');
        if (decoded is List) return decoded.map((e) => e.toString()).toList();
      } catch (_) {}
      return const [];
    }

    final catName = map['category'] as String? ?? '';
    final cat = GkCategory.values.firstWhere(
      (c) => c.name == catName,
      orElse: () => parseGkCategory(catName),
    );
    final diffName = map['difficulty'] as String? ?? 'medium';
    final diff = GkDifficulty.values.firstWhere(
      (d) => d.name == diffName,
      orElse: () => GkDifficulty.medium,
    );

    final optsEn = decodeOpts(map['options_en_json']);
    final optsHi = decodeOpts(map['options_hi_json']);

    return GkQuestion(
      id: map['id'] as String? ?? '',
      questionEn: map['question_en'] as String? ?? '',
      questionHi: map['question_hi'] as String? ?? '',
      optionsEn: optsEn.length == 4 ? optsEn : optsHi,
      optionsHi: optsHi,
      correctIndex: ((map['correct_index'] as num?)?.toInt() ?? 0).clamp(0, 3),
      explanationEn: map['explanation_en'] as String? ?? '',
      explanationHi: map['explanation_hi'] as String? ?? '',
      category: cat,
      difficulty: diff,
      language: map['language'] as String? ?? 'both',
      isImported: ((map['is_imported'] as num?)?.toInt() ?? 1) == 1,
      createdAt: (map['created_at'] as num?)?.toInt() ?? 0,
    );
  }
}

class GkScoreRecord {
  final String sessionId;
  final GkCategory category;
  final GkDifficulty difficulty;
  final String language;
  final int score;
  final int totalQuestions;
  final int xpEarned;
  final double avgSeconds;
  final int createdAt;

  const GkScoreRecord({
    required this.sessionId,
    required this.category,
    required this.difficulty,
    required this.language,
    required this.score,
    required this.totalQuestions,
    required this.xpEarned,
    required this.avgSeconds,
    required this.createdAt,
  });

  double get accuracyPercent =>
      totalQuestions == 0 ? 0 : (score / totalQuestions) * 100.0;

  factory GkScoreRecord.fromMap(Map<String, dynamic> map) {
    final catName = map['category'] as String? ?? 'generalKnowledge';
    final diffName = map['difficulty'] as String? ?? 'medium';
    return GkScoreRecord(
      sessionId: map['session_id'] as String? ?? '',
      category: GkCategory.values.firstWhere(
        (c) => c.name == catName,
        orElse: () => GkCategory.generalKnowledge,
      ),
      difficulty: GkDifficulty.values.firstWhere(
        (d) => d.name == diffName,
        orElse: () => GkDifficulty.medium,
      ),
      language: map['language'] as String? ?? 'en',
      score: (map['score'] as num?)?.toInt() ?? 0,
      totalQuestions: (map['total_questions'] as num?)?.toInt() ?? 0,
      xpEarned: (map['xp_earned'] as num?)?.toInt() ?? 0,
      avgSeconds: (map['avg_seconds'] as num?)?.toDouble() ?? 0,
      createdAt: (map['created_at'] as num?)?.toInt() ?? 0,
    );
  }
}

class GkStats {
  final int xp;
  final int streak;
  final int totalAttempted;
  final int totalCorrect;
  final double totalTimeSeconds;
  final String lastPlayDate;
  final Map<String, int> categoryCompletedCount;
  final int highScorePercent;

  const GkStats({
    this.xp = 0,
    this.streak = 0,
    this.totalAttempted = 0,
    this.totalCorrect = 0,
    this.totalTimeSeconds = 0,
    this.lastPlayDate = '',
    this.categoryCompletedCount = const {},
    this.highScorePercent = 0,
  });

  int get level => (xp ~/ 100) + 1;
  double get accuracyPercent =>
      totalAttempted == 0 ? 0 : (totalCorrect / totalAttempted) * 100.0;
  double get avgSolveSeconds =>
      totalAttempted == 0 ? 0 : totalTimeSeconds / totalAttempted;

  Map<String, dynamic> toMap() => {
        'xp': xp,
        'streak': streak,
        'totalAttempted': totalAttempted,
        'totalCorrect': totalCorrect,
        'totalTimeSeconds': totalTimeSeconds,
        'lastPlayDate': lastPlayDate,
        'categoryCompletedCount': categoryCompletedCount,
        'highScorePercent': highScorePercent,
      };

  factory GkStats.fromMap(Map<String, dynamic> map) {
    return GkStats(
      xp: (map['xp'] as num?)?.toInt() ?? 0,
      streak: (map['streak'] as num?)?.toInt() ?? 0,
      totalAttempted: (map['totalAttempted'] as num?)?.toInt() ?? 0,
      totalCorrect: (map['totalCorrect'] as num?)?.toInt() ?? 0,
      totalTimeSeconds: (map['totalTimeSeconds'] as num?)?.toDouble() ?? 0,
      lastPlayDate: map['lastPlayDate'] as String? ?? '',
      categoryCompletedCount:
          Map<String, int>.from(map['categoryCompletedCount'] ?? const {}),
      highScorePercent: (map['highScorePercent'] as num?)?.toInt() ?? 0,
    );
  }
}
