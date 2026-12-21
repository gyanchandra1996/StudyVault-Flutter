import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import '../database/app_database.dart';
import '../models/gk_models.dart';
import 'gamification_service.dart';

class GkProgressService extends ChangeNotifier {
  GkProgressService._();
  static final GkProgressService instance = GkProgressService._();

  static const String prefsKey = 'medhavi_gk_stats_v1';
  static String get _scopedPrefsKey => AppDatabase.profileScopedKey(prefsKey);
  GkStats _stats = const GkStats();
  bool _loaded = false;
  final Set<String> _submittedSessions = {};

  GkStats get stats => _stats;

  Future<void> initialize() async {
    if (_loaded) return;
    _loaded = true;
    await reload();
  }

  Future<void> reload() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_scopedPrefsKey);
      if (raw != null && raw.isNotEmpty) {
        _stats = GkStats.fromMap(jsonDecode(raw) as Map<String, dynamic>);
      } else {
        _stats = const GkStats();
      }
      _submittedSessions.clear();
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _saveStats() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_scopedPrefsKey, jsonEncode(_stats.toMap()));
    } catch (_) {}
  }

  Future<int> recordSession({
    required String sessionId,
    required GkCategory category,
    required GkDifficulty difficulty,
    required String language,
    required int correctCount,
    required int totalQuestions,
    required double totalElapsedSeconds,
  }) async {
    await initialize();
    if (_submittedSessions.contains(sessionId)) return 0;
    _submittedSessions.add(sessionId);

    final today = DateFormat('yyyy-MM-dd', 'en_US').format(DateTime.now());
    final accuracy =
        totalQuestions == 0 ? 0.0 : (correctCount / totalQuestions);
    final accPct = (accuracy * 100).round();
    final earnedXp =
        (correctCount * difficulty.xpMultiplier) + (accuracy >= 0.8 ? 20 : 0);

    int newStreak = _stats.streak;
    if (_stats.lastPlayDate != today) {
      if (_stats.lastPlayDate.isEmpty) {
        newStreak = 1;
      } else {
        try {
          final last =
              DateFormat('yyyy-MM-dd', 'en_US').parse(_stats.lastPlayDate);
          final now = DateFormat('yyyy-MM-dd', 'en_US').parse(today);
          newStreak = now.difference(last).inDays == 1 ? newStreak + 1 : 1;
        } catch (_) {
          newStreak = 1;
        }
      }
    }

    final completedMap = Map<String, int>.from(_stats.categoryCompletedCount);
    completedMap[category.name] = (completedMap[category.name] ?? 0) + 1;

    _stats = GkStats(
      xp: _stats.xp + earnedXp,
      streak: newStreak,
      totalAttempted: _stats.totalAttempted + totalQuestions,
      totalCorrect: _stats.totalCorrect + correctCount,
      totalTimeSeconds: _stats.totalTimeSeconds + totalElapsedSeconds,
      lastPlayDate: today,
      categoryCompletedCount: completedMap,
      highScorePercent:
          accPct > _stats.highScorePercent ? accPct : _stats.highScorePercent,
    );
    await _saveStats();

    try {
      final db = await AppDatabase.instance.database;
      await db.insert(
        'gk_scores',
        {
          'session_id': sessionId,
          'category': category.name,
          'difficulty': difficulty.name,
          'language': language,
          'score': correctCount,
          'total_questions': totalQuestions,
          'xp_earned': earnedXp,
          'avg_seconds':
              totalQuestions == 0 ? 0.0 : totalElapsedSeconds / totalQuestions,
          'created_at': DateTime.now().millisecondsSinceEpoch,
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    } catch (_) {}

    try {
      await GamificationService.recordActivity(
        xp: earnedXp,
        reason: 'GK ${category.name}',
      );
    } catch (_) {}

    notifyListeners();
    return earnedXp;
  }

  Future<List<GkScoreRecord>> getRecentScores({int limit = 30}) async {
    try {
      final db = await AppDatabase.instance.database;
      final rows = await db.query(
        'gk_scores',
        orderBy: 'created_at DESC',
        limit: limit,
      );
      return rows.map(GkScoreRecord.fromMap).toList();
    } catch (_) {
      return const [];
    }
  }

  Future<List<GkQuestion>> getImportedQuestions({
    GkCategory? category,
    GkDifficulty? difficulty,
  }) async {
    try {
      final db = await AppDatabase.instance.database;
      final whereParts = <String>[];
      final whereArgs = <Object?>[];
      if (category != null) {
        whereParts.add('category = ?');
        whereArgs.add(category.name);
      }
      if (difficulty != null) {
        whereParts.add('difficulty = ?');
        whereArgs.add(difficulty.name);
      }
      final rows = await db.query(
        'gk_questions',
        where: whereParts.isEmpty ? null : whereParts.join(' AND '),
        whereArgs: whereParts.isEmpty ? null : whereArgs,
        orderBy: 'created_at DESC',
      );
      return rows.map(GkQuestion.fromMap).toList();
    } catch (_) {
      return const [];
    }
  }

  Future<int> getImportedQuestionCount() async {
    try {
      final db = await AppDatabase.instance.database;
      final res = await db.rawQuery('SELECT COUNT(*) as c FROM gk_questions');
      return (res.first['c'] as num?)?.toInt() ?? 0;
    } catch (_) {
      return 0;
    }
  }

  static String normalizePrompt(String text) {
    return text
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAll(RegExp(r'[?.!,;:"\-()]'), '');
  }

  Future<Set<String>> getExistingNormalizedPrompts(
      List<GkQuestion> builtIn) async {
    final prompts = <String>{};
    for (final q in builtIn) {
      if (q.questionEn.trim().isNotEmpty) {
        prompts.add(normalizePrompt(q.questionEn));
      }
      if (q.questionHi.trim().isNotEmpty) {
        prompts.add(normalizePrompt(q.questionHi));
      }
    }
    final imported = await getImportedQuestions();
    for (final q in imported) {
      if (q.questionEn.trim().isNotEmpty) {
        prompts.add(normalizePrompt(q.questionEn));
      }
      if (q.questionHi.trim().isNotEmpty) {
        prompts.add(normalizePrompt(q.questionHi));
      }
    }
    return prompts;
  }

  /// Inserts new questions locally without overwriting existing questions automatically.
  Future<int> insertImportedQuestions(
    List<GkQuestion> questions, {
    bool skipDuplicates = true,
    List<GkQuestion> builtInBank = const [],
  }) async {
    if (questions.isEmpty) return 0;
    final db = await AppDatabase.instance.database;
    final seen = skipDuplicates
        ? await getExistingNormalizedPrompts(builtInBank)
        : <String>{};
    int inserted = 0;

    for (final q in questions) {
      final keyEn = normalizePrompt(q.questionEn);
      final keyHi = normalizePrompt(q.questionHi);
      if (skipDuplicates &&
          ((keyEn.isNotEmpty && seen.contains(keyEn)) ||
              (keyHi.isNotEmpty && seen.contains(keyHi)))) {
        continue;
      }
      if (keyEn.isNotEmpty) seen.add(keyEn);
      if (keyHi.isNotEmpty) seen.add(keyHi);

      final uid = q.id.isNotEmpty
          ? q.id
          : 'gk_imp_${DateTime.now().microsecondsSinceEpoch}_$inserted';
      await db.insert(
        'gk_questions',
        GkQuestion(
          id: uid,
          questionEn: q.questionEn,
          questionHi: q.questionHi,
          optionsEn: q.optionsEn,
          optionsHi: q.optionsHi,
          correctIndex: q.correctIndex,
          explanationEn: q.explanationEn,
          explanationHi: q.explanationHi,
          category: q.category,
          difficulty: q.difficulty,
          language: q.language,
          isImported: true,
          createdAt: q.createdAt > 0
              ? q.createdAt
              : DateTime.now().millisecondsSinceEpoch,
        ).toMap(),
        conflictAlgorithm: skipDuplicates
            ? ConflictAlgorithm.ignore
            : ConflictAlgorithm.replace,
      );
      inserted++;
    }
    notifyListeners();
    return inserted;
  }

  Future<void> updateImportedQuestion(GkQuestion q) async {
    final db = await AppDatabase.instance.database;
    await db.update(
      'gk_questions',
      q.toMap(),
      where: 'id = ?',
      whereArgs: [q.id],
    );
    notifyListeners();
  }

  Future<void> deleteImportedQuestion(String id) async {
    final db = await AppDatabase.instance.database;
    await db.delete('gk_questions', where: 'id = ?', whereArgs: [id]);
    notifyListeners();
  }
}
