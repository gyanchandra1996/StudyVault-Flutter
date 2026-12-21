import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/reasoning_models.dart';
import '../../providers/settings_provider.dart';
import '../../services/reasoning_progress_service.dart';
import '../../services/reasoning_question_bank.dart';
import '../../theme/app_design.dart';
import '../../widgets/reasoning/reasoning_visual_widgets.dart';

class ReasoningGamePlayScreen extends StatefulWidget {
  final ReasoningCategory category;
  final ReasoningDifficulty initialDifficulty;
  final ReasoningExamType examType;
  final bool isDailyChallenge;
  final bool? useHindi;

  const ReasoningGamePlayScreen({
    super.key,
    required this.category,
    this.initialDifficulty = ReasoningDifficulty.easy,
    this.examType = ReasoningExamType.all,
    this.isDailyChallenge = false,
    this.useHindi,
  });

  @override
  State<ReasoningGamePlayScreen> createState() =>
      _ReasoningGamePlayScreenState();
}

class _ReasoningAttemptLog {
  final ReasoningQuestion question;
  final int? selectedOption;
  const _ReasoningAttemptLog(
      {required this.question, required this.selectedOption});
}

class _ReasoningGamePlayScreenState extends State<ReasoningGamePlayScreen> {
  late ReasoningDifficulty _difficulty;
  late bool _useHindi;
  List<ReasoningQuestion> _questions = [];
  bool _isLoading = true;

  int _currentIndex = 0;
  int? _selectedOption;
  bool _answered = false;
  bool _showHint = false;
  bool _showTrick = false;
  bool _isPaused = false;
  bool _isCompleted = false;

  int _correctCount = 0;
  int _skippedCount = 0;
  int _remainingSeconds = 40;
  double _totalElapsedSeconds = 0;
  Timer? _timer;
  late String _sessionId;
  List<String> _newBadges = [];
  final List<_ReasoningAttemptLog> _attempts = [];

