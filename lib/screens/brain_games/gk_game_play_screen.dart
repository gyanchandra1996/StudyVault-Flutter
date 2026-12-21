import 'dart:async';
import 'package:flutter/material.dart';
import '../../models/gk_models.dart';
import '../../services/gk_progress_service.dart';
import '../../services/gk_question_bank.dart';
import '../../theme/app_design.dart';

class GkGamePlayScreen extends StatefulWidget {
  final GkCategory? category; // null => Mixed All Categories
  final GkDifficulty difficulty;
  final bool useHindi;

  const GkGamePlayScreen({
    super.key,
    this.category,
    this.difficulty = GkDifficulty.medium,
    required this.useHindi,
  });

  @override
  State<GkGamePlayScreen> createState() => _GkGamePlayScreenState();
}

class _AttemptRecord {
  final GkQuestion question;
  final int? selectedIndex;
  const _AttemptRecord({required this.question, required this.selectedIndex});
}

class _GkGamePlayScreenState extends State<GkGamePlayScreen> {
  late GkDifficulty _difficulty;
  late bool _isHindi;
  List<GkQuestion> _questions = [];
  bool _loading = true;
  bool _completed = false;
  bool _isPaused = false;
  bool _answered = false;
  int? _selectedOption;
  int _index = 0;
  int _correctCount = 0;
  int _earnedXp = 0;
  int _remainingSeconds = 30;
  double _totalElapsed = 0;
  Timer? _timer;
  late String _sessionId;
  final List<_AttemptRecord> _attempts = [];

