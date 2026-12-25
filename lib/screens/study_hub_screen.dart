import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/category.dart';
import '../models/question.dart';
import '../providers/study_provider.dart';
import '../providers/settings_provider.dart';
import '../database/quiz_repo.dart';
import '../database/category_repo.dart';
import '../database/pdf_repo.dart';
import '../services/pdf_storage_service.dart';
import '../widgets/ai_quiz_modal.dart';
import '../widgets/ai_assistant_modal.dart';
import '../widgets/import_questions_dialog.dart';
import '../widgets/question_modal.dart';
import '../widgets/category_visual_picker.dart';
import '../widgets/exam_analytics_modal.dart';
import '../widgets/task_reminder_sheet.dart';
import '../services/task_reminder_service.dart';
import '../theme/app_design.dart';
import 'categories_screen.dart';
import 'category_detail_screen.dart';
import 'document_vault_screen.dart';
import 'ebook_library_screen.dart';
import 'quiz_hub_screen.dart';
import 'quiz_runner_screen.dart';

class StudyHubScreen extends StatefulWidget {
  final VoidCallback? onOpenDrawer;

  const StudyHubScreen({super.key, this.onOpenDrawer});

  @override
  State<StudyHubScreen> createState() => _StudyHubScreenState();
}

class _StudyHubScreenState extends State<StudyHubScreen>
    with AutomaticKeepAliveClientMixin, SingleTickerProviderStateMixin {
  final QuizRepo _quizRepo = QuizRepo();
  final CategoryRepo _categoryRepo = CategoryRepo();
  final PdfRepo _pdfRepo = PdfRepo();
  late TabController _eduTabController;
  StudyProvider? _studyProviderRef;

  List<QuizQuestion> _allQuestions = [];
  List<QuizQuestion> _mistakeQuestions = [];
  Map<int, List<Category>> _subcategoriesMap = {};
  Map<int, List<Category>> _nestedSubcategoriesMap = {};
  Map<int, CategoryStats> _categoryStats = {};
  Map<String, List<int>> _catIdsByTitle = {};
  final Set<int> _expandedSubcategoryIds = {};
  int? _selectedCategoryId;
  bool _isLoading = true;
  bool _isFetching = false;
  bool _hasLoadedOnce = false;
  int _lastDataVersion = -1;
  int? _lastExamId;
  String _searchQuery = '';
  String _categoryFilterMode =
      'all'; // 'all' | 'has_pdfs' | 'has_quizzes' | 'az'

  static const List<({Color bg, Color iconBg, Color accent})>
      _categoryPastelThemes = [
    (
      bg: Color(0xFFF3EFFE),
      iconBg: Color(0xFFE7DFFE),
      accent: Color(0xFF5B3DF5)
    ),
    (
      bg: Color(0xFFEAF3FF),
      iconBg: Color(0xFFD9E9FF),
      accent: Color(0xFF2563EB)
    ),
    (
      bg: Color(0xFFEEF1FF),
      iconBg: Color(0xFFDEE4FF),
      accent: Color(0xFF4F46E5)
    ),
    (
      bg: Color(0xFFE8FAF0),
      iconBg: Color(0xFFD2F4E1),
      accent: Color(0xFF059669)
    ),
    (
      bg: Color(0xFFF6EDFF),
      iconBg: Color(0xFFEBD9FE),
      accent: Color(0xFF7C3AED)
    ),
    (
      bg: Color(0xFFFFF1E8),
      iconBg: Color(0xFFFFE2CF),
      accent: Color(0xFFEA580C)
    ),
    (
      bg: Color(0xFFFFF5E4),
      iconBg: Color(0xFFFFE9C7),
      accent: Color(0xFFD97706)
    ),
  ];

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _eduTabController = TabController(length: 3, vsync: this);
    _eduTabController.addListener(() {
      if (mounted && !_eduTabController.indexIsChanging) {
        setState(() {});
      }
    });
    _studyProviderRef = Provider.of<StudyProvider>(context, listen: false);
    _studyProviderRef!.eduSpaceTabNotifier.addListener(_onEduSpaceTabRequested);
    _loadAllStudyData(showLoading: true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final study = Provider.of<StudyProvider>(context);
    if (_hasLoadedOnce &&
        (study.dataVersion != _lastDataVersion ||
            study.selectedExam?.id != _lastExamId)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_isFetching) {
          _loadAllStudyData(showLoading: false);
        }
      });
    }
  }

  void _onEduSpaceTabRequested() {
    if (!mounted || _studyProviderRef == null) return;
    final target = _studyProviderRef!.eduSpaceTabNotifier.value.clamp(0, 2);
    if (_eduTabController.index != target) {
      _eduTabController.animateTo(target);
    }
  }

  @override
  void dispose() {
    _studyProviderRef?.eduSpaceTabNotifier
        .removeListener(_onEduSpaceTabRequested);
    _eduTabController.dispose();
    super.dispose();
  }

  Future<void> _loadAllStudyData({bool showLoading = false}) async {
    if (_isFetching) return;
    _isFetching = true;
    try {
      if (mounted && (showLoading && _hasLoadedOnce)) {
        setState(() => _isLoading = true);
      }
      final questions = await _quizRepo.getAllQuestions();
      final mistakes = await _quizRepo.getMistakeQuestions();

      final study = Provider.of<StudyProvider>(context, listen: false);
      if (_hasLoadedOnce) {
        await study.loadCategoriesForSelectedExam();
        await study.refreshRecentPdfs();
      } else {
        await study.loadInitialData();
        if (study.categories.isEmpty) {
          await study.loadCategoriesForSelectedExam();
        }
      }
      _lastDataVersion = study.dataVersion;
      _lastExamId = study.selectedExam?.id;
      final statsMap = await _categoryRepo.getAllCategoryStats();

      // Load subcategories for each root category and merge/deduplicate by category title
      final Map<int, List<Category>> subMap = {};
      final Map<int, List<Category>> nestedMap = {};
      final Map<String, List<Category>> subsByCatTitle = {};
      final Map<String, List<int>> idsByTitle = {};
      for (final cat in study.categories) {
        if (cat.id != null) {
          final subs = await _categoryRepo.getSubcategories(cat.id!);
          final catKey = cat.title.trim().toLowerCase();
          subsByCatTitle.putIfAbsent(catKey, () => []).addAll(subs);
          idsByTitle.putIfAbsent(catKey, () => []).add(cat.id!);
        }
      }
      for (final cat in study.categories) {
        if (cat.id != null) {
          final catKey = cat.title.trim().toLowerCase();
          final combined = subsByCatTitle[catKey] ?? [];
          final seenSubTitles = <String>{};
          final uniqueSubs = <Category>[];
          for (final s in combined) {
            final sKey = s.title.trim().toLowerCase();
            if (!seenSubTitles.contains(sKey)) {
              seenSubTitles.add(sKey);
              uniqueSubs.add(s);
              if (s.id != null) {
                nestedMap[s.id!] = await _categoryRepo.getSubcategories(s.id!);
              }
            }
          }
          subMap[cat.id!] = uniqueSubs;
        }
      }

      if (mounted) {
        setState(() {
          _allQuestions = questions;
          _mistakeQuestions = mistakes;
          _subcategoriesMap = subMap;
          _nestedSubcategoriesMap = nestedMap;
          _categoryStats = statsMap;
          _catIdsByTitle = idsByTitle;
          if (_selectedCategoryId == null ||
              !study.categories.any((c) => c.id == _selectedCategoryId)) {
            _selectedCategoryId =
                study.categories.isNotEmpty ? study.categories.first.id : null;
          }
          _isLoading = false;
          _hasLoadedOnce = true;
        });
      }
    } finally {
      _isFetching = false;
    }
  }

  Future<void> _importPdfIntoCategory(Category cat) async {
    final pdfs = await PdfStorageService.pickAndSaveMultiplePdfs(
      categoryId: cat.id,
      examId: cat.examId,
    );
    if (pdfs.isNotEmpty) {
      for (final pdf in pdfs) {
        await _pdfRepo.insertPdf(pdf);
      }
      await _loadAllStudyData();
      if (mounted) {
        Provider.of<StudyProvider>(context, listen: false).refreshRecentPdfs();
        final msg = pdfs.length == 1
            ? '✓ Saved "${pdfs.first.title}" inside ${cat.title}'
            : '✓ Saved ${pdfs.length} PDF files inside ${cat.title}';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg)),
        );
      }
    }
  }

  void _showAddSubcategoryDialog(Category parentCat) {
    showCategoryEditorDialog(
      context: context,
      parentTitle: parentCat.title,
      parentId: parentCat.id,
      examId: parentCat.examId,
      onSave: (newSub) async {
        await _categoryRepo.insertCategory(newSub);
        if (parentCat.id != null) {
          _selectedCategoryId = parentCat.id;
        }
        await _loadAllStudyData();
        if (mounted) {
          Provider.of<StudyProvider>(context, listen: false)
              .refreshRecentPdfs();
        }
      },
    );
  }

  Future<void> _confirmDeleteCategory(Category cat,
      {bool isSubcategory = false}) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isSubcategory ? 'Delete Subcategory?' : 'Delete Category?'),
        content: Text('Delete "${cat.title}" and all its nested topics?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm == true && cat.id != null && mounted) {
      await Provider.of<StudyProvider>(context, listen: false)
          .deleteCategory(cat.id!);
      if (!isSubcategory && _selectedCategoryId == cat.id) {
        _selectedCategoryId = null;
      }
      await _loadAllStudyData();
    }
  }

  void _showAddCategoryDialog() {
    final study = Provider.of<StudyProvider>(context, listen: false);
    showCategoryEditorDialog(
      context: context,
      examId: study.selectedExam?.id,
      onSave: (newCat) async {
        final newId = await _categoryRepo.insertCategory(newCat);
        _selectedCategoryId = newId;
        if (mounted) {
          await Provider.of<StudyProvider>(context, listen: false)
              .loadCategoriesForSelectedExam();
        }
        await _loadAllStudyData();
      },
    );
  }

  void _showRenameCategoryDialog(Category cat) {
    showCategoryEditorDialog(
      context: context,
      existing: cat,
      onSave: (updated) async {
        await _categoryRepo.updateCategory(updated);
        await _loadAllStudyData();
      },
    );
  }

  void _showStartPracticeQuiz(
      {List<QuizQuestion>? customQuestions, String? titlePrefix}) {
    final study = Provider.of<StudyProvider>(context, listen: false);
    final questionsPool = customQuestions ?? _allQuestions;
    if (questionsPool.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text(
                'No questions available in question bank yet. Import or generate one!')),
      );
      return;
    }

    final defaultTitle = titlePrefix != null
        ? '$titlePrefix Mock Test'
        : (study.selectedExam != null
            ? '${study.selectedExam!.title} Mock'
            : 'Practice Quiz');

    final titleController = TextEditingController(text: defaultTitle);
    final maxCount = questionsPool.length;
    int questionCount = maxCount > 5 ? 5 : maxCount;
    int durationMinutes = 10;
    bool isUntimed = false;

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
              children: const [
                Icon(Icons.quiz, color: Color(0xFF5B3DF5)),
                SizedBox(width: 8),
                Text('Start Practice Test',
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Quiz Name:',
                      style:
                          TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  TextField(
                    controller: titleController,
                    decoration: const InputDecoration(
                        border: OutlineInputBorder(), isDense: true),
                  ),
                  const SizedBox(height: 14),
                  const Text('Number of Questions:',
                      style:
                          TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    children: countPresets.map((c) {
                      final isSel = questionCount == c;
                      return ChoiceChip(
                        label: Text(c == maxCount ? 'All ($c)' : '$c Qs',
                            style: TextStyle(
                                fontSize: 11,
                                color: isSel ? Colors.white : null)),
                        selected: isSel,
                        selectedColor: const Color(0xFF5B3DF5),
                        onSelected: (_) =>
                            setDialogState(() => questionCount = c),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      const Icon(Icons.timer_outlined,
                          size: 16, color: Color(0xFF5B3DF5)),
                      const SizedBox(width: 4),
                      const Text('Duration:',
                          style: TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w600)),
                      const Spacer(),
                      InkWell(
                        onTap: () =>
                            setDialogState(() => isUntimed = !isUntimed),
                        child: Row(
                          children: [
                            Checkbox(
                              value: isUntimed,
                              activeColor: const Color(0xFF5B3DF5),
                              onChanged: (val) => setDialogState(
                                  () => isUntimed = val ?? false),
                            ),
                            const Text('Untimed',
                                style: TextStyle(fontSize: 12)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (!isUntimed) ...[
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      children: [5, 10, 15, 20, 30].map((m) {
                        final isSel = durationMinutes == m;
                        return ChoiceChip(
                          label: Text('${m}m',
                              style: TextStyle(
                                  fontSize: 11,
                                  color: isSel ? Colors.white : null)),
                          selected: isSel,
                          selectedColor: const Color(0xFF5B3DF5),
                          onSelected: (_) =>
                              setDialogState(() => durationMinutes = m),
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
                label: const Text('Start Now',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                onPressed: () {
                  final title = titleController.text.trim().isEmpty
                      ? defaultTitle
                      : titleController.text.trim();
                  Navigator.pop(ctx);
                  final selectedList = List<QuizQuestion>.from(questionsPool)
                    ..shuffle();
                  final testList = selectedList.take(questionCount).toList();

                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => QuizRunnerScreen(
                        quizTitle: title,
                        questions: testList,
                        durationMinutes: isUntimed ? null : durationMinutes,
                      ),
                    ),
                  ).then((_) => _loadAllStudyData());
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
    super.build(context);
    final study = Provider.of<StudyProvider>(context);
    final settings = Provider.of<SettingsProvider>(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isHi = Localizations.localeOf(context).languageCode == 'hi';

    const primaryBlue = Color(0xFF5B3DF5);

    final rawCategories = study.categories.where((cat) {
      final q = _searchQuery.trim().toLowerCase();
      if (q.isEmpty) return true;
      if (cat.title.toLowerCase().contains(q) ||
          cat.description.toLowerCase().contains(q)) {
        return true;
      }
      final subs = _subcategoriesMap[cat.id] ?? const <Category>[];
      return subs.any((sub) {
        if (sub.title.toLowerCase().contains(q)) return true;
        final nested = _nestedSubcategoriesMap[sub.id] ?? const <Category>[];
        return nested.any((t) => t.title.toLowerCase().contains(q));
      });
    }).toList();

    // Deduplicate categories by normalized lowercase title
    final seenTitles = <String>{};
    var filteredCategories = <Category>[];
    for (final cat in rawCategories) {
      final key = cat.title.trim().toLowerCase();
      if (!seenTitles.contains(key)) {
        seenTitles.add(key);
        filteredCategories.add(cat);
      }
    }

    if (_categoryFilterMode == 'has_pdfs') {
      filteredCategories = filteredCategories.where((c) {
        final ids = _catIdsByTitle[c.title.trim().toLowerCase()] ??
            (c.id != null ? [c.id!] : <int>[]);
        return ids.any((id) => (_categoryStats[id]?.pdfCount ?? 0) > 0);
      }).toList();
    } else if (_categoryFilterMode == 'has_quizzes') {
      filteredCategories = filteredCategories.where((c) {
        final ids = _catIdsByTitle[c.title.trim().toLowerCase()] ??
            (c.id != null ? [c.id!] : <int>[]);
        return ids.any((id) => (_categoryStats[id]?.questionCount ?? 0) > 0);
      }).toList();
    } else if (_categoryFilterMode == 'az') {
      filteredCategories.sort(
          (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
    }

    return Scaffold(
      backgroundColor:
          isDark ? AppDesign.scaffoldDark : AppDesign.scaffoldLight,
      body: SmartDeskBackdrop(
        forceDark: isDark,
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              // ==================== 1. CUSTOM STUDY HEADER BAR ====================
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 6, 14, 8),
                child: Row(
                  children: [
                    if (widget.onOpenDrawer != null) ...[
                      InkWell(
                        onTap: widget.onOpenDrawer,
                        borderRadius: BorderRadius.circular(10),
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(
                            Icons.menu_rounded,
                            color: isDark
                                ? Colors.white
                                : AppDesign.textPrimaryLight,
                            size: 22,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                    ],
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF312E81)
                            : const Color(0xFFE7E2FF),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: const Icon(Icons.school_rounded,
                          color: primaryBlue, size: 20),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Study',
                            style: AppDesign.appTitle(isDark)
                                .copyWith(fontSize: 17.5, height: 1.1),
                            overflow: TextOverflow.ellipsis,
                          ),
                          const Text(
                            'Notes • Quiz • Study',
                            style: TextStyle(
                              fontSize: 10,
                              color: AppDesign.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Notification Bell with Reminder Badge
                    AnimatedBuilder(
                      animation: TaskReminderService.instance,
                      builder: (context, _) {
                        final count = TaskReminderService.instance.activeCount;
                        return InkWell(
                          onTap: () => showTaskReminderSheet(context),
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              color: isDark ? AppDesign.cardDark : Colors.white,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: isDark
                                    ? Colors.white10
                                    : AppDesign.borderLight,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.04),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Icon(
                                  Icons.notifications_none_rounded,
                                  color: isDark
                                      ? Colors.white
                                      : AppDesign.textPrimaryLight,
                                  size: 20,
                                ),
                                if (count > 0)
                                  Positioned(
                                    top: -4,
                                    right: -4,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 4, vertical: 0.5),
                                      decoration: const BoxDecoration(
                                        color: Color(0xFFEF4444),
                                        shape: BoxShape.circle,
                                      ),
                                      child: Text(
                                        '$count',
                                        style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 8.5,
                                            fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(width: 8),
                    // Aarna AI Suite Pill Button
                    InkWell(
                      onTap: () {
                        showDialog(
                          context: context,
                          builder: (_) => const AiAssistantModal(),
                        );
                      },
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 7),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF5B3DF5), Color(0xFF8B5CF6)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF7C3AED).withOpacity(0.32),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.person_rounded,
                                size: 15, color: Colors.white),
                            SizedBox(width: 4),
                            Text(
                              'Aarna',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                            SizedBox(width: 2),
                            Icon(Icons.keyboard_arrow_down_rounded,
                                size: 15, color: Colors.white),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // ==================== 2. SEGMENTED PILL TABS (Notes / Quiz / Mistake) ====================
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
                child: AnimatedBuilder(
                  animation: _eduTabController,
                  builder: (context, _) {
                    final activeIdx = _eduTabController.index;
                    return Row(
                      children: [
                        Expanded(
                          child: _buildSegmentedPillTab(
                            index: 0,
                            activeIndex: activeIdx,
                            icon: Icons.menu_book_rounded,
                            label: isHi
                                ? 'नोट्स (${filteredCategories.length})'
                                : 'Notes (${filteredCategories.length})',
                            isDark: isDark,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _buildSegmentedPillTab(
                            index: 1,
                            activeIndex: activeIdx,
                            icon: Icons.quiz_rounded,
                            label: isHi ? 'क्विज़' : 'Quiz',
                            isDark: isDark,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _buildSegmentedPillTab(
                            index: 2,
                            activeIndex: activeIdx,
                            icon: Icons.error_outline_rounded,
                            label: isHi
                                ? 'गलतियाँ (${_mistakeQuestions.length})'
                                : 'Mistake (${_mistakeQuestions.length})',
                            isDark: isDark,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),

              // ==================== 3. TAB BODY ====================
              Expanded(
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : TabBarView(
                        controller: _eduTabController,
                        children: [
                          // ==================== TOP TAB 1: NOTES (Matching Screenshot Design) ====================
                          RefreshIndicator(
                            onRefresh: _loadAllStudyData,
                            child: SingleChildScrollView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: const EdgeInsets.only(bottom: 24),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Hero Banner: "Learn Smarter, Grow Better"
                                  Container(
                                    margin: const EdgeInsets.fromLTRB(
                                        14, 2, 14, 10),
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(
                                        colors: AppDesign.heroGradient,
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                      ),
                                      borderRadius: BorderRadius.circular(20),
                                      boxShadow: [
                                        BoxShadow(
                                          color: AppDesign.primary
                                              .withOpacity(0.28),
                                          blurRadius: 14,
                                          offset: const Offset(0, 5),
                                        ),
                                      ],
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(20),
                                      child: Stack(
                                        children: [
                                          const Positioned.fill(
                                            child: CustomPaint(
                                                painter:
                                                    SmartDeskHeroWavesPainter(
                                                        withSkyline: false)),
                                          ),
                                          Padding(
                                            padding: const EdgeInsets.fromLTRB(
                                                16, 14, 14, 14),
                                            child: Row(
                                              children: [
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Text(
                                                        isHi
                                                            ? 'स्मार्ट सीखें,\nबेहतर बढ़ें'
                                                            : 'Learn Smarter,\nGrow Better',
                                                        style: const TextStyle(
                                                          fontSize: 18.5,
                                                          fontWeight:
                                                              FontWeight.w800,
                                                          height: 1.15,
                                                          color: Colors.white,
                                                        ),
                                                      ),
                                                      const SizedBox(height: 5),
                                                      Text(
                                                        isHi
                                                            ? 'आपका स्मार्ट अध्ययन साथी'
                                                            : 'Your smart study companion',
                                                        style: TextStyle(
                                                          fontSize: 11.5,
                                                          color: Colors.white
                                                              .withOpacity(0.9),
                                                          fontWeight:
                                                              FontWeight.w500,
                                                        ),
                                                      ),
                                                      const SizedBox(
                                                          height: 12),
                                                      ElevatedButton(
                                                        style: ElevatedButton
                                                            .styleFrom(
                                                          backgroundColor:
                                                              Colors.white,
                                                          foregroundColor:
                                                              AppDesign.primary,
                                                          elevation: 0,
                                                          visualDensity:
                                                              VisualDensity
                                                                  .compact,
                                                          padding:
                                                              const EdgeInsets
                                                                  .symmetric(
                                                                  horizontal:
                                                                      16,
                                                                  vertical: 9),
                                                          shape:
                                                              RoundedRectangleBorder(
                                                            borderRadius:
                                                                BorderRadius
                                                                    .circular(
                                                                        20),
                                                          ),
                                                        ),
                                                        onPressed: () =>
                                                            _eduTabController
                                                                .animateTo(1),
                                                        child: Row(
                                                          mainAxisSize:
                                                              MainAxisSize.min,
                                                          children: [
                                                            Text(
                                                              isHi
                                                                  ? 'देखें'
                                                                  : 'Explore',
                                                              style: const TextStyle(
                                                                  fontSize:
                                                                      12.5,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w800),
                                                            ),
                                                            const SizedBox(
                                                                width: 5),
                                                            const Icon(
                                                                Icons
                                                                    .arrow_forward_rounded,
                                                                size: 15),
                                                          ],
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                _buildHeroIllustration(),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),

                                  // Search Bar + Filter Button Row
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                        14, 0, 14, 12),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Container(
                                            decoration: BoxDecoration(
                                              color: isDark
                                                  ? AppDesign.cardDark
                                                  : Colors.white,
                                              borderRadius:
                                                  BorderRadius.circular(16),
                                              border: Border.all(
                                                color: isDark
                                                    ? Colors.white10
                                                    : AppDesign.borderLight,
                                              ),
                                              boxShadow: [
                                                BoxShadow(
                                                  color: Colors.black
                                                      .withOpacity(0.03),
                                                  blurRadius: 8,
                                                  offset: const Offset(0, 2),
                                                ),
                                              ],
                                            ),
                                            child: TextField(
                                              onChanged: (val) => setState(
                                                  () => _searchQuery = val),
                                              style: const TextStyle(
                                                  fontSize: 12.5),
                                              decoration: const InputDecoration(
                                                hintText:
                                                    'Search subjects, topics (e.g. Data Structures...)',
                                                hintStyle: TextStyle(
                                                    fontSize: 12,
                                                    color: AppDesign
                                                        .textSecondary),
                                                prefixIcon: Icon(
                                                    Icons.search_rounded,
                                                    size: 20,
                                                    color: AppDesign
                                                        .textSecondary),
                                                border: InputBorder.none,
                                                contentPadding:
                                                    EdgeInsets.symmetric(
                                                        horizontal: 12,
                                                        vertical: 12),
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        InkWell(
                                          onTap: _showCategoryFilterSheet,
                                          borderRadius:
                                              BorderRadius.circular(14),
                                          child: Container(
                                            width: 44,
                                            height: 44,
                                            decoration: BoxDecoration(
                                              color:
                                                  _categoryFilterMode != 'all'
                                                      ? AppDesign.primary
                                                      : (isDark
                                                          ? AppDesign.cardDark
                                                          : Colors.white),
                                              borderRadius:
                                                  BorderRadius.circular(14),
                                              border: Border.all(
                                                color: isDark
                                                    ? Colors.white10
                                                    : AppDesign.borderLight,
                                              ),
                                              boxShadow: [
                                                BoxShadow(
                                                  color: Colors.black
                                                      .withOpacity(0.04),
                                                  blurRadius: 8,
                                                  offset: const Offset(0, 2),
                                                ),
                                              ],
                                            ),
                                            child: Icon(
                                              Icons.tune_rounded,
                                              size: 20,
                                              color:
                                                  _categoryFilterMode != 'all'
                                                      ? Colors.white
                                                      : (isDark
                                                          ? Colors.white
                                                          : AppDesign.primary),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),

                                  // ==================== CATEGORIES HEADER + PASTEL GRID ====================
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 14),
                                    child: Row(
                                      children: [
                                        const Icon(Icons.layers_rounded,
                                            color: AppDesign.primary, size: 20),
                                        const SizedBox(width: 7),
                                        Text(
                                          'Categories',
                                          style: AppDesign.sectionTitle(isDark)
                                              .copyWith(fontSize: 15),
                                        ),
                                        const Spacer(),
                                        if (settings.canManageFolders)
                                          InkWell(
                                            onTap: _showAddCategoryDialog,
                                            borderRadius:
                                                BorderRadius.circular(18),
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 12,
                                                      vertical: 6),
                                              decoration: BoxDecoration(
                                                color: isDark
                                                    ? AppDesign.cardDark
                                                    : Colors.white,
                                                borderRadius:
                                                    BorderRadius.circular(18),
                                                border: Border.all(
                                                  color: isDark
                                                      ? AppDesign
                                                          .primaryTextDark
                                                          .withOpacity(0.40)
                                                      : AppDesign.primary
                                                          .withOpacity(0.25),
                                                ),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(Icons.add_rounded,
                                                      size: 15,
                                                      color:
                                                          AppDesign.accentFor(
                                                              isDark)),
                                                  const SizedBox(width: 3),
                                                  Text(
                                                    'Add Category',
                                                    style: TextStyle(
                                                      fontSize: 11.5,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color:
                                                          AppDesign.accentFor(
                                                              isDark),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 10),

                                  if (filteredCategories.isEmpty)
                                    Container(
                                      margin: const EdgeInsets.symmetric(
                                          horizontal: 14),
                                      padding: const EdgeInsets.all(24),
                                      decoration:
                                          AppDesign.cardDecoration(isDark),
                                      child: Center(
                                        child: Column(
                                          children: [
                                            const Icon(Icons.category_outlined,
                                                size: 42, color: Colors.grey),
                                            const SizedBox(height: 8),
                                            const Text('No categories found.'),
                                            if (settings.canManageFolders) ...[
                                              const SizedBox(height: 8),
                                              ElevatedButton.icon(
                                                style: ElevatedButton.styleFrom(
                                                  backgroundColor:
                                                      AppDesign.primary,
                                                  foregroundColor: Colors.white,
                                                ),
                                                icon: const Icon(Icons.add,
                                                    size: 16),
                                                label:
                                                    const Text('Add Category'),
                                                onPressed:
                                                    _showAddCategoryDialog,
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    )
                                  else ...[
                                    Builder(
                                      builder: (ctx) {
                                        final selectedCat =
                                            filteredCategories.firstWhere(
                                          (c) => c.id == _selectedCategoryId,
                                          orElse: () =>
                                              filteredCategories.first,
                                        );
                                        final subs =
                                            _subcategoriesMap[selectedCat.id] ??
                                                [];

                                        // Keep ALL categories (zero deleted/hidden) across 2 independently
                                        // horizontally scrollable rows, 3 cards visible per row (Instant Study style)
                                        final allTiles = <Widget>[
                                          for (int idx = 0;
                                              idx < filteredCategories.length;
                                              idx++)
                                            _buildGridCategoryTile(
                                              cat: filteredCategories[idx],
                                              subs: _subcategoriesMap[
                                                      filteredCategories[idx]
                                                          .id] ??
                                                  [],
                                              colorIndex: idx,
                                              isSelected:
                                                  filteredCategories[idx].id ==
                                                      selectedCat.id,
                                              settings: settings,
                                              isDark: isDark,
                                            ),
                                          _buildMoreCategoriesTile(isDark),
                                        ];

                                        final row1 = <Widget>[];
                                        final row2 = <Widget>[];
                                        for (int i = 0;
                                            i < allTiles.length;
                                            i++) {
                                          if (i.isEven) {
                                            row1.add(allTiles[i]);
                                          } else {
                                            row2.add(allTiles[i]);
                                          }
                                        }

                                        Widget buildScrollRow(
                                            List<Widget> tiles,
                                            double tileW,
                                            double gap) {
                                          return SingleChildScrollView(
                                            scrollDirection: Axis.horizontal,
                                            physics:
                                                const BouncingScrollPhysics(),
                                            child: Row(
                                              children: [
                                                for (int i = 0;
                                                    i < tiles.length;
                                                    i++) ...[
                                                  SizedBox(
                                                    width: tileW,
                                                    height: 98,
                                                    child: tiles[i],
                                                  ),
                                                  if (i < tiles.length - 1)
                                                    SizedBox(width: gap),
                                                ],
                                              ],
                                            ),
                                          );
                                        }

                                        return Column(
                                          children: [
                                            // Instant Study Actions–style background card container
                                            Container(
                                              margin:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 14),
                                              padding:
                                                  const EdgeInsets.fromLTRB(
                                                      12, 10, 12, 11),
                                              decoration:
                                                  AppDesign.cardDecoration(
                                                      isDark),
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Row(
                                                    children: [
                                                      Icon(
                                                        Icons.category_rounded,
                                                        color:
                                                            AppDesign.accentFor(
                                                                isDark),
                                                        size: 18,
                                                      ),
                                                      const SizedBox(width: 6),
                                                      Expanded(
                                                        child: Text(
                                                          isHi
                                                              ? 'श्रेणियां (${filteredCategories.length})'
                                                              : 'Categories (${filteredCategories.length})',
                                                          style: AppDesign
                                                                  .sectionTitle(
                                                                      isDark)
                                                              .copyWith(
                                                            fontSize: 13.5,
                                                            fontWeight:
                                                                FontWeight.w800,
                                                          ),
                                                        ),
                                                      ),
                                                      Container(
                                                        padding:
                                                            const EdgeInsets
                                                                .symmetric(
                                                                horizontal: 7.5,
                                                                vertical: 2.5),
                                                        decoration:
                                                            BoxDecoration(
                                                          color: isDark
                                                              ? AppDesign
                                                                  .primary
                                                                  .withOpacity(
                                                                      0.24)
                                                              : AppDesign
                                                                  .primarySoft,
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(10),
                                                        ),
                                                        child: Row(
                                                          mainAxisSize:
                                                              MainAxisSize.min,
                                                          children: [
                                                            Text(
                                                              isHi
                                                                  ? 'स्वाइप'
                                                                  : 'Swipe',
                                                              style: TextStyle(
                                                                fontSize: 9.2,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w700,
                                                                color: AppDesign
                                                                    .accentFor(
                                                                        isDark),
                                                              ),
                                                            ),
                                                            const SizedBox(
                                                                width: 2),
                                                            Icon(
                                                              Icons
                                                                  .arrow_forward_rounded,
                                                              size: 10,
                                                              color: AppDesign
                                                                  .accentFor(
                                                                      isDark),
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                      const SizedBox(width: 8),
                                                      InkWell(
                                                        onTap: () {
                                                          Navigator.push(
                                                            context,
                                                            MaterialPageRoute(
                                                                builder: (_) =>
                                                                    const CategoriesScreen()),
                                                          ).then((_) =>
                                                              _loadAllStudyData());
                                                        },
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(8),
                                                        child: Padding(
                                                          padding:
                                                              const EdgeInsets
                                                                  .symmetric(
                                                                  horizontal: 2,
                                                                  vertical: 2),
                                                          child: Row(
                                                            mainAxisSize:
                                                                MainAxisSize
                                                                    .min,
                                                            children: [
                                                              Text(
                                                                isHi
                                                                    ? 'सभी देखें'
                                                                    : 'See All',
                                                                style: AppDesign
                                                                    .seeAllStyleFor(
                                                                        isDark),
                                                              ),
                                                              const SizedBox(
                                                                  width: 2),
                                                              Icon(
                                                                Icons
                                                                    .arrow_forward_rounded,
                                                                size: 12,
                                                                color: AppDesign
                                                                    .accentFor(
                                                                        isDark),
                                                              ),
                                                            ],
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                  const SizedBox(height: 9),
                                                  LayoutBuilder(
                                                    builder:
                                                        (context, constraints) {
                                                      const gap = 8.0;
                                                      final tileW = (constraints
                                                                  .maxWidth -
                                                              gap * 2) /
                                                          3;
                                                      return Column(
                                                        mainAxisSize:
                                                            MainAxisSize.min,
                                                        children: [
                                                          buildScrollRow(
                                                              row1, tileW, gap),
                                                          if (row2
                                                              .isNotEmpty) ...[
                                                            const SizedBox(
                                                                height: gap),
                                                            buildScrollRow(row2,
                                                                tileW, gap),
                                                          ],
                                                        ],
                                                      );
                                                    },
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const SizedBox(height: 12),
                                            // Selected Category Panel (Subcategories List + Actions + Start Quiz)
                                            _buildSelectedCategoryPanel(
                                              cat: selectedCat,
                                              subcategories: subs,
                                              settings: settings,
                                              isDark: isDark,
                                            ),
                                          ],
                                        );
                                      },
                                    ),
                                  ],
                                  const SizedBox(height: 14),

                                  // ==================== QUICK ACTIONS SECTION (Matches Screenshot) ====================
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 14),
                                    child: Row(
                                      children: [
                                        const Icon(Icons.bolt_rounded,
                                            color: AppDesign.primary, size: 20),
                                        const SizedBox(width: 5),
                                        Text('Quick Actions',
                                            style:
                                                AppDesign.sectionTitle(isDark)
                                                    .copyWith(fontSize: 15)),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  SizedBox(
                                    height: 86,
                                    child: ListView(
                                      scrollDirection: Axis.horizontal,
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 14),
                                      children: [
                                        if (settings.canManageFolders)
                                          _buildQuickActionSquare(
                                            icon: Icons.folder_outlined,
                                            label: '+ Subcategory',
                                            bgColor: const Color(0xFFF3EFFE),
                                            iconColor: AppDesign.primary,
                                            isDark: isDark,
                                            onTap: () {
                                              if (filteredCategories
                                                  .isNotEmpty) {
                                                final cat = filteredCategories
                                                    .firstWhere(
                                                  (c) =>
                                                      c.id ==
                                                      _selectedCategoryId,
                                                  orElse: () =>
                                                      filteredCategories.first,
                                                );
                                                _showAddSubcategoryDialog(cat);
                                              }
                                            },
                                          ),
                                        if (settings.canManageFiles)
                                          _buildQuickActionSquare(
                                            icon: Icons.upload_file_rounded,
                                            label: 'Import PDFs',
                                            bgColor: const Color(0xFFEAF3FF),
                                            iconColor: const Color(0xFF0284C7),
                                            isDark: isDark,
                                            onTap: () {
                                              if (filteredCategories
                                                  .isNotEmpty) {
                                                final cat = filteredCategories
                                                    .firstWhere(
                                                  (c) =>
                                                      c.id ==
                                                      _selectedCategoryId,
                                                  orElse: () =>
                                                      filteredCategories.first,
                                                );
                                                _importPdfIntoCategory(cat);
                                              }
                                            },
                                          ),
                                        if (settings.isAiEnabled &&
                                            settings.isAiQuizEnabled &&
                                            settings.canEdit)
                                          _buildQuickActionSquare(
                                            icon: Icons.auto_awesome_rounded,
                                            label: 'AI Quiz',
                                            bgColor: const Color(0xFFFDF2F8),
                                            iconColor: const Color(0xFFDB2777),
                                            isDark: isDark,
                                            onTap: () {
                                              showDialog(
                                                context: context,
                                                builder: (_) => AiQuizModal(
                                                  examId:
                                                      study.selectedExam?.id,
                                                  onGenerated:
                                                      _loadAllStudyData,
                                                ),
                                              );
                                            },
                                          ),
                                        if (settings.canManageFiles)
                                          _buildQuickActionSquare(
                                            icon: Icons.table_chart_rounded,
                                            label: 'Import CSV Quiz',
                                            bgColor: const Color(0xFFE8FAF0),
                                            iconColor: const Color(0xFF059669),
                                            isDark: isDark,
                                            onTap: () {
                                              showDialog(
                                                context: context,
                                                builder: (_) =>
                                                    ImportQuestionsDialog(
                                                  examId:
                                                      study.selectedExam?.id,
                                                  onImported: _loadAllStudyData,
                                                ),
                                              );
                                            },
                                          ),
                                        _buildQuickActionSquare(
                                          icon: Icons.bar_chart_rounded,
                                          label: 'Study Analytics',
                                          bgColor: const Color(0xFFFFF3E6),
                                          iconColor: const Color(0xFFEA580C),
                                          isDark: isDark,
                                          onTap: () {
                                            showDialog(
                                              context: context,
                                              builder: (_) =>
                                                  ExamAnalyticsModal(
                                                      onRefresh:
                                                          _loadAllStudyData),
                                            );
                                          },
                                        ),
                                        _buildQuickActionSquare(
                                          icon: Icons.play_arrow_rounded,
                                          label: 'Practice Test',
                                          bgColor: const Color(0xFFEEF2FF),
                                          iconColor: const Color(0xFF4F46E5),
                                          isDark: isDark,
                                          onTap: () => _showStartPracticeQuiz(),
                                        ),
                                        if (settings.canEdit)
                                          _buildQuickActionSquare(
                                            icon: Icons
                                                .add_circle_outline_rounded,
                                            label: '+ Question',
                                            bgColor: const Color(0xFFF0FDF4),
                                            iconColor: const Color(0xFF16A34A),
                                            isDark: isDark,
                                            onTap: () {
                                              showDialog(
                                                context: context,
                                                builder: (_) => QuestionModal(
                                                  examId:
                                                      study.selectedExam?.id,
                                                  onSaved: _loadAllStudyData,
                                                ),
                                              );
                                            },
                                          ),
                                        _buildQuickActionSquare(
                                          icon: Icons.lock_rounded,
                                          label: 'Vault',
                                          bgColor: const Color(0xFFF3EFFE),
                                          iconColor: AppDesign.primary,
                                          isDark: isDark,
                                          onTap: () {
                                            Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                  builder: (_) =>
                                                      const DocumentVaultScreen()),
                                            );
                                          },
                                        ),
                                        _buildQuickActionSquare(
                                          icon: Icons.menu_book_rounded,
                                          label: 'E Book',
                                          bgColor: const Color(0xFFE8FAF0),
                                          iconColor: AppDesign.greenAccent,
                                          isDark: isDark,
                                          onTap: () {
                                            Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                  builder: (_) =>
                                                      const EbookLibraryScreen()),
                                            );
                                          },
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 12),

                                  // ==================== TRACK YOUR PROGRESS CARD (Bottom Banner matching Screenshot) ====================
                                  Container(
                                    margin:
                                        const EdgeInsets.fromLTRB(14, 0, 14, 8),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 14, vertical: 12),
                                    decoration: AppDesign.cardDecoration(isDark,
                                        radius: 18),
                                    child: Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.all(10),
                                          decoration: BoxDecoration(
                                            color: AppDesign.primary
                                                .withOpacity(0.12),
                                            borderRadius:
                                                BorderRadius.circular(14),
                                          ),
                                          child: const Icon(
                                              Icons.track_changes_rounded,
                                              color: AppDesign.primary,
                                              size: 22),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                'Track Your Progress',
                                                style:
                                                    AppDesign.cardTitle(isDark)
                                                        .copyWith(
                                                            fontSize: 13.5),
                                              ),
                                              const SizedBox(height: 2),
                                              const Text(
                                                'View performance & improve learning',
                                                style: TextStyle(
                                                    fontSize: 10.5,
                                                    color: AppDesign
                                                        .textSecondary),
                                              ),
                                            ],
                                          ),
                                        ),
                                        ElevatedButton(
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: AppDesign.primary,
                                            foregroundColor: Colors.white,
                                            elevation: 0,
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 14, vertical: 9),
                                            shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(20)),
                                          ),
                                          onPressed: () {
                                            showDialog(
                                              context: context,
                                              builder: (_) =>
                                                  ExamAnalyticsModal(
                                                      onRefresh:
                                                          _loadAllStudyData),
                                            );
                                          },
                                          child: const Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text('View Stats',
                                                  style: TextStyle(
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.bold)),
                                              SizedBox(width: 4),
                                              Icon(Icons.arrow_forward_rounded,
                                                  size: 14),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),

                          // ==================== TOP TAB 2: QUIZ (Full QuizHub merged into Study) ====================
                          const QuizHubScreen(embeddedInEduSpace: true),

                          // ==================== TOP TAB 3: MISTAKE BANK ====================
                          RefreshIndicator(
                            onRefresh: _loadAllStudyData,
                            child: SingleChildScrollView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding:
                                  const EdgeInsets.only(top: 10, bottom: 40),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 14),
                                    child: Container(
                                      padding: const EdgeInsets.all(14),
                                      decoration:
                                          AppDesign.cardDecoration(isDark),
                                      child: Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.all(9),
                                            decoration: BoxDecoration(
                                              color: Colors.deepOrange
                                                  .withOpacity(0.12),
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            child: const Icon(
                                                Icons.error_outline_rounded,
                                                color: Colors.deepOrange,
                                                size: 22),
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  'Mistake Bank (${_mistakeQuestions.length})',
                                                  style: AppDesign.sectionTitle(
                                                          isDark)
                                                      .copyWith(fontSize: 14.5),
                                                ),
                                                const Text(
                                                  'Review and master your weak questions',
                                                  style: TextStyle(
                                                      fontSize: 11,
                                                      color: AppDesign
                                                          .textSecondary),
                                                ),
                                              ],
                                            ),
                                          ),
                                          if (_mistakeQuestions.isNotEmpty)
                                            ElevatedButton.icon(
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor:
                                                    Colors.deepOrange,
                                                foregroundColor: Colors.white,
                                                visualDensity:
                                                    VisualDensity.compact,
                                                shape: RoundedRectangleBorder(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            14)),
                                              ),
                                              icon: const Icon(
                                                  Icons.refresh_rounded,
                                                  size: 16),
                                              label: const Text('Revise All',
                                                  style: TextStyle(
                                                      fontWeight:
                                                          FontWeight.bold)),
                                              onPressed: () {
                                                _showStartPracticeQuiz(
                                                  customQuestions:
                                                      _mistakeQuestions,
                                                  titlePrefix:
                                                      'Mistakes Revision',
                                                );
                                              },
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  if (_mistakeQuestions.isEmpty)
                                    Container(
                                      margin: const EdgeInsets.symmetric(
                                          horizontal: 14),
                                      padding: const EdgeInsets.all(24),
                                      decoration:
                                          AppDesign.cardDecoration(isDark),
                                      child: const Center(
                                        child: Column(
                                          children: [
                                            Icon(
                                                Icons
                                                    .check_circle_outline_rounded,
                                                size: 48,
                                                color: Color(0xFF10B981)),
                                            SizedBox(height: 8),
                                            Text(
                                                'Great job! No mistakes recorded.',
                                                style: TextStyle(
                                                    fontWeight:
                                                        FontWeight.bold)),
                                            SizedBox(height: 4),
                                            Text(
                                              'Questions you answer incorrectly will appear here for targeted revision.',
                                              textAlign: TextAlign.center,
                                              style: TextStyle(
                                                  fontSize: 12,
                                                  color:
                                                      AppDesign.textSecondary),
                                            ),
                                          ],
                                        ),
                                      ),
                                    )
                                  else
                                    ListView.builder(
                                      shrinkWrap: true,
                                      physics:
                                          const NeverScrollableScrollPhysics(),
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 14),
                                      itemCount: _mistakeQuestions.length,
                                      itemBuilder: (ctx, idx) {
                                        final q = _mistakeQuestions[idx];
                                        return Container(
                                          margin:
                                              const EdgeInsets.only(bottom: 10),
                                          decoration: AppDesign.cardDecoration(
                                              isDark,
                                              radius: 16),
                                          child: Theme(
                                            data: Theme.of(ctx).copyWith(
                                                dividerColor:
                                                    Colors.transparent),
                                            child: ExpansionTile(
                                              leading: CircleAvatar(
                                                backgroundColor: Colors.red
                                                    .withOpacity(0.12),
                                                child: Text('${idx + 1}',
                                                    style: const TextStyle(
                                                        color: Colors.red,
                                                        fontWeight:
                                                            FontWeight.bold)),
                                              ),
                                              title: Text(q.questionText,
                                                  style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      fontSize: 13)),
                                              subtitle: Text(
                                                  'Subject: ${q.subject}',
                                                  style: const TextStyle(
                                                      fontSize: 11,
                                                      color: AppDesign
                                                          .textSecondary)),
                                              children: [
                                                Padding(
                                                  padding:
                                                      const EdgeInsets.fromLTRB(
                                                          14, 0, 14, 14),
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      ...q.options
                                                          .asMap()
                                                          .entries
                                                          .map((e) {
                                                        final isCorrect = e
                                                                .key ==
                                                            q.correctOptionIndex;
                                                        return Padding(
                                                          padding:
                                                              const EdgeInsets
                                                                  .symmetric(
                                                                  vertical: 2),
                                                          child: Row(
                                                            children: [
                                                              Icon(
                                                                isCorrect
                                                                    ? Icons
                                                                        .check_circle
                                                                    : Icons
                                                                        .radio_button_unchecked,
                                                                size: 16,
                                                                color: isCorrect
                                                                    ? Colors
                                                                        .green
                                                                    : Colors
                                                                        .grey,
                                                              ),
                                                              const SizedBox(
                                                                  width: 6),
                                                              Expanded(
                                                                child: Text(
                                                                  e.value,
                                                                  style:
                                                                      TextStyle(
                                                                    fontWeight: isCorrect
                                                                        ? FontWeight
                                                                            .bold
                                                                        : FontWeight
                                                                            .normal,
                                                                    color: isCorrect
                                                                        ? (isDark
                                                                            ? Colors.greenAccent
                                                                            : Colors.green.shade800)
                                                                        : null,
                                                                    fontSize:
                                                                        12,
                                                                  ),
                                                                ),
                                                              ),
                                                            ],
                                                          ),
                                                        );
                                                      }),
                                                      if (q.explanation
                                                          .isNotEmpty) ...[
                                                        const SizedBox(
                                                            height: 8),
                                                        Container(
                                                          width:
                                                              double.infinity,
                                                          padding:
                                                              const EdgeInsets
                                                                  .all(10),
                                                          decoration:
                                                              BoxDecoration(
                                                            color: AppDesign
                                                                .primary
                                                                .withOpacity(
                                                                    0.08),
                                                            borderRadius:
                                                                BorderRadius
                                                                    .circular(
                                                                        10),
                                                          ),
                                                          child: Text(
                                                            '💡 Explanation: ${q.explanation}',
                                                            style: TextStyle(
                                                              fontSize: 11.5,
                                                              color: isDark
                                                                  ? const Color(
                                                                      0xFFC4B5FD)
                                                                  : AppDesign
                                                                      .primary,
                                                            ),
                                                          ),
                                                        ),
                                                      ],
                                                    ],
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSegmentedPillTab({
    required int index,
    required int activeIndex,
    required IconData icon,
    required String label,
    required bool isDark,
  }) {
    final isSelected = activeIndex == index;
    return InkWell(
      onTap: () => _eduTabController.animateTo(index),
      borderRadius: BorderRadius.circular(22),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
        decoration: BoxDecoration(
          gradient: isSelected
              ? const LinearGradient(
                  colors: [Color(0xFF5B3DF5), Color(0xFF7C3AED)],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                )
              : null,
          color:
              isSelected ? null : (isDark ? AppDesign.cardDark : Colors.white),
          borderRadius: BorderRadius.circular(22),
          border: isSelected
              ? null
              : Border.all(
                  color: isDark ? Colors.white10 : AppDesign.borderLight),
          boxShadow: [
            BoxShadow(
              color: isSelected
                  ? AppDesign.primary.withOpacity(0.28)
                  : Colors.black.withOpacity(0.04),
              blurRadius: isSelected ? 8 : 5,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: isSelected
                  ? Colors.white
                  : (isDark ? Colors.white70 : const Color(0xFF334155)),
            ),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: isSelected
                      ? Colors.white
                      : (isDark ? Colors.white70 : const Color(0xFF334155)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeroIllustration() {
    return SizedBox(
      width: 102,
      height: 92,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          Positioned(
            right: 6,
            bottom: 4,
            child: Container(
              width: 78,
              height: 54,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.14),
                borderRadius: BorderRadius.circular(18),
              ),
            ),
          ),
          // Lightbulb glow
          Positioned(
            left: 2,
            top: 4,
            child: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: const Color(0xFFFDE047).withOpacity(0.25),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.lightbulb_rounded,
                  color: Color(0xFFFDE047), size: 22),
            ),
          ),
          // Bottom orange book
          Positioned(
            right: 6,
            bottom: 4,
            child: Container(
              width: 68,
              height: 18,
              decoration: BoxDecoration(
                color: const Color(0xFFF97316),
                borderRadius: BorderRadius.circular(5),
                border:
                    Border.all(color: Colors.white.withOpacity(0.4), width: 1),
              ),
            ),
          ),
          // Middle blue book
          Positioned(
            right: 10,
            bottom: 20,
            child: Container(
              width: 64,
              height: 16,
              decoration: BoxDecoration(
                color: const Color(0xFF38BDF8),
                borderRadius: BorderRadius.circular(5),
                border:
                    Border.all(color: Colors.white.withOpacity(0.45), width: 1),
              ),
            ),
          ),
          // Graduation cap on top
          const Positioned(
            right: 14,
            top: 4,
            child: Icon(Icons.school_rounded, color: Colors.white, size: 48),
          ),
        ],
      ),
    );
  }

  void _showCategoryFilterSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Filter & Sort Categories',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('All Categories'),
                    selected: _categoryFilterMode == 'all',
                    onSelected: (_) {
                      setState(() => _categoryFilterMode = 'all');
                      Navigator.pop(ctx);
                    },
                  ),
                  ChoiceChip(
                    label: const Text('Has PDFs / Files'),
                    selected: _categoryFilterMode == 'has_pdfs',
                    onSelected: (_) {
                      setState(() => _categoryFilterMode = 'has_pdfs');
                      Navigator.pop(ctx);
                    },
                  ),
                  ChoiceChip(
                    label: const Text('Has Quizzes'),
                    selected: _categoryFilterMode == 'has_quizzes',
                    onSelected: (_) {
                      setState(() => _categoryFilterMode = 'has_quizzes');
                      Navigator.pop(ctx);
                    },
                  ),
                  ChoiceChip(
                    label: const Text('Sort A → Z'),
                    selected: _categoryFilterMode == 'az',
                    onSelected: (_) {
                      setState(() => _categoryFilterMode = 'az');
                      Navigator.pop(ctx);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ListTile(
                dense: true,
                leading: const Icon(Icons.grid_view_rounded,
                    color: AppDesign.primary),
                title: const Text('Manage All Categories & Subcategories',
                    style: TextStyle(fontWeight: FontWeight.w600)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const CategoriesScreen()),
                  ).then((_) => _loadAllStudyData());
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMoreCategoriesTile(bool isDark) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const CategoriesScreen()),
        ).then((_) => _loadAllStudyData());
      },
      child: Container(
        padding: const EdgeInsets.fromLTRB(9, 9, 7, 8),
        decoration: BoxDecoration(
          color: isDark ? AppDesign.cardDark : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isDark ? Colors.white12 : AppDesign.borderLight,
            width: 0.9,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: AppDesign.primary.withOpacity(0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.grid_view_rounded,
                  size: 17, color: AppDesign.primary),
            ),
            Text(
              'More\nCategories',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppDesign.cardTitle(isDark)
                  .copyWith(fontSize: 10.5, height: 1.15),
            ),
            const Align(
              alignment: Alignment.centerRight,
              child: Icon(Icons.chevron_right_rounded,
                  size: 14, color: AppDesign.primary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickActionSquare({
    required IconData icon,
    required String label,
    required Color bgColor,
    required Color iconColor,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return Container(
      width: 78,
      margin: const EdgeInsets.only(right: 8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          decoration: BoxDecoration(
            color: isDark ? AppDesign.cardDark : bgColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isDark
                  ? iconColor.withOpacity(0.28)
                  : iconColor.withOpacity(0.14),
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: iconColor.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 18, color: iconColor),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 9.8,
                  height: 1.1,
                  fontWeight: FontWeight.w700,
                  color: isDark ? Colors.white : const Color(0xFF1E293B),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static const List<Color> _subPalette = [
    Color(0xFFE11D48),
    Color(0xFF059669),
    Color(0xFF4F46E5),
    Color(0xFFD97706),
    Color(0xFF0284C7),
    Color(0xFF7C3AED),
  ];

  Widget _buildGridCategoryTile({
    required Category cat,
    required List<Category> subs,
    required int colorIndex,
    required bool isSelected,
    required SettingsProvider settings,
    required bool isDark,
  }) {
    final pastel =
        _categoryPastelThemes[colorIndex % _categoryPastelThemes.length];
    final topicCount = subs.length;

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () {
        if (isSelected) {
          Navigator.push(
            context,
            MaterialPageRoute(
                builder: (_) => CategoryDetailScreen(category: cat)),
          ).then((_) => _loadAllStudyData());
        } else {
          setState(() => _selectedCategoryId = cat.id);
        }
      },
      onLongPress:
          settings.canEdit ? () => _showRenameCategoryDialog(cat) : null,
      child: Container(
        key: ValueKey(cat.id ?? cat.title),
        padding: const EdgeInsets.fromLTRB(8, 8, 6, 7),
        decoration: BoxDecoration(
          gradient: isDark
              ? LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color.lerp(const Color(0xFF141D33), pastel.accent,
                            isSelected ? 0.30 : 0.20) ??
                        const Color(0xFF141D33),
                    const Color(0xFF111A30),
                  ],
                )
              : LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    pastel.bg,
                    Color.lerp(pastel.bg, pastel.accent, 0.08) ?? pastel.bg,
                  ],
                ),
          borderRadius: BorderRadius.circular(AppDesign.innerRadius),
          border: Border.all(
            color: isSelected
                ? pastel.accent
                : (isDark
                    ? AppDesign.brightenForDark(pastel.accent, true, 0.36)
                        .withOpacity(0.36)
                    : pastel.accent.withOpacity(0.16)),
            width: isSelected ? 1.5 : 0.9,
          ),
          boxShadow: isDark
              ? null
              : [
                  BoxShadow(
                    color: isSelected
                        ? pastel.accent.withOpacity(0.16)
                        : pastel.accent.withOpacity(0.06),
                    blurRadius: isSelected ? 8 : 6,
                    offset: const Offset(0, 2),
                  ),
                ],
        ),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                CategoryVisualBadge(
                  category: cat,
                  size: 30,
                  borderRadius: 9,
                ),
                Text(
                  cat.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppDesign.cardTitle(isDark).copyWith(
                    fontSize: 10.4,
                    height: 1.15,
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '$topicCount Subcategories',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 8.2,
                          fontWeight: FontWeight.w600,
                          color:
                              isDark ? Colors.white60 : AppDesign.textSecondary,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 13,
                      color: pastel.accent,
                    ),
                  ],
                ),
              ],
            ),
            if (settings.canEdit || settings.canDelete)
              Positioned(
                top: -8,
                right: -8,
                child: PopupMenuButton<String>(
                  icon: Icon(Icons.more_horiz,
                      size: 14, color: Colors.grey.shade500),
                  padding: EdgeInsets.zero,
                  onSelected: (val) {
                    if (val == 'edit') {
                      _showRenameCategoryDialog(cat);
                    } else if (val == 'open') {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) =>
                                CategoryDetailScreen(category: cat)),
                      ).then((_) => _loadAllStudyData());
                    } else if (val == 'delete') {
                      _confirmDeleteCategory(cat);
                    }
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                        value: 'open', child: Text('Open Folder')),
                    if (settings.canEdit)
                      const PopupMenuItem(
                          value: 'edit', child: Text('Edit Category')),
                    if (settings.canDelete)
                      const PopupMenuItem(
                        value: 'delete',
                        child: Text('Delete Category',
                            style: TextStyle(color: Colors.red)),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSelectedCategoryPanel({
    required Category cat,
    required List<Category> subcategories,
    required SettingsProvider settings,
    required bool isDark,
  }) {
    final catKey = cat.title.trim().toLowerCase();
    final mergedIds =
        _catIdsByTitle[catKey] ?? (cat.id != null ? [cat.id!] : <int>[]);
    int totalPdfs = 0;
    int totalQuestions = 0;
    for (final id in mergedIds) {
      final st = _categoryStats[id];
      if (st != null) {
        totalPdfs += st.pdfCount;
        totalQuestions += st.questionCount;
      }
    }

    final catQuestions = _allQuestions.where((q) {
      if (q.categoryId != null && mergedIds.contains(q.categoryId)) return true;
      final qSub = q.subject.trim().toLowerCase();
      if (qSub == catKey) return true;
      return subcategories.any(
          (s) => s.id == q.categoryId || s.title.trim().toLowerCase() == qSub);
    }).toList();

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(14),
      decoration: AppDesign.cardDecoration(isDark),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Selected Category Header Row
          Row(
            children: [
              InkWell(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => CategoryDetailScreen(category: cat)),
                  ).then((_) => _loadAllStudyData());
                },
                borderRadius: BorderRadius.circular(12),
                child: CategoryVisualBadge(
                  category: cat,
                  size: 44,
                  borderRadius: 12,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: InkWell(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => CategoryDetailScreen(category: cat)),
                    ).then((_) => _loadAllStudyData());
                  },
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        cat.title,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 13.2),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        totalPdfs > 0 || totalQuestions > 0
                            ? 'Select a subcategory • $totalPdfs Files • $totalQuestions Qs'
                            : 'Select a subcategory to start',
                        style: TextStyle(
                            fontSize: 9.8,
                            color: AppDesign.subtitleColor(isDark)),
                      ),
                    ],
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppDesign.primary.withOpacity(isDark ? 0.28 : 0.10),
                  borderRadius: BorderRadius.circular(14),
                  border: isDark
                      ? Border.all(
                          color: AppDesign.primaryTextDark.withOpacity(0.35))
                      : null,
                ),
                child: Text(
                  '${subcategories.length} Total',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: AppDesign.accentFor(isDark),
                  ),
                ),
              ),
              if (settings.canEdit ||
                  settings.canManageFolders ||
                  settings.canManageFiles ||
                  settings.canDelete)
                PopupMenuButton<String>(
                  icon:
                      const Icon(Icons.more_vert, size: 19, color: Colors.grey),
                  onSelected: (val) {
                    if (val == 'edit') {
                      _showRenameCategoryDialog(cat);
                    } else if (val == 'open') {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) =>
                                CategoryDetailScreen(category: cat)),
                      ).then((_) => _loadAllStudyData());
                    } else if (val == 'add_sub') {
                      _showAddSubcategoryDialog(cat);
                    } else if (val == 'import_pdf') {
                      _importPdfIntoCategory(cat);
                    } else if (val == 'delete') {
                      _confirmDeleteCategory(cat);
                    }
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                        value: 'open', child: Text('Open Category Folder')),
                    if (settings.canEdit)
                      const PopupMenuItem(
                          value: 'edit',
                          child: Text('Edit Category (Name / Icon / Image)')),
                    if (settings.canManageFolders)
                      const PopupMenuItem(
                          value: 'add_sub', child: Text('Add Subcategory')),
                    if (settings.canManageFiles)
                      const PopupMenuItem(
                          value: 'import_pdf',
                          child: Text('Import Multiple PDFs')),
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
          const SizedBox(height: 10),

          // Quick Category Actions Ribbon
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                if (settings.canManageFolders) ...[
                  _buildCompactPanelChip(
                    icon: Icons.create_new_folder_outlined,
                    label: '+ Subcategory',
                    color: AppDesign.primary,
                    onTap: () => _showAddSubcategoryDialog(cat),
                  ),
                  const SizedBox(width: 6),
                ],
                if (settings.canManageFiles) ...[
                  _buildCompactPanelChip(
                    icon: Icons.upload_file_outlined,
                    label: 'Import PDFs',
                    color: AppDesign.greenAccent,
                    onTap: () => _importPdfIntoCategory(cat),
                  ),
                  const SizedBox(width: 6),
                ],
                if (settings.isAiEnabled &&
                    settings.isAiQuizEnabled &&
                    settings.canEdit) ...[
                  _buildCompactPanelChip(
                    icon: Icons.auto_awesome,
                    label: 'AI Quiz',
                    color: AppDesign.primaryLight,
                    onTap: () {
                      showDialog(
                        context: context,
                        builder: (_) => AiQuizModal(
                          initialCategory: cat.title,
                          initialCategoryId: cat.id,
                          examId: cat.examId,
                          onGenerated: _loadAllStudyData,
                        ),
                      );
                    },
                  ),
                  const SizedBox(width: 6),
                ],
                if (settings.canManageFiles) ...[
                  _buildCompactPanelChip(
                    icon: Icons.table_chart_outlined,
                    label: 'Import CSV',
                    color: AppDesign.orangeAccent,
                    onTap: () {
                      showDialog(
                        context: context,
                        builder: (_) => ImportQuestionsDialog(
                          initialCategory: cat.title,
                          initialCategoryId: cat.id,
                          examId: cat.examId,
                          onImported: _loadAllStudyData,
                        ),
                      );
                    },
                  ),
                  const SizedBox(width: 6),
                ],
                _buildCompactPanelChip(
                  icon: Icons.folder_open_rounded,
                  label: 'Open Folder',
                  color: AppDesign.blueAccent,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => CategoryDetailScreen(category: cat)),
                    ).then((_) => _loadAllStudyData());
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Subcategory Rows (Matches list in reference image)
          if (subcategories.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
              decoration: BoxDecoration(
                color:
                    isDark ? const Color(0xFF0F172A) : const Color(0xFFF6F5FF),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isDark ? Colors.white10 : const Color(0xFFE2E8F0),
                ),
              ),
              child: Row(
                children: [
                  Icon(Icons.folder_open_outlined,
                      size: 20, color: AppDesign.subtitleColor(isDark)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'No subcategories yet. Add one or open folder to view PDFs.',
                      style: TextStyle(
                          fontSize: 12, color: AppDesign.subtitleColor(isDark)),
                    ),
                  ),
                  if (settings.canManageFolders)
                    TextButton(
                      style: TextButton.styleFrom(
                        foregroundColor: AppDesign.accentFor(isDark),
                      ),
                      onPressed: () => _showAddSubcategoryDialog(cat),
                      child: const Text('+ Add',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                ],
              ),
            )
          else
            Column(
              children: subcategories.asMap().entries.map((entry) {
                final idx = entry.key;
                final sub = entry.value;
                final subStats =
                    _categoryStats[sub.id] ?? const CategoryStats();
                final nestedSubs =
                    _nestedSubcategoriesMap[sub.id] ?? const <Category>[];
                final isSubExpanded =
                    sub.id != null && _expandedSubcategoryIds.contains(sub.id);
                final subColor = sub.color.isNotEmpty && sub.color != cat.color
                    ? parseCategoryColor(sub.color)
                    : _subPalette[idx % _subPalette.length];

                final countLabel = subStats.questionCount > 0
                    ? '${subStats.questionCount} Questions'
                    : (subStats.pdfCount > 0
                        ? '${subStats.pdfCount} Files'
                        : '${nestedSubs.length} Topics');

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    InkWell(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => CategoryDetailScreen(
                              category: sub,
                              breadcrumbPath: [cat, sub],
                            ),
                          ),
                        ).then((_) => _loadAllStudyData());
                      },
                      onLongPress: settings.canEdit
                          ? () => _showRenameCategoryDialog(sub)
                          : null,
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 10),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF0F172A)
                              : const Color(0xFFF6F5FF),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isDark
                                ? Colors.white10
                                : const Color(0xFFEFF3FB),
                          ),
                        ),
                        child: Row(
                          children: [
                            CategoryVisualBadge(
                              category: sub,
                              size: 36,
                              circular: true,
                              overrideColor: subColor,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    sub.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12.0,
                                      color: isDark
                                          ? Colors.white
                                          : const Color(0xFF1E293B),
                                    ),
                                  ),
                                  if (subStats.pdfCount > 0 ||
                                      nestedSubs.isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      [
                                        if (nestedSubs.isNotEmpty)
                                          '${nestedSubs.length} subtopics',
                                        if (subStats.pdfCount > 0)
                                          '${subStats.pdfCount} PDFs',
                                      ].join(' • '),
                                      style: const TextStyle(
                                          fontSize: 9.5, color: Colors.grey),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            if (nestedSubs.isNotEmpty && sub.id != null) ...[
                              InkWell(
                                onTap: () {
                                  setState(() {
                                    if (isSubExpanded) {
                                      _expandedSubcategoryIds.remove(sub.id!);
                                    } else {
                                      _expandedSubcategoryIds.add(sub.id!);
                                    }
                                  });
                                },
                                borderRadius: BorderRadius.circular(10),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 6, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: AppDesign.primary.withOpacity(0.10),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(
                                    isSubExpanded
                                        ? Icons.expand_less
                                        : Icons.expand_more,
                                    size: 16,
                                    color: AppDesign.primary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                            ],
                            Text(
                              countLabel,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: isDark
                                    ? Colors.white70
                                    : const Color(0xFF475569),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                color: isDark ? Colors.white10 : Colors.white,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: isDark
                                      ? Colors.white12
                                      : const Color(0xFFE2E8F0),
                                ),
                              ),
                              child: Icon(
                                Icons.chevron_right_rounded,
                                size: 16,
                                color:
                                    isDark ? Colors.white70 : AppDesign.primary,
                              ),
                            ),
                            if (settings.canEdit ||
                                settings.canManageFolders ||
                                settings.canDelete)
                              PopupMenuButton<String>(
                                icon: Icon(Icons.more_vert,
                                    size: 16, color: Colors.grey.shade500),
                                padding: EdgeInsets.zero,
                                onSelected: (val) {
                                  if (val == 'edit') {
                                    _showRenameCategoryDialog(sub);
                                  } else if (val == 'add_topic') {
                                    _showAddSubcategoryDialog(sub);
                                  } else if (val == 'delete') {
                                    _confirmDeleteCategory(sub,
                                        isSubcategory: true);
                                  }
                                },
                                itemBuilder: (_) => [
                                  if (settings.canEdit)
                                    const PopupMenuItem(
                                        value: 'edit',
                                        child: Text('Edit Subcategory')),
                                  if (settings.canManageFolders)
                                    const PopupMenuItem(
                                        value: 'add_topic',
                                        child: Text('Add Nested Topic')),
                                  if (settings.canDelete)
                                    const PopupMenuItem(
                                      value: 'delete',
                                      child: Text('Delete',
                                          style: TextStyle(color: Colors.red)),
                                    ),
                                ],
                              ),
                          ],
                        ),
                      ),
                    ),
                    if (isSubExpanded && nestedSubs.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(left: 16, bottom: 10),
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: nestedSubs.map((topic) {
                            final tStats = _categoryStats[topic.id] ??
                                const CategoryStats();
                            return InkWell(
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => CategoryDetailScreen(
                                      category: topic,
                                      breadcrumbPath: [cat, sub, topic],
                                    ),
                                  ),
                                ).then((_) => _loadAllStudyData());
                              },
                              borderRadius: BorderRadius.circular(10),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                  color: AppDesign.primary.withOpacity(0.08),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                      color:
                                          AppDesign.primary.withOpacity(0.22)),
                                ),
                                child: Text(
                                  '${topic.title} (${tStats.pdfCount} 📄 • ${tStats.questionCount} Qs)',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: isDark
                                        ? AppDesign.primarySoft
                                        : AppDesign.primaryDeep,
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                  ],
                );
              }).toList(),
            ),

          const SizedBox(height: 6),

          // Full-Width Gradient Start Quiz Button (Matches reference image)
          SizedBox(
            width: double.infinity,
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () {
                if (catQuestions.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                          'No questions in "${cat.title}" yet. Import CSV/Excel or generate with AI!'),
                    ),
                  );
                  return;
                }
                _showStartPracticeQuiz(
                  customQuestions: catQuestions,
                  titlePrefix: cat.title,
                );
              },
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: AppDesign.primaryGradient,
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                  ),
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color: AppDesign.primary.withOpacity(0.32),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Spacer(),
                    Icon(Icons.play_arrow_rounded,
                        color: Colors.white, size: 22),
                    SizedBox(width: 6),
                    Text(
                      'Start Quiz',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 13.2,
                      ),
                    ),
                    Spacer(),
                    Icon(Icons.arrow_forward_rounded,
                        color: Colors.white, size: 18),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompactPanelChip({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fg = AppDesign.brightenForDark(color, isDark, 0.42);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: color.withOpacity(isDark ? 0.22 : 0.10),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: fg.withOpacity(isDark ? 0.48 : 0.28)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                  fontSize: 11, fontWeight: FontWeight.bold, color: fg),
            ),
          ],
        ),
      ),
    );
  }
}