  @override
  void initState() {
    super.initState();
    _difficulty = widget.initialDifficulty;
    _useHindi = widget.useHindi ??
        (Provider.of<SettingsProvider>(context, listen: false).appLocaleCode ==
            'hi');
    _startSession();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _startSession() async {
    _timer?.cancel();
    setState(() {
      _isLoading = true;
      _currentIndex = 0;
      _selectedOption = null;
      _answered = false;
      _showHint = false;
      _showTrick = false;
      _isPaused = false;
      _isCompleted = false;
      _correctCount = 0;
      _skippedCount = 0;
      _totalElapsedSeconds = 0;
      _newBadges = [];
      _attempts.clear();
      _sessionId =
          '${widget.category.name}_${_difficulty.name}_${DateTime.now().microsecondsSinceEpoch}';
    });

    final loaded = await ReasoningQuestionBank.getQuestions(
      category: widget.category,
      difficulty: _difficulty,
      examType: widget.examType,
      count: 50,
    );

    if (!mounted) return;
    setState(() {
      _questions = loaded;
      _isLoading = false;
      _remainingSeconds = loaded.isNotEmpty
          ? loaded.first.timeLimitSeconds
          : _difficulty.defaultSeconds;
    });

    if (loaded.isNotEmpty) {
      _startTimer();
    }
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted || _isPaused || _answered || _isCompleted) return;
      _totalElapsedSeconds += 1;
      if (_remainingSeconds <= 1) {
        _attempts.add(_ReasoningAttemptLog(
            question: _questions[_currentIndex], selectedOption: null));
        setState(() {
          _remainingSeconds = 0;
          _answered = true;
        });
      } else {
        setState(() => _remainingSeconds--);
      }
    });
  }

  void _selectOption(int index) {
    if (_answered || _isPaused) return;
    final q = _questions[_currentIndex];
    final isCorrect = index == q.correctIndex;
    _attempts.add(_ReasoningAttemptLog(question: q, selectedOption: index));
    setState(() {
      _selectedOption = index;
      _answered = true;
      if (isCorrect) _correctCount++;
    });
  }

  void _skipQuestion() {
    if (_answered || _isPaused) return;
    _skippedCount++;
    _attempts.add(_ReasoningAttemptLog(
        question: _questions[_currentIndex], selectedOption: null));
    _nextQuestion();
  }

  Future<void> _nextQuestion() async {
    if (_currentIndex + 1 < _questions.length) {
      final next = _questions[_currentIndex + 1];
      setState(() {
        _currentIndex++;
        _selectedOption = null;
        _answered = false;
        _showHint = false;
        _showTrick = false;
        _remainingSeconds = next.timeLimitSeconds;
      });
    } else {
      _timer?.cancel();
      final badges = await ReasoningProgressService.instance.recordSession(
        sessionId: _sessionId,
        category: widget.category,
        difficulty: _difficulty,
        examType: widget.examType,
        correctCount: _correctCount,
        totalQuestions: _questions.length,
        totalElapsedSeconds: _totalElapsedSeconds,
        isDailyChallenge: widget.isDailyChallenge,
      );
      if (!mounted) return;
      setState(() {
        _isCompleted = true;
        _newBadges = badges;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final meta = getReasoningMeta(widget.category);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final stats = ReasoningProgressService.instance.stats;
    final maxUnlockedIdx = stats.unlockedDifficultyIndex(widget.category);

    return Scaffold(
      backgroundColor:
          isDark ? AppDesign.scaffoldDark : AppDesign.scaffoldLight,
      appBar: AppBar(
        title: Text(meta.localizedTitle(_useHindi),
            style: AppDesign.appTitle(isDark)),
        actions: [
          TextButton.icon(
            onPressed: () => setState(() => _useHindi = !_useHindi),
            icon: const Icon(Icons.translate_rounded,
                size: 17, color: AppDesign.primary),
            label: Text(
              _useHindi ? 'हिंदी' : 'EN',
              style: const TextStyle(
                  fontWeight: FontWeight.w800, color: AppDesign.primary),
            ),
          ),
          if (!_isCompleted && !_isLoading && _questions.isNotEmpty)
            IconButton(
              icon: Icon(
                  _isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded),
              tooltip: _isPaused
                  ? (_useHindi ? 'जारी रखें' : 'Resume')
                  : (_useHindi ? 'रोकें' : 'Pause'),
              onPressed: () => setState(() => _isPaused = !_isPaused),
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _questions.isEmpty
              ? const Center(
                  child: Text('No questions found for this selection.'))
              : _isCompleted
                  ? _buildCompletionView(meta, isDark)
                  : Stack(
                      children: [
                        Column(
                          children: [
                            // Level Selector + Timer Bar
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
                              child: Column(
                                children: [
                                  Row(
                                    children:
                                        ReasoningDifficulty.values.map((d) {
                                      final unlocked =
                                          d.index <= maxUnlockedIdx ||
                                              d == ReasoningDifficulty.easy;
                                      final selected = d == _difficulty;
                                      return Expanded(
                                        child: GestureDetector(
                                          onTap: unlocked
                                              ? () {
                                                  if (_difficulty != d) {
                                                    setState(
                                                        () => _difficulty = d);
                                                    _startSession();
                                                  }
                                                }
                                              : () {
                                                  ScaffoldMessenger.of(context)
                                                      .showSnackBar(
                                                    SnackBar(
                                                        content: Text(
                                                            'Score 60%+ in ${ReasoningDifficulty.values[d.index - 1].label} to unlock ${d.label}!')),
                                                  );
                                                },
                                          child: Container(
                                            margin: const EdgeInsets.symmetric(
                                                horizontal: 3),
                                            padding: const EdgeInsets.symmetric(
                                                vertical: 6),
                                            decoration: BoxDecoration(
                                              color: selected
                                                  ? d.color
                                                  : (isDark
                                                      ? AppDesign.cardDark
                                                      : Colors.white),
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              border: Border.all(
                                                color: selected
                                                    ? d.color
                                                    : AppDesign.borderLight,
                                              ),
                                            ),
                                            child: Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                if (!unlocked) ...[
                                                  const Icon(Icons.lock_outline,
                                                      size: 11,
                                                      color: AppDesign
                                                          .textSecondary),
                                                  const SizedBox(width: 2),
                                                ],
                                                Text(
                                                  d.localizedLabel(_useHindi),
                                                  style: TextStyle(
                                                    fontSize: 10.5,
                                                    fontWeight: FontWeight.w700,
                                                    color: selected
                                                        ? Colors.white
                                                        : (unlocked
                                                            ? (isDark
                                                                ? Colors.white
                                                                : AppDesign
                                                                    .textPrimaryLight)
                                                            : AppDesign
                                                                .textSecondary),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: AppDesign.purpleBg,
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        child: Text(
                                          'Q ${_currentIndex + 1}/${_questions.length}',
                                          style: const TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              color: AppDesign.primary),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 9, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: meta.bgColor,
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        child: Text(
                                          widget.examType
                                              .localizedLabel(_useHindi),
                                          style: TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w700,
                                              color: meta.color),
                                        ),
                                      ),
                                      const Spacer(),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: _remainingSeconds <= 10
                                              ? const Color(0xFFFEE2E2)
                                              : AppDesign.orangeBg,
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.timer_rounded,
                                              size: 14,
                                              color: _remainingSeconds <= 10
                                                  ? Colors.red
                                                  : AppDesign.orangeAccent,
                                            ),
                                            const SizedBox(width: 4),
                                            Text(
                                              '${_remainingSeconds}s',
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w800,
                                                color: _remainingSeconds <= 10
                                                    ? Colors.red
                                                    : AppDesign.orangeAccent,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),

                            // Question & Options Area
                            Expanded(
                              child: SingleChildScrollView(
                                padding:
                                    const EdgeInsets.fromLTRB(16, 4, 16, 20),
                                child: _buildQuestionBody(isDark),
                              ),
                            ),
                          ],
                        ),
                        if (_isPaused)
                          Container(
                            color: Colors.black54,
                            alignment: Alignment.center,
                            child: Container(
                              margin: const EdgeInsets.all(24),
                              padding: const EdgeInsets.all(20),
                              decoration: AppDesign.cardDecoration(isDark),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.pause_circle_filled_rounded,
                                      size: 48, color: AppDesign.primary),
                                  const SizedBox(height: 10),
                                  Text('Game Paused',
                                      style: AppDesign.sectionTitle(isDark)),
                                  const SizedBox(height: 6),
                                  const Text(
                                      'Timer is paused. Resume whenever you are ready.',
                                      style: AppDesign.cardSubtitle),
                                  const SizedBox(height: 14),
                                  ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppDesign.primary,
                                      foregroundColor: Colors.white,
                                      shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(14)),
                                    ),
                                    icon: const Icon(Icons.play_arrow_rounded),
                                    label: const Text('Resume Game'),
                                    onPressed: () =>
                                        setState(() => _isPaused = false),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
    );
  }

  Widget _buildQuestionBody(bool isDark) {
    final q = _questions[_currentIndex];
    final promptText = q.localizedQuestion(_useHindi);
    final optsText = q.localizedOptions(_useHindi);
    final hintText = q.localizedHint(_useHindi);
    final trickText = q.localizedTrick(_useHindi);
    final expText = q.localizedExplanation(_useHindi);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Question Card
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: AppDesign.cardDecoration(isDark),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ReasoningVisualPanel(
                question: q,
                showSolutionOverlay: _answered,
              ),
              Text(
                promptText,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  height: 1.4,
                  color: isDark ? Colors.white : AppDesign.textPrimaryLight,
                ),
              ),
              if (_showHint) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppDesign.orangeBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.lightbulb_rounded,
                          size: 16, color: AppDesign.orangeAccent),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '${_useHindi ? "संकेत:" : "Hint:"} $hintText',
                          style: const TextStyle(
                              fontSize: 11.5,
                              color: AppDesign.orangeAccent,
                              fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (_showTrick) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppDesign.purpleBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.bolt_rounded,
                          size: 16, color: AppDesign.primary),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          trickText,
                          style: const TextStyle(
                              fontSize: 11.5,
                              color: AppDesign.primary,
                              fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Options A, B, C, D
        ...List.generate(optsText.length, (i) {
          final isSelected = _selectedOption == i;
          final isCorrect = i == q.correctIndex;
          Color bg = isDark ? AppDesign.cardDark : Colors.white;
          Color border = isDark ? Colors.white12 : AppDesign.borderLight;
          Color textCol = isDark ? Colors.white : AppDesign.textPrimaryLight;

          if (_answered) {
            if (isCorrect) {
              bg = AppDesign.greenBg;
              border = AppDesign.greenAccent;
              textCol = AppDesign.greenAccent;
            } else if (isSelected) {
              bg = const Color(0xFFFEE2E2);
              border = Colors.red;
              textCol = Colors.red.shade700;
            }
          }

          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(AppDesign.innerRadius),
              border: Border.all(
                  color: border,
                  width: (_answered && (isCorrect || isSelected)) ? 1.5 : 0.9),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(AppDesign.innerRadius),
              onTap: _answered ? null : () => _selectOption(i),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 13,
                      backgroundColor: (_answered && isCorrect)
                          ? AppDesign.greenAccent
                          : (_answered && isSelected)
                              ? Colors.red
                              : AppDesign.purpleBg,
                      child: Text(
                        ['A', 'B', 'C', 'D'][i],
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: (_answered && (isCorrect || isSelected))
                              ? Colors.white
                              : AppDesign.primary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        optsText[i],
                        style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: textCol),
                      ),
                    ),
                    if (_answered && isCorrect)
                      const Icon(Icons.check_circle_rounded,
                          color: AppDesign.greenAccent, size: 18),
                    if (_answered && isSelected && !isCorrect)
                      const Icon(Icons.cancel_rounded,
                          color: Colors.red, size: 18),
                  ],
                ),
              ),
            ),
          );
        }),

        // Action Row (Hint, Trick & Skip before answer)
        if (!_answered) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppDesign.orangeAccent,
                  side: const BorderSide(color: AppDesign.orangeAccent),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                icon: const Icon(Icons.lightbulb_outline_rounded, size: 16),
                label: Text(_useHindi ? 'संकेत' : 'Hint',
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w700)),
                onPressed: () => setState(() => _showHint = true),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppDesign.primary,
                  side: const BorderSide(color: AppDesign.primary),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                icon: const Icon(Icons.bolt_rounded, size: 16),
                label: Text(_useHindi ? 'ट्रिक' : 'Trick',
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w700)),
                onPressed: () => setState(() => _showTrick = true),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: _skipQuestion,
                icon: const Icon(Icons.skip_next_rounded, size: 18),
                label: Text(_useHindi ? 'छोड़ें' : 'Skip',
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        ],

        // Solution & Next Question after answer
        if (_answered) ...[
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isDark ? AppDesign.cardDark : AppDesign.purpleBg,
              borderRadius: BorderRadius.circular(AppDesign.innerRadius),
              border: Border.all(color: AppDesign.primary.withOpacity(0.25)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _useHindi
                      ? 'हल एवं शॉर्टकट ट्रिक'
                      : 'Solution & Shortcut Trick',
                  style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: AppDesign.primary),
                ),
                const SizedBox(height: 4),
                Text(
                  expText,
                  style: TextStyle(
                      fontSize: 12,
                      height: 1.35,
                      color:
                          isDark ? Colors.white70 : AppDesign.textPrimaryLight),
                ),
                const SizedBox(height: 6),
                Text(
                  trickText,
                  style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppDesign.orangeAccent),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppDesign.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
              icon: Icon(_currentIndex + 1 < _questions.length
                  ? Icons.arrow_forward_rounded
                  : Icons.flag_rounded),
              label: Text(
                _currentIndex + 1 < _questions.length
                    ? (_useHindi ? 'अगला प्रश्न' : 'Next Question')
                    : (_useHindi
                        ? 'समाप्त करें व उत्तर समीक्षा देखें'
                        : 'Finish & Review Answers'),
                style: const TextStyle(
                    fontSize: 13.5, fontWeight: FontWeight.w700),
              ),
              onPressed: _nextQuestion,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildCompletionView(ReasoningCategoryMeta meta, bool isDark) {
    final total = _questions.length;
    final accuracy = total == 0 ? 0 : ((_correctCount / total) * 100).round();
    final avgSec = total == 0 ? 0.0 : (_totalElapsedSeconds / total);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: AppDesign.cardDecoration(isDark),
            child: Column(
              children: [
                CircleAvatar(
                  radius: 32,
                  backgroundColor:
                      accuracy >= 60 ? AppDesign.greenBg : AppDesign.orangeBg,
                  child: Icon(
                    accuracy >= 60
                        ? Icons.emoji_events_rounded
                        : Icons.psychology_rounded,
                    size: 34,
                    color: accuracy >= 60
                        ? AppDesign.greenAccent
                        : AppDesign.orangeAccent,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  _useHindi
                      ? (accuracy >= 80
                          ? 'उत्कृष्ट तर्कशक्ति!'
                          : accuracy >= 60
                              ? 'बहुत बढ़िया प्रयास!'
                              : 'अभ्यास जारी रखें!')
                      : (accuracy >= 80
                          ? 'Outstanding Logic!'
                          : accuracy >= 60
                              ? 'Great Effort!'
                              : 'Keep Practicing!'),
                  style: AppDesign.sectionTitle(isDark).copyWith(fontSize: 18),
                ),
                const SizedBox(height: 4),
                Text(
                  '${meta.localizedTitle(_useHindi)} • ${_difficulty.localizedLabel(_useHindi)}',
                  style: AppDesign.cardSubtitle.copyWith(fontSize: 12),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    _statBox(
                        _useHindi ? 'स्कोर' : 'Score',
                        '$_correctCount/$total',
                        AppDesign.purpleBg,
                        AppDesign.primary),
                    const SizedBox(width: 8),
                    _statBox(_useHindi ? 'सटीकता' : 'Accuracy', '$accuracy%',
                        AppDesign.greenBg, AppDesign.greenAccent),
                    const SizedBox(width: 8),
                    _statBox(
                        _useHindi ? 'औसत समय' : 'Avg Time',
                        '${avgSec.toStringAsFixed(1)}s',
                        AppDesign.orangeBg,
                        AppDesign.orangeAccent),
                  ],
                ),
                if (_skippedCount > 0) ...[
                  const SizedBox(height: 8),
                  Text('${_useHindi ? "छोड़े गए" : "Skipped"}: $_skippedCount',
                      style: AppDesign.cardSubtitle),
                ],
                if (_newBadges.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppDesign.orangeBg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.workspace_premium_rounded,
                            color: AppDesign.orangeAccent, size: 18),
                        const SizedBox(width: 6),
                        Text(
                          '${_useHindi ? "नए बैज मिले" : "New Badge Unlocked"}: ${_newBadges.length}!',
                          style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppDesign.orangeAccent),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                        ),
                        icon: const Icon(Icons.replay_rounded, size: 18),
                        label: Text(_useHindi ? 'पुनः खेलें' : 'Retry'),
                        onPressed: _startSession,
                      ),
                    ),
                    if (_difficulty.index < 3 && accuracy >= 60) ...[
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppDesign.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 11),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14)),
                          ),
                          icon:
                              const Icon(Icons.arrow_forward_rounded, size: 18),
                          label: Text(
                              '${_useHindi ? "अगला:" : "Next:"} ${ReasoningDifficulty.values[_difficulty.index + 1].localizedLabel(_useHindi)}'),
                          onPressed: () {
                            setState(() => _difficulty = ReasoningDifficulty
                                .values[_difficulty.index + 1]);
                            _startSession();
                          },
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          if (_attempts.isNotEmpty) ...[
            const SizedBox(height: 18),
            Text(
              _useHindi
                  ? 'उत्तर समीक्षा व व्याख्या'
                  : 'Answer Review & Explanations',
              style: AppDesign.sectionTitle(isDark),
            ),
            const SizedBox(height: 8),
            ...List.generate(_attempts.length, (idx) {
              final log = _attempts[idx];
              final opts = log.question.localizedOptions(_useHindi);
              final ok = log.selectedOption == log.question.correctIndex;
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(12),
                decoration: AppDesign.cardDecoration(isDark, radius: 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          ok
                              ? Icons.check_circle_rounded
                              : Icons.cancel_rounded,
                          size: 18,
                          color:
                              ok ? AppDesign.greenAccent : AppDesign.roseAccent,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            '${idx + 1}. ${log.question.localizedQuestion(_useHindi)}',
                            style: const TextStyle(
                                fontSize: 12.5, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${_useHindi ? "सही उत्तर:" : "Correct:"} ${opts[log.question.correctIndex]}',
                      style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: AppDesign.greenAccent),
                    ),
                    if (!ok && log.selectedOption != null)
                      Text(
                        '${_useHindi ? "आपका उत्तर:" : "Your pick:"} ${opts[log.selectedOption!]}',
                        style: const TextStyle(
                            fontSize: 11.5, color: AppDesign.roseAccent),
                      ),
                    if (log.question
                        .localizedExplanation(_useHindi)
                        .isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        log.question.localizedExplanation(_useHindi),
                        style:
                            const TextStyle(fontSize: 11, color: Colors.grey),
                      ),
                    ],
                  ],
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  Widget _statBox(String label, String val, Color bg, Color col) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration:
            BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14)),
        child: Column(
          children: [
            Text(val,
                style: TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w800, color: col)),
            const SizedBox(height: 2),
            Text(label, style: AppDesign.cardSubtitle),
          ],
        ),
      ),
    );
  }
}
