import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/question.dart';
import '../models/quiz_result.dart';
import 'app_database.dart';
import 'category_repo.dart';

class QuestionImportSummary {
  final int inserted;
  final int updated;
  final int skippedDuplicates;

  const QuestionImportSummary({
    this.inserted = 0,
    this.updated = 0,
    this.skippedDuplicates = 0,
  });
}

class QuizRepo {
  final AppDatabase dbProvider = AppDatabase.instance;
  final CategoryRepo _categoryRepo = CategoryRepo();

  Future<List<QuizQuestion>> getAllQuestions() async {
    final db = await dbProvider.database;
    final res = await db.query('quiz_questions', orderBy: 'id DESC');
    return res.map((m) => QuizQuestion.fromMap(m)).toList();
  }

  Future<List<QuizQuestion>> getQuestionsByCategory(
    int categoryId, {
    bool recursive = true,
  }) async {
    final db = await dbProvider.database;
    if (!recursive) {
      final res = await db.query(
        'quiz_questions',
        where: 'category_id = ?',
        whereArgs: [categoryId],
        orderBy: 'id DESC',
      );
      return res.map((m) => QuizQuestion.fromMap(m)).toList();
    }

    final allCatIds = await _categoryRepo.getAllDescendantIds(categoryId);
    final placeholders = List.filled(allCatIds.length, '?').join(',');
    final res = await db.query(
      'quiz_questions',
      where: 'category_id IN ($placeholders)',
      whereArgs: allCatIds.toList(),
      orderBy: 'id DESC',
    );
    return res.map((m) => QuizQuestion.fromMap(m)).toList();
  }

  Future<List<QuizQuestion>> getQuestionsByExam(int? examId) async {
    final db = await dbProvider.database;
    final res = await db.query(
      'quiz_questions',
      where: examId == null ? null : 'exam_id = ?',
      whereArgs: examId == null ? null : [examId],
      orderBy: 'id DESC',
    );
    return res.map((m) => QuizQuestion.fromMap(m)).toList();
  }

  Future<int> insertQuestion(QuizQuestion question) async {
    final db = await dbProvider.database;
    return await db.insert('quiz_questions', question.toMap());
  }

  Future<int> updateQuestion(QuizQuestion question) async {
    if (question.id == null) return 0;
    final db = await dbProvider.database;
    return await db.update(
      'quiz_questions',
      question.toMap(),
      where: 'id = ?',
      whereArgs: [question.id],
    );
  }

  Future<void> insertMultipleQuestions(List<QuizQuestion> questions) async {
    final db = await dbProvider.database;
    final batch = db.batch();
    for (final q in questions) {
      batch.insert('quiz_questions', q.toMap());
    }
    await batch.commit(noResult: true);
  }

  Future<List<QuizQuestion>> getQuestionsByIds(List<int> ids) async {
    if (ids.isEmpty) return [];
    final db = await dbProvider.database;
    final placeholders = List.filled(ids.length, '?').join(',');
    final res = await db.query(
      'quiz_questions',
      where: 'id IN ($placeholders)',
      whereArgs: ids,
    );
    final byId = {
      for (final m in res)
        if (m['id'] != null) (m['id'] as int): QuizQuestion.fromMap(m),
    };
    return [
      for (final id in ids)
        if (byId.containsKey(id)) byId[id]!,
    ];
  }

