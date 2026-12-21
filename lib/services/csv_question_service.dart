import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import '../models/question.dart';
import '../models/reasoning_models.dart';

class CsvImportResult {
  final List<QuizQuestion> questions;
  final int totalRows;
  final int validCount;
  final int skippedCount;
  final List<String> detectedCategories;
  final List<String> errors;
  final List<({String category, String subcategory})> categoryPaths;
  final int missingCategoryCount;

  CsvImportResult({
    required this.questions,
    required this.totalRows,
    required this.validCount,
    required this.skippedCount,
    required this.detectedCategories,
    required this.errors,
    this.categoryPaths = const [],
    this.missingCategoryCount = 0,
  });
}

class CsvQuestionService {
  /// Header names expected in standard Excel/CSV template
  static const List<String> templateHeaders = [
    'Question',
    'Option A',
    'Option B',
    'Option C',
    'Option D',
    'Correct Option',
    'Explanation',
    'Category',
  ];

  /// Sample rows for preview or export
  static const List<List<String>> sampleQuestionsData = [
    [
      'What is the capital of India?',
      'Mumbai',
      'New Delhi',
      'Kolkata',
      'Chennai',
      'B',
      'New Delhi is the official capital of India and seat of the government.',
      'General Knowledge'
    ],
    [
      'Under which Article of the Indian Constitution is the Right to Equality guaranteed?',
      'Article 14',
      'Article 19',
      'Article 21',
      'Article 32',
      'A',
      'Article 14 guarantees equality before the law and equal protection of the laws within India.',
      'Indian Polity'
    ],
    [
      'Who was the Governor-General of India during the Revolt of 1857?',
      'Lord Dalhousie',
      'Lord Canning',
      'Lord Curzon',
      'Lord Ripon',
      'B',
      'Lord Canning served as Governor-General during 1857 and became the first Viceroy in 1858.',
      'Modern Indian History'
    ],
    [
      'If 20% of a number is 60, what is 40% of that number?',
      '80',
      '100',
      '120',
      '150',
      'C',
      'Let number be x. 0.20x = 60 => x = 300. 40% of 300 = 120.',
      'Quantitative Aptitude'
    ],
    [
      'Which vitamin is essential for normal blood clotting?',
      'Vitamin A',
      'Vitamin C',
      'Vitamin D',
      'Vitamin K',
      'D',
      'Vitamin K (phylloquinone) is synthesized by gut bacteria and is required for prothrombin synthesis.',
      'General Science'
    ],
    [
      'Which gas is known as Laughing Gas?',
      'Nitrous Oxide (N2O)',
      'Carbon Monoxide',
      'Sulfur Dioxide',
      'Methane',
      'A',
      'Nitrous oxide is an oxide of nitrogen with the formula N2O, commonly used as an analgesic.',
      'General Science'
    ]
  ];

  /// Generates the raw CSV string with proper quotes and UTF-8 encoding
  static String generateSampleCsvContent() {
    final buffer = StringBuffer();
    // Header
    buffer.writeln(templateHeaders.map((h) => '"$h"').join(','));

    // Rows
    for (final row in sampleQuestionsData) {
      final escaped =
          row.map((cell) => '"${cell.replaceAll('"', '""')}"').join(',');
      buffer.writeln(escaped);
    }
    return buffer.toString();
  }

  /// Saves the sample CSV template into the temporary/documents directory
  static Future<File> saveSampleCsvTemplate() async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/GyanSetu_Question_Bank_Template.csv');
    final content = generateSampleCsvContent();
    return await file.writeAsString(content, encoding: utf8);
  }

