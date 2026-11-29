import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/category.dart';
import '../models/question.dart';
import '../models/quiz_result.dart';
import '../database/category_repo.dart';
import '../database/quiz_repo.dart';
import '../providers/settings_provider.dart';
import '../providers/study_provider.dart';
import '../widgets/ai_quiz_modal.dart';
import '../widgets/import_questions_dialog.dart';
import '../widgets/question_modal.dart';
import 'quiz_runner_screen.dart';
import 'quiz_scorecard_screen.dart';

class QuizHubScreen extends StatefulWidget {
  final VoidCallback? onOpenDrawer;

  const QuizHubScreen({Key? key, this.onOpenDrawer}) : super(key: key);

  @override
  State<QuizHubScreen> createState() => _QuizHubScreenState();
}

class _QuizHubScreenState extends State<QuizHubScreen> with SingleTickerProviderStateMixin {
  final QuizRepo _quizRepo = QuizRepo();
  final CategoryRepo _categoryRepo = CategoryRepo();
  late TabController _tabController;

  List<Category> _categories = [];
  Map<int, Set<int>> _descendantsByCatId = {};
  Category? _selectedCategory; // null = All Categories
  int? _lastLoadedExamId;

  List<QuizQuestion> _allQuestions = [];
  List<QuizQuestion> _mistakeQuestions = [];
  List<QuizResult> _pastResults = [];
  bool _isLoading = true;
  bool _hasLoadedOnce = false;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadQuizData(showLoading: true);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadQuizData({bool showLoading = false}) async {
    if (showLoading || !_hasLoadedOnce) {
      setState(() => _isLoading = true);
    }

    final study = Provider.of<StudyProvider>(context, listen: false);
    final examId = study.selectedExam?.id;
    _lastLoadedExamId = examId;

    final cats = await _categoryRepo.getCategoriesFlatByExam(examId);
    final Map<int, Set<int>> descMap = {};
    for (final c in cats) {
      if (c.id != null) {
        descMap[c.id!] = _computeDescendantIds(c.id!, cats);
      }
    }

    final questions = await _quizRepo.getAllQuestions();
    final results = await _quizRepo.getAllResults();
    final mistakes = await _quizRepo.getMistakeQuestions();

    if (!mounted) return;
    setState(() {
      _categories = cats;
      _descendantsByCatId = descMap;
      if (_selectedCategory != null) {
        final match = cats.where((c) => c.id == _selectedCategory!.id).toList();
        _selectedCategory = match.isNotEmpty ? match.first : null;
      }
      _allQuestions = questions;
      _pastResults = results;
      _mistakeQuestions = mistakes;
      _isLoading = false;
      _hasLoadedOnce = true;
    });
  }

  Set<int> _computeDescendantIds(int rootId, List<Category> allCats) {
    final result = <int>{rootId};
    var frontier = <int>[rootId];
    while (frontier.isNotEmpty) {
      final next = <int>[];
      for (final c in allCats) {
        if (c.id != null && c.parentId != null && frontier.contains(c.parentId)) {
          if (result.add(c.id!)) {
            next.add(c.id!);
          }
        }
      }
      frontier = next;
    }
    return result;
  }

  bool _matchesSelectedCategory({int? categoryId, String? subjectOrName}) {
    final sel = _selectedCategory;
    if (sel == null) return true;
    final selId = sel.id;
    if (selId != null && categoryId != null) {
      final allowed = _descendantsByCatId[selId] ?? {selId};
      return allowed.contains(categoryId);
    }
    if (categoryId == null && subjectOrName != null) {
      final allowedNames = <String>{sel.title.trim().toLowerCase()};
      final allowedIds = _descendantsByCatId[selId] ?? <int>{};
      for (final c in _categories) {
        if (c.id != null && allowedIds.contains(c.id)) {
          allowedNames.add(c.title.trim().toLowerCase());
        }
      }
      return allowedNames.contains(subjectOrName.trim().toLowerCase());
    }
    return false;
  }