  /// Inserts [questions] while avoiding duplicate question texts.
  /// If an existing question has no valid `category_id` (null or deleted category)
  /// and [updateUnlinkedCategory] is true, its `category_id`, `subject`, and
  /// `exam_id` are updated instead of creating a duplicate.
  Future<QuestionImportSummary> insertQuestionsDeduplicated(
    List<QuizQuestion> questions, {
    bool updateUnlinkedCategory = true,
    bool requireCategoryId = false,
  }) async {
    if (questions.isEmpty) return const QuestionImportSummary();
    final db = await dbProvider.database;
    final existing = await getAllQuestions();
    final validCatRows = await db.rawQuery('SELECT id FROM categories');
    final validCatIds =
        validCatRows.map((r) => r['id'] as int?).whereType<int>().toSet();

    final Map<String, QuizQuestion> existingByText = {};
    final Map<String, QuizQuestion> unlinkedByText = {};
    for (final q in existing) {
      final stem = q.questionText.trim().toLowerCase();
      final isUnlinked =
          q.categoryId == null || !validCatIds.contains(q.categoryId);
      if (isUnlinked) {
        unlinkedByText[stem] = q;
      } else {
        final scopedKey = '${q.examId ?? 0}::${q.categoryId ?? 0}::$stem';
        existingByText[scopedKey] = q;
      }
    }

    int inserted = 0;
    int updated = 0;
    int skipped = 0;
    final batch = db.batch();

    for (final q in questions) {
      final stem = q.questionText.trim().toLowerCase();
      if (stem.isEmpty || (requireCategoryId && q.categoryId == null)) {
        skipped++;
        continue;
      }
      final scopedKey = '${q.examId ?? 0}::${q.categoryId ?? 0}::$stem';
      final match = existingByText[scopedKey] ?? unlinkedByText[stem];
      if (match != null) {
        final isUnlinked =
            match.categoryId == null || !validCatIds.contains(match.categoryId);
        if (updateUnlinkedCategory &&
            match.id != null &&
            isUnlinked &&
            q.categoryId != null) {
          batch.update(
            'quiz_questions',
            {
              'category_id': q.categoryId,
              'subject': q.subject,
              if (q.examId != null) 'exam_id': q.examId,
            },
            where: 'id = ?',
            whereArgs: [match.id],
          );
          unlinkedByText.remove(stem);
          existingByText[scopedKey] = match.copyWith(
            categoryId: q.categoryId,
            subject: q.subject,
            examId: q.examId ?? match.examId,
          );
          updated++;
        } else {
          skipped++;
        }
        continue;
      }

      batch.insert('quiz_questions', q.toMap());
      existingByText[scopedKey] = q;
      inserted++;
    }

    await batch.commit(noResult: true);
    return QuestionImportSummary(
      inserted: inserted,
      updated: updated,
      skippedDuplicates: skipped,
    );
  }

  Future<int> deleteQuestion(int id) async {
    final db = await dbProvider.database;
    return await db.delete('quiz_questions', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<QuizResult>> getAllResults() async {
    final db = await dbProvider.database;
    final res = await db.query('quiz_results', orderBy: 'id DESC');
    return res.map((m) => QuizResult.fromMap(m)).toList();
  }

  Future<List<QuizResult>> getResultsByCategory(String categoryName) async {
    final db = await dbProvider.database;
    final res = await db.query(
      'quiz_results',
      where: 'LOWER(category_name) = ? OR LOWER(quiz_title) LIKE ?',
      whereArgs: [
        categoryName.toLowerCase(),
        '%${categoryName.toLowerCase()}%'
      ],
      orderBy: 'id DESC',
    );
    return res.map((m) => QuizResult.fromMap(m)).toList();
  }

  Future<int> saveQuizResult(QuizResult result) async {
    final db = await dbProvider.database;
    return await db.insert('quiz_results', result.toMap());
  }

  Future<int> updateQuizResult(QuizResult result) async {
    final db = await dbProvider.database;
    if (result.id == null) return 0;
    return await db.update(
      'quiz_results',
      result.toMap(),
      where: 'id = ?',
      whereArgs: [result.id],
    );
  }

  Future<int> deleteQuizResult(int id) async {
    final db = await dbProvider.database;
    return await db.delete('quiz_results', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<QuizQuestion>> getMistakeQuestions() async {
    final results = await getAllResults();
    final Map<String, QuizQuestion> mistakes = {};
    for (final r in results) {
      final questions = r.parsedQuestions;
      final userAnswers = r.parsedUserAnswers;
      for (int i = 0; i < questions.length; i++) {
        final selected = userAnswers[i];
        final q = questions[i];
        if (selected != null && selected != q.correctOptionIndex) {
          mistakes[q.questionText.trim()] = (q.categoryId == null &&
                  r.categoryId != null)
              ? q.copyWith(categoryId: r.categoryId, subject: r.displayCategory)
              : q;
        }
      }
    }
    return mistakes.values.toList();
  }

  static const String _categoryQuizzesPrefsKey = 'category_quizzes_v1';
  static String get _scopedCategoryQuizzesKey =>
      AppDatabase.profileScopedKey(_categoryQuizzesPrefsKey);

  Future<List<CategoryQuizItem>> getAllCategoryQuizItems() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_scopedCategoryQuizzesKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map>()
          .map((m) => CategoryQuizItem.fromJson(Map<String, dynamic>.from(m)))
          .toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    } catch (_) {
      return [];
    }
  }

  Future<void> saveCategoryQuizItem(CategoryQuizItem item) async {
    final all = await getAllCategoryQuizItems();
    final idx = all.indexWhere((e) => e.id == item.id);
    if (idx != -1) {
      all[idx] = item;
    } else {
      all.insert(0, item);
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _scopedCategoryQuizzesKey,
      jsonEncode(all.map((e) => e.toJson()).toList()),
    );
  }

  Future<void> deleteCategoryQuizItem(String id) async {
    final all = await getAllCategoryQuizItems();
    all.removeWhere((e) => e.id == id);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _scopedCategoryQuizzesKey,
      jsonEncode(all.map((e) => e.toJson()).toList()),
    );
  }
}
