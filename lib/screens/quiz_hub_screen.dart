import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/category.dart';
import '../models/question.dart';
import '../models/quiz_result.dart';
import '../database/category_repo.dart';
import '../database/quiz_repo.dart';
import '../providers/settings_provider.dart';
import '../providers/study_provider.dart';
import '../services/master_excel_service.dart';
import '../services/share_service.dart';
import '../theme/app_design.dart';
import '../widgets/ai_quiz_modal.dart';
import '../widgets/import_questions_dialog.dart';
import '../widgets/master_excel_import_modal.dart';
import '../widgets/question_modal.dart';
import 'quiz_runner_screen.dart';
import 'quiz_scorecard_screen.dart';

class QuizHubScreen extends StatefulWidget {
  final VoidCallback? onOpenDrawer;
  final bool embeddedInEduSpace;

  const QuizHubScreen({
    super.key,
    this.onOpenDrawer,
    this.embeddedInEduSpace = false,
  });

  @override
  State<QuizHubScreen> createState() => _QuizHubScreenState();
}

class _QuizHubScreenState extends State<QuizHubScreen>
    with SingleTickerProviderStateMixin {
  final QuizRepo _quizRepo = QuizRepo();
  final CategoryRepo _categoryRepo = CategoryRepo();
  late TabController _tabController;

  List<Category> _categories = [];
  Map<int, Set<int>> _descendantsByCatId = {};
  Category? _selectedCategory; // null = All Categories
  int? _lastLoadedExamId;
  int _lastDataVersion = -1;

  List<QuizQuestion> _allQuestions = [];
  List<QuizQuestion> _mistakeQuestions = [];
  List<QuizResult> _pastResults = [];
  List<CategoryQuizItem> _savedQuizItems = [];
  bool _isLoading = true;
  bool _isFetching = false;
  bool _hasLoadedOnce = false;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: widget.embeddedInEduSpace ? 2 : 3,
      vsync: this,
    );
    _tabController.addListener(() {
      if (mounted && !_tabController.indexIsChanging) {
        setState(() {});
      }
    });
    _loadQuizData(showLoading: true);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadQuizData({bool showLoading = false}) async {
    if (_isFetching) return;
    _isFetching = true;
    try {
      if (mounted && showLoading && _hasLoadedOnce) {
        setState(() => _isLoading = true);
      }

      final study = Provider.of<StudyProvider>(context, listen: false);
      final examId = study.selectedExam?.id;
      _lastLoadedExamId = examId;
      _lastDataVersion = study.dataVersion;

      final cats = await _categoryRepo.getCategoriesFlatByExam(examId);
      final Map<int, Set<int>> descMap = {};
      for (final c in cats) {
        if (c.id != null) {
          descMap[c.id!] = _computeDescendantIds(c.id!, cats);
        }
      }

      final catIdSet = cats.map((c) => c.id).whereType<int>().toSet();
      final allRawQuestions = await _quizRepo.getAllQuestions();
      final questions = examId == null
          ? allRawQuestions
          : allRawQuestions
              .where((q) =>
                  q.examId == null ||
                  q.examId == examId ||
                  (q.categoryId != null && catIdSet.contains(q.categoryId)))
              .toList();
      final results = await _quizRepo.getAllResults();
      final mistakes = await _quizRepo.getMistakeQuestions();
      final savedItems = await _quizRepo.getAllCategoryQuizItems();

      if (!mounted) return;
      setState(() {
        _categories = cats;
        _descendantsByCatId = descMap;
        if (_selectedCategory != null) {
          final match =
              cats.where((c) => c.id == _selectedCategory!.id).toList();
          _selectedCategory = match.isNotEmpty ? match.first : null;
        }
        _allQuestions = questions;
        _pastResults = results;
        _mistakeQuestions = mistakes;
        _savedQuizItems = savedItems;
        _isLoading = false;
        _hasLoadedOnce = true;
      });
    } finally {
      _isFetching = false;
    }
  }

  Set<int> _computeDescendantIds(int rootId, List<Category> allCats) {
    final result = <int>{rootId};
    var frontier = <int>[rootId];
    while (frontier.isNotEmpty) {
      final next = <int>[];
      for (final c in allCats) {
        if (c.id != null &&
            c.parentId != null &&
            frontier.contains(c.parentId)) {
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
      .where((q) => _matchesSelectedCategory(
          categoryId: q.categoryId, subjectOrName: q.subject))
      .toList();

  List<QuizResult> get _filteredResults => _pastResults
      .where((r) => _matchesSelectedCategory(
          categoryId: r.categoryId, subjectOrName: r.displayCategory))
      .toList();

  List<QuizQuestion> get _filteredMistakes => _mistakeQuestions
      .where((q) => _matchesSelectedCategory(
          categoryId: q.categoryId, subjectOrName: q.subject))
      .toList();

  List<CategoryQuizItem> get _filteredSavedItems => _savedQuizItems
      .where((item) => _matchesSelectedCategory(
          categoryId: item.categoryId, subjectOrName: item.categoryName))
      .toList();

  List<QuizQuestion> _questionsForCategory(Category cat) {
    if (cat.id == null) return [];
    final allowed = _descendantsByCatId[cat.id!] ?? {cat.id!};
    return _allQuestions.where((q) {
      if (q.categoryId != null) return allowed.contains(q.categoryId);
      return q.subject.trim().toLowerCase() == cat.title.trim().toLowerCase();
    }).toList();
  }

  List<QuizQuestion> _questionsForSavedItem(CategoryQuizItem item) {
    final allowed = _descendantsByCatId[item.categoryId] ?? {item.categoryId};
    final catQuestions = _allQuestions.where((q) {
      if (q.categoryId != null) return allowed.contains(q.categoryId);
      return q.subject.trim().toLowerCase() ==
          item.categoryName.trim().toLowerCase();
    }).toList();

    if (item.questionIds.isNotEmpty) {
      final byId = {
        for (final q in catQuestions)
          if (q.id != null) q.id!: q,
      };
      final assigned = [
        for (final id in item.questionIds)
          if (byId.containsKey(id)) byId[id]!,
      ];
      if (assigned.isNotEmpty) return assigned;
    }
    final count = item.questionCount
        .clamp(1, catQuestions.isEmpty ? 1 : catQuestions.length);
    return catQuestions.take(count).toList();
  }

  int _questionCountForCategory(Category cat) {
    return _questionsForCategory(cat).length;
  }

  List<Category> _breadcrumbFor(Category cat) {
    final byId = {
      for (final c in _categories)
        if (c.id != null) c.id!: c,
    };
    final path = <Category>[];
    final visited = <int>{};
    Category? cur = cat;
    while (cur != null) {
      if (cur.id != null && !visited.add(cur.id!)) break;
      path.insert(0, cur);
      cur = (cur.parentId != null) ? byId[cur.parentId!] : null;
    }
    return path;
  }

  List<QuizQuestion> get _uncategorizedQuestions {
    final catIds = _categories.map((c) => c.id).whereType<int>().toSet();
    final catTitles =
        _categories.map((c) => c.title.trim().toLowerCase()).toSet();
    return _allQuestions.where((q) {
      if (q.categoryId != null && catIds.contains(q.categoryId)) return false;
      if (q.categoryId == null &&
          catTitles.contains(q.subject.trim().toLowerCase())) {
        return false;
      }
      return true;
    }).toList();
  }

  Future<void> _openMasterImport() async {
    await showDialog(
      context: context,
      builder: (_) => const MasterExcelImportModal(),
    );
    if (!mounted) return;
    await Provider.of<StudyProvider>(context, listen: false)
        .loadInitialData(force: true);
    await _loadQuizData();
  }

  Future<void> _runMasterExport() async {
    try {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Exporting Master Excel workbook...'),
            duration: Duration(seconds: 2)),
      );
      final file = await MasterExcelService.exportCurrentMasterWorkbook();
      if (!mounted) return;
      await ShareService.shareFile(file.path,
          title: 'SmartDesk_Master_Data_Export.xlsx');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('Master Export failed: $e'),
            backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _showCategoryEditorDialog(
      {Category? existing, Category? parent}) async {
    final isEdit = existing != null;
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    final study = Provider.of<StudyProvider>(context, listen: false);
    String? validationError;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text(
            isEdit
                ? 'Edit Category'
                : (parent != null
                    ? 'New Subcategory in "${parent.title}"'
                    : 'New Category'),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: 'Category Name *',
                  hintText: 'e.g. Computer Science, Stack',
                  errorText: validationError,
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
                onChanged: (_) {
                  if (validationError != null) {
                    setDialogState(() => validationError = null);
                  }
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: descCtrl,
                decoration: const InputDecoration(
                  labelText: 'Description (optional)',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                maxLines: 2,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF5B3DF5),
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                final title = titleCtrl.text.trim();
                if (title.isEmpty) {
                  setDialogState(
                      () => validationError = 'Please enter a category name.');
                  return;
                }
                final targetParentId = isEdit ? existing.parentId : parent?.id;
                final duplicateExists = _categories.any((c) =>
                    c.parentId == targetParentId &&
                    c.id != existing?.id &&
                    c.title.trim().toLowerCase() == title.toLowerCase());
                if (duplicateExists) {
                  setDialogState(() => validationError =
                      'A category named "$title" already exists here.');
                  return;
                }
                final desc = descCtrl.text.trim();
                if (isEdit) {
                  await _categoryRepo.updateCategory(
                    existing.copyWith(title: title, description: desc),
                  );
                } else {
                  await _categoryRepo.insertCategory(
                    Category(
                      title: title,
                      description: desc,
                      parentId: parent?.id,
                      examId: parent?.examId ?? study.selectedExam?.id,
                    ),
                  );
                }
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) {
                  await study.loadCategoriesForSelectedExam();
                  await _loadQuizData();
                }
              },
              child: Text(isEdit ? 'Save' : 'Create'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDeleteCategory(Category cat) async {
    if (cat.id == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Category?'),
        content: Text(
          'Delete "${cat.title}" and its subcategories? Questions will remain safely in the Question Bank.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _categoryRepo.deleteCategory(cat.id!);
    if (_selectedCategory?.id == cat.id) {
      final parentMatches = cat.parentId != null
          ? _categories.where((c) => c.id == cat.parentId).toList()
          : <Category>[];
      _selectedCategory = parentMatches.isNotEmpty ? parentMatches.first : null;
    }
    if (!mounted) return;
    await Provider.of<StudyProvider>(context, listen: false)
        .loadCategoriesForSelectedExam();
    await _loadQuizData();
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
      final catLabel =
          selectedCat != null ? '"${selectedCat.title}"' : 'the question bank';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              'No questions available in $catLabel yet. Import Excel/CSV or add questions first!'),
        ),
      );
      return;
    }

    final resolvedCategoryName =
        titlePrefix ?? selectedCat?.title ?? 'General Practice';
    final resolvedCategoryId = selectedCat?.id;
    final defaultTitle = titlePrefix != null
        ? '$titlePrefix ${defaultUntimed ? "Quiz" : "Assessment"}'
        : selectedCat != null
            ? '${selectedCat.title} ${defaultUntimed ? "Quiz" : "Assessment"}'
            : (study.selectedExam != null
                ? '${study.selectedExam!.title} Mock'
                : 'Practice Quiz');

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
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2563EB).withOpacity(0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child:
                      const Icon(Icons.quiz_rounded, color: Color(0xFF5B3DF5)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    defaultUntimed ? 'Start Category Quiz' : 'Start Assessment',
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 17),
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
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xFF5B3DF5).withOpacity(0.08),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.folder_outlined,
                                size: 15, color: Color(0xFF5B3DF5)),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'Category: ${selectedCat.title} ($maxCount Qs)',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF5B3DF5),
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
                  const Text('Number of Questions:',
                      style:
                          TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: countPresets.map((c) {
                      final isSel = questionCount == c;
                      return ChoiceChip(
                        label: Text('$c Qs'),
                        selected: isSel,
                        selectedColor: const Color(0xFF5B3DF5),
                        labelStyle: TextStyle(
                            color: isSel ? Colors.white : Colors.black87),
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
                      const Text('Timer Mode:',
                          style: TextStyle(
                              fontWeight: FontWeight.w600, fontSize: 12)),
                      TextButton(
                        onPressed: () =>
                            setDialogState(() => isUntimed = !isUntimed),
                        child: Text(isUntimed
                            ? 'Untimed Quiz'
                            : '$durationMinutes Minutes (Timed)'),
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
                          selectedColor: const Color(0xFF5B3DF5),
                          labelStyle: TextStyle(
                              color: isSel ? Colors.white : Colors.black87,
                              fontSize: 12),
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
              TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancel')),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF5B3DF5),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                icon: const Icon(Icons.play_arrow, size: 18),
                label: Text(defaultUntimed ? 'Start Quiz' : 'Start Assessment'),
                onPressed: () {
                  Navigator.pop(ctx);
                  final randomized = List<QuizQuestion>.from(questionsPool)
                    ..shuffle();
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
                        categoryId: resolvedCategoryId ??
                            (selected.isNotEmpty
                                ? selected.first.categoryId
                                : null),
                      ),
                    ),
                  ).then((_) {
                    study.notifyDataChanged();
                    _loadQuizData();
                  });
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
    final isHi = Localizations.localeOf(context).languageCode == 'hi';
    const primaryBlue = Color(0xFF5B3DF5);

    if (!_isFetching &&
        _hasLoadedOnce &&
        (study.selectedExam?.id != _lastLoadedExamId ||
            study.dataVersion != _lastDataVersion)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_isFetching) {
          _lastLoadedExamId = study.selectedExam?.id;
          _lastDataVersion = study.dataVersion;
          _loadQuizData();
        }
      });
    }

    final filteredResults = _filteredResults;
    final filteredMistakes = _filteredMistakes;
    final filteredQuestions = _filteredQuestions;

    final List<Widget> actionWidgets = [
      if (settings.canEdit)
        IconButton(
          icon: const Icon(Icons.add_circle_outline, color: AppDesign.primary),
          tooltip: 'Create Category Quiz / Assessment',
          onPressed: () => _showCreateCategoryQuizDialog(),
        ),
      if (settings.canManageFiles)
        IconButton(
          icon: const Icon(Icons.table_chart, color: AppDesign.greenAccent),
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
          icon: const Icon(Icons.auto_awesome, color: AppDesign.primaryLight),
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
      if (settings.canManageFolders || settings.canManageFiles)
        PopupMenuButton<String>(
          icon: const Icon(Icons.more_vert),
          tooltip: 'Category & Master Excel/CSV Tools',
          onSelected: (val) {
            if (val == 'new_cat') {
              _showCategoryEditorDialog(parent: _selectedCategory);
            } else if (val == 'master_import') {
              _openMasterImport();
            } else if (val == 'master_export') {
              _runMasterExport();
            }
          },
          itemBuilder: (_) => [
            if (settings.canManageFolders)
              PopupMenuItem(
                value: 'new_cat',
                child: Row(
                  children: [
                    const Icon(Icons.create_new_folder_outlined,
                        size: 18, color: AppDesign.primary),
                    const SizedBox(width: 8),
                    Text(_selectedCategory == null
                        ? 'New Category'
                        : 'New Subcategory'),
                  ],
                ),
              ),
            if (settings.canManageFiles)
              const PopupMenuItem(
                value: 'master_import',
                child: Row(
                  children: [
                    Icon(Icons.upload_file_rounded,
                        size: 18, color: AppDesign.greenAccent),
                    SizedBox(width: 8),
                    Text('Master Excel / CSV Import'),
                  ],
                ),
              ),
            if (settings.canManageFiles)
              const PopupMenuItem(
                value: 'master_export',
                child: Row(
                  children: [
                    Icon(Icons.download_for_offline_outlined,
                        size: 18, color: AppDesign.blueAccent),
                    SizedBox(width: 8),
                    Text('Master Excel Export'),
                  ],
                ),
              ),
          ],
        ),
    ];

    final quizTabItems = <(IconData, String)>[
      (
        Icons.quiz_rounded,
        isHi
            ? 'क्विज़ और टेस्ट (${_selectedCategory == null ? _categories.where((c) => _questionCountForCategory(c) > 0).length : _filteredSavedItems.length + (filteredQuestions.isNotEmpty ? 2 : 0)})'
            : 'Quizzes & Tests (${_selectedCategory == null ? _categories.where((c) => _questionCountForCategory(c) > 0).length : _filteredSavedItems.length + (filteredQuestions.isNotEmpty ? 2 : 0)})',
      ),
      if (!widget.embeddedInEduSpace)
        (
          Icons.error_outline_rounded,
          isHi
              ? 'गलतियाँ (${filteredMistakes.length})'
              : 'Mistake Bank (${filteredMistakes.length})'
        ),
      (
        Icons.library_books_rounded,
        isHi
            ? 'प्रश्न बैंक (${filteredQuestions.length})'
            : 'Question Bank (${filteredQuestions.length})'
      ),
    ];

    return Scaffold(
      backgroundColor:
          isDark ? AppDesign.scaffoldDark : const Color(0xFFF5F3FF),
      appBar: widget.embeddedInEduSpace
          ? null
          : AppBar(
              backgroundColor: isDark ? AppDesign.cardDark : Colors.white,
              leading: widget.onOpenDrawer != null
                  ? IconButton(
                      icon: const Icon(Icons.menu_rounded),
                      tooltip: isHi ? 'मेनू खोलें' : 'Open Navigation Menu',
                      onPressed: widget.onOpenDrawer,
                    )
                  : null,
              title: Text(
                  isHi ? 'मूल्यांकन और क्विज़' : 'Assessments & Quizzes',
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              elevation: 0,
              actions: actionWidgets,
            ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                // Modern Segmented Sub-Tab Pill Strip + Tools Row
                Container(
                  padding: const EdgeInsets.fromLTRB(14, 6, 10, 8),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF1E293B)
                        : Colors.white.withOpacity(0.85),
                    border: Border(
                      bottom: BorderSide(
                        color: isDark ? Colors.white10 : AppDesign.borderLight,
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: AnimatedBuilder(
                          animation: _tabController,
                          builder: (context, _) {
                            return SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children:
                                    List.generate(quizTabItems.length, (i) {
                                  final item = quizTabItems[i];
                                  final isSel = _tabController.index == i;
                                  return Padding(
                                    padding: const EdgeInsets.only(right: 6),
                                    child: InkWell(
                                      onTap: () => _tabController.animateTo(i),
                                      borderRadius: BorderRadius.circular(18),
                                      child: AnimatedContainer(
                                        duration:
                                            const Duration(milliseconds: 180),
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 11, vertical: 7),
                                        decoration: BoxDecoration(
                                          gradient: isSel
                                              ? const LinearGradient(
                                                  colors: [
                                                    Color(0xFF5B3DF5),
                                                    Color(0xFF7C3AED)
                                                  ],
                                                )
                                              : null,
                                          color: isSel
                                              ? null
                                              : (isDark
                                                  ? AppDesign.scaffoldDark
                                                  : const Color(0xFFF3F1FF)),
                                          borderRadius:
                                              BorderRadius.circular(18),
                                          border: isSel
                                              ? null
                                              : Border.all(
                                                  color: isDark
                                                      ? Colors.white10
                                                      : AppDesign.borderLight,
                                                ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              item.$1,
                                              size: 14,
                                              color: isSel
                                                  ? Colors.white
                                                  : (isDark
                                                      ? Colors.white70
                                                      : primaryBlue),
                                            ),
                                            const SizedBox(width: 5),
                                            Text(
                                              item.$2,
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w700,
                                                color: isSel
                                                    ? Colors.white
                                                    : (isDark
                                                        ? Colors.white70
                                                        : const Color(
                                                            0xFF334155)),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
                                }),
                              ),
                            );
                          },
                        ),
                      ),
                      if (widget.embeddedInEduSpace) ...actionWidgets,
                    ],
                  ),
                ),

                // Quiz Summary & Quick Launch Banner
                Container(
                  margin: const EdgeInsets.fromLTRB(14, 8, 14, 6),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: isDark
                          ? const [Color(0xFF2E225D), Color(0xFF1E1B4B)]
                          : const [Color(0xFF5B3DF5), Color(0xFF7C3AED)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: [
                      BoxShadow(
                        color: primaryBlue.withOpacity(0.22),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.16),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(Icons.emoji_events_rounded,
                                color: Colors.amberAccent, size: 20),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _selectedCategory != null
                                      ? '${_selectedCategory!.title} Quiz Hub'
                                      : 'Practice & Mock Assessments',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13.8,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  '${filteredQuestions.length} Questions • ${filteredResults.length} Completed • ${filteredMistakes.length} Mistakes',
                                  style: TextStyle(
                                    color: Colors.white.withOpacity(0.85),
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: primaryBlue,
                                elevation: 0,
                                visualDensity: VisualDensity.compact,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 9),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12)),
                              ),
                              icon: const Icon(Icons.quiz_outlined, size: 16),
                              label: const Text('Start Quiz',
                                  style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800)),
                              onPressed: () =>
                                  _showStartPracticeQuiz(defaultUntimed: true),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF10B981),
                                foregroundColor: Colors.white,
                                elevation: 0,
                                visualDensity: VisualDensity.compact,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 9),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12)),
                              ),
                              icon: const Icon(Icons.timer_outlined, size: 16),
                              label: const Text('Timed Test',
                                  style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800)),
                              onPressed: () =>
                                  _showStartPracticeQuiz(defaultUntimed: false),
                            ),
                          ),
                          if (settings.isAiEnabled &&
                              settings.isAiQuizEnabled &&
                              settings.canEdit) ...[
                            const SizedBox(width: 8),
                            InkWell(
                              onTap: () {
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
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 11, vertical: 8),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.18),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                      color: Colors.white.withOpacity(0.28)),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.auto_awesome,
                                        size: 16, color: Colors.amberAccent),
                                    SizedBox(width: 4),
                                    Text('AI',
                                        style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w800)),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),

                // Category Selector Strip
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(14, 2, 14, 6),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text('All (${_allQuestions.length})'),
                            selected: _selectedCategory == null,
                            selectedColor: primaryBlue,
                            backgroundColor:
                                isDark ? AppDesign.cardDark : Colors.white,
                            side: BorderSide(
                                color: isDark
                                    ? Colors.white10
                                    : AppDesign.borderLight),
                            labelStyle: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: _selectedCategory == null
                                  ? Colors.white
                                  : (isDark ? Colors.white70 : Colors.black87),
                            ),
                            onSelected: (_) =>
                                setState(() => _selectedCategory = null),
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
                              backgroundColor:
                                  isDark ? AppDesign.cardDark : Colors.white,
                              side: BorderSide(
                                  color: isDark
                                      ? Colors.white10
                                      : AppDesign.borderLight),
                              labelStyle: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: isSel
                                    ? Colors.white
                                    : (isDark
                                        ? Colors.white70
                                        : Colors.black87),
                              ),
                              onSelected: (_) =>
                                  setState(() => _selectedCategory = cat),
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ),

                // Breadcrumb bar when a category/subcategory is selected
                if (_selectedCategory != null)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(14, 2, 14, 6),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          InkWell(
                            onTap: () =>
                                setState(() => _selectedCategory = null),
                            child: const Text(
                              'All Categories',
                              style: TextStyle(
                                  fontSize: 11.5,
                                  color: primaryBlue,
                                  fontWeight: FontWeight.w600),
                            ),
                          ),
                          ..._breadcrumbFor(_selectedCategory!).map((crumb) {
                            final isCurrent = crumb.id == _selectedCategory?.id;
                            return Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 4),
                                  child: Icon(Icons.chevron_right,
                                      size: 14, color: Colors.grey),
                                ),
                                InkWell(
                                  onTap: isCurrent
                                      ? null
                                      : () => setState(
                                          () => _selectedCategory = crumb),
                                  child: Text(
                                    crumb.title,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: isCurrent
                                          ? FontWeight.bold
                                          : FontWeight.w600,
                                      color: isCurrent
                                          ? (isDark
                                              ? Colors.white
                                              : Colors.black87)
                                          : primaryBlue,
                                    ),
                                  ),
                                ),
                              ],
                            );
                          }),
                        ],
                      ),
                    ),
                  ),

                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      // TAB 1: Category Quizzes & Assessments
                      _buildQuizzesAndAssessmentsTab(
                          settings, filteredResults, filteredQuestions),

                      // TAB 2: Mistake Bank (when standalone)
                      if (!widget.embeddedInEduSpace)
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
        label: Text(_selectedCategory != null
            ? 'Start ${_selectedCategory!.title}'
            : 'Start Assessment'),
        onPressed: () => _showStartPracticeQuiz(),
      ),
    );
  }

  void _launchQuizRunner({
    required String title,
    required List<QuizQuestion> questions,
    required String categoryName,
    required int? categoryId,
    int? durationMinutes,
    double negativeRate = 0.0,
    double marksPerQuestion = 1.0,
    bool shuffleQuestions = true,
  }) {
    if (questions.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('No questions available in "$categoryName" yet.')),
      );
      return;
    }
    final study = Provider.of<StudyProvider>(context, listen: false);
    final pool = List<QuizQuestion>.from(questions);
    if (shuffleQuestions) pool.shuffle();

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => QuizRunnerScreen(
          quizTitle: title,
          questions: pool,
          durationMinutes: durationMinutes,
          categoryName: categoryName,
          categoryId: categoryId,
          negativeRate: negativeRate,
          marksPerQuestion: marksPerQuestion,
        ),
      ),
    ).then((_) {
      study.notifyDataChanged();
      _loadQuizData();
    });
  }

  void _showQuizOrAssessmentDetails({
    required String title,
    required String categoryName,
    required int? categoryId,
    required bool isAssessment,
    required List<QuizQuestion> questions,
    int? durationMinutes,
    double negativeRate = 0.0,
    double marksPerQuestion = 1.0,
    String? savedItemId,
  }) {
    final settings = Provider.of<SettingsProvider>(context, listen: false);
    const primaryBlue = Color(0xFF5B3DF5);
    final accent = isAssessment ? primaryBlue : Colors.teal;

    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 500, maxHeight: 620),
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: accent.withOpacity(0.12),
                    child: Icon(
                      isAssessment
                          ? Icons.assignment_outlined
                          : Icons.quiz_outlined,
                      color: accent,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                              fontSize: 16.5, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Category: $categoryName',
                          style: TextStyle(
                              fontSize: 12,
                              color: accent,
                              fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                  if (savedItemId != null && settings.canDelete)
                    IconButton(
                      icon: const Icon(Icons.delete_outline,
                          color: Colors.redAccent),
                      tooltip: 'Delete ${isAssessment ? "Assessment" : "Quiz"}',
                      onPressed: () async {
                        await _quizRepo.deleteCategoryQuizItem(savedItemId);
                        if (ctx.mounted) Navigator.pop(ctx);
                        _loadQuizData();
                      },
                    ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  Chip(
                    avatar: Icon(Icons.help_outline, size: 15, color: accent),
                    label: Text('${questions.length} Questions',
                        style: const TextStyle(fontSize: 12)),
                    visualDensity: VisualDensity.compact,
                  ),
                  Chip(
                    avatar: Icon(
                      isAssessment ? Icons.timer_outlined : Icons.all_inclusive,
                      size: 15,
                      color: accent,
                    ),
                    label: Text(
                      durationMinutes != null
                          ? '$durationMinutes min Timed'
                          : 'Untimed Mode',
                      style: const TextStyle(fontSize: 12),
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                  if (negativeRate > 0)
                    Chip(
                      label: Text(
                        '+${marksPerQuestion.toStringAsFixed(0)} / -${(negativeRate * marksPerQuestion).toStringAsFixed(2)}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Assigned Questions (${questions.length}):',
                style:
                    const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
              const SizedBox(height: 8),
              Flexible(
                child: questions.isEmpty
                    ? Container(
                        padding: const EdgeInsets.all(16),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: Colors.grey.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          'No questions found in "$categoryName". Import Excel/CSV or add questions first.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              color: Colors.grey, fontSize: 12.5),
                        ),
                      )
                    : ListView.separated(
                        shrinkWrap: true,
                        itemCount: questions.length,
                        separatorBuilder: (_, __) => const Divider(height: 10),
                        itemBuilder: (_, idx) {
                          final q = questions[idx];
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              CircleAvatar(
                                radius: 11,
                                backgroundColor: accent.withOpacity(0.12),
                                child: Text(
                                  '${idx + 1}',
                                  style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: accent),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      q.questionText,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w500),
                                    ),
                                    Text(
                                      q.subject,
                                      style: const TextStyle(
                                          fontSize: 10.5, color: Colors.grey),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          );
                        },
                      ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Close'),
                  ),
                  const Spacer(),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 18, vertical: 11),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                    icon: const Icon(Icons.play_arrow_rounded, size: 20),
                    label: Text(
                      isAssessment ? 'Start Assessment' : 'Start Quiz',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    onPressed: questions.isEmpty
                        ? null
                        : () {
                            Navigator.pop(ctx);
                            _launchQuizRunner(
                              title: title,
                              questions: questions,
                              categoryName: categoryName,
                              categoryId: categoryId,
                              durationMinutes: durationMinutes,
                              negativeRate: negativeRate,
                              marksPerQuestion: marksPerQuestion,
                            );
                          },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showCreateCategoryQuizDialog({bool defaultIsAssessment = false}) {
    if (_categories.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Create or import a category first.')),
      );
      return;
    }

    Category targetCategory = _selectedCategory ??
        _categories.firstWhere(
          (c) => _questionCountForCategory(c) > 0,
          orElse: () => _categories.first,
        );
    bool isAssessment = defaultIsAssessment;
    final titleCtrl = TextEditingController(
      text: '${targetCategory.title} ${isAssessment ? "Assessment" : "Quiz"}',
    );
    int durationMinutes = 15;
    double negativeRate = 0.0;
    double marksPerQuestion = 1.0;
    bool pickSpecific = false;
    final Set<int> selectedQuestionIds = {};
    int questionCount = 10;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final catQuestions = _questionsForCategory(targetCategory);
          final maxQ = catQuestions.length;
          if (questionCount > maxQ && maxQ > 0) {
            questionCount = maxQ;
          }

          return Dialog(
            insetPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            child: Container(
              constraints: const BoxConstraints(maxWidth: 520, maxHeight: 680),
              padding: const EdgeInsets.all(18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.playlist_add_check_rounded,
                          color: Color(0xFF5B3DF5)),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Create Category Quiz / Assessment',
                          style: TextStyle(
                              fontSize: 16.5, fontWeight: FontWeight.bold),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SegmentedButton<bool>(
                            segments: const [
                              ButtonSegment(
                                  value: false,
                                  icon: Icon(Icons.quiz_outlined),
                                  label: Text('Quiz')),
                              ButtonSegment(
                                  value: true,
                                  icon: Icon(Icons.assignment_outlined),
                                  label: Text('Assessment')),
                            ],
                            selected: {isAssessment},
                            onSelectionChanged: (vals) {
                              setDialogState(() {
                                isAssessment = vals.first;
                                if (titleCtrl.text.trim().isEmpty ||
                                    titleCtrl.text.endsWith('Quiz') ||
                                    titleCtrl.text.endsWith('Assessment')) {
                                  titleCtrl.text =
                                      '${targetCategory.title} ${isAssessment ? "Assessment" : "Quiz"}';
                                }
                              });
                            },
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<int>(
                            value: targetCategory.id,
                            isDense: true,
                            decoration: const InputDecoration(
                              labelText: 'Category',
                              border: OutlineInputBorder(),
                            ),
                            items: _categories
                                .where((c) => c.id != null)
                                .map((c) => DropdownMenuItem<int>(
                                      value: c.id!,
                                      child: Text(
                                        '${c.parentId != null ? "↳ " : ""}${c.title} (${_questionCountForCategory(c)} Qs)',
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 13),
                                      ),
                                    ))
                                .toList(),
                            onChanged: (catId) {
                              if (catId == null) return;
                              final found = _categories
                                  .where((c) => c.id == catId)
                                  .toList();
                              if (found.isNotEmpty) {
                                setDialogState(() {
                                  targetCategory = found.first;
                                  selectedQuestionIds.clear();
                                  final newMax =
                                      _questionsForCategory(targetCategory)
                                          .length;
                                  questionCount = newMax > 10
                                      ? 10
                                      : (newMax > 0 ? newMax : 1);
                                  titleCtrl.text =
                                      '${targetCategory.title} ${isAssessment ? "Assessment" : "Quiz"}';
                                });
                              }
                            },
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: titleCtrl,
                            decoration: InputDecoration(
                              labelText: isAssessment
                                  ? 'Assessment Title'
                                  : 'Quiz Title',
                              border: const OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                          const SizedBox(height: 12),
                          if (catQuestions.isEmpty)
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.orange.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                'No questions in "${targetCategory.title}" yet. Import Excel/CSV or add questions first.',
                                style: const TextStyle(
                                    fontSize: 12, color: Colors.deepOrange),
                              ),
                            )
                          else ...[
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                  'Select Specific Questions (${catQuestions.length} available)',
                                  style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600)),
                              value: pickSpecific,
                              onChanged: (v) =>
                                  setDialogState(() => pickSpecific = v),
                            ),
                            if (!pickSpecific) ...[
                              const Text('Number of Questions:',
                                  style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600)),
                              const SizedBox(height: 6),
                              Builder(builder: (_) {
                                final counts = [3, 5, 10, 15, 20, maxQ]
                                    .where((n) => n > 0 && n <= maxQ)
                                    .toSet()
                                    .toList()
                                  ..sort();
                                return Wrap(
                                  spacing: 6,
                                  children: counts.map((n) {
                                    final sel = questionCount == n;
                                    return ChoiceChip(
                                      label: Text(
                                          n == maxQ ? 'All ($n)' : '$n Qs'),
                                      selected: sel,
                                      onSelected: (_) => setDialogState(
                                          () => questionCount = n),
                                    );
                                  }).toList(),
                                );
                              }),
                            ] else ...[
                              Container(
                                height: 180,
                                decoration: BoxDecoration(
                                  border:
                                      Border.all(color: Colors.grey.shade300),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: ListView.builder(
                                  itemCount: catQuestions.length,
                                  itemBuilder: (_, i) {
                                    final q = catQuestions[i];
                                    final qid = q.id;
                                    if (qid == null) {
                                      return const SizedBox.shrink();
                                    }
                                    final checked =
                                        selectedQuestionIds.contains(qid);
                                    return CheckboxListTile(
                                      dense: true,
                                      value: checked,
                                      title: Text(
                                        q.questionText,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                      onChanged: (v) {
                                        setDialogState(() {
                                          if (v == true) {
                                            selectedQuestionIds.add(qid);
                                          } else {
                                            selectedQuestionIds.remove(qid);
                                          }
                                        });
                                      },
                                    );
                                  },
                                ),
                              ),
                            ],
                          ],
                          if (isAssessment) ...[
                            const SizedBox(height: 12),
                            const Text('Duration:',
                                style: TextStyle(
                                    fontSize: 12, fontWeight: FontWeight.w600)),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              children: [5, 10, 15, 20, 30, 45].map((m) {
                                return ChoiceChip(
                                  label: Text('${m}m'),
                                  selected: durationMinutes == m,
                                  onSelected: (_) =>
                                      setDialogState(() => durationMinutes = m),
                                );
                              }).toList(),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Cancel'),
                      ),
                      const Spacer(),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF5B3DF5),
                          foregroundColor: Colors.white,
                        ),
                        icon: const Icon(Icons.save_outlined, size: 18),
                        label: Text(
                            'Save ${isAssessment ? "Assessment" : "Quiz"}'),
                        onPressed: catQuestions.isEmpty ||
                                (pickSpecific && selectedQuestionIds.isEmpty) ||
                                targetCategory.id == null
                            ? null
                            : () async {
                                final title = titleCtrl.text.trim().isNotEmpty
                                    ? titleCtrl.text.trim()
                                    : '${targetCategory.title} ${isAssessment ? "Assessment" : "Quiz"}';
                                final qIds = pickSpecific
                                    ? selectedQuestionIds.toList()
                                    : const <int>[];
                                final item = CategoryQuizItem(
                                  id: DateTime.now()
                                      .microsecondsSinceEpoch
                                      .toString(),
                                  title: title,
                                  categoryId: targetCategory.id!,
                                  categoryName: targetCategory.title,
                                  isAssessment: isAssessment,
                                  durationMinutes:
                                      isAssessment ? durationMinutes : null,
                                  questionIds: qIds,
                                  questionCount: pickSpecific
                                      ? qIds.length
                                      : questionCount,
                                  negativeRate: negativeRate,
                                  marksPerQuestion: marksPerQuestion,
                                );
                                await _quizRepo.saveCategoryQuizItem(item);
                                if (ctx.mounted) Navigator.pop(ctx);
                                if (mounted) {
                                  setState(
                                      () => _selectedCategory = targetCategory);
                                  Provider.of<StudyProvider>(context,
                                          listen: false)
                                      .notifyDataChanged();
                                  _loadQuizData();
                                }
                              },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildQuizzesAndAssessmentsTab(
    SettingsProvider settings,
    List<QuizResult> results,
    List<QuizQuestion> availableQuestions,
  ) {
    final selectedCat = _selectedCategory;
    if (selectedCat == null) {
      return _buildAllCategoriesOverview(settings, results);
    }

    final catSavedItems = _filteredSavedItems;
    final savedQuizzes = catSavedItems.where((e) => !e.isAssessment).toList();
    final savedAssessments =
        catSavedItems.where((e) => e.isAssessment).toList();

    final directSubcategories =
        _categories.where((c) => c.parentId == selectedCat.id).toList();
    final directSubcategoriesWithQuestions = directSubcategories
        .where((c) => _questionCountForCategory(c) > 0)
        .toList();

    final hasAnyQuiz = savedQuizzes.isNotEmpty || availableQuestions.isNotEmpty;
    final hasAnyAssessment =
        savedAssessments.isNotEmpty || availableQuestions.isNotEmpty;
    final totalQuizzesCount = savedQuizzes.length +
        (availableQuestions.isNotEmpty
            ? 1 + directSubcategoriesWithQuestions.length
            : 0);
    final totalAssessmentsCount =
        savedAssessments.length + (availableQuestions.isNotEmpty ? 1 : 0);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
      children: [
        // Category Summary Banner (Modern Purple-Lavender Card)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Theme.of(context).brightness == Brightness.dark
                ? const Color(0xFF1E293B)
                : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border:
                Border.all(color: const Color(0xFF5B3DF5).withOpacity(0.16)),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF5B3DF5).withOpacity(0.06),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.folder_special_rounded,
                      color: Color(0xFF5B3DF5), size: 24),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          selectedCat.title,
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 15),
                        ),
                        Text(
                          '${availableQuestions.length} Questions • ${directSubcategories.length} Subcategories • $totalQuizzesCount Quizzes • $totalAssessmentsCount Assessments',
                          style: const TextStyle(
                              fontSize: 11.5, color: Colors.grey),
                        ),
                        if (selectedCat.description.trim().isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              selectedCat.description.trim(),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 11, color: AppDesign.textSecondary),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (settings.canEdit || settings.canDelete)
                    PopupMenuButton<String>(
                      icon: const Icon(Icons.more_vert, size: 20),
                      onSelected: (val) {
                        if (val == 'edit') {
                          _showCategoryEditorDialog(existing: selectedCat);
                        } else if (val == 'delete') {
                          _confirmDeleteCategory(selectedCat);
                        }
                      },
                      itemBuilder: (_) => [
                        if (settings.canEdit)
                          const PopupMenuItem(
                              value: 'edit',
                              child: Text('Rename / Edit Category')),
                        if (settings.canDelete)
                          const PopupMenuItem(
                            value: 'delete',
                            child: Text('Delete Category',
                                style: TextStyle(color: Colors.red)),
                          ),
                      ],
                    ),
                ],
              ),
              if (settings.canManageFolders ||
                  settings.canEdit ||
                  settings.canManageFiles) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    if (settings.canManageFolders)
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          foregroundColor: const Color(0xFF5B3DF5),
                        ),
                        icon: const Icon(Icons.create_new_folder_outlined,
                            size: 15),
                        label: const Text('+ Subcategory',
                            style: TextStyle(fontSize: 11.5)),
                        onPressed: () =>
                            _showCategoryEditorDialog(parent: selectedCat),
                      ),
                    if (settings.canManageFiles)
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          foregroundColor: AppDesign.greenAccent,
                        ),
                        icon: const Icon(Icons.upload_file, size: 15),
                        label: const Text('Import Excel/CSV',
                            style: TextStyle(fontSize: 11.5)),
                        onPressed: () {
                          final study = Provider.of<StudyProvider>(context,
                              listen: false);
                          showDialog(
                            context: context,
                            builder: (_) => ImportQuestionsDialog(
                              examId: study.selectedExam?.id,
                              initialCategory: selectedCat.title,
                              initialCategoryId: selectedCat.id,
                              onImported: _loadQuizData,
                            ),
                          );
                        },
                      ),
                    if (settings.canEdit)
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          foregroundColor: AppDesign.primary,
                        ),
                        icon: const Icon(Icons.add_circle_outline, size: 15),
                        label: const Text('Create Quiz/Test',
                            style: TextStyle(fontSize: 11.5)),
                        onPressed: () => _showCreateCategoryQuizDialog(),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
        if (directSubcategories.isNotEmpty) ...[
          const SizedBox(height: 14),
          Row(
            children: [
              const Icon(Icons.account_tree_outlined,
                  color: Color(0xFF5B3DF5), size: 18),
              const SizedBox(width: 6),
              Text(
                'Subcategories (${directSubcategories.length})',
                style: const TextStyle(
                    fontSize: 13.2, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ...directSubcategories.map((sub) {
            final subQs = _questionCountForCategory(sub);
            final childCount =
                _categories.where((c) => c.parentId == sub.id).length;
            return Card(
              elevation: 0.8,
              margin: const EdgeInsets.only(bottom: 6),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              child: ListTile(
                dense: true,
                leading: CircleAvatar(
                  radius: 16,
                  backgroundColor: const Color(0xFF5B3DF5).withOpacity(0.1),
                  child: const Icon(Icons.folder_open,
                      size: 17, color: Color(0xFF5B3DF5)),
                ),
                title: Text(sub.title,
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 12.0)),
                subtitle: Text(
                  '$subQs Questions${childCount > 0 ? " • $childCount Subcategories" : ""}',
                  style: const TextStyle(fontSize: 9.8),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (settings.canEdit ||
                        settings.canManageFolders ||
                        settings.canDelete)
                      PopupMenuButton<String>(
                        icon: const Icon(Icons.more_vert, size: 18),
                        onSelected: (val) {
                          if (val == 'sub') {
                            _showCategoryEditorDialog(parent: sub);
                          } else if (val == 'edit') {
                            _showCategoryEditorDialog(existing: sub);
                          } else if (val == 'delete') {
                            _confirmDeleteCategory(sub);
                          }
                        },
                        itemBuilder: (_) => [
                          if (settings.canManageFolders)
                            const PopupMenuItem(
                                value: 'sub', child: Text('+ Add Subcategory')),
                          if (settings.canEdit)
                            const PopupMenuItem(
                                value: 'edit', child: Text('Rename / Edit')),
                          if (settings.canDelete)
                            const PopupMenuItem(
                                value: 'delete',
                                child: Text('Delete',
                                    style: TextStyle(color: Colors.red))),
                        ],
                      ),
                    const Icon(Icons.chevron_right,
                        size: 18, color: Color(0xFF5B3DF5)),
                  ],
                ),
                onTap: () => setState(() => _selectedCategory = sub),
              ),
            );
          }),
        ],
        const SizedBox(height: 16),

        // ==================== QUIZZES SECTION ====================
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                const Icon(Icons.quiz_outlined, color: Colors.teal, size: 19),
                const SizedBox(width: 6),
                Text(
                  'Quizzes ($totalQuizzesCount)',
                  style: const TextStyle(
                      fontSize: 13.2, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            if (settings.canEdit)
              TextButton.icon(
                icon: const Icon(Icons.add_circle_outline,
                    size: 15, color: Colors.teal),
                label: const Text('+ Quiz',
                    style: TextStyle(fontSize: 12, color: Colors.teal)),
                onPressed: () =>
                    _showCreateCategoryQuizDialog(defaultIsAssessment: false),
              ),
          ],
        ),
        const SizedBox(height: 6),
        if (!hasAnyQuiz)
          _buildCategoryEmptyBox(
            icon: Icons.quiz_outlined,
            color: Colors.teal,
            title: 'No Quizzes in ${selectedCat.title}',
            subtitle:
                'Import Excel/CSV questions into ${selectedCat.title} to unlock category quizzes.',
            settings: settings,
          )
        else ...[
          if (availableQuestions.isNotEmpty)
            _buildPlayableItemCard(
              title: '${selectedCat.title} Practice Quiz',
              subtitle:
                  '${availableQuestions.length} Questions • Untimed • Auto-synced from ${selectedCat.title}',
              badgeText: 'QUIZ',
              color: Colors.teal,
              icon: Icons.quiz_rounded,
              buttonLabel: 'Start Quiz',
              onTapDetails: () => _showQuizOrAssessmentDetails(
                title: '${selectedCat.title} Practice Quiz',
                categoryName: selectedCat.title,
                categoryId: selectedCat.id,
                isAssessment: false,
                questions: availableQuestions,
              ),
              onTapStart: () => _launchQuizRunner(
                title: '${selectedCat.title} Practice Quiz',
                questions: availableQuestions,
                categoryName: selectedCat.title,
                categoryId: selectedCat.id,
                durationMinutes: null,
              ),
            ),
          ...directSubcategoriesWithQuestions.map((sub) {
            final subQs = _questionsForCategory(sub);
            return _buildPlayableItemCard(
              title: '${sub.title} Topic Quiz',
              subtitle:
                  '${subQs.length} Questions • Subtopic of ${selectedCat.title}',
              badgeText: 'TOPIC QUIZ',
              color: Colors.teal.shade700,
              icon: Icons.topic_outlined,
              buttonLabel: 'Start Quiz',
              onTapDetails: () => _showQuizOrAssessmentDetails(
                title: '${sub.title} Topic Quiz',
                categoryName: sub.title,
                categoryId: sub.id,
                isAssessment: false,
                questions: subQs,
              ),
              onTapStart: () => _launchQuizRunner(
                title: '${sub.title} Topic Quiz',
                questions: subQs,
                categoryName: sub.title,
                categoryId: sub.id,
                durationMinutes: null,
              ),
            );
          }),
          ...savedQuizzes.map((item) {
            final itemQs = _questionsForSavedItem(item);
            return _buildPlayableItemCard(
              title: item.title,
              subtitle: '${itemQs.length} Questions • Custom Category Quiz',
              badgeText: 'CUSTOM QUIZ',
              color: Colors.teal,
              icon: Icons.playlist_play_rounded,
              buttonLabel: 'Start Quiz',
              onTapDetails: () => _showQuizOrAssessmentDetails(
                title: item.title,
                categoryName: item.categoryName,
                categoryId: item.categoryId,
                isAssessment: false,
                questions: itemQs,
                savedItemId: item.id,
              ),
              onTapStart: () => _launchQuizRunner(
                title: item.title,
                questions: itemQs,
                categoryName: item.categoryName,
                categoryId: item.categoryId,
                durationMinutes: null,
              ),
            );
          }),
        ],
        const SizedBox(height: 18),

        // ==================== ASSESSMENTS SECTION ====================
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                const Icon(Icons.assignment_turned_in_outlined,
                    color: Color(0xFF5B3DF5), size: 19),
                const SizedBox(width: 6),
                Text(
                  'Assessments ($totalAssessmentsCount)',
                  style: const TextStyle(
                      fontSize: 15.5, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            if (settings.canEdit)
              TextButton.icon(
                icon: const Icon(Icons.add_circle_outline,
                    size: 15, color: Color(0xFF5B3DF5)),
                label: const Text('+ Assessment',
                    style: TextStyle(fontSize: 12, color: Color(0xFF5B3DF5))),
                onPressed: () =>
                    _showCreateCategoryQuizDialog(defaultIsAssessment: true),
              ),
          ],
        ),
        const SizedBox(height: 6),
        if (!hasAnyAssessment)
          _buildCategoryEmptyBox(
            icon: Icons.assignment_outlined,
            color: const Color(0xFF5B3DF5),
            title: 'No Assessments in ${selectedCat.title}',
            subtitle:
                'Add questions or create a timed assessment for ${selectedCat.title}.',
            settings: settings,
          )
        else ...[
          if (availableQuestions.isNotEmpty)
            _buildPlayableItemCard(
              title: '${selectedCat.title} Timed Assessment',
              subtitle:
                  '${availableQuestions.length} Questions • 15 min Timed Mock Test',
              badgeText: 'ASSESSMENT',
              color: const Color(0xFF5B3DF5),
              icon: Icons.timer_outlined,
              buttonLabel: 'Start Assessment',
              onTapDetails: () => _showQuizOrAssessmentDetails(
                title: '${selectedCat.title} Timed Assessment',
                categoryName: selectedCat.title,
                categoryId: selectedCat.id,
                isAssessment: true,
                questions: availableQuestions,
                durationMinutes: 15,
              ),
              onTapStart: () => _launchQuizRunner(
                title: '${selectedCat.title} Timed Assessment',
                questions: availableQuestions,
                categoryName: selectedCat.title,
                categoryId: selectedCat.id,
                durationMinutes: 15,
              ),
            ),
          ...savedAssessments.map((item) {
            final itemQs = _questionsForSavedItem(item);
            final mins = item.durationMinutes ?? 15;
            return _buildPlayableItemCard(
              title: item.title,
              subtitle:
                  '${itemQs.length} Questions • $mins min Timed Assessment',
              badgeText: 'CUSTOM ASSESSMENT',
              color: const Color(0xFF5B3DF5),
              icon: Icons.fact_check_outlined,
              buttonLabel: 'Start Assessment',
              onTapDetails: () => _showQuizOrAssessmentDetails(
                title: item.title,
                categoryName: item.categoryName,
                categoryId: item.categoryId,
                isAssessment: true,
                questions: itemQs,
                durationMinutes: mins,
                negativeRate: item.negativeRate,
                marksPerQuestion: item.marksPerQuestion,
                savedItemId: item.id,
              ),
              onTapStart: () => _launchQuizRunner(
                title: item.title,
                questions: itemQs,
                categoryName: item.categoryName,
                categoryId: item.categoryId,
                durationMinutes: mins,
                negativeRate: item.negativeRate,
                marksPerQuestion: item.marksPerQuestion,
              ),
            );
          }),
        ],
        if (results.isNotEmpty) ...[
          const SizedBox(height: 18),
          Row(
            children: [
              const Icon(Icons.history_edu, color: AppDesign.primary, size: 19),
              const SizedBox(width: 6),
              Text(
                'Completed Results (${results.length})',
                style: const TextStyle(
                    fontSize: 15.5, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ...results.map((r) => _buildResultHistoryCard(r, settings)),
        ],
      ],
    );
  }

  Widget _buildAllCategoriesOverview(
      SettingsProvider settings, List<QuizResult> results) {
    final rootCategories =
        _categories.where((c) => c.parentId == null).toList();
    final uncategorizedQs = _uncategorizedQuestions;

    if (rootCategories.isEmpty && uncategorizedQs.isEmpty && results.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.quiz_outlined, size: 64, color: Colors.grey),
              const SizedBox(height: 12),
              const Text(
                'No Category Quizzes or Assessments Yet!',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              const Text(
                'Optionally create a category, use Master Import, or import Excel/CSV questions to get started.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey),
              ),
              const SizedBox(height: 18),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  if (settings.canManageFolders)
                    OutlinedButton.icon(
                      icon: const Icon(Icons.create_new_folder_outlined),
                      label: const Text('New Category'),
                      onPressed: () => _showCategoryEditorDialog(),
                    ),
                  if (settings.canManageFiles)
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppDesign.greenAccent,
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.upload_file),
                      label: const Text('Master Excel Import'),
                      onPressed: _openMasterImport,
                    ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final topScore = results.isEmpty
        ? 0
        : results.map((r) => r.scorePercentage).reduce((a, b) => a > b ? a : b);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 88),
      children: [
        // 1. Purple Quiz & Mock Test Hub Banner (Matches Panel 2)
        Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AppDesign.primary, AppDesign.primaryLight],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(AppDesign.cardRadius),
            boxShadow: [
              BoxShadow(
                color: AppDesign.primary.withOpacity(0.24),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Quiz & Mock Test\nHub',
                      style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 15.0,
                          height: 1.2),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Test Your Knowledge, Track Your Progress',
                      style: TextStyle(
                          color: Colors.white.withOpacity(0.9), fontSize: 10.0),
                    ),
                    const SizedBox(height: 10),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: AppDesign.primary,
                        elevation: 0,
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 13, vertical: 7),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18)),
                      ),
                      icon: const Text('Start Assessment',
                          style: TextStyle(
                              fontSize: 11.5, fontWeight: FontWeight.w800)),
                      label: const Icon(Icons.arrow_forward_rounded, size: 14),
                      onPressed: () {
                        if (_allQuestions.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content: Text(
                                    'No questions available yet. Import CSV or create an AI Quiz!')),
                          );
                          return;
                        }
                        _showQuizOrAssessmentDetails(
                          title: 'Quick Assessment',
                          categoryName: 'All Categories',
                          categoryId: null,
                          isAssessment: true,
                          questions: _allQuestions,
                          durationMinutes: 15,
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.18),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: const Stack(
                  alignment: Alignment.center,
                  children: [
                    Icon(Icons.assignment_turned_in_rounded,
                        color: Colors.white, size: 32),
                    Positioned(
                      bottom: 6,
                      right: 6,
                      child: Icon(Icons.emoji_events_rounded,
                          color: Colors.amberAccent, size: 18),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // 2. Quick Access 4-Tile Row (Matches Panel 2)
        Row(
          children: [
            const Icon(Icons.bolt_rounded, color: Colors.amber, size: 18),
            const SizedBox(width: 6),
            Text('Quick Access', style: AppDesign.sectionTitle(isDark)),
            const Spacer(),
            if (settings.canEdit)
              InkWell(
                onTap: () => _showCreateCategoryQuizDialog(),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('New Quiz', style: AppDesign.seeAllStyle),
                    SizedBox(width: 2),
                    Icon(Icons.arrow_forward_rounded,
                        size: 13, color: AppDesign.primary),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _buildQuizQuickTile(
                icon: Icons.folder_rounded,
                label: 'All Categories\n(${rootCategories.length})',
                bgColor: AppDesign.purpleBg,
                color: AppDesign.primary,
                isDark: isDark,
                onTap: () {
                  if (rootCategories.isNotEmpty) {
                    setState(() => _selectedCategory = rootCategories.first);
                  }
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildQuizQuickTile(
                icon: Icons.emoji_events_rounded,
                label: 'My Attempts\n(${results.length})',
                bgColor: AppDesign.greenBg,
                color: AppDesign.greenAccent,
                isDark: isDark,
                onTap: () {
                  if (results.isNotEmpty) {
                    final r = results.first;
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
                    );
                  }
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildQuizQuickTile(
                icon: Icons.bar_chart_rounded,
                label: 'Performance\n(${_allQuestions.length} Qs)',
                bgColor: const Color(0xFFFDF2F8),
                color: const Color(0xFFDB2777),
                isDark: isDark,
                onTap: () {
                  _tabController.animateTo(_tabController.length - 1);
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildQuizQuickTile(
                icon: Icons.star_rounded,
                label: 'Top Scores\n($topScore%)',
                bgColor: AppDesign.orangeBg,
                color: AppDesign.orangeAccent,
                isDark: isDark,
                onTap: () {
                  if (results.isNotEmpty) {
                    final best = results.reduce((a, b) =>
                        a.scorePercentage >= b.scorePercentage ? a : b);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => QuizScorecardScreen(
                          quizTitle: best.quizTitle,
                          categoryName: best.displayCategory,
                          categoryId: best.categoryId,
                          questions: best.parsedQuestions,
                          selectedAnswers: best.parsedUserAnswers,
                          correctCount: best.correctAnswers,
                          durationSeconds: best.durationSeconds,
                        ),
                      ),
                    );
                  }
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        // 3. Import CSV Quiz / AI Quiz / Master Import Stack (Matches Panel 2)
        if (settings.canEdit || settings.canManageFiles) ...[
          Row(
            children: [
              const Icon(Icons.school_rounded,
                  color: AppDesign.primary, size: 18),
              const SizedBox(width: 7),
              Text('Import CSV Quiz', style: AppDesign.sectionTitle(isDark)),
            ],
          ),
          const SizedBox(height: 2),
          const Text(
            'Import CSV and create quiz with categories',
            style: AppDesign.cardSubtitle,
          ),
          const SizedBox(height: 8),
          if (settings.canManageFiles)
            _buildQuizActionRowCard(
              icon: Icons.table_chart_rounded,
              title: 'Import CSV',
              subtitle: 'Add Category & Subcategory',
              color: AppDesign.greenAccent,
              isDark: isDark,
              onTap: () {
                showDialog(
                  context: context,
                  builder: (_) => ImportQuestionsDialog(
                    examId: Provider.of<StudyProvider>(context, listen: false)
                        .selectedExam
                        ?.id,
                    onImported: _loadQuizData,
                  ),
                );
              },
            ),
          if (settings.isAiEnabled &&
              settings.isAiQuizEnabled &&
              settings.canEdit)
            _buildQuizActionRowCard(
              icon: Icons.auto_awesome_rounded,
              title: 'AI Quiz',
              subtitle: 'Create quiz using AI with category',
              color: AppDesign.primary,
              isDark: isDark,
              onTap: () {
                showDialog(
                  context: context,
                  builder: (_) => AiQuizModal(
                    examId: Provider.of<StudyProvider>(context, listen: false)
                        .selectedExam
                        ?.id,
                    onGenerated: _loadQuizData,
                  ),
                );
              },
            ),
          if (settings.canManageFiles)
            _buildQuizActionRowCard(
              icon: Icons.upload_file_rounded,
              title: 'Master Excel / CSV Import',
              subtitle: 'Import Quiz, Handbook, Flashcards & Categories',
              color: AppDesign.blueAccent,
              isDark: isDark,
              onTap: _openMasterImport,
            ),
          const SizedBox(height: 8),
        ],

        // 4. Quiz Categories List (Matches Panel 2)
        if (rootCategories.isNotEmpty) ...[
          Row(
            children: [
              const Icon(Icons.bolt_rounded,
                  color: AppDesign.primary, size: 18),
              const SizedBox(width: 6),
              Text('Quiz Categories', style: AppDesign.sectionTitle(isDark)),
            ],
          ),
          const SizedBox(height: 2),
          const Text(
            'Choose a category to start quiz',
            style: AppDesign.cardSubtitle,
          ),
          const SizedBox(height: 8),
          ...rootCategories.map((cat) {
            final catQs = _questionsForCategory(cat);
            final subCount =
                _categories.where((c) => c.parentId == cat.id).length;
            final allowed = cat.id != null
                ? (_descendantsByCatId[cat.id!] ?? {cat.id!})
                : <int>{};
            final catSaved = _savedQuizItems
                .where((s) => allowed.contains(s.categoryId))
                .toList();
            final quizCount = catSaved.where((s) => !s.isAssessment).length +
                (catQs.isNotEmpty ? 1 : 0);
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              decoration: AppDesign.cardDecoration(isDark),
              padding: const EdgeInsets.all(13),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  InkWell(
                    onTap: () => setState(() => _selectedCategory = cat),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(9),
                          decoration: BoxDecoration(
                            color: AppDesign.purpleBg,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.computer_rounded,
                              color: AppDesign.primary, size: 20),
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(cat.title,
                                  style: AppDesign.cardTitle(isDark)),
                              const SizedBox(height: 2),
                              Text(
                                '$subCount Subcategories • $quizCount Quizzes (${catQs.length} Qs)',
                                style: AppDesign.cardSubtitle,
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: AppDesign.primary,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text('View',
                                  style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700)),
                              SizedBox(width: 3),
                              Icon(Icons.arrow_forward_rounded,
                                  size: 13, color: Colors.white),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (catQs.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.teal,
                              side: const BorderSide(color: Colors.teal),
                              visualDensity: VisualDensity.compact,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8)),
                            ),
                            icon: const Icon(Icons.quiz_outlined, size: 15),
                            label: const Text('Start Quiz',
                                style: TextStyle(
                                    fontSize: 12, fontWeight: FontWeight.bold)),
                            onPressed: () => _showQuizOrAssessmentDetails(
                              title: '${cat.title} Practice Quiz',
                              categoryName: cat.title,
                              categoryId: cat.id,
                              isAssessment: false,
                              questions: catQs,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF5B3DF5),
                              foregroundColor: Colors.white,
                              visualDensity: VisualDensity.compact,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8)),
                            ),
                            icon: const Icon(Icons.timer_outlined, size: 15),
                            label: const Text('Start Assessment',
                                style: TextStyle(
                                    fontSize: 12, fontWeight: FontWeight.bold)),
                            onPressed: () => _showQuizOrAssessmentDetails(
                              title: '${cat.title} Timed Assessment',
                              categoryName: cat.title,
                              categoryId: cat.id,
                              isAssessment: true,
                              questions: catQs,
                              durationMinutes: 15,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ] else if (settings.canManageFiles) ...[
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.teal,
                          side: const BorderSide(color: Colors.teal),
                          visualDensity: VisualDensity.compact,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8)),
                        ),
                        icon: const Icon(Icons.upload_file, size: 15),
                        label: const Text('Import Excel / CSV Questions',
                            style: TextStyle(
                                fontSize: 12, fontWeight: FontWeight.bold)),
                        onPressed: () {
                          final study = Provider.of<StudyProvider>(context,
                              listen: false);
                          showDialog(
                            context: context,
                            builder: (_) => ImportQuestionsDialog(
                              examId: study.selectedExam?.id,
                              initialCategory: cat.title,
                              initialCategoryId: cat.id,
                              onImported: _loadQuizData,
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ],
              ),
            );
          }),
        ],
        if (uncategorizedQs.isNotEmpty) ...[
          const SizedBox(height: 6),
          Card(
            elevation: 1,
            margin: const EdgeInsets.only(bottom: 10),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: Colors.teal.withOpacity(0.1),
                        child:
                            const Icon(Icons.quiz_outlined, color: Colors.teal),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'General / Uncategorized Questions',
                              style: TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 15),
                            ),
                            Text(
                              '${uncategorizedQs.length} Questions • Works without creating categories',
                              style: const TextStyle(
                                  fontSize: 11.5, color: Colors.grey),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.teal,
                            side: const BorderSide(color: Colors.teal),
                            visualDensity: VisualDensity.compact,
                          ),
                          icon: const Icon(Icons.quiz_outlined, size: 15),
                          label: const Text('Start Quiz',
                              style: TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.bold)),
                          onPressed: () => _showQuizOrAssessmentDetails(
                            title: 'General Practice Quiz',
                            categoryName: 'General',
                            categoryId: null,
                            isAssessment: false,
                            questions: uncategorizedQs,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF5B3DF5),
                            foregroundColor: Colors.white,
                            visualDensity: VisualDensity.compact,
                          ),
                          icon: const Icon(Icons.timer_outlined, size: 15),
                          label: const Text('Start Assessment',
                              style: TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.bold)),
                          onPressed: () => _showQuizOrAssessmentDetails(
                            title: 'General Timed Assessment',
                            categoryName: 'General',
                            categoryId: null,
                            isAssessment: true,
                            questions: uncategorizedQs,
                            durationMinutes: 15,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
        if (results.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(
            'Recent Completed Results (${results.length})',
            style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          ...results.map((r) => _buildResultHistoryCard(r, settings)),
        ],
      ],
    );
  }

  Widget _buildQuizQuickTile({
    required IconData icon,
    required String label,
    required Color bgColor,
    required Color color,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppDesign.innerRadius),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
        decoration: BoxDecoration(
          color: isDark ? AppDesign.cardDark : bgColor,
          borderRadius: BorderRadius.circular(AppDesign.innerRadius),
          border: Border.all(
            color: isDark ? color.withOpacity(0.25) : color.withOpacity(0.14),
            width: 0.9,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircleAvatar(
              radius: 14,
              backgroundColor: color.withOpacity(0.16),
              child: Icon(icon, color: color, size: 16),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppDesign.cardTitle(isDark)
                  .copyWith(fontSize: 9.8, height: 1.15),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuizActionRowCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration:
          AppDesign.cardDecoration(isDark, radius: AppDesign.tileRadius),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppDesign.tileRadius),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, color: color, size: 19),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: AppDesign.cardTitle(isDark)
                            .copyWith(fontSize: 12.0)),
                    const SizedBox(height: 1),
                    Text(subtitle, style: AppDesign.cardSubtitle),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded,
                  size: 18,
                  color: isDark ? Colors.white60 : AppDesign.textSecondary),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryEmptyBox({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required SettingsProvider settings,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.05),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withOpacity(0.18)),
      ),
      child: Column(
        children: [
          Icon(icon, size: 36, color: color),
          const SizedBox(height: 8),
          Text(title,
              textAlign: TextAlign.center,
              style:
                  const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
          const SizedBox(height: 4),
          Text(subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: Colors.grey)),
          if (settings.canManageFiles) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              icon: const Icon(Icons.upload_file, size: 16, color: Colors.teal),
              label: const Text('Import Excel / CSV',
                  style: TextStyle(fontSize: 12, color: Colors.teal)),
              onPressed: () {
                final study =
                    Provider.of<StudyProvider>(context, listen: false);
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
    );
  }

  Widget _buildPlayableItemCard({
    required String title,
    required String subtitle,
    required String badgeText,
    required Color color,
    required IconData icon,
    required String buttonLabel,
    required VoidCallback onTapDetails,
    required VoidCallback onTapStart,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: AppDesign.cardDecoration(isDark),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppDesign.cardRadius),
        onTap: onTapDetails,
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: color.withOpacity(0.12),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: color.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            badgeText,
                            style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.bold,
                                color: color),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(title, style: AppDesign.cardTitle(isDark)),
                    const SizedBox(height: 2),
                    Text(subtitle, style: AppDesign.cardSubtitle),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: color,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  visualDensity: VisualDensity.compact,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                icon: const Icon(Icons.play_arrow_rounded, size: 16),
                label: Text(buttonLabel,
                    style: const TextStyle(
                        fontSize: 11.5, fontWeight: FontWeight.bold)),
                onPressed: onTapStart,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildResultHistoryCard(QuizResult r, SettingsProvider settings) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final percent = r.scorePercentage;
    final isPass = percent >= 50;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: AppDesign.cardDecoration(isDark),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        leading: CircleAvatar(
          radius: 21,
          backgroundColor: isPass
              ? Colors.green.withOpacity(0.15)
              : Colors.red.withOpacity(0.15),
          child: Text(
            '$percent%',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 12.5,
              color: isPass ? Colors.green.shade800 : Colors.red.shade800,
            ),
          ),
        ),
        title: Text(r.quizTitle, style: AppDesign.cardTitle(isDark)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 3),
            Text(
                'Score: ${r.correctAnswers}/${r.totalQuestions} • Category: ${r.displayCategory}',
                style: AppDesign.cardSubtitle.copyWith(fontSize: 11)),
            Text(
              'Duration: ${(r.durationSeconds / 60).toStringAsFixed(1)} min',
              style: AppDesign.cardSubtitle,
            ),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (settings.canDelete && r.id != null)
              IconButton(
                icon: const Icon(Icons.delete_outline,
                    size: 20, color: Colors.redAccent),
                tooltip: 'Delete Result',
                onPressed: () async {
                  await _quizRepo.deleteQuizResult(r.id!);
                  if (mounted) {
                    Provider.of<StudyProvider>(context, listen: false)
                        .notifyDataChanged();
                  }
                  _loadQuizData();
                },
              ),
            const Icon(Icons.chevron_right, color: Color(0xFF5B3DF5)),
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
              const Icon(Icons.check_circle_outline,
                  size: 64, color: Colors.green),
              const SizedBox(height: 12),
              Text(
                catTitle != null
                    ? 'No Mistakes in $catTitle!'
                    : 'No Mistakes Recorded!',
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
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
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: ExpansionTile(
            shape: const Border(),
            collapsedShape: const Border(),
            leading: CircleAvatar(
              backgroundColor: Colors.red.withOpacity(0.12),
              child: Text('${idx + 1}',
                  style: const TextStyle(
                      color: Colors.red, fontWeight: FontWeight.bold)),
            ),
            title: Text(q.questionText,
                style: const TextStyle(
                    fontWeight: FontWeight.w600, fontSize: 13.5)),
            subtitle: Text('Subject: ${q.subject}',
                style: const TextStyle(fontSize: 11, color: Colors.grey)),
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
                              isCorrect
                                  ? Icons.check_circle
                                  : Icons.radio_button_unchecked,
                              size: 16,
                              color: isCorrect ? Colors.green : Colors.grey,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                e.value,
                                style: TextStyle(
                                  fontWeight: isCorrect
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                                  color:
                                      isCorrect ? Colors.green.shade800 : null,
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
                          style: const TextStyle(
                              fontSize: 11.5, color: Color(0xFF5B3DF5)),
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
              const Icon(Icons.inventory_2_outlined,
                  size: 64, color: Colors.grey),
              const SizedBox(height: 12),
              Text(
                catTitle != null
                    ? 'No Questions in $catTitle'
                    : 'Question Pool is Empty',
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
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
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              isDense: true,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor:
                              const Color(0xFF5B3DF5).withOpacity(0.1),
                          child: Text(
                            '${idx + 1}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF5B3DF5),
                            ),
                          ),
                        ),
                        title: Text(
                          q.questionText,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(q.subject,
                            style: const TextStyle(
                                fontSize: 11, color: Colors.grey)),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (settings.canEdit)
                              IconButton(
                                icon: const Icon(Icons.edit_outlined,
                                    size: 18, color: AppDesign.textSecondary),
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
                                icon: const Icon(Icons.delete_outline,
                                    size: 18, color: Colors.redAccent),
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
