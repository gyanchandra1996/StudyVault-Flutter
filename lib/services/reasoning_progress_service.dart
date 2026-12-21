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
  final Map<String, int>
      categoryMaxLevel; // category.name -> 0..3 (Easy..Expert)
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
      dailyChallengeDate ==
      DateFormat('yyyy-MM-dd', 'en_US').format(DateTime.now());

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
      categoryMaxLevel:
          Map<String, int>.from(map['categoryMaxLevel'] ?? const {}),
      categoryCompletedCount:
          Map<String, int>.from(map['categoryCompletedCount'] ?? const {}),
    );
  }
}

class ReasoningScoreRecord {
  final String sessionId;
  final ReasoningCategory category;
  final ReasoningDifficulty difficulty;
  final ReasoningExamType examType;
  final int score;
  final int totalQuestions;
  final int xpEarned;
  final int coinsEarned;
  final double avgSeconds;
  final int createdAt;

  const ReasoningScoreRecord({
    required this.sessionId,
    required this.category,
    required this.difficulty,
    required this.examType,
    required this.score,
    required this.totalQuestions,
    required this.xpEarned,
    required this.coinsEarned,
    required this.avgSeconds,
    required this.createdAt,
  });

  double get accuracyPercent =>
      totalQuestions == 0 ? 0 : (score / totalQuestions) * 100.0;
}

class ReasoningProgressService extends ChangeNotifier {
  ReasoningProgressService._();
  static final ReasoningProgressService instance = ReasoningProgressService._();

  static const String _prefsKey = 'medhavi_reasoning_stats_v1';
  static String get _scopedPrefsKey => AppDatabase.profileScopedKey(_prefsKey);
  ReasoningStats _stats = const ReasoningStats();
  bool _loaded = false;
  final Set<String> _submittedSessions = {};

  ReasoningStats get stats => _stats;