  /// Parses CSV / TSV text and returns a CsvImportResult
  static CsvImportResult parseCsvQuestions(
    String rawCsv, {
    String? defaultCategory,
    int? examId,
    int? categoryId,
    bool forceDefaultCategory = false,
  }) {
    // 1. Strip UTF-8 BOM if present from Excel
    String cleanText = rawCsv;
    if (cleanText.startsWith('\uFEFF')) {
      cleanText = cleanText.substring(1);
    }

    final rawRows = _parseCsvRows(cleanText);
    if (rawRows.isEmpty) {
      return CsvImportResult(
        questions: [],
        totalRows: 0,
        validCount: 0,
        skippedCount: 0,
        detectedCategories: [],
        errors: ['File is empty or contains no valid rows.'],
      );
    }

    // 2. Identify header row and map column indices
    int headerIndex = -1;
    int qCol = -1;
    int optACol = -1;
    int optBCol = -1;
    int optCCol = -1;
    int optDCol = -1;
    int correctCol = -1;
    int expCol = -1;
    int catCol = -1;
    int subCol = -1;

    for (int i = 0; i < rawRows.length && i < 15; i++) {
      final row = rawRows[i].map((c) => c.toLowerCase().trim()).toList();
      int qIdx = row.indexWhere(
          (c) => c.contains('question') || c == 'q' || c.contains('stem'));
      int aIdx = row.indexWhere((c) =>
          c.contains('option a') ||
          c.contains('opt a') ||
          c == 'optiona' ||
          c == 'option_a' ||
          c == 'a' ||
          c == 'opt1' ||
          c == 'option 1');
      int bIdx = row.indexWhere((c) =>
          c.contains('option b') ||
          c.contains('opt b') ||
          c == 'optionb' ||
          c == 'option_b' ||
          c == 'b' ||
          c == 'opt2' ||
          c == 'option 2');

      if (qIdx != -1 && aIdx != -1 && bIdx != -1) {
        headerIndex = i;
        qCol = qIdx;
        optACol = aIdx;
        optBCol = bIdx;
        optCCol = row.indexWhere((c) =>
            c.contains('option c') ||
            c.contains('opt c') ||
            c == 'optionc' ||
            c == 'option_c' ||
            c == 'c' ||
            c == 'opt3' ||
            c == 'option 3');
        optDCol = row.indexWhere((c) =>
            c.contains('option d') ||
            c.contains('opt d') ||
            c == 'optiond' ||
            c == 'option_d' ||
            c == 'd' ||
            c == 'opt4' ||
            c == 'option 4');
        correctCol = row.indexWhere((c) =>
            c.contains('correct') ||
            c.contains('answer') ||
            c == 'ans' ||
            c == 'key');
        expCol = row.indexWhere((c) =>
            c.contains('explanation') ||
            c.contains('solution') ||
            c == 'exp' ||
            c == 'reason');
        subCol = row.indexWhere((c) =>
            c.contains('subcategory') ||
            c.contains('sub_category') ||
            c.contains('sub category'));
        // Prefer exact match for Category/Subject before substring, and avoid matching Subcategory
        catCol = row.indexWhere((c) =>
            c == 'category' ||
            c == 'subject' ||
            c == 'section' ||
            c == 'topic');
        if (catCol == -1) {
          catCol = row.indexWhere((c) =>
              !c.contains('sub') &&
              (c.contains('category') ||
                  c.contains('subject') ||
                  c.contains('topic') ||
                  c == 'section'));
        }
        break;
      }
    }

    final questions = <QuizQuestion>[];
    final categoryPaths = <({String category, String subcategory})>[];
    final detectedCats = <String>{};
    final errors = <String>[];
    int skippedCount = 0;
    int missingCategoryCount = 0;

    final startIndex = headerIndex != -1 ? headerIndex + 1 : 0;
    final cleanDefault = defaultCategory?.trim() ?? '';

    for (int i = startIndex; i < rawRows.length; i++) {
      final row = rawRows[i];
      if (row.isEmpty || (row.length == 1 && row[0].trim().isEmpty)) {
        continue;
      }

      String qText = '';
      String optA = '';
      String optB = '';
      String optC = '';
      String optD = '';
      String correctStr = '0';
      String explanation = '';
      String category = cleanDefault;
      String subcategory = '';

      if (headerIndex != -1) {
        if (qCol != -1 && qCol < row.length) qText = row[qCol].trim();
        if (optACol != -1 && optACol < row.length) optA = row[optACol].trim();
        if (optBCol != -1 && optBCol < row.length) optB = row[optBCol].trim();
        if (optCCol != -1 && optCCol < row.length) optC = row[optCCol].trim();
        if (optDCol != -1 && optDCol < row.length) optD = row[optDCol].trim();
        if (correctCol != -1 && correctCol < row.length) {
          correctStr = row[correctCol].trim();
        }
        if (expCol != -1 && expCol < row.length) {
          explanation = row[expCol].trim();
        }
        if (!forceDefaultCategory) {
          if (catCol != -1 &&
              catCol < row.length &&
              row[catCol].trim().isNotEmpty) {
            category = row[catCol].trim();
          }
          if (subCol != -1 &&
              subCol < row.length &&
              row[subCol].trim().isNotEmpty) {
            subcategory = row[subCol].trim();
          }
          if (category.isEmpty && subcategory.isNotEmpty) {
            category = subcategory;
            subcategory = '';
          }
        }
      } else {
        // Fallback positional indexing: Q, A, B, C, D, Correct, Exp, Cat, Subcat
        if (row.isNotEmpty) qText = row[0].trim();
        if (row.length > 1) optA = row[1].trim();
        if (row.length > 2) optB = row[2].trim();
        if (row.length > 3) optC = row[3].trim();
        if (row.length > 4) optD = row[4].trim();
        if (row.length > 5) correctStr = row[5].trim();
        if (row.length > 6) explanation = row[6].trim();
        if (!forceDefaultCategory) {
          if (row.length > 7 && row[7].trim().isNotEmpty) {
            category = row[7].trim();
          }
          if (row.length > 8 && row[8].trim().isNotEmpty) {
            subcategory = row[8].trim();
          }
          if (category.isEmpty && subcategory.isNotEmpty) {
            category = subcategory;
            subcategory = '';
          }
        }
      }

      if (qText.isEmpty || optA.isEmpty || optB.isEmpty) {
        skippedCount++;
        errors
            .add('Row ${i + 1}: Missing question text or required Option A/B.');
        continue;
      }

      if (category.trim().isEmpty && subcategory.trim().isEmpty) {
        missingCategoryCount++;
      } else {
        final displayCat =
            subcategory.isNotEmpty ? '$category › $subcategory' : category;
        detectedCats.add(displayCat);
      }

      final correctIndex = _parseCorrectOptionIndex(
        correctStr,
        options: [optA, optB, optC, optD],
      );
      final effectiveSubject = subcategory.isNotEmpty ? subcategory : category;
      categoryPaths.add((category: category, subcategory: subcategory));

      questions.add(
        QuizQuestion(
          questionText: qText,
          optionA: optA,
          optionB: optB,
          optionC: optC,
          optionD: optD,
          correctOptionIndex: correctIndex,
          explanation: explanation,
          subject: effectiveSubject,
          examId: examId,
          categoryId: categoryId,
        ),
      );
    }

    return CsvImportResult(
      questions: questions,
      totalRows: rawRows.length - startIndex,
      validCount: questions.length,
      skippedCount: skippedCount,
      detectedCategories: detectedCats.toList(),
      errors: errors,
      categoryPaths: categoryPaths,
      missingCategoryCount: missingCategoryCount,
    );
  }

