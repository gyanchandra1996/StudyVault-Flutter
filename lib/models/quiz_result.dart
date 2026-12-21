import 'dart:convert';
import 'question.dart';

class QuizResult {
  final int? id;
  final String quizTitle;
  final String? categoryName;
  final int? categoryId;
  final int totalQuestions;
  final int correctAnswers;
  final int scorePercentage;
  final int durationSeconds;
  final String? questionsJson;
  final String? userAnswersJson;
  final int createdAt;

  QuizResult({
    this.id,
    required this.quizTitle,
    this.categoryName,
    this.categoryId,
    required this.totalQuestions,
    required this.correctAnswers,
    required this.scorePercentage,
    required this.durationSeconds,
    this.questionsJson,
    this.userAnswersJson,
    int? createdAt,
  }) : createdAt = createdAt ?? DateTime.now().millisecondsSinceEpoch;

  String get displayCategory {
    if (categoryName != null && categoryName!.trim().isNotEmpty) {
      return categoryName!.trim();
    }
    if (parsedQuestions.isNotEmpty &&
        parsedQuestions.first.subject.trim().isNotEmpty) {
      return parsedQuestions.first.subject.trim();
    }
    return 'General';
  }

  List<QuizQuestion> get parsedQuestions {
    if (questionsJson == null || questionsJson!.isEmpty) return [];
    try {
      final List<dynamic> list = jsonDecode(questionsJson!);
      return list
          .map((item) => QuizQuestion.fromMap(item as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Map<int, int> get parsedUserAnswers {
    if (userAnswersJson == null || userAnswersJson!.isEmpty) return {};
    try {
      final Map<String, dynamic> map = jsonDecode(userAnswersJson!);
      return map.map((key, value) => MapEntry(int.parse(key), value as int));
    } catch (_) {
      return {};
    }
  }

  String get formattedDuration {
    final mins = durationSeconds ~/ 60;
    final secs = durationSeconds % 60;
    if (mins == 0) return '${secs}s';
    return '${mins}m ${secs.toString().padLeft(2, '0')}s';
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'quiz_title': quizTitle,
      'category_name': categoryName,
      'category_id': categoryId,
      'total_questions': totalQuestions,
      'correct_answers': correctAnswers,
      'score_percentage': scorePercentage,
      'duration_seconds': durationSeconds,
      'questions_json': questionsJson,
      'user_answers_json': userAnswersJson,
      'created_at': createdAt,
    };
  }

  factory QuizResult.fromMap(Map<String, dynamic> map) {
    return QuizResult(
      id: map['id'] as int?,
      quizTitle: (map['quiz_title'] as String?) ?? 'Quiz',
      categoryName: map['category_name'] as String?,
      categoryId: map['category_id'] as int?,
      totalQuestions: (map['total_questions'] as int?) ?? 0,
      correctAnswers: (map['correct_answers'] as int?) ?? 0,
      scorePercentage: (map['score_percentage'] as int?) ?? 0,
      durationSeconds: (map['duration_seconds'] as int?) ?? 0,
      questionsJson: map['questions_json'] as String?,
      userAnswersJson: map['user_answers_json'] as String?,
      createdAt: map['created_at'] as int?,
    );
  }
}

/// Represents a category-scoped Quiz or Timed Assessment created by the user/admin
/// or derived from a category's Question Bank.
class CategoryQuizItem {
  final String id;
  final String title;
  final int categoryId;
  final String categoryName;
  final bool isAssessment;
  final int? durationMinutes;
  final List<int> questionIds;
  final int questionCount;
  final double negativeRate;
  final double marksPerQuestion;
  final int createdAt;

  CategoryQuizItem({
    required this.id,
    required this.title,
    required this.categoryId,
    required this.categoryName,
    this.isAssessment = false,
    this.durationMinutes,
    this.questionIds = const [],
    this.questionCount = 10,
    this.negativeRate = 0.0,
    this.marksPerQuestion = 1.0,
    int? createdAt,
  }) : createdAt = createdAt ?? DateTime.now().millisecondsSinceEpoch;

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'category_id': categoryId,
      'category_name': categoryName,
      'is_assessment': isAssessment,
      'duration_minutes': durationMinutes,
      'question_ids': questionIds,
      'question_count': questionCount,
      'negative_rate': negativeRate,
      'marks_per_question': marksPerQuestion,
      'created_at': createdAt,
    };
  }

  factory CategoryQuizItem.fromJson(Map<String, dynamic> map) {
    final rawIds = map['question_ids'];
    final parsedIds = <int>[];
    if (rawIds is List) {
      for (final item in rawIds) {
        if (item is int) {
          parsedIds.add(item);
        } else if (item != null) {
          final v = int.tryParse(item.toString());
          if (v != null) parsedIds.add(v);
        }
      }
    }
    return CategoryQuizItem(
      id: (map['id'] as String?) ??
          DateTime.now().microsecondsSinceEpoch.toString(),
      title: (map['title'] as String?) ?? 'Category Quiz',
      categoryId: (map['category_id'] as int?) ?? 0,
      categoryName: (map['category_name'] as String?) ?? '',
      isAssessment: (map['is_assessment'] as bool?) ?? false,
      durationMinutes: map['duration_minutes'] as int?,
      questionIds: parsedIds,
      questionCount: (map['question_count'] as int?) ?? 10,
      negativeRate: ((map['negative_rate'] as num?) ?? 0.0).toDouble(),
      marksPerQuestion: ((map['marks_per_question'] as num?) ?? 1.0).toDouble(),
      createdAt: map['created_at'] as int?,
    );
  }
}