  Future<void> reload() async {
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_scopedPrefsKey);
      if (raw != null && raw.isNotEmpty) {
        _stats =
            ReasoningStats.fromMap(jsonDecode(raw) as Map<String, dynamic>);
      } else {
        _stats = const ReasoningStats();
      }
      notifyListeners();
    } catch (_) {}
  }

  Future<void> initialize() async {
    if (_loaded) return;
    await reload();
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_scopedPrefsKey, jsonEncode(_stats.toMap()));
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

    final today = DateFormat('yyyy-MM-dd', 'en_US').format(DateTime.now());
    final accuracy =
        totalQuestions == 0 ? 0.0 : (correctCount / totalQuestions);
    final baseXp = correctCount * difficulty.xpMultiplier;
    final bonusXp =
        (isDailyChallenge && !_stats.isDailyChallengeDoneToday) ? 50 : 0;
    final earnedXp = baseXp + bonusXp + (accuracy >= 0.8 ? 15 : 0);
    final earnedCoins = (correctCount * 5) +
        (accuracy >= 0.8 ? 15 : 0) +
        (bonusXp > 0 ? 25 : 0);

    int newStreak = _stats.streak;
    if (_stats.lastPlayDate != today) {
      if (_stats.lastPlayDate.isEmpty) {
        newStreak = 1;
      } else {
        try {
          final last =
              DateFormat('yyyy-MM-dd', 'en_US').parse(_stats.lastPlayDate);
          final now = DateFormat('yyyy-MM-dd', 'en_US').parse(today);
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
    if ((category == ReasoningCategory.syllogism ||
            category == ReasoningCategory.vennDiagram) &&
        accuracy >= 0.8) {
      unlock('r_syllogism_pro');
    }
    if (newStreak >= 5) unlock('r_streak_5');
    if (totalQuestions > 0 &&
        (totalElapsedSeconds / totalQuestions) < 12.0 &&
        accuracy >= 0.6) {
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
          'avg_seconds':
              totalQuestions == 0 ? 0.0 : totalElapsedSeconds / totalQuestions,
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

  static String normalizePrompt(String text) {
    return text
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAll(RegExp(r'[?.!,;:"\-()]'), '');
  }

  Future<Set<String>> getExistingNormalizedPrompts(
      [List<ReasoningQuestion> builtIn = const []]) async {
    final prompts = <String>{};
    for (final q in builtIn) {
      if (q.question.trim().isNotEmpty) {
        prompts.add(normalizePrompt(q.question));
      }
      if (q.questionHi.trim().isNotEmpty) {
        prompts.add(normalizePrompt(q.questionHi));
      }
    }
    final existing = await getImportedQuestions();
    for (final q in existing) {
      if (q.question.trim().isNotEmpty) {
        prompts.add(normalizePrompt(q.question));
      }
      if (q.questionHi.trim().isNotEmpty) {
        prompts.add(normalizePrompt(q.questionHi));
      }
    }
    return prompts;
  }

  Future<int> insertImportedQuestions(
    List<ReasoningQuestion> questions, {
    bool skipDuplicates = true,
    List<ReasoningQuestion> builtInBank = const [],
  }) async {
    if (questions.isEmpty) return 0;
    final db = await AppDatabase.instance.database;
    final seen = skipDuplicates
        ? await getExistingNormalizedPrompts(builtInBank)
        : <String>{};
    int inserted = 0;
    final now = DateTime.now().millisecondsSinceEpoch;
    for (final q in questions) {
      final kEn = normalizePrompt(q.question);
      final kHi = normalizePrompt(q.questionHi);
      if (skipDuplicates &&
          ((kEn.isNotEmpty && seen.contains(kEn)) ||
              (kHi.isNotEmpty && seen.contains(kHi)))) {
        continue;
      }
      if (kEn.isNotEmpty) seen.add(kEn);
      if (kHi.isNotEmpty) seen.add(kHi);

      final uid = q.id.isNotEmpty
          ? q.id
          : 'rq_imp_${DateTime.now().microsecondsSinceEpoch}_$inserted';
      final optsEn = q.options.length == 4 ? q.options : q.optionsHi;
      final optsHi =
          q.optionsHi.length == 4 ? q.optionsHi : const ['', '', '', ''];
      try {
        await db.insert(
          'reasoning_questions',
          {
            'id': uid,
            'question': q.question,
            'question_hi': q.questionHi,
            'option_a': optsEn[0],
            'option_b': optsEn[1],
            'option_c': optsEn[2],
            'option_d': optsEn[3],
            'option_a_hi': optsHi[0],
            'option_b_hi': optsHi[1],
            'option_c_hi': optsHi[2],
            'option_d_hi': optsHi[3],
            'correct_index': q.correctIndex.clamp(0, 3),
            'explanation': q.explanation,
            'explanation_hi': q.explanationHi,
            'hint': q.hint,
            'hint_hi': q.hintHi,
            'trick': q.trick,
            'trick_hi': q.trickHi,
            'category': q.category.name,
            'difficulty': q.difficulty.name,
            'exam_type': q.examType.name,
            'time_limit': q.timeLimitSeconds,
            'language': q.language,
            'visual_type': q.visualType,
            'visual_data':
                q.visualData != null ? jsonEncode(q.visualData) : null,
            'created_at': q.createdAt > 0 ? q.createdAt : now,
          },
          conflictAlgorithm: skipDuplicates
              ? ConflictAlgorithm.ignore
              : ConflictAlgorithm.replace,
        );
        inserted++;
      } catch (_) {}
    }
    notifyListeners();
    return inserted;
  }

  Future<void> updateImportedQuestion(ReasoningQuestion q) async {
    final db = await AppDatabase.instance.database;
    final optsEn = q.options.length == 4 ? q.options : q.optionsHi;
    final optsHi =
        q.optionsHi.length == 4 ? q.optionsHi : const ['', '', '', ''];
    await db.update(
      'reasoning_questions',
      {
        'question': q.question,
        'question_hi': q.questionHi,
        'option_a': optsEn[0],
        'option_b': optsEn[1],
        'option_c': optsEn[2],
        'option_d': optsEn[3],
        'option_a_hi': optsHi[0],
        'option_b_hi': optsHi[1],
        'option_c_hi': optsHi[2],
        'option_d_hi': optsHi[3],
        'correct_index': q.correctIndex.clamp(0, 3),
        'explanation': q.explanation,
        'explanation_hi': q.explanationHi,
        'hint': q.hint,
        'hint_hi': q.hintHi,
        'trick': q.trick,
        'trick_hi': q.trickHi,
        'category': q.category.name,
        'difficulty': q.difficulty.name,
        'exam_type': q.examType.name,
        'time_limit': q.timeLimitSeconds,
        'language': q.language,
      },
      where: 'id = ?',
      whereArgs: [q.id],
    );
    notifyListeners();
  }

  Future<void> deleteImportedQuestion(String id) async {
    final db = await AppDatabase.instance.database;
    await db.delete('reasoning_questions', where: 'id = ?', whereArgs: [id]);
    notifyListeners();
  }

  Future<List<ReasoningScoreRecord>> getRecentScores({int limit = 30}) async {
    try {
      final db = await AppDatabase.instance.database;
      final rows = await db.query(
        'reasoning_scores',
        orderBy: 'created_at DESC',
        limit: limit,
      );
      return rows.map((r) {
        final catName = r['category'] as String? ?? 'logicalPuzzles';
        final diffName = r['difficulty'] as String? ?? 'easy';
        final examName = r['exam_type'] as String? ?? 'all';
        return ReasoningScoreRecord(
          sessionId: r['session_id'] as String? ?? '',
          category: ReasoningCategory.values.firstWhere(
            (c) => c.name == catName,
            orElse: () => ReasoningCategory.logicalPuzzles,
          ),
          difficulty: ReasoningDifficulty.values.firstWhere(
            (d) => d.name == diffName,
            orElse: () => ReasoningDifficulty.easy,
          ),
          examType: ReasoningExamType.values.firstWhere(
            (e) => e.name == examName,
            orElse: () => ReasoningExamType.all,
          ),
          score: (r['score'] as num?)?.toInt() ?? 0,
          totalQuestions: (r['total_questions'] as num?)?.toInt() ?? 0,
          xpEarned: (r['xp_earned'] as num?)?.toInt() ?? 0,
          coinsEarned: (r['coins_earned'] as num?)?.toInt() ?? 0,
          avgSeconds: (r['avg_seconds'] as num?)?.toDouble() ?? 0,
          createdAt: (r['created_at'] as num?)?.toInt() ?? 0,
        );
      }).toList();
    } catch (_) {
      return const [];
    }
  }

  Future<List<ReasoningQuestion>> getImportedQuestions({
    ReasoningCategory? category,
    ReasoningDifficulty? difficulty,
    ReasoningExamType? examType,
  }) async {
    try {
      final db = await AppDatabase.instance.database;
      final rows =
          await db.query('reasoning_questions', orderBy: 'created_at DESC');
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

        final optsHi = <String>[
          r['option_a_hi'] as String? ?? '',
          r['option_b_hi'] as String? ?? '',
          r['option_c_hi'] as String? ?? '',
          r['option_d_hi'] as String? ?? '',
        ];
        Map<String, dynamic>? visualData;
        final vdRaw = r['visual_data'] as String?;
        if (vdRaw != null && vdRaw.isNotEmpty) {
          try {
            visualData = jsonDecode(vdRaw) as Map<String, dynamic>;
          } catch (_) {}
        }

        list.add(ReasoningQuestion(
          id: r['id'] as String,
          question: r['question'] as String,
          questionHi: r['question_hi'] as String? ?? '',
          options: [
            r['option_a'] as String,
            r['option_b'] as String,
            r['option_c'] as String,
            r['option_d'] as String,
          ],
          optionsHi:
              optsHi.every((e) => e.trim().isNotEmpty) ? optsHi : const [],
          correctIndex: (r['correct_index'] as num).toInt(),
          explanation: r['explanation'] as String? ?? '',
          explanationHi: r['explanation_hi'] as String? ?? '',
          hint: r['hint'] as String? ??
              'Eliminate options that violate the rule.',
          hintHi: r['hint_hi'] as String? ?? '',
          trick: r['trick'] as String?,
          trickHi: r['trick_hi'] as String? ?? '',
          category: cat,
          difficulty: diff,
          examType: exam,
          timeLimitSeconds: (r['time_limit'] as num?)?.toInt() ?? 40,
          language: r['language'] as String? ?? 'both',
          isImported: true,
          createdAt: (r['created_at'] as num?)?.toInt() ?? 0,
          visualType: r['visual_type'] as String?,
          visualData: visualData,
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
      final res =
          await db.rawQuery('SELECT COUNT(*) as c FROM reasoning_questions');
      return (res.first['c'] as num?)?.toInt() ?? 0;
    } catch (_) {
      return 0;
    }
  }
}
