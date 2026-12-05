import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import '../database/app_database.dart';
import '../models/reasoning_models.dart';
import 'gamification_service.dart';

class ReasoningStats {
  final int xp;
  final int coins;
  final int streak;
  final int totalAttempted;
  final int totalCorrect;
  final double totalTimeSeconds;
  final String lastPlayDate;
  final String dailyChallengeDate;
  final List<String> unlockedBadges;
  final Map<String, int> categoryMaxLevel; // category.name -> 0..3 (Easy..Expert)
  final Map<String, int> categoryCompletedCount;

  const ReasoningStats({
    this.xp = 0,
    this.coins = 0,
    this.streak = 0,
    this.totalAttempted = 0,
    this.totalCorrect = 0,
    this.totalTimeSeconds = 0,
    this.lastPlayDate = '',
    this.dailyChallengeDate = '',
    this.unlockedBadges = const [],
    this.categoryMaxLevel = const {},
    this.categoryCompletedCount = const {},
  });

  int get level => (xp ~/ 100) + 1;
  double get accuracyPercent =>
      totalAttempted == 0 ? 0 : (totalCorrect / totalAttempted) * 100.0;
  double get avgSolveSeconds =>
      totalAttempted == 0 ? 0 : totalTimeSeconds / totalAttempted;
  int get completedCategoriesCount =>
      categoryCompletedCount.values.where((v) => v > 0).length;

  bool get isDailyChallengeDoneToday =>
      dailyChallengeDate == DateFormat('yyyy-MM-dd').format(DateTime.now());

  int unlockedDifficultyIndex(ReasoningCategory cat) {
    return (categoryMaxLevel[cat.name] ?? 0).clamp(0, 3);
  }

  Map<String, dynamic> toMap() => {
        'xp': xp,
        'coins': coins,
        'streak': streak,
        'totalAttempted': totalAttempted,
        'totalCorrect': totalCorrect,
        'totalTimeSeconds': totalTimeSeconds,
        'lastPlayDate': lastPlayDate,
        'dailyChallengeDate': dailyChallengeDate,
        'unlockedBadges': unlockedBadges,
        'categoryMaxLevel': categoryMaxLevel,
        'categoryCompletedCount': categoryCompletedCount,
      };

  factory ReasoningStats.fromMap(Map<String, dynamic> map) {
    return ReasoningStats(
      xp: (map['xp'] as num?)?.toInt() ?? 0,
      coins: (map['coins'] as num?)?.toInt() ?? 0,
      streak: (map['streak'] as num?)?.toInt() ?? 0,
      totalAttempted: (map['totalAttempted'] as num?)?.toInt() ?? 0,
      totalCorrect: (map['totalCorrect'] as num?)?.toInt() ?? 0,
      totalTimeSeconds: (map['totalTimeSeconds'] as num?)?.toDouble() ?? 0,
      lastPlayDate: map['lastPlayDate'] as String? ?? '',
      dailyChallengeDate: map['dailyChallengeDate'] as String? ?? '',
      unlockedBadges: List<String>.from(map['unlockedBadges'] ?? const []),
      categoryMaxLevel: Map<String, int>.from(map['categoryMaxLevel'] ?? const {}),
      categoryCompletedCount: Map<String, int>.from(map['categoryCompletedCount'] ?? const {}),
    );
  }
}

class ReasoningProgressService extends ChangeNotifier {
  ReasoningProgressService._();
  static final ReasoningProgressService instance = ReasoningProgressService._();

  static const String _prefsKey = 'medhavi_reasoning_stats_v1';
  ReasoningStats _stats = const ReasoningStats();
  bool _loaded = false;
  final Set<String> _submittedSessions = {};

  ReasoningStats get stats => _stats;