  /// Converts 'A'..'D', 'OPT A'..'OPT D', '1'..'4', '0', or matching option text into 0-indexed int.
  static int _parseCorrectOptionIndex(String val,
      {List<String> options = const []}) {
    final clean = val.trim().toUpperCase();
    if (clean == 'A' ||
        clean == '1' ||
        clean == 'OPT A' ||
        clean == 'OPTION A' ||
        clean == '0') {
      return 0;
    }
    if (clean == 'B' ||
        clean == '2' ||
        clean == 'OPT B' ||
        clean == 'OPTION B') {
      return 1;
    }
    if (clean == 'C' ||
        clean == '3' ||
        clean == 'OPT C' ||
        clean == 'OPTION C') {
      return 2;
    }
    if (clean == 'D' ||
        clean == '4' ||
        clean == 'OPT D' ||
        clean == 'OPTION D') {
      return 3;
    }
    for (int i = 0; i < options.length && i < 4; i++) {
      if (options[i].trim().isNotEmpty &&
          options[i].trim().toUpperCase() == clean) {
        return i;
      }
    }
    return 0; // Default to Option A
  }

  /// Internal RFC-4180 CSV / TSV parser
  static List<List<String>> _parseCsvRows(String text) {
    final normalized = text.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    final rows = <List<String>>[];
    var currentRow = <String>[];
    final currentCell = StringBuffer();
    bool insideQuote = false;

    // Detect delimiter across first 5 non-empty lines
    final sampleLines = normalized
        .split('\n')
        .where((l) => l.trim().isNotEmpty)
        .take(5)
        .join('\n');
    final tabCount = '\t'.allMatches(sampleLines).length;
    final commaCount = ','.allMatches(sampleLines).length;
    final delimiter = (tabCount > 0 && tabCount > commaCount) ? '\t' : ',';

    for (int i = 0; i < normalized.length; i++) {
      final ch = normalized[i];
      final nextCh = i + 1 < normalized.length ? normalized[i + 1] : '';

      if (insideQuote) {
        if (ch == '"') {
          if (nextCh == '"') {
            currentCell.write('"');
            i++; // skip escaped quote
          } else {
            insideQuote = false;
          }
        } else {
          currentCell.write(ch);
        }
      } else {
        if (ch == '"' && currentCell.toString().trim().isEmpty) {
          currentCell.clear();
          insideQuote = true;
        } else if (ch == delimiter) {
          currentRow.add(currentCell.toString().trim());
          currentCell.clear();
        } else if (ch == '\n') {
          currentRow.add(currentCell.toString().trim());
          if (currentRow.any((c) => c.isNotEmpty)) {
            rows.add(currentRow);
          }
          currentRow = <String>[];
          currentCell.clear();
        } else {
          currentCell.write(ch);
        }
      }
    }

    if (currentCell.isNotEmpty || currentRow.isNotEmpty) {
      currentRow.add(currentCell.toString().trim());
      if (currentRow.any((c) => c.isNotEmpty)) {
        rows.add(currentRow);
      }
    }

    return rows;
  }

