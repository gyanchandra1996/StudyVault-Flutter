import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/share_service.dart';
import '../models/category.dart';
import '../models/pdf_document.dart';
import '../models/question.dart';
import '../models/quiz_result.dart';
import '../database/category_repo.dart';
import '../database/pdf_repo.dart';
import '../database/quiz_repo.dart';
import '../providers/settings_provider.dart';
import '../providers/study_provider.dart';
import '../services/pdf_storage_service.dart';
import '../theme/app_design.dart';
import '../widgets/ai_quiz_modal.dart';
import '../widgets/ai_notes_generator_modal.dart';
import '../widgets/question_modal.dart';
import '../widgets/import_questions_dialog.dart';
import '../widgets/category_visual_picker.dart';
import 'pdf_reader_screen.dart';
import 'quiz_runner_screen.dart';
import 'quiz_scorecard_screen.dart';

class CategoryDetailScreen extends StatefulWidget {
  final Category category;
  final List<Category> breadcrumbPath;

  const CategoryDetailScreen({
    super.key,
    required this.category,
    this.breadcrumbPath = const [],
  });

  @override
  State<CategoryDetailScreen> createState() => _CategoryDetailScreenState();
}

class _CategoryDetailScreenState extends State<CategoryDetailScreen> {
  final CategoryRepo _catRepo = CategoryRepo();
  final PdfRepo _pdfRepo = PdfRepo();
  final QuizRepo _quizRepo = QuizRepo();

  List<Category> _subcategories = [];
  Map<int, CategoryStats> _allStats = {};
  List<PdfDocument> _pdfs = [];
  List<QuizQuestion> _questions = [];
  List<QuizResult> _quizzes = [];
  bool _isLoading = true;
  bool _hasLoadedOnce = false;
  bool _showAllQuestions = false;

  @override
  void initState() {
    super.initState();
    _loadData(showLoading: true);
  }

  Future<void> _loadData({bool showLoading = false}) async {
    if (showLoading || !_hasLoadedOnce) {
      setState(() => _isLoading = true);
    }
    final subs = await _catRepo.getSubcategories(widget.category.id!);
    final pdfDocs = await _pdfRepo.getPdfsByCategory(widget.category.id!);
    final statsMap = await _catRepo.getAllCategoryStats();
    final catQuestions = await _quizRepo.getQuestionsByCategory(
      widget.category.id!,
      recursive: true,
    );

    final descendantIds =
        await _catRepo.getAllDescendantIds(widget.category.id!);
    final allQuizzes = await _quizRepo.getAllResults();
    final catQuizzes = allQuizzes
        .where((r) =>
            (r.categoryId != null && descendantIds.contains(r.categoryId)) ||
            (r.categoryId == null &&
                r.displayCategory.toLowerCase() ==
                    widget.category.title.toLowerCase()))
        .toList();

    if (!mounted) return;
    setState(() {
      _subcategories = subs;
      _allStats = statsMap;
      _pdfs = pdfDocs;
      _questions = catQuestions;
      _quizzes = catQuizzes;
      _isLoading = false;
      _hasLoadedOnce = true;
    });
  }