  Future<void> initialize() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw != null && raw.isNotEmpty) {
        _stats = ReasoningStats.fromMap(jsonDecode(raw) as Map<String, dynamic>);
      }
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, jsonEncode(_stats.toMap()));
    } catch (_) {}
  }

  /// Records a completed game session, prevents duplicate submissions for [sessionId],
  /// updates XP/coins/streak/level unlocks/badges, and returns newly unlocked badge IDs.
  Future<List<String>> recordSession({
    required String sessionId,
    required ReasoningCategory category,
    required ReasoningDifficulty difficulty,
    required ReasoningExamType examType,
    required int correctCount,
    required int totalQuestions,
    required double totalElapsedSeconds,
    bool isDailyChallenge = false,
  }) async {
    await initialize();
    if (_submittedSessions.contains(sessionId)) {
      return const [];
    }
    _submittedSessions.add(sessionId);

    // Check DB for duplicate sessionId as well
    try {
      final db = await AppDatabase.instance.database;
      final existing = await db.query(
        'reasoning_scores',
        where: 'session_id = ?',
        whereArgs: [sessionId],
        limit: 1,
      );
      if (existing.isNotEmpty) return const [];
    } catch (_) {}

    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final accuracy = totalQuestions == 0 ? 0.0 : (correctCount / totalQuestions);
    final baseXp = correctCount * difficulty.xpMultiplier;
    final bonusXp = (isDailyChallenge && !_stats.isDailyChallengeDoneToday) ? 50 : 0;
    final earnedXp = baseXp + bonusXp + (accuracy >= 0.8 ? 15 : 0);
    final earnedCoins = (correctCount * 5) + (accuracy >= 0.8 ? 15 : 0) + (bonusXp > 0 ? 25 : 0);

    int newStreak = _stats.streak;
    if (_stats.lastPlayDate != today) {
      if (_stats.lastPlayDate.isEmpty) {
        newStreak = 1;
      } else {
        try {
          final last = DateFormat('yyyy-MM-dd').parse(_stats.lastPlayDate);
          final now = DateFormat('yyyy-MM-dd').parse(today);
          final diff = now.difference(last).inDays;
          newStreak = diff == 1 ? newStreak + 1 : 1;
        } catch (_) {
          newStreak = 1;
        }
      }
    }

    final maxLevels = Map<String, int>.from(_stats.categoryMaxLevel);
    final currentMax = maxLevels[category.name] ?? 0;
    if (accuracy >= 0.6 && difficulty.index >= currentMax && currentMax < 3) {
      maxLevels[category.name] = currentMax + 1;
    }

    final completedMap = Map<String, int>.from(_stats.categoryCompletedCount);
    completedMap[category.name] = (completedMap[category.name] ?? 0) + 1;

    final badges = List<String>.from(_stats.unlockedBadges);
    final newlyUnlocked = <String>[];

    void unlock(String id) {
      if (!badges.contains(id)) {
        badges.add(id);
        newlyUnlocked.add(id);
      }
    }

    unlock('r_first_win');
    if ((category == ReasoningCategory.syllogism || category == ReasoningCategory.vennDiagram) &&
        accuracy >= 0.8) {
      unlock('r_syllogism_pro');
    }
    if (newStreak >= 5) unlock('r_streak_5');
    if (totalQuestions > 0 && (totalElapsedSeconds / totalQuestions) < 12.0 && accuracy >= 0.6) {
      unlock('r_speed_demon');
    }
    if (completedMap.values.where((v) => v > 0).length >= 5) {
      unlock('r_explorer_5');
    }
    if (difficulty == ReasoningDifficulty.expert && accuracy >= 0.6) {
      unlock('r_expert_clear');
    }

    _stats = ReasoningStats(
      xp: _stats.xp + earnedXp,
      coins: _stats.coins + earnedCoins,
      streak: newStreak,
      totalAttempted: _stats.totalAttempted + totalQuestions,
      totalCorrect: _stats.totalCorrect + correctCount,
      totalTimeSeconds: _stats.totalTimeSeconds + totalElapsedSeconds,
      lastPlayDate: today,
      dailyChallengeDate: isDailyChallenge ? today : _stats.dailyChallengeDate,
      unlockedBadges: badges,
      categoryMaxLevel: maxLevels,
      categoryCompletedCount: completedMap,
    );

    await _save();

    // Persist score in SQLite
    try {
      final db = await AppDatabase.instance.database;
      await db.insert(
        'reasoning_scores',
        {
          'session_id': sessionId,
          'category': category.name,
          'difficulty': difficulty.name,
          'exam_type': examType.name,
          'score': correctCount,
          'total_questions': totalQuestions,
          'xp_earned': earnedXp,
          'coins_earned': earnedCoins,
          'avg_seconds': totalQuestions == 0 ? 0.0 : totalElapsedSeconds / totalQuestions,
          'created_at': DateTime.now().millisecondsSinceEpoch,
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    } catch (_) {}

    // Sync with main app GamificationService
    try {
      await GamificationService.recordActivity(
        xp: earnedXp,
        reason: 'Reasoning ${category.name}',
      );
    } catch (_) {}

    notifyListeners();
    return newlyUnlocked;
  }

  // ==================== IMPORTED / CUSTOM REASONING QUESTIONS ====================

  Future<int> insertImportedQuestions(List<ReasoningQuestion> questions) async {
    if (questions.isEmpty) return 0;
    final db = await AppDatabase.instance.database;
    int inserted = 0;
    final now = DateTime.now().millisecondsSinceEpoch;
    for (final q in questions) {
      try {
        await db.insert(
          'reasoning_questions',
          {
            'id': q.id,
            'question': q.question,
            'option_a': q.options[0],
            'option_b': q.options[1],
            'option_c': q.options[2],
            'option_d': q.options[3],
            'correct_index': q.correctIndex,
            'explanation': q.explanation,
            'hint': q.hint,
            'category': q.category.name,
            'difficulty': q.difficulty.name,
            'exam_type': q.examType.name,
            'time_limit': q.timeLimitSeconds,
            'created_at': now,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        inserted++;
      } catch (_) {}
    }
    notifyListeners();
    return inserted;
  }

  Future<List<ReasoningQuestion>> getImportedQuestions({
    ReasoningCategory? category,
    ReasoningDifficulty? difficulty,
    ReasoningExamType? examType,
  }) async {
    try {
      final db = await AppDatabase.instance.database;
      final rows = await db.query('reasoning_questions', orderBy: 'created_at DESC');
      final list = <ReasoningQuestion>[];
      for (final r in rows) {
        final catName = r['category'] as String? ?? '';
        final cat = ReasoningCategory.values.firstWhere(
          (c) => c.name == catName,
          orElse: () => ReasoningCategory.logicalPuzzles,
        );
        if (category != null && cat != category) continue;

        final diffName = r['difficulty'] as String? ?? 'easy';
        final diff = ReasoningDifficulty.values.firstWhere(
          (d) => d.name == diffName,
          orElse: () => ReasoningDifficulty.easy,
        );
        if (difficulty != null && diff != difficulty) continue;

        final examName = r['exam_type'] as String? ?? 'all';
        final exam = ReasoningExamType.values.firstWhere(
          (e) => e.name == examName,
          orElse: () => ReasoningExamType.all,
        );
        if (examType != null &&
            examType != ReasoningExamType.all &&
            exam != ReasoningExamType.all &&
            exam != examType) {
          continue;
        }

        list.add(ReasoningQuestion(
          id: r['id'] as String,
          question: r['question'] as String,
          options: [
            r['option_a'] as String,
            r['option_b'] as String,
            r['option_c'] as String,
            r['option_d'] as String,
          ],
          correctIndex: (r['correct_index'] as num).toInt(),
          explanation: r['explanation'] as String? ?? '',
          hint: r['hint'] as String? ?? 'Eliminate options that violate the rule.',
          category: cat,
          difficulty: diff,
          examType: exam,
          timeLimitSeconds: (r['time_limit'] as num?)?.toInt() ?? 40,
        ));
      }
      return list;
    } catch (_) {
      return const [];
    }
  }

  Future<int> getImportedQuestionCount() async {
    try {
      final db = await AppDatabase.instance.database;
      final res = await db.rawQuery('SELECT COUNT(*) as c FROM reasoning_questions');
      return (res.first['c'] as num?)?.toInt() ?? 0;
    } catch (_) {
      return 0;
    }
  }
}
