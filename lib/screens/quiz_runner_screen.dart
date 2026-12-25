import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import '../models/question.dart';
import '../models/quiz_result.dart';
import '../database/quiz_repo.dart';
import '../services/gamification_service.dart';
import '../theme/app_design.dart';
import 'quiz_scorecard_screen.dart';

class QuizRunnerScreen extends StatefulWidget {
  final List<QuizQuestion> questions;
  final String quizTitle;
  final String? categoryName;
  final int? categoryId;
  final int? existingResultId;
  final int? durationMinutes;
  final double negativeRate;
  final double marksPerQuestion;

  const QuizRunnerScreen({
    super.key,
    required this.questions,
    required this.quizTitle,
    this.categoryName,
    this.categoryId,
    this.existingResultId,
    this.durationMinutes,
    this.negativeRate = 0.0,
    this.marksPerQuestion = 1.0,
  });

  @override
  State<QuizRunnerScreen> createState() => _QuizRunnerScreenState();
}

class _QuizRunnerScreenState extends State<QuizRunnerScreen> {
  int _currentIndex = 0;
  final Map<int, int> _selectedAnswers = {};
  int _secondsElapsed = 0;
  int _secondsRemaining = 0;
  bool _isTimed = false;
  Timer? _timer;
  final QuizRepo _quizRepo = QuizRepo();