  @override
  void initState() {
    super.initState();
    _difficulty = widget.difficulty;
    _isHindi = widget.useHindi;
    _startGame();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _startGame() async {
    _timer?.cancel();
    setState(() {
      _loading = true;
      _completed = false;
      _isPaused = false;
      _answered = false;
      _selectedOption = null;
      _index = 0;
      _correctCount = 0;
      _earnedXp = 0;
      _totalElapsed = 0;
      _attempts.clear();
      _remainingSeconds = _difficulty.defaultSeconds;
      _sessionId =
          'gk_${widget.category?.name ?? "mixed"}_${DateTime.now().microsecondsSinceEpoch}';
    });

    final loaded = await GkQuestionBank.getQuestions(
      category: widget.category,
      difficulty: _difficulty,
      count: 15,
    );
    if (!mounted) return;
    setState(() {
      _questions = loaded;
      _loading = false;
    });
    if (loaded.isNotEmpty) {
      _startTimer();
    }
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _isPaused || _answered || _completed) return;
      _totalElapsed += 1;
      if (_remainingSeconds <= 1) {
        final q = _questions[_index];
        _attempts.add(_AttemptRecord(question: q, selectedIndex: null));
        setState(() {
          _remainingSeconds = 0;
          _answered = true;
        });
      } else {
        setState(() => _remainingSeconds--);
      }
    });
  }

  void _selectOption(int idx) {
    if (_answered || _isPaused) return;
    final q = _questions[_index];
    final ok = idx == q.correctIndex;
    _attempts.add(_AttemptRecord(question: q, selectedIndex: idx));
    setState(() {
      _selectedOption = idx;
      _answered = true;
      if (ok) _correctCount++;
    });
  }

  Future<void> _nextQuestion() async {
    if (_index + 1 < _questions.length) {
      setState(() {
        _index++;
        _answered = false;
        _selectedOption = null;
        _remainingSeconds = _difficulty.defaultSeconds;
      });
    } else {
      _timer?.cancel();
      final xp = await GkProgressService.instance.recordSession(
        sessionId: _sessionId,
        category: widget.category ?? GkCategory.generalKnowledge,
        difficulty: _difficulty,
        language: _isHindi ? 'hi' : 'en',
        correctCount: _correctCount,
        totalQuestions: _questions.length,
        totalElapsedSeconds: _totalElapsed,
      );
      if (!mounted) return;
      setState(() {
        _earnedXp = xp;
        _completed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final catTitle = widget.category == null
        ? (_isHindi ? 'मिश्रित सामान्य ज्ञान' : 'Mixed GK Challenge')
        : getGkCategoryMeta(widget.category!).title(_isHindi);

    return Scaffold(
      backgroundColor:
          isDark ? AppDesign.scaffoldDark : AppDesign.scaffoldLight,
      appBar: AppBar(
        title: Text(catTitle,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        backgroundColor: AppDesign.primary,
        foregroundColor: Colors.white,
        actions: [
          TextButton.icon(
            onPressed: () => setState(() => _isHindi = !_isHindi),
            icon: const Icon(Icons.translate_rounded,
                color: Colors.white, size: 17),
            label: Text(
              _isHindi ? 'हिं / EN' : 'EN / हिं',
              style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 12),
            ),
          ),
          if (!_loading && !_completed && _questions.isNotEmpty)
            IconButton(
              icon: Icon(
                  _isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded),
              onPressed: () => setState(() => _isPaused = !_isPaused),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _questions.isEmpty
              ? Center(
                  child: Text(
                    _isHindi
                        ? 'कोई प्रश्न उपलब्ध नहीं है।'
                        : 'No GK questions found.',
                    style: const TextStyle(color: Colors.grey),
                  ),
                )
              : _completed
                  ? _buildSummaryView(isDark)
                  : _buildQuestionView(isDark),
    );
  }

  Widget _buildQuestionView(bool isDark) {
    final q = _questions[_index];
    final prompt = q.localizedQuestion(_isHindi);
    final options = q.localizedOptions(_isHindi);
    final exp = q.localizedExplanation(_isHindi);

    return Stack(
      children: [
        SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: AppDesign.purpleBg,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${_index + 1} / ${_questions.length}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: AppDesign.primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: _difficulty.color.withOpacity(0.14),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      _difficulty.localizedLabel(_isHindi),
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: _difficulty.color,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: _remainingSeconds <= 7
                          ? AppDesign.roseBg
                          : AppDesign.blueBg,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.timer_rounded,
                          size: 15,
                          color: _remainingSeconds <= 7
                              ? AppDesign.roseAccent
                              : AppDesign.blueAccent,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${_remainingSeconds}s',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: _remainingSeconds <= 7
                                ? AppDesign.roseAccent
                                : AppDesign.blueAccent,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              LinearProgressIndicator(
                value: (_index + 1) / _questions.length,
                minHeight: 6,
                borderRadius: BorderRadius.circular(6),
                backgroundColor: Colors.grey.withOpacity(0.15),
                color: AppDesign.primary,
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: AppDesign.cardDecoration(isDark),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          getGkCategoryMeta(q.category).title(_isHindi),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: AppDesign.primary,
                          ),
                        ),
                        if (q.isImported) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 1),
                            decoration: BoxDecoration(
                              color: AppDesign.greenBg,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              _isHindi ? 'आयातित' : 'Imported',
                              style: const TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                color: AppDesign.greenAccent,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      prompt,
                      style: AppDesign.cardTitle(isDark)
                          .copyWith(fontSize: 15.5, height: 1.4),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              ...List.generate(options.length, (i) {
                final isCorrect = i == q.correctIndex;
                final isSelected = i == _selectedOption;
                Color border = isDark ? Colors.white12 : AppDesign.borderLight;
                Color bg = isDark ? AppDesign.cardDark : Colors.white;
                if (_answered) {
                  if (isCorrect) {
                    border = AppDesign.greenAccent;
                    bg = isDark
                        ? AppDesign.greenAccent.withOpacity(0.18)
                        : AppDesign.greenBg;
                  } else if (isSelected) {
                    border = AppDesign.roseAccent;
                    bg = isDark
                        ? AppDesign.roseAccent.withOpacity(0.18)
                        : AppDesign.roseBg;
                  }
                }
                return Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: _answered ? null : () => _selectOption(i),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 13),
                      decoration: BoxDecoration(
                        color: bg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: border, width: 1.3),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 13,
                            backgroundColor: _answered && isCorrect
                                ? AppDesign.greenAccent
                                : _answered && isSelected
                                    ? AppDesign.roseAccent
                                    : AppDesign.purpleBg,
                            child: Text(
                              String.fromCharCode(65 + i),
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: _answered && (isCorrect || isSelected)
                                    ? Colors.white
                                    : AppDesign.primary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Text(
                              options[i],
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: isDark
                                    ? Colors.white
                                    : AppDesign.textPrimaryLight,
                              ),
                            ),
                          ),
                          if (_answered && isCorrect)
                            const Icon(Icons.check_circle_rounded,
                                color: AppDesign.greenAccent, size: 20),
                          if (_answered && isSelected && !isCorrect)
                            const Icon(Icons.cancel_rounded,
                                color: AppDesign.roseAccent, size: 20),
                        ],
                      ),
                    ),
                  ),
                );
              }),
              if (_answered) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E293B) : AppDesign.blueBg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                        color: AppDesign.blueAccent.withOpacity(0.25)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _isHindi ? 'व्याख्या (Explanation):' : 'Explanation:',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: AppDesign.blueAccent,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        exp.isNotEmpty
                            ? exp
                            : (_isHindi
                                ? 'सही उत्तर: ${options[q.correctIndex]}'
                                : 'Correct answer: ${options[q.correctIndex]}'),
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.4,
                          color: isDark
                              ? Colors.white70
                              : AppDesign.textPrimaryLight,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppDesign.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  icon: Icon(_index + 1 < _questions.length
                      ? Icons.arrow_forward_rounded
                      : Icons.flag_rounded),
                  label: Text(
                    _index + 1 < _questions.length
                        ? (_isHindi ? 'अगला प्रश्न' : 'Next Question')
                        : (_isHindi
                            ? 'परिणाम व समीक्षा देखें'
                            : 'Finish & Review Answers'),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  onPressed: _nextQuestion,
                ),
              ],
            ],
          ),
        ),
        if (_isPaused)
          Positioned.fill(
            child: Container(
              color: Colors.black54,
              child: Center(
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: Text(_isHindi ? 'क्विज़ जारी रखें' : 'Resume Quiz'),
                  onPressed: () => setState(() => _isPaused = false),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildSummaryView(bool isDark) {
    final total = _questions.length;
    final acc = total == 0 ? 0 : ((_correctCount / total) * 100).round();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: AppDesign.cardDecoration(isDark),
          child: Column(
            children: [
              CircleAvatar(
                radius: 30,
                backgroundColor:
                    acc >= 60 ? AppDesign.greenBg : AppDesign.orangeBg,
                child: Icon(
                  Icons.emoji_events_rounded,
                  size: 32,
                  color: acc >= 60
                      ? AppDesign.greenAccent
                      : AppDesign.orangeAccent,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                _isHindi
                    ? (acc >= 80 ? 'शानदार प्रदर्शन!' : 'अच्छा प्रयास!')
                    : (acc >= 80 ? 'Excellent GK Score!' : 'Good Practice!'),
                style: AppDesign.sectionTitle(isDark).copyWith(fontSize: 18),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  _sumStat(
                      _isHindi ? 'स्कोर' : 'Score',
                      '$_correctCount/$total',
                      AppDesign.purpleBg,
                      AppDesign.primary),
                  const SizedBox(width: 8),
                  _sumStat(_isHindi ? 'सटीकता' : 'Accuracy', '$acc%',
                      AppDesign.greenBg, AppDesign.greenAccent),
                  const SizedBox(width: 8),
                  _sumStat('XP', '+$_earnedXp', AppDesign.orangeBg,
                      AppDesign.orangeAccent),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.replay_rounded),
                      label: Text(_isHindi ? 'पुनः खेलें' : 'Play Again'),
                      onPressed: _startGame,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                          backgroundColor: AppDesign.primary,
                          foregroundColor: Colors.white),
                      icon: const Icon(Icons.done_all_rounded),
                      label: Text(_isHindi ? 'पूर्ण' : 'Done'),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text(
          _isHindi
              ? 'उत्तर समीक्षा (Answer Review)'
              : 'Answer Review & Explanations',
          style: AppDesign.sectionTitle(isDark),
        ),
        const SizedBox(height: 8),
        ...List.generate(_attempts.length, (i) {
          final a = _attempts[i];
          final opts = a.question.localizedOptions(_isHindi);
          final isOk = a.selectedIndex == a.question.correctIndex;
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(12),
            decoration: AppDesign.cardDecoration(isDark, radius: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      isOk ? Icons.check_circle_rounded : Icons.cancel_rounded,
                      color:
                          isOk ? AppDesign.greenAccent : AppDesign.roseAccent,
                      size: 18,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${i + 1}. ${a.question.localizedQuestion(_isHindi)}',
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 13),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '${_isHindi ? "सही उत्तर:" : "Correct:"} ${opts[a.question.correctIndex]}',
                  style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppDesign.greenAccent),
                ),
                if (!isOk && a.selectedIndex != null)
                  Text(
                    '${_isHindi ? "आपका उत्तर:" : "Your pick:"} ${opts[a.selectedIndex!]}',
                    style: const TextStyle(
                        fontSize: 12, color: AppDesign.roseAccent),
                  ),
                if (a.question.localizedExplanation(_isHindi).isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    a.question.localizedExplanation(_isHindi),
                    style: const TextStyle(fontSize: 11.5, color: Colors.grey),
                  ),
                ],
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget _sumStat(String label, String val, Color bg, Color fg) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration:
            BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
        child: Column(
          children: [
            Text(val,
                style: TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w800, color: fg)),
            Text(label, style: TextStyle(fontSize: 10.5, color: fg)),
          ],
        ),
      ),
    );
  }
}