  /// Parses CSV/TSV rows into [ReasoningQuestion] objects for the Reasoning Game Zone.
  static List<ReasoningQuestion> parseReasoningCsvContent(
    String csvText, {
    ReasoningCategory? fallbackCategory,
  }) {
    final rows = _parseCsvRows(csvText);
    if (rows.isEmpty) return const [];

    int startIdx = 0;
    final header = rows.first.map((h) => h.trim().toLowerCase()).toList();
    final hasHeader =
        header.any((h) => h.contains('question') || h.contains('option'));
    if (hasHeader) startIdx = 1;

    int colIdx(List<String> keys, int def) {
      if (!hasHeader) return def;
      for (int i = 0; i < header.length; i++) {
        for (final k in keys) {
          if (header[i].contains(k)) return i;
        }
      }
      return -1;
    }

    final idCol = colIdx(['question id', 'id'], -1);
    final qCol = colIdx(['question'], 0);
    final aCol = colIdx(['option a', 'opt a'], 1);
    final bCol = colIdx(['option b', 'opt b'], 2);
    final cCol = colIdx(['option c', 'opt c'], 3);
    final dCol = colIdx(['option d', 'opt d'], 4);
    final ansCol = colIdx(['correct', 'answer'], 5);
    final expCol = colIdx(['explanation', 'solution'], 6);
    final catCol = colIdx(['category', 'topic'], 7);
    final diffCol = colIdx(['difficulty', 'level'], 8);
    final examCol = colIdx(['exam'], 9);
    final timeCol = colIdx(['time'], 10);
    final hintCol = colIdx(['hint'], 11);

    String cell(List<String> row, int idx) =>
        (idx >= 0 && idx < row.length) ? row[idx].trim() : '';

    final result = <ReasoningQuestion>[];
    for (int i = startIdx; i < rows.length; i++) {
      final r = rows[i];
      final qText = cell(r, qCol);
      final optA = cell(r, aCol);
      final optB = cell(r, bCol);
      final optC = cell(r, cCol);
      final optD = cell(r, dCol);
      if (qText.isEmpty || optA.isEmpty || optB.isEmpty) continue;

      final catRaw = cell(r, catCol);
      final cat = parseReasoningCategory(catRaw) ??
          fallbackCategory ??
          ReasoningCategory.logicalPuzzles;

      final diffRaw = cell(r, diffCol).toLowerCase();
      final diff = diffRaw.contains('expert')
          ? ReasoningDifficulty.expert
          : diffRaw.contains('hard')
              ? ReasoningDifficulty.hard
              : diffRaw.contains('med')
                  ? ReasoningDifficulty.medium
                  : ReasoningDifficulty.easy;

      final exam = ReasoningExamTypeExt.fromString(cell(r, examCol));
      final timeLimit = int.tryParse(cell(r, timeCol)) ?? diff.defaultSeconds;
      final ansIdx = _parseCorrectOptionIndex(cell(r, ansCol));
      final qId = cell(r, idCol).isNotEmpty
          ? cell(r, idCol)
          : 'csv_${DateTime.now().millisecondsSinceEpoch}_$i';

      result.add(ReasoningQuestion(
        id: qId,
        question: qText,
        options: [
          optA,
          optB,
          optC.isNotEmpty ? optC : 'None of these',
          optD.isNotEmpty ? optD : 'Cannot be determined',
        ],
        correctIndex: ansIdx,
        explanation: cell(r, expCol).isNotEmpty
            ? cell(r, expCol)
            : 'Correct option is ${['A', 'B', 'C', 'D'][ansIdx]}.',
        hint: cell(r, hintCol).isNotEmpty
            ? cell(r, hintCol)
            : 'Analyze the relationship carefully and eliminate wrong options.',
        category: cat,
        difficulty: diff,
        examType: exam,
        timeLimitSeconds: timeLimit.clamp(15, 180),
      ));
    }
    return result;
  }
}