  List<QuizQuestion> get _filteredQuestions => _allQuestions
      .where((q) => _matchesSelectedCategory(categoryId: q.categoryId, subjectOrName: q.subject))
      .toList();

  List<QuizResult> get _filteredResults => _pastResults
      .where((r) => _matchesSelectedCategory(categoryId: r.categoryId, subjectOrName: r.displayCategory))
      .toList();

  List<QuizQuestion> get _filteredMistakes => _mistakeQuestions
      .where((q) => _matchesSelectedCategory(categoryId: q.categoryId, subjectOrName: q.subject))
      .toList();

  int _questionCountForCategory(Category cat) {
    if (cat.id == null) return 0;
    final allowed = _descendantsByCatId[cat.id!] ?? {cat.id!};
    return _allQuestions.where((q) => q.categoryId != null && allowed.contains(q.categoryId)).length;
  }

  void _showStartPracticeQuiz({
    List<QuizQuestion>? customQuestions,
    String? titlePrefix,
    bool defaultUntimed = false,
  }) {
    final study = Provider.of<StudyProvider>(context, listen: false);
    final selectedCat = _selectedCategory;
    final questionsPool = customQuestions ?? _filteredQuestions;

    if (questionsPool.isEmpty) {
      final catLabel = selectedCat != null ? '"${selectedCat.title}"' : 'the question bank';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('No questions available in $catLabel yet. Import Excel/CSV or add questions first!'),
        ),
      );
      return;
    }

    final resolvedCategoryName = titlePrefix ?? selectedCat?.title ?? 'General Practice';
    final resolvedCategoryId = selectedCat?.id;
    final defaultTitle = titlePrefix != null
        ? '$titlePrefix ${defaultUntimed ? "Quiz" : "Assessment"}'
        : selectedCat != null
            ? '${selectedCat.title} ${defaultUntimed ? "Quiz" : "Assessment"}'
            : (study.selectedExam != null ? '${study.selectedExam!.title} Mock' : 'Practice Quiz');

    final titleController = TextEditingController(text: defaultTitle);
    final maxCount = questionsPool.length;
    int questionCount = maxCount > 10 ? 10 : maxCount;
    int durationMinutes = 10;
    bool isUntimed = defaultUntimed;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final countPresets = [3, 5, 10, 15, 20, maxCount]
              .where((c) => c <= maxCount && c > 0)
              .toSet()
              .toList()
            ..sort();

          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2563EB).withOpacity(0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.quiz_rounded, color: Color(0xFF1E3A8A)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    defaultUntimed ? 'Start Category Quiz' : 'Start Assessment',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
                  ),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (selectedCat != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E3A8A).withOpacity(0.08),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.folder_outlined, size: 15, color: Color(0xFF1E3A8A)),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'Category: ${selectedCat.title} ($maxCount Qs)',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF1E3A8A),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  TextField(
                    controller: titleController,
                    decoration: const InputDecoration(
                      labelText: 'Quiz / Assessment Title',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text('Number of Questions:', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: countPresets.map((c) {
                      final isSel = questionCount == c;
                      return ChoiceChip(
                        label: Text('$c Qs'),
                        selected: isSel,
                        selectedColor: const Color(0xFF1E3A8A),
                        labelStyle: TextStyle(color: isSel ? Colors.white : Colors.black87),
                        onSelected: (val) {
                          if (val) setDialogState(() => questionCount = c);
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Timer Mode:', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                      TextButton(
                        onPressed: () => setDialogState(() => isUntimed = !isUntimed),
                        child: Text(isUntimed ? 'Untimed Quiz' : '$durationMinutes Minutes (Timed)'),
                      ),
                    ],
                  ),
                  if (!isUntimed) ...[
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 8,
                      children: [5, 10, 15, 30].map((m) {
                        final isSel = durationMinutes == m;
                        return ChoiceChip(
                          label: Text('${m}m'),
                          selected: isSel,
                          selectedColor: const Color(0xFF1E3A8A),
                          labelStyle: TextStyle(color: isSel ? Colors.white : Colors.black87, fontSize: 12),
                          onSelected: (val) {
                            if (val) setDialogState(() => durationMinutes = m);
                          },
                        );
                      }).toList(),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1E3A8A),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                icon: const Icon(Icons.play_arrow, size: 18),
                label: Text(defaultUntimed ? 'Start Quiz' : 'Start Assessment'),
                onPressed: () {
                  Navigator.pop(ctx);
                  final randomized = List<QuizQuestion>.from(questionsPool)..shuffle();
                  final selected = randomized.take(questionCount).toList();

                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => QuizRunnerScreen(
                        quizTitle: titleController.text.trim().isNotEmpty
                            ? titleController.text.trim()
                            : defaultTitle,
                        questions: selected,
                        durationMinutes: isUntimed ? null : durationMinutes,
                        categoryName: resolvedCategoryName,
                        categoryId: resolvedCategoryId ?? (selected.isNotEmpty ? selected.first.categoryId : null),
                      ),
                    ),
                  ).then((_) => _loadQuizData());
                },
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final study = Provider.of<StudyProvider>(context);
    final settings = Provider.of<SettingsProvider>(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const primaryBlue = Color(0xFF1E3A8A);

    if (_hasLoadedOnce && study.selectedExam?.id != _lastLoadedExamId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadQuizData();
      });
    }

    final filteredResults = _filteredResults;
    final filteredMistakes = _filteredMistakes;
    final filteredQuestions = _filteredQuestions;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
        leading: widget.onOpenDrawer != null
            ? IconButton(
                icon: const Icon(Icons.menu_rounded),
                tooltip: 'Open Navigation Menu',
                onPressed: widget.onOpenDrawer,
              )
            : null,
        title: const Text('Assessments & Quizzes', style: TextStyle(fontWeight: FontWeight.bold)),
        elevation: 0.5,
        actions: [
          if (settings.canManageFiles)
            IconButton(
              icon: const Icon(Icons.table_chart, color: Colors.teal),
              tooltip: 'Import Excel / CSV Questions',
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (_) => ImportQuestionsDialog(
                    examId: study.selectedExam?.id,
                    initialCategory: _selectedCategory?.title,
                    initialCategoryId: _selectedCategory?.id,
                    onImported: _loadQuizData,
                  ),
                );
              },
            ),
          if (settings.isAiEnabled && settings.isAiQuizEnabled && settings.canEdit)
            IconButton(
              icon: const Icon(Icons.auto_awesome, color: Colors.purple),
              tooltip: 'AI Create Quiz',
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (_) => AiQuizModal(
                    examId: study.selectedExam?.id,
                    initialCategory: _selectedCategory?.title,
                    initialCategoryId: _selectedCategory?.id,
                    onGenerated: _loadQuizData,
                  ),
                );
              },
            ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: primaryBlue,
          labelColor: primaryBlue,
          unselectedLabelColor: isDark ? Colors.white60 : Colors.black54,
          indicatorWeight: 3,
          tabs: [
            Tab(text: 'Assessments (${filteredResults.length})'),
            Tab(text: 'Mistake Bank (${filteredMistakes.length})'),
            Tab(text: 'Question Bank (${filteredQuestions.length})'),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                // Category Selector Strip
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                  color: isDark ? const Color(0xFF1E293B) : Colors.white,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text('All Categories (${_allQuestions.length})'),
                            selected: _selectedCategory == null,
                            selectedColor: primaryBlue,
                            labelStyle: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: _selectedCategory == null
                                  ? Colors.white
                                  : (isDark ? Colors.white70 : Colors.black87),
                            ),
                            onSelected: (_) => setState(() => _selectedCategory = null),
                          ),
                        ),
                        ..._categories.map((cat) {
                          final isSel = _selectedCategory?.id == cat.id;
                          final qCount = _questionCountForCategory(cat);
                          final labelPrefix = cat.parentId != null ? '↳ ' : '';
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text('$labelPrefix${cat.title} ($qCount)'),
                              selected: isSel,
                              selectedColor: primaryBlue,
                              labelStyle: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: isSel
                                    ? Colors.white
                                    : (isDark ? Colors.white70 : Colors.black87),
                              ),
                              onSelected: (_) => setState(() => _selectedCategory = cat),
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ),

                // Top Quick Action Strip
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  color: isDark ? const Color(0xFF1E293B) : Colors.white,
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: primaryBlue),
                            foregroundColor: primaryBlue,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          icon: const Icon(Icons.quiz_outlined, size: 17),
                          label: const Text('Start Quiz', style: TextStyle(fontWeight: FontWeight.bold)),
                          onPressed: () => _showStartPracticeQuiz(defaultUntimed: true),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: primaryBlue,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          icon: const Icon(Icons.timer_outlined, size: 17),
                          label: const Text('Start Assessment', style: TextStyle(fontWeight: FontWeight.bold)),
                          onPressed: () => _showStartPracticeQuiz(defaultUntimed: false),
                        ),
                      ),
                      if (settings.isAiEnabled && settings.isAiQuizEnabled && settings.canEdit) ...[
                        const SizedBox(width: 8),
                        IconButton.outlined(
                          style: IconButton.styleFrom(
                            side: const BorderSide(color: Colors.purple),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          icon: const Icon(Icons.auto_awesome, size: 18, color: Colors.purple),
                          tooltip: 'AI Quiz',
                          onPressed: () {
                            showDialog(
                              context: context,
                              builder: (_) => AiQuizModal(
                                examId: study.selectedExam?.id,
                                initialCategory: _selectedCategory?.title,
                                initialCategoryId: _selectedCategory?.id,
                                onGenerated: _loadQuizData,
                              ),
                            );
                          },
                        ),
                      ],
                    ],
                  ),
                ),

                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      // TAB 1: Category Quizzes & Assessments
                      _buildPastResultsTab(settings, filteredResults, filteredQuestions),

                      // TAB 2: Mistake Bank
                      _buildMistakeBankTab(filteredMistakes),

                      // TAB 3: Question Bank Explorer
                      _buildQuestionPoolTab(settings, filteredQuestions, study),
                    ],
                  ),
                ),
              ],
            ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: primaryBlue,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.play_arrow_rounded),
        label: Text(_selectedCategory != null ? 'Start ${_selectedCategory!.title}' : 'Start Assessment'),
        onPressed: () => _showStartPracticeQuiz(),
      ),
    );
  }

  Widget _buildPastResultsTab(
    SettingsProvider settings,
    List<QuizResult> results,
    List<QuizQuestion> availableQuestions,
  ) {
    final catTitle = _selectedCategory?.title;
    if (results.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.quiz_outlined, size: 64, color: Colors.grey),
              const SizedBox(height: 12),
              Text(
                catTitle != null
                    ? 'No Quizzes or Assessments in $catTitle'
                    : 'No Quiz Attempts Yet!',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Text(
                catTitle != null
                    ? (availableQuestions.isNotEmpty
                        ? '${availableQuestions.length} questions ready in $catTitle. Start a quiz or timed assessment!'
                        : 'Import Excel/CSV questions into $catTitle or generate with AI to start practicing.')
                    : 'Take practice mock tests or generate quizzes with AI to build your score history.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.grey),
              ),
              const SizedBox(height: 20),
              if (availableQuestions.isNotEmpty)
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      icon: const Icon(Icons.quiz_outlined),
                      label: const Text('Start Quiz'),
                      onPressed: () => _showStartPracticeQuiz(
                        customQuestions: availableQuestions,
                        defaultUntimed: true,
                      ),
                    ),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1E3A8A),
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.play_arrow),
                      label: const Text('Start Assessment'),
                      onPressed: () => _showStartPracticeQuiz(
                        customQuestions: availableQuestions,
                        defaultUntimed: false,
                      ),
                    ),
                  ],
                )
              else if (settings.canManageFiles)
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.teal,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.upload_file),
                  label: const Text('Import Excel / CSV Questions'),
                  onPressed: () {
                    final study = Provider.of<StudyProvider>(context, listen: false);
                    showDialog(
                      context: context,
                      builder: (_) => ImportQuestionsDialog(
                        examId: study.selectedExam?.id,
                        initialCategory: _selectedCategory?.title,
                        initialCategoryId: _selectedCategory?.id,
                        onImported: _loadQuizData,
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 80),
      itemCount: results.length,
      itemBuilder: (ctx, idx) {
        final r = results[idx];
        final percent = r.scorePercentage;
        final isPass = percent >= 50;

        return Card(
          elevation: 1.5,
          margin: const EdgeInsets.only(bottom: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            leading: CircleAvatar(
              radius: 22,
              backgroundColor: isPass ? Colors.green.withOpacity(0.15) : Colors.red.withOpacity(0.15),
              child: Text(
                '$percent%',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: isPass ? Colors.green.shade800 : Colors.red.shade800,
                ),
              ),
            ),
            title: Text(r.quizTitle, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 4),
                Text('Score: ${r.correctAnswers}/${r.totalQuestions} • Category: ${r.displayCategory}'),
                Text(
                  'Duration: ${(r.durationSeconds / 60).toStringAsFixed(1)} min',
                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                ),
              ],
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (settings.canDelete && r.id != null)
                  IconButton(
                    icon: const Icon(Icons.delete_outline, size: 20, color: Colors.redAccent),
                    tooltip: 'Delete Result',
                    onPressed: () async {
                      await _quizRepo.deleteQuizResult(r.id!);
                      _loadQuizData();
                    },
                  ),
                const Icon(Icons.chevron_right, color: Color(0xFF1E3A8A)),
              ],
            ),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => QuizScorecardScreen(
                    quizTitle: r.quizTitle,
                    categoryName: r.displayCategory,
                    categoryId: r.categoryId,
                    questions: r.parsedQuestions,
                    selectedAnswers: r.parsedUserAnswers,
                    correctCount: r.correctAnswers,
                    durationSeconds: r.durationSeconds,
                  ),
                ),
              ).then((_) => _loadQuizData());
            },
          ),
        );
      },
    );
  }

  Widget _buildMistakeBankTab(List<QuizQuestion> mistakes) {
    final catTitle = _selectedCategory?.title;
    if (mistakes.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.check_circle_outline, size: 64, color: Colors.green),
              const SizedBox(height: 12),
              Text(
                catTitle != null
                    ? 'No Mistakes in $catTitle!'
                    : 'No Mistakes Recorded!',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              const Text(
                'Questions you answer incorrectly during mock tests will appear here for targeted revision.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 80),
      itemCount: mistakes.length,
      itemBuilder: (ctx, idx) {
        final q = mistakes[idx];
        return Card(
          elevation: 1,
          margin: const EdgeInsets.only(bottom: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: ExpansionTile(
            shape: const Border(),
            collapsedShape: const Border(),
            leading: CircleAvatar(
              backgroundColor: Colors.red.withOpacity(0.12),
              child: Text('${idx + 1}', style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
            ),
            title: Text(q.questionText, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
            subtitle: Text('Subject: ${q.subject}', style: const TextStyle(fontSize: 11, color: Colors.grey)),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ...q.options.asMap().entries.map((e) {
                      final isCorrect = e.key == q.correctOptionIndex;
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          children: [
                            Icon(
                              isCorrect ? Icons.check_circle : Icons.radio_button_unchecked,
                              size: 16,
                              color: isCorrect ? Colors.green : Colors.grey,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                e.value,
                                style: TextStyle(
                                  fontWeight: isCorrect ? FontWeight.bold : FontWeight.normal,
                                  color: isCorrect ? Colors.green.shade800 : null,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                    if (q.explanation.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.blue.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '💡 Explanation: ${q.explanation}',
                          style: const TextStyle(fontSize: 11.5, color: Color(0xFF1E3A8A)),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildQuestionPoolTab(
    SettingsProvider settings,
    List<QuizQuestion> questions,
    StudyProvider study,
  ) {
    final catTitle = _selectedCategory?.title;
    if (questions.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.inventory_2_outlined, size: 64, color: Colors.grey),
              const SizedBox(height: 12),
              Text(
                catTitle != null
                    ? 'No Questions in $catTitle'
                    : 'Question Pool is Empty',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Text(
                catTitle != null
                    ? 'Import Excel/CSV questions or add questions to $catTitle.'
                    : 'Import question banks via CSV/Excel or generate topic-based quizzes with AI.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.grey),
              ),
              if (settings.canManageFiles) ...[
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.teal,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.upload_file),
                  label: const Text('Import Excel / CSV'),
                  onPressed: () {
                    showDialog(
                      context: context,
                      builder: (_) => ImportQuestionsDialog(
                        examId: study.selectedExam?.id,
                        initialCategory: _selectedCategory?.title,
                        initialCategoryId: _selectedCategory?.id,
                        onImported: _loadQuizData,
                      ),
                    );
                  },
                ),
              ],
            ],
          ),
        ),
      );
    }

    final qLower = _searchQuery.trim().toLowerCase();
    final filteredPool = qLower.isEmpty
        ? questions
        : questions
            .where((q) =>
                q.questionText.toLowerCase().contains(qLower) ||
                q.subject.toLowerCase().contains(qLower))
            .toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
          child: TextField(
            onChanged: (val) => setState(() => _searchQuery = val),
            decoration: InputDecoration(
              hintText: catTitle != null
                  ? 'Search in $catTitle (${questions.length})...'
                  : 'Search questions or subject (${questions.length})...',
              prefixIcon: const Icon(Icons.search, size: 20),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            ),
          ),
        ),
        Expanded(
          child: filteredPool.isEmpty
              ? const Center(child: Text('No matching questions found.'))
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
                  itemCount: filteredPool.length,
                  itemBuilder: (ctx, idx) {
                    final q = filteredPool[idx];
                    return Card(
                      elevation: 1,
                      margin: const EdgeInsets.only(bottom: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: const Color(0xFF1E3A8A).withOpacity(0.1),
                          child: Text(
                            '${idx + 1}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF1E3A8A),
                            ),
                          ),
                        ),
                        title: Text(
                          q.questionText,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(q.subject, style: const TextStyle(fontSize: 11, color: Colors.grey)),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (settings.canEdit)
                              IconButton(
                                icon: const Icon(Icons.edit_outlined, size: 18, color: Colors.blueGrey),
                                tooltip: 'Edit Question',
                                onPressed: () {
                                  showDialog(
                                    context: context,
                                    builder: (_) => QuestionModal(
                                      existingQuestion: q,
                                      examId: study.selectedExam?.id,
                                      initialCategory: q.subject,
                                      initialCategoryId: q.categoryId,
                                      onSaved: _loadQuizData,
                                    ),
                                  );
                                },
                              ),
                            if (settings.canDelete && q.id != null)
                              IconButton(
                                icon: const Icon(Icons.delete_outline, size: 18, color: Colors.redAccent),
                                tooltip: 'Delete Question',
                                onPressed: () async {
                                  await _quizRepo.deleteQuestion(q.id!);
                                  await study.loadCategoriesForSelectedExam();
                                  _loadQuizData();
                                },
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
