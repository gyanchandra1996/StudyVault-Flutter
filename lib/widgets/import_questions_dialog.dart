import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:open_file/open_file.dart';
import 'package:provider/provider.dart';
import '../models/category.dart';
import '../models/question.dart';
import '../database/category_repo.dart';
import '../database/quiz_repo.dart';
import '../providers/study_provider.dart';
import '../providers/settings_provider.dart';
import '../services/csv_question_service.dart';
import '../services/master_excel_service.dart';
import '../theme/app_design.dart';

class ImportQuestionsDialog extends StatefulWidget {
  final VoidCallback onImported;
  final int? examId;
  final String? initialCategory;
  final int? initialCategoryId;

  const ImportQuestionsDialog({
    super.key,
    required this.onImported,
    this.examId,
    this.initialCategory,
    this.initialCategoryId,
  });

  @override
  State<ImportQuestionsDialog> createState() => _ImportQuestionsDialogState();
}

class _ImportQuestionsDialogState extends State<ImportQuestionsDialog> {
  final QuizRepo _quizRepo = QuizRepo();
  final CategoryRepo _categoryRepo = CategoryRepo();

  List<Category> _availableCategories = [];
  String? _selectedCategory;
  int? _selectedCategoryId;
  bool _autoDetectCategory = true;
  final TextEditingController _customCatController = TextEditingController();

