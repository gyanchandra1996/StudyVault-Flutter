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

  /// Inserts [questions] while avoiding duplicate question texts.
  /// If an existing question has no `category_id` (or belongs to a different
  /// unlinked import) and [updateUnlinkedCategory] is true, its `category_id`,
  /// `subject`, and `exam_id` are updated instead of creating a duplicate.
  Future<QuestionImportSummary> insertQuestionsDeduplicated(
    List<QuizQuestion> questions, {
    bool updateUnlinkedCategory = true,
  }) async {
    if (questions.isEmpty) return const QuestionImportSummary();
    final db = await dbProvider.database;
    final existing = await getAllQuestions();
    final Map<String, QuizQuestion> existingByText = {};
    for (final q in existing) {
      existingByText[q.questionText.trim().toLowerCase()] = q;
    }

    int inserted = 0;
    int updated = 0;
    int skipped = 0;
    final batch = db.batch();

    for (final q in questions) {
      final key = q.questionText.trim().toLowerCase();
      if (key.isEmpty) {
        skipped++;
        continue;
      }
      final match = existingByText[key];
      if (match != null) {
        if (updateUnlinkedCategory &&
            match.id != null &&
            match.categoryId == null &&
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
          existingByText[key] = match.copyWith(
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
      existingByText[key] = q;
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
      whereArgs: [categoryName.toLowerCase(), '%${categoryName.toLowerCase()}%'],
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
          mistakes[q.questionText.trim()] = q;
        }
      }
    }
    return mistakes.values.toList();
  }
}