  @override
  void initState() {
    super.initState();
    if (widget.durationMinutes != null && widget.durationMinutes! > 0) {
      _isTimed = true;
      _secondsRemaining = widget.durationMinutes! * 60;
    }

    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        _secondsElapsed++;
        if (_isTimed) {
          if (_secondsRemaining > 0) {
            _secondsRemaining--;
          } else {
            _timer?.cancel();
            _finishQuiz();
          }
        }
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<bool> _onWillPop() async {
    final isHi = Localizations.localeOf(context).languageCode == 'hi';
    final shouldExit = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isHi ? 'क्विज़ छोड़ें?' : 'Exit Quiz?'),
        content: Text(isHi
            ? 'यदि आप अभी बाहर निकलते हैं तो आपकी वर्तमान प्रगति सहेजी नहीं जाएगी।'
            : 'Your current progress will not be saved if you exit now.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(isHi ? 'क्विज़ जारी रखें' : 'Continue Quiz'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(isHi ? 'बाहर निकलें' : 'Exit'),
          ),
        ],
      ),
    );
    return shouldExit ?? false;
  }

  void _confirmSubmit() {
    final isHi = Localizations.localeOf(context).languageCode == 'hi';
    final answered = _selectedAnswers.length;
    final total = widget.questions.length;
    final unanswered = total - answered;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isHi ? 'क्विज़ सबमिट करें?' : 'Submit Assessment?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
                isHi
                    ? 'क्विज़: ${widget.quizTitle}'
                    : 'Quiz: ${widget.quizTitle}',
                style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            Text(isHi
                ? '• कुल प्रश्न: $total'
                : '• Total Questions: $total'),
            Text(isHi ? '• उत्तर दिए: $answered' : '• Answered: $answered',
                style: const TextStyle(
                    color: Colors.green, fontWeight: FontWeight.w600)),
            if (unanswered > 0)
              Text(
                  isHi
                      ? '• छोड़े गए: $unanswered'
                      : '• Unanswered: $unanswered',
                  style: const TextStyle(
                      color: Colors.orange, fontWeight: FontWeight.w600)),
            const SizedBox(height: 12),
            Text(
                isHi
                    ? '⏱️ बिताया समय: ${_formatDuration(_secondsElapsed)}'
                    : '⏱️ Time Elapsed: ${_formatDuration(_secondsElapsed)}',
                style: const TextStyle(fontWeight: FontWeight.w500)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(isHi ? 'उत्तर जांचें' : 'Review Answers'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              Navigator.pop(ctx);
              _finishQuiz();
            },
            child: Text(isHi ? 'अभी सबमिट करें' : 'Submit Now'),
          ),
        ],
      ),
    );
  }

  String _formatDuration(int seconds) {
    final mins = seconds ~/ 60;
    final secs = seconds % 60;
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  void _finishQuiz() async {
    _timer?.cancel();

    int correct = 0;
    for (int i = 0; i < widget.questions.length; i++) {
      if (_selectedAnswers[i] == widget.questions[i].correctOptionIndex) {
        correct++;
      }
    }

    final total = widget.questions.length;
    final percentage = total > 0 ? ((correct / total) * 100).round() : 0;

    // Serialize full questions and user answers for permanent local DB offline review and reattempt
    final questionsJson =
        jsonEncode(widget.questions.map((q) => q.toMap()).toList());
    final userAnswersMap =
        _selectedAnswers.map((k, v) => MapEntry(k.toString(), v));
    final userAnswersJson = jsonEncode(userAnswersMap);

    final result = QuizResult(
      id: widget.existingResultId,
      quizTitle: widget.quizTitle,
      categoryName: widget.categoryName ??
          (widget.questions.isNotEmpty
              ? widget.questions.first.subject
              : 'General'),
      categoryId: widget.categoryId ??
          (widget.questions.isNotEmpty
              ? widget.questions.first.categoryId
              : null),
      totalQuestions: total,
      correctAnswers: correct,
      scorePercentage: percentage,
      durationSeconds: _secondsElapsed,
      questionsJson: questionsJson,
      userAnswersJson: userAnswersJson,
    );

    if (widget.existingResultId != null) {
      await _quizRepo.updateQuizResult(result);
    } else {
      await _quizRepo.saveQuizResult(result);
    }

    // Award XP and check streak & badges
    final isMastery = widget.questions.isNotEmpty &&
        (correct / widget.questions.length) >= 0.8;
    await GamificationService.recordActivity(
      xp: 25,
      reason: 'Quiz Finished',
      badgeToUnlock: isMastery ? 'quiz_ace' : null,
    );

    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => QuizScorecardScreen(
          quizTitle: widget.quizTitle,
          categoryName: widget.categoryName ??
              (widget.questions.isNotEmpty
                  ? widget.questions.first.subject
                  : 'General'),
          categoryId: widget.categoryId ??
              (widget.questions.isNotEmpty
                  ? widget.questions.first.categoryId
                  : null),
          questions: widget.questions,
          selectedAnswers: _selectedAnswers,
          correctCount: correct,
          durationSeconds: _secondsElapsed,
          negativeRate: widget.negativeRate,
          marksPerQuestion: widget.marksPerQuestion,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isHi = Localizations.localeOf(context).languageCode == 'hi';
    if (widget.questions.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.quizTitle)),
        body: Center(
          child: Text(isHi ? 'कोई प्रश्न उपलब्ध नहीं है।' : 'No questions available.'),
        ),
      );
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final q = widget.questions[_currentIndex];
    final selectedOption = _selectedAnswers[_currentIndex];
    final isLowTime = _isTimed && _secondsRemaining <= 60;
    final accent = AppDesign.accentFor(isDark);
    final timerColor = _isTimed
        ? (isLowTime ? (isDark ? const Color(0xFFF87171) : Colors.red) : accent)
        : accent;
    final timeStr = _isTimed
        ? _formatDuration(_secondsRemaining)
        : _formatDuration(_secondsElapsed);

    return PopScope(
      canPop: false,
      onPopInvoked: (didPop) async {
        if (didPop) return;
        final shouldPop = await _onWillPop();
        if (shouldPop && context.mounted) {
          Navigator.pop(context);
        }
      },
      child: Scaffold(
        backgroundColor:
            isDark ? AppDesign.scaffoldDark : AppDesign.scaffoldLight,
        appBar: AppBar(
          backgroundColor: isDark ? AppDesign.cardDark : Colors.white,
          foregroundColor: isDark ? Colors.white : AppDesign.textPrimaryLight,
          elevation: 0,
          scrolledUnderElevation: 0.5,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.quizTitle,
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                isHi
                    ? 'प्रश्न ${_currentIndex + 1} / ${widget.questions.length}'
                    : 'Question ${_currentIndex + 1} of ${widget.questions.length}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.normal,
                  color: AppDesign.subtitleColor(isDark),
                ),
              ),
            ],
          ),
          actions: [
            Center(
              child: Container(
                margin: const EdgeInsets.only(right: 14),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: timerColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                      color: timerColor.withOpacity(0.4),
                      width: isLowTime ? 1.5 : 1.0),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _isTimed
                          ? (isLowTime
                              ? Icons.alarm_on
                              : Icons.hourglass_bottom)
                          : Icons.timer_outlined,
                      size: 16,
                      color: timerColor,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      _isTimed
                          ? (isHi ? '$timeStr शेष' : '$timeStr left')
                          : timeStr,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: timerColor,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Progress Bar
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: (_currentIndex + 1) / widget.questions.length,
                  backgroundColor: Colors.grey.withOpacity(0.2),
                  color: AppDesign.primary,
                  minHeight: 6,
                ),
              ),
              const SizedBox(height: 12),

              // Question navigator pills
              SizedBox(
                height: 32,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: widget.questions.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 6),
                  itemBuilder: (ctx, idx) {
                    final isCurrent = idx == _currentIndex;
                    final isAnswered = _selectedAnswers.containsKey(idx);

                    Color bg = isDark
                        ? AppDesign.cardDark
                        : Colors.grey.shade200;
                    Color text = isDark
                        ? AppDesign.textSecondaryDark
                        : Colors.grey.shade700;
                    if (isCurrent) {
                      bg = AppDesign.primary;
                      text = Colors.white;
                    } else if (isAnswered) {
                      bg = isDark
                          ? AppDesign.greenAccent.withOpacity(0.28)
                          : Colors.green.shade100;
                      text = isDark
                          ? const Color(0xFF86EFAC)
                          : Colors.green.shade900;
                    }

                    return GestureDetector(
                      onTap: () => setState(() => _currentIndex = idx),
                      child: Container(
                        width: 32,
                        height: 32,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: bg,
                          shape: BoxShape.circle,
                          border: isCurrent
                              ? Border.all(color: AppDesign.primary, width: 2)
                              : null,
                        ),
                        child: Text(
                          '${idx + 1}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: text,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),

              // Question Text Card
              Card(
                elevation: 0,
                color: isDark
                    ? AppDesign.cardDark
                    : AppDesign.primary.withOpacity(0.05),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(
                    color: isDark
                        ? AppDesign.primaryTextDark.withOpacity(0.28)
                        : AppDesign.primary.withOpacity(0.15),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppDesign.primary,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'Q${_currentIndex + 1}',
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold),
                            ),
                          ),
                          if (q.subject.isNotEmpty && q.subject != 'General')
                            Text(
                              q.subject,
                              style: TextStyle(
                                  fontSize: 11,
                                  color: AppDesign.subtitleColor(isDark),
                                  fontStyle: FontStyle.italic),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        q.questionText,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          height: 1.4,
                          color:
                              isDark ? Colors.white : AppDesign.textPrimaryLight,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Options List
              Expanded(
                child: ListView.builder(
                  itemCount: q.options.length,
                  itemBuilder: (ctx, idx) {
                    final isSelected = selectedOption == idx;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? AppDesign.primary.withOpacity(isDark ? 0.22 : 0.08)
                            : (isDark ? AppDesign.cardDark : Colors.white),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected
                              ? (isDark
                                  ? AppDesign.primaryTextDark
                                  : AppDesign.primary)
                              : (isDark
                                  ? AppDesign.borderDark
                                  : AppDesign.borderLight),
                          width: isSelected ? 1.8 : 1,
                        ),
                        boxShadow: isSelected && !isDark
                            ? [
                                BoxShadow(
                                    color: AppDesign.primary.withOpacity(0.1),
                                    blurRadius: 4,
                                    offset: const Offset(0, 2))
                              ]
                            : null,
                      ),
                      child: ListTile(
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                        leading: CircleAvatar(
                          radius: 14,
                          backgroundColor: isSelected
                              ? AppDesign.primary
                              : (isDark
                                  ? Colors.white.withOpacity(0.12)
                                  : Colors.grey.withOpacity(0.15)),
                          child: Text(
                            String.fromCharCode(65 + idx),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: isSelected
                                  ? Colors.white
                                  : (isDark ? Colors.white70 : Colors.black87),
                            ),
                          ),
                        ),
                        title: Text(
                          q.options[idx],
                          style: TextStyle(
                            fontSize: 14,
                            color: isDark
                                ? Colors.white
                                : AppDesign.textPrimaryLight,
                            fontWeight: isSelected
                                ? FontWeight.w600
                                : FontWeight.normal,
                          ),
                        ),
                        trailing: isSelected
                            ? Icon(Icons.check_circle,
                                color: accent, size: 20)
                            : null,
                        onTap: () {
                          setState(() {
                            _selectedAnswers[_currentIndex] = idx;
                          });
                        },
                      ),
                    );
                  },
                ),
              ),

              // Bottom Actions (Previous, Next, Submit)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (_currentIndex > 0)
                    OutlinedButton.icon(
                      icon: const Icon(Icons.arrow_back),
                      label: Text(isHi ? 'पिछला' : 'Previous'),
                      onPressed: () => setState(() => _currentIndex--),
                    )
                  else
                    const SizedBox.shrink(),
                  if (_currentIndex < widget.questions.length - 1)
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppDesign.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 20, vertical: 12),
                      ),
                      icon: const Icon(Icons.arrow_forward),
                      label: Text(isHi ? 'अगला' : 'Next'),
                      onPressed: () => setState(() => _currentIndex++),
                    )
                  else
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppDesign.greenAccent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 20, vertical: 12),
                      ),
                      icon: const Icon(Icons.check_circle),
                      label: Text(isHi ? 'क्विज़ सबमिट करें' : 'Submit Quiz'),
                      onPressed: _confirmSubmit,
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