  File? _pickedFile;
  String? _pickedFileName;
  CsvImportResult? _importResult;
  bool _isParsing = false;
  bool _isSaving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    if (widget.initialCategoryId != null ||
        (widget.initialCategory != null &&
            widget.initialCategory!.isNotEmpty)) {
      _selectedCategory = widget.initialCategory;
      _selectedCategoryId = widget.initialCategoryId;
      _autoDetectCategory = false;
    }
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    final cats = await _categoryRepo.getCategoriesFlatByExam(widget.examId);
    if (!mounted) return;
    setState(() {
      _availableCategories = cats;
      if (_selectedCategoryId != null) {
        final match = cats.where((c) => c.id == _selectedCategoryId).toList();
        if (match.isNotEmpty) {
          _selectedCategory = match.first.title;
        }
      } else if (_selectedCategory != null && _selectedCategory != 'Custom') {
        final match = cats
            .where((c) =>
                c.title.toLowerCase() == _selectedCategory!.toLowerCase())
            .toList();
        if (match.isNotEmpty) {
          _selectedCategoryId = match.first.id;
        }
      }
    });
  }

  @override
  void dispose() {
    _customCatController.dispose();
    super.dispose();
  }

  Future<CsvImportResult> _parsePickedFile(File file) async {
    final defaultCat = _autoDetectCategory
        ? null
        : (_selectedCategory == 'Custom'
            ? (_customCatController.text.trim().isNotEmpty
                ? _customCatController.text.trim()
                : null)
            : _selectedCategory);

    if (file.path.toLowerCase().endsWith('.xlsx')) {
      final parsed = await MasterExcelService.parseFile(file.path);
      final detectedCats = <String>{};
      final categoryPaths = <({String category, String subcategory})>[];
      int missingCategoryCount = 0;

      final questions = parsed.quizItems.map((e) {
        if (!_autoDetectCategory &&
            defaultCat != null &&
            defaultCat.isNotEmpty) {
          detectedCats.add(defaultCat);
          categoryPaths.add((category: defaultCat, subcategory: ''));
          return QuizQuestion(
            questionText: e.questionText,
            optionA: e.optionA,
            optionB: e.optionB,
            optionC: e.optionC,
            optionD: e.optionD,
            correctOptionIndex: e.correctOptionIndex,
            explanation: e.explanation,
            subject: defaultCat,
            examId: widget.examId,
            categoryId: _selectedCategoryId,
          );
        }

        final rawCat = e.category.trim();
        final rawSub = e.subcategory.trim();
        final effectiveCat = rawCat.isNotEmpty ? rawCat : rawSub;
        final effectiveSub = rawCat.isNotEmpty ? rawSub : '';
        if (effectiveCat.isEmpty) {
          missingCategoryCount++;
        } else {
          detectedCats.add(effectiveSub.isNotEmpty
              ? '$effectiveCat › $effectiveSub'
              : effectiveCat);
        }
        categoryPaths.add((category: effectiveCat, subcategory: effectiveSub));
        return QuizQuestion(
          questionText: e.questionText,
          optionA: e.optionA,
          optionB: e.optionB,
          optionC: e.optionC,
          optionD: e.optionD,
          correctOptionIndex: e.correctOptionIndex,
          explanation: e.explanation,
          subject: effectiveSub.isNotEmpty ? effectiveSub : effectiveCat,
          examId: widget.examId,
          categoryId: null,
        );
      }).toList();

      return CsvImportResult(
        questions: questions,
        totalRows: questions.length,
        validCount: questions.length,
        skippedCount: 0,
        detectedCategories: detectedCats.toList(),
        errors: parsed.warnings,
        categoryPaths: categoryPaths,
        missingCategoryCount: missingCategoryCount,
      );
    }

    final bytes = await file.readAsBytes();
    final rawContent = utf8.decode(bytes, allowMalformed: true);
    return CsvQuestionService.parseCsvQuestions(
      rawContent,
      defaultCategory: defaultCat,
      examId: widget.examId,
      categoryId: _autoDetectCategory ? null : _selectedCategoryId,
      forceDefaultCategory: !_autoDetectCategory,
    );
  }

  Future<void> _pickFile() async {
    setState(() {
      _errorMessage = null;
    });

    try {
      final res = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xlsx', 'csv', 'txt', 'tsv'],
      );

      if (res != null && res.files.single.path != null) {
        final file = File(res.files.single.path!);

        setState(() {
          _pickedFile = file;
          _pickedFileName = res.files.single.name;
          _isParsing = true;
        });

        final result = await _parsePickedFile(file);

        if (!mounted) return;
        setState(() {
          _importResult = result;
          _isParsing = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isParsing = false;
        _errorMessage = 'Error reading file: $e';
      });
    }
  }

  Future<void> _saveImportedQuestions() async {
    if (_importResult == null || _importResult!.questions.isEmpty) return;

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      final questions = _importResult!.questions;
      final List<QuizQuestion> finalQuestions = [];

      if (!_autoDetectCategory) {
        final targetCatName = _selectedCategory == 'Custom'
            ? _customCatController.text.trim()
            : (_selectedCategory ?? widget.initialCategory ?? '').trim();

        if (targetCatName.isEmpty) {
          setState(() {
            _isSaving = false;
            _errorMessage =
                'Please select or enter a target category before importing.';
          });
          return;
        }

        int? resolvedCatId =
            (_selectedCategory != 'Custom') ? _selectedCategoryId : null;
        int? resolvedExamId = widget.examId;
        if (resolvedCatId == null) {
          final cat = await _categoryRepo.resolveCategoryForImport(
            categoryTitle: targetCatName,
            examId: widget.examId,
          );
          resolvedCatId = cat.id;
          resolvedExamId ??= cat.examId;
        }
        if (resolvedCatId == null) {
          setState(() {
            _isSaving = false;
            _errorMessage =
                'Could not resolve target category "$targetCatName". Please try again.';
          });
          return;
        }

        for (final q in questions) {
          finalQuestions.add(
            q.copyWith(
              subject: targetCatName,
              examId: resolvedExamId ?? q.examId,
              categoryId: resolvedCatId,
            ),
          );
        }
      } else {
        // Validate that every row has an explicit category before saving
        if (_importResult!.missingCategoryCount > 0) {
          setState(() {
            _isSaving = false;
            _errorMessage =
                '${_importResult!.missingCategoryCount} question(s) have no Category column/value in the file. '
                'Add a Category value in Excel/CSV or choose "Assign all questions to a specific category" above.';
          });
          return;
        }

        // Auto-detect: map each question's category/subcategory path to a real Category record
        final Map<String, Category> resolvedCache = {};
        final paths = _importResult!.categoryPaths;
        for (int i = 0; i < questions.length; i++) {
          final q = questions[i];
          final rawCat =
              i < paths.length ? paths[i].category.trim() : q.subject.trim();
          final rawSub = i < paths.length ? paths[i].subcategory.trim() : '';
          if (rawCat.isEmpty && rawSub.isEmpty) {
            setState(() {
              _isSaving = false;
              _errorMessage =
                  'One or more questions are missing a category mapping.';
            });
            return;
          }

          final cacheKey = '${rawCat.toLowerCase()}::${rawSub.toLowerCase()}';
          Category? resolved = resolvedCache[cacheKey];
          if (resolved == null) {
            final segments =
                MasterExcelService.splitCategorySegments(rawCat, rawSub);
            if (segments.isEmpty) {
              setState(() {
                _isSaving = false;
                _errorMessage =
                    'One or more questions are missing a category mapping.';
              });
              return;
            }
            Category current = await _categoryRepo.resolveCategoryForImport(
              categoryTitle: segments.first,
              examId: widget.examId,
            );
            for (int segIdx = 1; segIdx < segments.length; segIdx++) {
              current = await _categoryRepo.ensureCategory(
                title: segments[segIdx],
                parentId: current.id,
                examId: widget.examId ?? current.examId,
              );
            }
            resolved = current;
            resolvedCache[cacheKey] = resolved;
          }
          if (resolved.id == null) {
            setState(() {
              _isSaving = false;
              _errorMessage =
                  'Failed to resolve category "${rawSub.isNotEmpty ? rawSub : rawCat}".';
            });
            return;
          }
          finalQuestions.add(
            q.copyWith(
              subject: resolved.title,
              examId: widget.examId ?? resolved.examId ?? q.examId,
              categoryId: resolved.id,
            ),
          );
        }
      }

      final summary = await _quizRepo.insertQuestionsDeduplicated(
        finalQuestions,
        updateUnlinkedCategory: true,
        requireCategoryId: true,
      );

      if (mounted) {
        await Provider.of<StudyProvider>(context, listen: false)
            .loadCategoriesForSelectedExam();
      }
      widget.onImported();

      if (!mounted) return;
      Navigator.pop(context);

      final addedCount = summary.inserted + summary.updated;
      final dupMsg = summary.skippedDuplicates > 0
          ? ' (${summary.skippedDuplicates} duplicates skipped)'
          : '';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              '🎉 Imported $addedCount questions into Question Bank$dupMsg!'),
          backgroundColor: Colors.green.shade800,
          duration: const Duration(seconds: 4),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _errorMessage = 'Failed to save questions to database: $e';
      });
    }
  }

  void _copySampleTemplate() {
    final csv = CsvQuestionService.generateSampleCsvContent();
    Clipboard.setData(ClipboardData(text: csv));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
            '📋 Sample Excel/CSV template copied to clipboard! Paste into Excel or Notepad.'),
        backgroundColor: AppDesign.primary,
      ),
    );
  }

  Future<void> _saveAndOpenSampleTemplate() async {
    try {
      final file = await CsvQuestionService.saveSampleCsvTemplate();
      final res = await OpenFile.open(file.path);
      if (res.type != ResultType.done && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('📁 Saved to ${file.path} (Open in Excel / Sheets)'),
            backgroundColor: AppDesign.primary,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error saving template: $e')),
      );
    }
  }

  void _showSampleTemplatePreview() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.table_chart_outlined, color: Colors.teal),
            SizedBox(width: 8),
            Text('Sample Excel Template Format',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ],
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Columns in Excel/CSV:\n'
                '1. Question | 2. Option A | 3. Option B | 4. Option C | 5. Option D | 6. Correct Option (A/B/C/D) | 7. Explanation | 8. Category',
                style: TextStyle(
                    fontSize: 12, color: AppDesign.textSecondary, height: 1.4),
              ),
              const SizedBox(height: 12),
              Flexible(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SingleChildScrollView(
                    child: DataTable(
                      headingRowColor:
                          WidgetStateProperty.all(Colors.teal.shade50),
                      headingTextStyle: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                          color: Colors.teal),
                      dataTextStyle: const TextStyle(fontSize: 11),
                      columnSpacing: 14,
                      columns: CsvQuestionService.templateHeaders
                          .map((h) => DataColumn(label: Text(h)))
                          .toList(),
                      rows: CsvQuestionService.sampleQuestionsData.map((row) {
                        return DataRow(
                          cells: row
                              .map((cell) => DataCell(Text(cell.length > 25
                                  ? '${cell.substring(0, 22)}...'
                                  : cell)))
                              .toList(),
                        );
                      }).toList(),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton.icon(
            icon: const Icon(Icons.copy, size: 16),
            label: const Text('Copy CSV'),
            onPressed: () {
              Navigator.pop(ctx);
              _copySampleTemplate();
            },
          ),
          ElevatedButton.icon(
            icon: const Icon(Icons.file_download, size: 16),
            label: const Text('Save .csv File'),
            onPressed: () {
              Navigator.pop(ctx);
              _saveAndOpenSampleTemplate();
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final study = Provider.of<StudyProvider>(context);
    final settings = Provider.of<SettingsProvider>(context);
    final themeColor = settings.activeAccentColor;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 540, maxHeight: 680),
        child: Column(
          children: [
            // Header
            Container(
              padding: const EdgeInsets.fromLTRB(20, 16, 12, 16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [themeColor, themeColor.withOpacity(0.85)],
                ),
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(20)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.upload_file_rounded,
                      color: Colors.white, size: 26),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Import Questions from Excel / CSV',
                          style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16),
                        ),
                        Text(
                          'Bulk add MCQs into Question Bank category-wise',
                          style: TextStyle(color: Colors.white70, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),

            // Content
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Step 1: Sample Template Card
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.teal.shade50.withOpacity(0.5),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.teal.shade200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              CircleAvatar(
                                radius: 14,
                                backgroundColor: Colors.teal.shade100,
                                child: const Text('1',
                                    style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                        color: Colors.teal)),
                              ),
                              const SizedBox(width: 8),
                              const Expanded(
                                child: Text(
                                  'Excel / CSV Template Format',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                      color: Colors.teal),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Need the format? Download or copy the official sample template with Question, 4 Options, Answer & Category columns.',
                            style: TextStyle(
                              fontSize: 12,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurface
                                  .withOpacity(0.85),
                              height: 1.3,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              OutlinedButton.icon(
                                icon: const Icon(Icons.visibility_outlined,
                                    size: 15),
                                label: const Text('Preview Table',
                                    style: TextStyle(fontSize: 11)),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.teal.shade800,
                                  visualDensity: VisualDensity.compact,
                                ),
                                onPressed: _showSampleTemplatePreview,
                              ),
                              OutlinedButton.icon(
                                icon: const Icon(Icons.copy, size: 15),
                                label: const Text('Copy CSV',
                                    style: TextStyle(fontSize: 11)),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.teal.shade800,
                                  visualDensity: VisualDensity.compact,
                                ),
                                onPressed: _copySampleTemplate,
                              ),
                              ElevatedButton.icon(
                                icon: const Icon(Icons.download, size: 15),
                                label: const Text('Download .csv',
                                    style: TextStyle(fontSize: 11)),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.teal.shade700,
                                  foregroundColor: Colors.white,
                                  visualDensity: VisualDensity.compact,
                                ),
                                onPressed: _saveAndOpenSampleTemplate,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Step 2: Category Assignment
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.grey.shade300),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              CircleAvatar(
                                radius: 14,
                                backgroundColor: themeColor.withOpacity(0.15),
                                child: Text('2',
                                    style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                        color: themeColor)),
                              ),
                              const SizedBox(width: 8),
                              const Text(
                                'Category Assignment',
                                style: TextStyle(
                                    fontWeight: FontWeight.bold, fontSize: 14),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          RadioListTile<bool>(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: const Text(
                                '✨ Auto-detect from CSV "Category" column (Recommended)',
                                style: TextStyle(
                                    fontSize: 13, fontWeight: FontWeight.w600)),
                            subtitle: const Text(
                                'Questions are grouped automatically by the Category column in Excel.',
                                style: TextStyle(fontSize: 11)),
                            value: true,
                            groupValue: _autoDetectCategory,
                            onChanged: (val) {
                              setState(() {
                                _autoDetectCategory = val ?? true;
                                if (_pickedFile != null) _reparseFile();
                              });
                            },
                          ),
                          RadioListTile<bool>(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: const Text(
                                '📁 Assign all questions to a specific category',
                                style: TextStyle(
                                    fontSize: 13, fontWeight: FontWeight.w600)),
                            value: false,
                            groupValue: _autoDetectCategory,
                            onChanged: (val) {
                              setState(() {
                                _autoDetectCategory = val ?? false;
                                if (_pickedFile != null) _reparseFile();
                              });
                            },
                          ),
                          if (!_autoDetectCategory) ...[
                            const SizedBox(height: 6),
                            Builder(
                              builder: (context) {
                                final categorySource =
                                    _availableCategories.isNotEmpty
                                        ? _availableCategories
                                        : study.categories;
                                final byId = {
                                  for (final c in categorySource)
                                    if (c.id != null) c.id!: c,
                                };
                                String labelFor(Category c) {
                                  if (c.parentId != null &&
                                      byId.containsKey(c.parentId)) {
                                    return '${byId[c.parentId]!.title} › ${c.title}';
                                  }
                                  return c.parentId != null
                                      ? '↳ ${c.title}'
                                      : c.title;
                                }

                                String? dropdownVal;
                                if (_selectedCategory == 'Custom') {
                                  dropdownVal = '__custom__';
                                } else if (_selectedCategoryId != null &&
                                    categorySource.any(
                                        (c) => c.id == _selectedCategoryId)) {
                                  dropdownVal = 'id_$_selectedCategoryId';
                                } else if (_selectedCategory != null) {
                                  final byTitle = categorySource
                                      .where((c) =>
                                          c.title.toLowerCase() ==
                                          _selectedCategory!.toLowerCase())
                                      .toList();
                                  if (byTitle.isNotEmpty &&
                                      byTitle.first.id != null) {
                                    dropdownVal = 'id_${byTitle.first.id}';
                                  } else {
                                    dropdownVal = 'title_$_selectedCategory';
                                  }
                                }

                                return DropdownButtonFormField<String>(
                                  value: dropdownVal,
                                  isDense: true,
                                  decoration: InputDecoration(
                                    labelText: 'Target Category / Subject',
                                    border: OutlineInputBorder(
                                        borderRadius:
                                            BorderRadius.circular(10)),
                                    contentPadding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 8),
                                  ),
                                  items: [
                                    if (dropdownVal != null &&
                                        dropdownVal.startsWith('title_') &&
                                        _selectedCategory != null)
                                      DropdownMenuItem(
                                        value: dropdownVal,
                                        child: Text(_selectedCategory!,
                                            style:
                                                const TextStyle(fontSize: 13)),
                                      ),
                                    ...categorySource
                                        .where((c) => c.id != null)
                                        .map((c) => DropdownMenuItem(
                                              value: 'id_${c.id}',
                                              child: Text(
                                                labelFor(c),
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                    fontSize: 13),
                                              ),
                                            )),
                                    const DropdownMenuItem(
                                      value: '__custom__',
                                      child: Text('+ Other Custom Category',
                                          style: TextStyle(
                                              fontSize: 13,
                                              color: AppDesign.primary)),
                                    ),
                                  ],
                                  onChanged: (val) {
                                    setState(() {
                                      if (val == '__custom__') {
                                        _selectedCategory = 'Custom';
                                        _selectedCategoryId = null;
                                      } else if (val != null &&
                                          val.startsWith('id_')) {
                                        final id =
                                            int.tryParse(val.substring(3));
                                        final match = categorySource
                                            .where((c) => c.id == id)
                                            .toList();
                                        if (match.isNotEmpty) {
                                          _selectedCategory = match.first.title;
                                          _selectedCategoryId = match.first.id;
                                        }
                                      } else if (val != null &&
                                          val.startsWith('title_')) {
                                        _selectedCategory = val.substring(6);
                                        _selectedCategoryId = null;
                                      }
                                      if (_pickedFile != null) _reparseFile();
                                    });
                                  },
                                );
                              },
                            ),
                            if (_selectedCategory == 'Custom') ...[
                              const SizedBox(height: 8),
                              TextField(
                                controller: _customCatController,
                                decoration: InputDecoration(
                                  labelText: 'Enter Category Name',
                                  hintText: 'e.g. Indian Economy',
                                  border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(10)),
                                  isDense: true,
                                ),
                                onChanged: (_) {
                                  if (_pickedFile != null) _reparseFile();
                                },
                              ),
                            ],
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Step 3: Pick File & Status
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppDesign.purpleBg.withOpacity(0.6),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                            color: AppDesign.primary.withOpacity(0.22)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              CircleAvatar(
                                radius: 14,
                                backgroundColor: AppDesign.purpleBgEnd,
                                child: const Text('3',
                                    style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                        color: AppDesign.primary)),
                              ),
                              const SizedBox(width: 8),
                              const Text(
                                'Select Excel (.xlsx / .csv / .tsv) File',
                                style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                    color: AppDesign.primary),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Center(
                            child: ElevatedButton.icon(
                              icon: const Icon(Icons.attach_file),
                              label: Text(_pickedFileName != null
                                  ? 'Change File ($_pickedFileName)'
                                  : 'Choose CSV / Excel File'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppDesign.primary,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 20, vertical: 12),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10)),
                              ),
                              onPressed: _pickFile,
                            ),
                          ),
                          if (_isParsing) ...[
                            const SizedBox(height: 12),
                            const Center(child: CircularProgressIndicator()),
                          ],
                          if (_errorMessage != null) ...[
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.red.shade50,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: Colors.red.shade200),
                              ),
                              child: Text(_errorMessage!,
                                  style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.red.shade800)),
                            ),
                          ],
                          if (_importResult != null) ...[
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Colors.green.shade50,
                                borderRadius: BorderRadius.circular(10),
                                border:
                                    Border.all(color: Colors.green.shade300),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(Icons.check_circle,
                                          color: Colors.green, size: 20),
                                      const SizedBox(width: 6),
                                      Text(
                                        'Ready to Import: ${_importResult!.validCount} Questions',
                                        style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13,
                                            color: Colors.green.shade900),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    _importResult!.detectedCategories.isEmpty
                                        ? 'Categories detected: None'
                                        : 'Target categories: ${_importResult!.detectedCategories.join(", ")}',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurface
                                          .withOpacity(0.85),
                                    ),
                                  ),
                                  if (_autoDetectCategory &&
                                      _importResult!.missingCategoryCount > 0)
                                    Text(
                                      '⚠️ ${_importResult!.missingCategoryCount} rows have no Category column/value (select a category above or add Category in file)',
                                      style: TextStyle(
                                          fontSize: 11,
                                          color: Colors.red.shade800,
                                          fontWeight: FontWeight.w600),
                                    ),
                                  if (_importResult!.skippedCount > 0)
                                    Text(
                                      '⚠️ ${_importResult!.skippedCount} rows skipped (blank or incomplete)',
                                      style: TextStyle(
                                          fontSize: 11,
                                          color: Colors.orange.shade900),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Footer Actions
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: Colors.grey.shade200)),
              ),
              child: Row(
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancel'),
                  ),
                  const Spacer(),
                  ElevatedButton.icon(
                    icon: _isSaving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.save_alt),
                    label: Text(_isSaving
                        ? 'Importing...'
                        : 'Import to Bank (${_importResult?.validCount ?? 0})'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: themeColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 18, vertical: 12),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: (_importResult != null &&
                            _importResult!.validCount > 0 &&
                            !_isSaving)
                        ? _saveImportedQuestions
                        : null,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _reparseFile() async {
    if (_pickedFile == null) return;
    try {
      final result = await _parsePickedFile(_pickedFile!);
      if (!mounted) return;
      setState(() {
        _importResult = result;
        _errorMessage = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Error re-parsing file: $e';
      });
    }
  }
}