  Future<void> _addPdf() async {
    final pdfs = await PdfStorageService.pickAndSaveMultiplePdfs(
      categoryId: widget.category.id,
      examId: widget.category.examId,
    );
    if (pdfs.isNotEmpty) {
      for (final pdf in pdfs) {
        await _pdfRepo.insertPdf(pdf);
      }
      await _loadData();
      if (mounted) {
        Provider.of<StudyProvider>(context, listen: false).refreshRecentPdfs();
        final msg = pdfs.length == 1
            ? '✓ Imported "${pdfs.first.title}"'
            : '✓ Imported ${pdfs.length} PDF files into ${widget.category.title}';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg)),
        );
      }
    }
  }

  void _showAddSubcategoryDialog() {
    showCategoryEditorDialog(
      context: context,
      parentTitle: widget.category.title,
      parentId: widget.category.id,
      examId: widget.category.examId,
      onSave: (newCat) async {
        await _catRepo.insertCategory(newCat);
        await _loadData();
        if (mounted) {
          final study = Provider.of<StudyProvider>(context, listen: false);
          await study.loadCategoriesForSelectedExam();
          await study.refreshRecentPdfs();
        }
      },
    );
  }

  void _showActionSheet() {
    final settings = Provider.of<SettingsProvider>(context, listen: false);
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (settings.canManageFolders)
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: AppDesign.purpleBg,
                    child:
                        Icon(Icons.create_new_folder, color: AppDesign.primary),
                  ),
                  title: const Text('New Subcategory / Topic',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: const Text(
                      'Create a nested topic (e.g. Stack, Queue, Linked List)'),
                  onTap: () {
                    Navigator.pop(ctx);
                    _showAddSubcategoryDialog();
                  },
                ),
              if (settings.canManageFiles) ...[
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFFF0FDF4),
                    child:
                        Icon(Icons.table_chart, color: AppDesign.greenAccent),
                  ),
                  title: const Text('Import CSV Quiz / Questions',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: const Text(
                      'Import questions from CSV file directly into this category'),
                  onTap: () {
                    Navigator.pop(ctx);
                    showDialog(
                      context: context,
                      builder: (_) => ImportQuestionsDialog(
                        initialCategory: widget.category.title,
                        initialCategoryId: widget.category.id,
                        examId: widget.category.examId,
                        onImported: _loadData,
                      ),
                    );
                  },
                ),
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFFFEF2F2),
                    child: Icon(Icons.upload_file, color: Colors.red),
                  ),
                  title: const Text('Import PDF Notes',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle:
                      const Text('Add PDF document directly to this folder'),
                  onTap: () {
                    Navigator.pop(ctx);
                    _addPdf();
                  },
                ),
              ],
              if (settings.canEdit)
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFFEFF6FF),
                    child: Icon(Icons.add_task, color: AppDesign.primary),
                  ),
                  title: const Text('Add Question to Bank',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle:
                      const Text('Create a manual question for this category'),
                  onTap: () {
                    Navigator.pop(ctx);
                    showDialog(
                      context: context,
                      builder: (_) => QuestionModal(
                        initialCategory: widget.category.title,
                        initialCategoryId: widget.category.id,
                        examId: widget.category.examId,
                        onSaved: _loadData,
                      ),
                    );
                  },
                ),
              if (settings.isAiEnabled &&
                  settings.isAiPdfNotesEnabled &&
                  settings.canManageFiles)
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFFF3E8FF),
                    child:
                        Icon(Icons.auto_awesome, color: AppDesign.primaryLight),
                  ),
                  title: const Text('Generate AI PDF Notes',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: const Text(
                      'AI writes structured notes and saves directly as PDF'),
                  onTap: () {
                    Navigator.pop(ctx);
                    showDialog(
                      context: context,
                      builder: (_) => AiNotesGeneratorModal(
                        initialTopic: widget.category.title,
                        onGenerated: _loadData,
                      ),
                    );
                  },
                ),
              if (settings.isAiEnabled &&
                  settings.isAiQuizEnabled &&
                  settings.canEdit)
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFFF0FDF4),
                    child: Icon(Icons.quiz, color: Colors.green),
                  ),
                  title: const Text('Create AI Quiz',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: const Text('Generate MCQs and test your knowledge'),
                  onTap: () {
                    Navigator.pop(ctx);
                    showDialog(
                      context: context,
                      builder: (_) => AiQuizModal(
                        initialCategory: widget.category.title,
                        initialCategoryId: widget.category.id,
                        examId: widget.category.examId,
                        onGenerated: _loadData,
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _showRenameCategoryDialog(Category cat) {
    showCategoryEditorDialog(
      context: context,
      existing: cat,
      onSave: (updated) async {
        await _catRepo.updateCategory(updated);
        await _loadData();
        if (mounted) {
          Provider.of<StudyProvider>(context, listen: false)
              .loadCategoriesForSelectedExam();
        }
      },
    );
  }

  void _deletePdf(PdfDocument pdf) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Move PDF to Recycle Bin?'),
        content: Text(
            'Move "${pdf.title}" to Recycle Bin? You can restore it later.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Move to Bin'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    await _pdfRepo.deletePdf(pdf.id!);
    if (mounted) {
      final study = Provider.of<StudyProvider>(context, listen: false);
      study.refreshRecentPdfs();
      study.notifyDataChanged();
    }
    _loadData();
  }

  Future<void> _confirmDeleteSubcategory(Category sub) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Subfolder?'),
        content: Text(
            'Delete "${sub.title}" and its nested folders? Any PDFs inside will move safely to Recycle Bin.'),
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
    if (confirm == true && sub.id != null) {
      await _catRepo.deleteCategory(sub.id!);
      if (mounted) {
        final study = Provider.of<StudyProvider>(context, listen: false);
        await study.loadCategoriesForSelectedExam();
        study.refreshRecentPdfs();
        study.notifyDataChanged();
      }
      _loadData();
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<SettingsProvider>(context);
    final showDelete = settings.canDelete;
    final isGrid = settings.isCategoryGridView;

    final fullBreadcrumb = widget.breadcrumbPath.isEmpty
        ? [widget.category]
        : widget.breadcrumbPath;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.category.title),
        actions: [
          IconButton(
            icon: Icon(isGrid ? Icons.view_list : Icons.grid_view),
            tooltip: isGrid ? 'Switch to List View' : 'Switch to Grid View',
            onPressed: () => settings.toggleCategoryViewMode(),
          ),
        ],
      ),
      floatingActionButton: settings.canCreateContent
          ? FloatingActionButton.extended(
              backgroundColor: const Color(0xFF5B3DF5),
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add),
              label: const Text('Add Content'),
              onPressed: _showActionSheet,
            )
          : null,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadData,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // Breadcrumb Navigation Bar
                  if (fullBreadcrumb.length > 1) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: Theme.of(context).brightness == Brightness.dark
                            ? AppDesign.cardDark
                            : Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            const Icon(Icons.home,
                                size: 16, color: AppDesign.primary),
                            const SizedBox(width: 4),
                            ...fullBreadcrumb.asMap().entries.map((entry) {
                              final idx = entry.key;
                              final cat = entry.value;
                              final isLast = idx == fullBreadcrumb.length - 1;

                              return Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (idx > 0)
                                    const Padding(
                                      padding:
                                          EdgeInsets.symmetric(horizontal: 4),
                                      child: Icon(Icons.chevron_right,
                                          size: 14, color: Colors.grey),
                                    ),
                                  InkWell(
                                    onTap: isLast
                                        ? null
                                        : () {
                                            final stepsBack =
                                                (fullBreadcrumb.length - 1) -
                                                    idx;
                                            for (int i = 0;
                                                i < stepsBack &&
                                                    Navigator.canPop(context);
                                                i++) {
                                              Navigator.pop(context);
                                            }
                                          },
                                    child: Text(
                                      cat.title,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: isLast
                                            ? FontWeight.bold
                                            : FontWeight.w500,
                                        decoration: isLast
                                            ? null
                                            : TextDecoration.underline,
                                        color: isLast
                                            ? AppDesign.primary
                                            : (Theme.of(context).brightness ==
                                                    Brightness.dark
                                                ? Colors.white70
                                                : Colors.grey.shade700),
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
                    const SizedBox(height: 16),
                  ],

                  // Subfolders Section
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.folder_copy_outlined,
                              color: AppDesign.primary, size: 18),
                          const SizedBox(width: 6),
                          Text(
                            Localizations.localeOf(context).languageCode == 'hi'
                                ? 'उप-विषय / फ़ोल्डर (${_subcategories.length})'
                                : 'Subtopics / Folders (${_subcategories.length})',
                            style: const TextStyle(
                                fontSize: 13.2, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      if (settings.canManageFolders)
                        TextButton.icon(
                          icon: const Icon(Icons.create_new_folder, size: 16),
                          label: Text(
                              Localizations.localeOf(context).languageCode ==
                                      'hi'
                                  ? 'नया विषय'
                                  : 'New Topic',
                              style: const TextStyle(fontSize: 12)),
                          onPressed: _showAddSubcategoryDialog,
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (_subcategories.isEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          vertical: 16, horizontal: 12),
                      decoration: AppDesign.innerBoxDecoration(
                          Theme.of(context).brightness == Brightness.dark),
                      child: Row(
                        children: [
                          const Icon(Icons.info_outline,
                              size: 18, color: Colors.grey),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              Localizations.localeOf(context).languageCode ==
                                      'hi'
                                  ? 'यहाँ कोई सब-फ़ोल्डर नहीं है। विषय के अनुसार व्यवस्थित करने के लिए "+ नया विषय" दबाएं।'
                                  : 'No subfolders here. Tap "+ New Topic" to organize by topic (e.g. Data Structures).',
                              style: const TextStyle(
                                  fontSize: 12, color: Colors.grey),
                            ),
                          ),
                        ],
                      ),
                    )
                  else if (isGrid)
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                        childAspectRatio: 1.32,
                      ),
                      itemCount: _subcategories.length,
                      itemBuilder: (ctx, idx) {
                        final sub = _subcategories[idx];
                        final stats =
                            _allStats[sub.id] ?? const CategoryStats();
                        return _buildFolderGridCard(
                            sub, stats, fullBreadcrumb, settings);
                      },
                    )
                  else
                    ..._subcategories.map((sub) {
                      final stats = _allStats[sub.id] ?? const CategoryStats();
                      return _buildFolderListTile(
                          sub, stats, fullBreadcrumb, settings);
                    }),
                  const SizedBox(height: 24),

                  // Study Notes & PDFs Section
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.picture_as_pdf,
                              color: Colors.red, size: 18),
                          const SizedBox(width: 6),
                          Text(
                            'Documents & Notes (${_pdfs.length})',
                            style: const TextStyle(
                                fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      if (settings.canManageFiles)
                        TextButton.icon(
                          icon: const Icon(Icons.upload_file, size: 16),
                          label: const Text('Import PDF',
                              style: TextStyle(fontSize: 12)),
                          onPressed: _addPdf,
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (_pdfs.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(28),
                      alignment: Alignment.center,
                      decoration: AppDesign.innerBoxDecoration(
                          Theme.of(context).brightness == Brightness.dark),
                      child: Column(
                        children: const [
                          Icon(Icons.picture_as_pdf,
                              size: 40, color: Colors.grey),
                          SizedBox(height: 8),
                          Text(
                            'No PDFs in this folder.\nTap "+ Import PDF" to add study materials!',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.grey, fontSize: 13),
                          ),
                        ],
                      ),
                    )
                  else
                    ..._pdfs.map((pdf) {
                      final mbSize =
                          (pdf.fileSize / (1024 * 1024)).toStringAsFixed(1);
                      return Card(
                        elevation: 1,
                        margin: const EdgeInsets.only(bottom: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: BorderSide(color: Colors.grey.shade200),
                        ),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: Colors.red.withOpacity(0.1),
                            child: const Icon(Icons.picture_as_pdf,
                                color: Colors.red),
                          ),
                          title: Text(
                            pdf.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            '${mbSize}MB • Page ${pdf.lastPage}/${pdf.totalPages} ${pdf.isCompleted == 1 ? "• ✓ Completed" : ""}',
                            style: TextStyle(
                              fontSize: 12,
                              color: pdf.isCompleted == 1
                                  ? Colors.green
                                  : Colors.grey,
                            ),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.share_outlined,
                                    size: 20, color: Colors.grey),
                                tooltip: 'Share PDF',
                                onPressed: () {
                                  ShareService.sharePdf(pdf.localPath,
                                      title: pdf.title);
                                },
                              ),
                              if (showDelete)
                                IconButton(
                                  icon: const Icon(Icons.delete_outline,
                                      size: 20, color: Colors.grey),
                                  onPressed: () => _deletePdf(pdf),
                                ),
                            ],
                          ),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => PdfReaderScreen(pdf: pdf),
                              ),
                            ).then((_) => _loadData());
                          },
                        ),
                      );
                    }),
                  const SizedBox(height: 24),

                  // Category Question Bank Section
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.help_outline_rounded,
                              color: Colors.teal, size: 18),
                          const SizedBox(width: 6),
                          Text(
                            'Question Bank (${_questions.length})',
                            style: const TextStyle(
                                fontSize: 13.2, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_questions.isNotEmpty)
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF5B3DF5),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 6),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8)),
                                visualDensity: VisualDensity.compact,
                              ),
                              icon: const Icon(Icons.play_arrow, size: 15),
                              label: const Text('Start Quiz',
                                  style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold)),
                              onPressed: () {
                                final pool = List<QuizQuestion>.from(_questions)
                                  ..shuffle();
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => QuizRunnerScreen(
                                      questions: pool,
                                      quizTitle:
                                          '${widget.category.title} Quiz',
                                      categoryName: widget.category.title,
                                      categoryId: widget.category.id,
                                    ),
                                  ),
                                ).then((_) => _loadData());
                              },
                            ),
                          if (settings.canEdit)
                            IconButton(
                              icon: const Icon(Icons.add_circle_outline,
                                  size: 20, color: AppDesign.primary),
                              tooltip: 'Add Question',
                              onPressed: () {
                                showDialog(
                                  context: context,
                                  builder: (_) => QuestionModal(
                                    initialCategory: widget.category.title,
                                    initialCategoryId: widget.category.id,
                                    examId: widget.category.examId,
                                    onSaved: _loadData,
                                  ),
                                );
                              },
                            ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (_questions.isEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          vertical: 14, horizontal: 12),
                      decoration: BoxDecoration(
                        color: Colors.teal.withOpacity(0.04),
                        borderRadius: BorderRadius.circular(10),
                        border:
                            Border.all(color: Colors.teal.withOpacity(0.18)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.inventory_2_outlined,
                              size: 18, color: Colors.teal),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'No questions in ${widget.category.title} yet. Import from Excel/CSV or add manually.',
                              style: const TextStyle(
                                  fontSize: 12, color: Colors.grey),
                            ),
                          ),
                        ],
                      ),
                    )
                  else ...[
                    ...(_showAllQuestions
                            ? _questions
                            : _questions.take(10).toList())
                        .asMap()
                        .entries
                        .map((entry) {
                      final idx = entry.key;
                      final q = entry.value;
                      return Card(
                        elevation: 1,
                        margin: const EdgeInsets.only(bottom: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side:
                              BorderSide(color: Colors.teal.withOpacity(0.15)),
                        ),
                        child: ExpansionTile(
                          shape: const Border(),
                          collapsedShape: const Border(),
                          leading: CircleAvatar(
                            radius: 15,
                            backgroundColor: Colors.teal.withOpacity(0.12),
                            child: Text(
                              '${idx + 1}',
                              style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.teal),
                            ),
                          ),
                          title: Text(
                            q.questionText,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 12.0, fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            q.subject,
                            style: const TextStyle(
                                fontSize: 9.8, color: Colors.grey),
                          ),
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
                                        initialCategory: widget.category.title,
                                        initialCategoryId: widget.category.id,
                                        examId: widget.category.examId,
                                        onSaved: _loadData,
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
                                    final confirm = await showDialog<bool>(
                                      context: context,
                                      builder: (dCtx) => AlertDialog(
                                        title: const Text('Delete Question?'),
                                        content: const Text(
                                            'Remove this question from the question bank?'),
                                        actions: [
                                          TextButton(
                                              onPressed: () =>
                                                  Navigator.pop(dCtx, false),
                                              child: const Text('Cancel')),
                                          ElevatedButton(
                                            style: ElevatedButton.styleFrom(
                                                backgroundColor: Colors.red,
                                                foregroundColor: Colors.white),
                                            onPressed: () =>
                                                Navigator.pop(dCtx, true),
                                            child: const Text('Delete'),
                                          ),
                                        ],
                                      ),
                                    );
                                    if (confirm == true) {
                                      await _quizRepo.deleteQuestion(q.id!);
                                      if (mounted) {
                                        Provider.of<StudyProvider>(context,
                                                listen: false)
                                            .notifyDataChanged();
                                      }
                                      _loadData();
                                    }
                                  },
                                ),
                            ],
                          ),
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  ...q.options.asMap().entries.map((opt) {
                                    final isCorrect =
                                        opt.key == q.correctOptionIndex;
                                    return Padding(
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 2),
                                      child: Row(
                                        children: [
                                          Icon(
                                            isCorrect
                                                ? Icons.check_circle
                                                : Icons.radio_button_unchecked,
                                            size: 15,
                                            color: isCorrect
                                                ? Colors.green
                                                : Colors.grey,
                                          ),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Text(
                                              opt.value,
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: isCorrect
                                                    ? FontWeight.bold
                                                    : FontWeight.normal,
                                                color: isCorrect
                                                    ? Colors.green.shade800
                                                    : null,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  }),
                                  if (q.explanation.isNotEmpty) ...[
                                    const SizedBox(height: 6),
                                    Text(
                                      '💡 ${q.explanation}',
                                      style: const TextStyle(
                                          fontSize: 11.5,
                                          color: Color(0xFF5B3DF5)),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                    if (_questions.length > 10)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          icon: Icon(
                              _showAllQuestions
                                  ? Icons.expand_less
                                  : Icons.expand_more,
                              size: 18),
                          label: Text(
                            _showAllQuestions
                                ? 'Show Less'
                                : 'View All ${_questions.length} Questions',
                            style: const TextStyle(
                                fontSize: 12, fontWeight: FontWeight.bold),
                          ),
                          onPressed: () => setState(
                              () => _showAllQuestions = !_showAllQuestions),
                        ),
                      ),
                  ],
                  const SizedBox(height: 24),

                  // Category Quizzes Section
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.quiz_outlined,
                              color: AppDesign.primaryLight, size: 18),
                          const SizedBox(width: 6),
                          Text(
                            'Quizzes (${_quizzes.length})',
                            style: const TextStyle(
                                fontSize: 13.2, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      if (settings.canManageFiles ||
                          (settings.isAiEnabled &&
                              settings.isAiQuizEnabled &&
                              settings.canEdit))
                        Row(
                          children: [
                            if (settings.canManageFiles)
                              TextButton.icon(
                                icon: const Icon(Icons.table_chart,
                                    size: 15, color: AppDesign.greenAccent),
                                label: const Text('CSV Quiz',
                                    style: TextStyle(
                                        fontSize: 12,
                                        color: AppDesign.greenAccent)),
                                onPressed: () {
                                  showDialog(
                                    context: context,
                                    builder: (_) => ImportQuestionsDialog(
                                      initialCategory: widget.category.title,
                                      initialCategoryId: widget.category.id,
                                      examId: widget.category.examId,
                                      onImported: _loadData,
                                    ),
                                  );
                                },
                              ),
                            if (settings.isAiEnabled &&
                                settings.isAiQuizEnabled &&
                                settings.canEdit)
                              TextButton.icon(
                                icon: const Icon(Icons.auto_awesome,
                                    size: 15, color: AppDesign.primaryLight),
                                label: const Text('AI Quiz',
                                    style: TextStyle(
                                        fontSize: 12,
                                        color: AppDesign.primaryLight)),
                                onPressed: () {
                                  showDialog(
                                    context: context,
                                    builder: (_) => AiQuizModal(
                                      initialCategory: widget.category.title,
                                      initialCategoryId: widget.category.id,
                                      examId: widget.category.examId,
                                      onGenerated: _loadData,
                                    ),
                                  );
                                },
                              ),
                          ],
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (_quizzes.isEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          vertical: 14, horizontal: 12),
                      decoration: BoxDecoration(
                        color: AppDesign.primaryLight.withOpacity(0.06),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                            color: AppDesign.primaryLight.withOpacity(0.18)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.quiz,
                              size: 18, color: AppDesign.primaryLight),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              (settings.isAiEnabled && settings.isAiQuizEnabled)
                                  ? 'No quizzes created for ${widget.category.title} yet. Tap "+ AI Quiz" to generate one!'
                                  : 'No quizzes created for ${widget.category.title} yet. Tap "+ Question" to add questions!',
                              style: const TextStyle(
                                  fontSize: 12, color: Colors.grey),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    ..._quizzes
                        .map((quiz) => _buildCategoryQuizCard(quiz, settings)),
                  const SizedBox(height: 80),
                ],
              ),
            ),
    );
  }

  Widget _buildFolderGridCard(Category sub, CategoryStats stats,
      List<Category> breadcrumb, SettingsProvider settings) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => CategoryDetailScreen(
              category: sub,
              breadcrumbPath: [...breadcrumb, sub],
            ),
          ),
        ).then((_) => _loadData());
      },
      onLongPress:
          settings.canEdit ? () => _showRenameCategoryDialog(sub) : null,
      borderRadius: BorderRadius.circular(AppDesign.tileRadius),
      child: Container(
        padding: const EdgeInsets.all(11),
        decoration:
            AppDesign.cardDecoration(isDark, radius: AppDesign.tileRadius),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                CategoryVisualBadge(category: sub, size: 36, borderRadius: 11),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (settings.canEdit)
                      InkWell(
                        onTap: () => _showRenameCategoryDialog(sub),
                        child: const Padding(
                          padding: EdgeInsets.all(2),
                          child: Icon(Icons.edit,
                              size: 14, color: AppDesign.textSecondary),
                        ),
                      ),
                    if (settings.canDelete) ...[
                      const SizedBox(width: 2),
                      InkWell(
                        onTap: () => _confirmDeleteSubcategory(sub),
                        child: const Padding(
                          padding: EdgeInsets.all(2),
                          child: Icon(Icons.delete_outline,
                              size: 15, color: Colors.redAccent),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  sub.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppDesign.cardTitle(isDark).copyWith(fontSize: 12.5),
                ),
                const SizedBox(height: 5),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withOpacity(0.08)
                        : AppDesign.purpleBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '📁 ${stats.directSubcategoryCount} • 📄 ${stats.pdfCount} • ❓ ${stats.questionCount}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 9.8,
                      fontWeight: FontWeight.w700,
                      color: isDark ? Colors.white70 : AppDesign.primary,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFolderListTile(Category sub, CategoryStats stats,
      List<Category> breadcrumb, SettingsProvider settings) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration:
          AppDesign.cardDecoration(isDark, radius: AppDesign.tileRadius),
      child: ListTile(
        leading: CategoryVisualBadge(category: sub, size: 40, borderRadius: 12),
        title: Text(sub.title,
            style: AppDesign.cardTitle(isDark).copyWith(fontSize: 13)),
        subtitle: Text(
          '📁 ${stats.directSubcategoryCount} Topics • 📄 ${stats.pdfCount} Files • ❓ ${stats.questionCount} Qs',
          style: AppDesign.cardSubtitle,
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (settings.canEdit)
              IconButton(
                icon: const Icon(Icons.edit_outlined,
                    size: 18, color: AppDesign.textSecondary),
                tooltip: 'Rename Folder',
                onPressed: () => _showRenameCategoryDialog(sub),
              ),
            if (settings.canDelete)
              IconButton(
                icon: const Icon(Icons.delete_outline,
                    size: 18, color: Colors.redAccent),
                tooltip: 'Delete Folder',
                onPressed: () => _confirmDeleteSubcategory(sub),
              ),
            const Icon(Icons.chevron_right, color: Colors.grey),
          ],
        ),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => CategoryDetailScreen(
                category: sub,
                breadcrumbPath: [...breadcrumb, sub],
              ),
            ),
          ).then((_) => _loadData());
        },
      ),
    );
  }

  Widget _buildCategoryQuizCard(QuizResult r, SettingsProvider settings) {
    final isPassed = r.scorePercentage >= 60;
    final statusColor = isPassed ? Colors.green : Colors.orange;

    return Card(
      elevation: 1.5,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: statusColor.withOpacity(0.35), width: 1.2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: statusColor.withOpacity(0.12),
                  child: Text(
                    '${r.scorePercentage}%',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 11,
                      color: isPassed
                          ? Colors.green.shade800
                          : Colors.orange.shade900,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        r.quizTitle,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${r.correctAnswers}/${r.totalQuestions} Correct • ⏱️ ${r.formattedDuration}',
                        style: TextStyle(
                            fontSize: 12, color: Colors.grey.shade600),
                      ),
                    ],
                  ),
                ),
                if (settings.canDelete)
                  IconButton(
                    icon: const Icon(Icons.delete_outline,
                        size: 18, color: Colors.redAccent),
                    onPressed: () async {
                      if (r.id != null) {
                        await _quizRepo.deleteQuizResult(r.id!);
                        _loadData();
                      }
                    },
                  ),
              ],
            ),
            const SizedBox(height: 6),
            const Divider(height: 1),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton.icon(
                  icon: const Icon(Icons.visibility_outlined,
                      size: 16, color: AppDesign.primary),
                  label: const Text('Review',
                      style: TextStyle(fontSize: 12, color: AppDesign.primary)),
                  onPressed: () {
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
                    ).then((_) => _loadData());
                  },
                ),
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppDesign.primary,
                    foregroundColor: Colors.white,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8)),
                  ),
                  icon: const Icon(Icons.replay, size: 14, color: Colors.white),
                  label: const Text('Re-attempt',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Colors.white)),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => QuizRunnerScreen(
                          questions: r.parsedQuestions,
                          quizTitle: r.quizTitle,
                          categoryName: r.displayCategory,
                          categoryId: r.categoryId,
                          existingResultId: r.id,
                          durationMinutes: r.durationSeconds > 0
                              ? ((r.durationSeconds + 59) ~/ 60)
                              : null,
                        ),
                      ),
                    ).then((_) => _loadData());
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
