import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:xml/xml.dart';
import '../models/gk_models.dart';
import '../models/reasoning_models.dart';
import 'gk_progress_service.dart';
import 'gk_question_bank.dart';
import 'master_excel_service.dart';
import 'reasoning_progress_service.dart';
import 'reasoning_question_bank.dart';

class ImportRowIssue {
  final int rowNumber;
  final String preview;
  final String reason;

  const ImportRowIssue({
    required this.rowNumber,
    required this.preview,
    required this.reason,
  });
}

class QuestionImportPreview<T> {
  final String format; // csv, xlsx, json
  final List<T> newItems;
  final List<T> duplicateItems;
  final List<ImportRowIssue> errors;

  const QuestionImportPreview({
    required this.format,
    required this.newItems,
    required this.duplicateItems,
    required this.errors,
  });

  int get totalParsed => newItems.length + duplicateItems.length;
}

/// Handles parsing, validating, duplicate-detecting, and generating sample templates
/// for CSV, XLSX, and JSON question banks (both GK and Reasoning, Hindi + English).
class QuestionBankImportService {
  QuestionBankImportService._();

  // ==================== SAMPLE TEMPLATES ====================

  static String gkSampleCsv() {
    const rows = [
      [
        'question_en',
        'question_hi',
        'option_a_en',
        'option_b_en',
        'option_c_en',
        'option_d_en',
        'option_a_hi',
        'option_b_hi',
        'option_c_hi',
        'option_d_hi',
        'correct_answer',
        'explanation_en',
        'explanation_hi',
        'category',
        'difficulty',
        'language',
      ],
      [
        'Which river flows westward through a rift valley in India?',
        'भारत में कौन सी नदी भ्रंश घाटी से होकर पश्चिम की ओर बहती है?',
        'Ganga',
        'Narmada',
        'Godavari',
        'Yamuna',
        'गंगा',
        'नर्मदा',
        'गोदावरी',
        'यमुना',
        'B',
        'Narmada and Tapi rivers flow westward into the Arabian Sea through rift valleys.',
        'नर्मदा और तापी नदियाँ भ्रंश घाटी से होकर पश्चिम दिशा में अरब सागर में गिरती हैं।',
        'Geography',
        'medium',
        'both',
      ],
      [
        'संविधान दिवस किस तिथि को मनाया जाता है?',
        'संविधान दिवस किस तिथि को मनाया जाता है?',
        '15 August',
        '26 January',
        '26 November',
        '2 October',
        '15 अगस्त',
        '26 जनवरी',
        '26 नवंबर',
        '2 अक्टूबर',
        'C',
        'Adopted on 26 November 1949.',
        '26 नवंबर 1949 को भारतीय संविधान को अंगीकृत किया गया था।',
        'भारतीय संविधान',
        'easy',
        'hi',
      ],
    ];
    return _rowsToCsv(rows);
  }

  static String gkSampleJson() {
    const list = [
      {
        'question_en': 'Who invented the World Wide Web (WWW)?',
        'question_hi': 'वर्ल्ड वाइड वेब (WWW) के जनक कौन हैं?',
        'options_en': [
          'Tim Berners-Lee',
          'Charles Babbage',
          'Alan Turing',
          'Vint Cerf'
        ],
        'options_hi': [
          'टिम बर्नर्स-ली',
          'चार्ल्स बैबेज',
          'एलन ट्यूरिंग',
          'विंट सर्फ'
        ],
        'correct_answer': 'A',
        'explanation_en':
            'Sir Tim Berners-Lee invented the World Wide Web in 1989 at CERN.',
        'explanation_hi':
            'सर टिम बर्नर्स-ली ने 1989 में CERN में वर्ल्ड वाइड वेब का आविष्कार किया था।',
        'category': 'General Knowledge',
        'difficulty': 'easy',
        'language': 'both',
      },
    ];
    return const JsonEncoder.withIndent('  ').convert(list);
  }

  static Uint8List gkSampleXlsxBytes() {
    final csvRows = parseCsvRows(gkSampleCsv());
    return MasterExcelService.encodeXlsxSheets({'GK_Questions': csvRows});
  }

  static String reasoningSampleCsv() {
    const rows = [
      [
        'question_en',
        'question_hi',
        'option_a_en',
        'option_b_en',
        'option_c_en',
        'option_d_en',
        'option_a_hi',
        'option_b_hi',
        'option_c_hi',
        'option_d_hi',
        'correct_answer',
        'explanation_en',
        'explanation_hi',
        'hint_en',
        'hint_hi',
        'category',
        'difficulty',
        'language',
        'exam_type',
      ],
      [
        'Find the next term: 3, 9, 27, 81, ?',
        'अगला पद ज्ञात करें: 3, 9, 27, 81, ?',
        '162',
        '243',
        '216',
        '324',
        '162',
        '243',
        '216',
        '324',
        'B',
        'Each term is multiplied by 3: 81 × 3 = 243.',
        'प्रत्येक पद पिछले का 3 गुना है: 81 × 3 = 243।',
        'Check the ratio between consecutive terms.',
        'लगातार संख्याओं का अनुपात देखें।',
        'Number Series',
        'easy',
        'both',
        'SSC',
      ],
    ];
    return _rowsToCsv(rows);
  }

  static String reasoningSampleJson() {
    const list = [
      {
        'question_en': 'Clock : Time :: Thermometer : ?',
        'question_hi': 'घड़ी : समय :: थर्मामीटर : ?',
        'options_en': ['Temperature', 'Heat', 'Pressure', 'Speed'],
        'options_hi': ['तापमान', 'ऊष्मा', 'दाब', 'गति'],
        'correct_answer': 'A',
        'explanation_en':
            'Clock measures Time; Thermometer measures Temperature.',
        'explanation_hi': 'घड़ी समय मापती है, थर्मामीटर तापमान मापता है।',
        'hint_en': 'Think of the quantity measured.',
        'hint_hi': 'मापी जाने वाली भौतिक राशि पर विचार करें।',
        'category': 'Analogy',
        'difficulty': 'easy',
        'language': 'both',
        'exam_type': 'Railway',
      },
    ];
    return const JsonEncoder.withIndent('  ').convert(list);
  }

  static Uint8List reasoningSampleXlsxBytes() {
    final csvRows = parseCsvRows(reasoningSampleCsv());
    return MasterExcelService.encodeXlsxSheets(
        {'Reasoning_Questions': csvRows});
  }

  static Future<File> saveTemplateToTemp({
    required bool isGk,
    required String format, // 'csv', 'xlsx', 'json'
  }) async {
    final dir = await getTemporaryDirectory();
    final prefix =
        isGk ? 'smartdesk_gk_template' : 'smartdesk_reasoning_template';
    final file = File(p.join(dir.path, '$prefix.$format'));
    if (format == 'xlsx') {
      final bytes = isGk ? gkSampleXlsxBytes() : reasoningSampleXlsxBytes();
      await file.writeAsBytes(bytes, flush: true);
    } else if (format == 'json') {
      final content = isGk ? gkSampleJson() : reasoningSampleJson();
      await file.writeAsString(content, flush: true);
    } else {
      final content = isGk ? gkSampleCsv() : reasoningSampleCsv();
      await file.writeAsString(content, flush: true);
    }
    return file;
  }

  // ==================== GK IMPORT PIPELINE ====================

  static Future<QuestionImportPreview<GkQuestion>> previewGkFromFile({
    required String filename,
    Uint8List? bytes,
    String? filePath,
  }) async {
    final ext = p.extension(filename).replaceFirst('.', '').toLowerCase();
    final rawBytes = bytes ??
        (filePath != null ? await File(filePath).readAsBytes() : Uint8List(0));
    if (rawBytes.isEmpty) {
      return QuestionImportPreview(
        format: ext,
        newItems: const [],
        duplicateItems: const [],
        errors: const [
          ImportRowIssue(
              rowNumber: 0,
              preview: '',
              reason: 'File is empty or unreadable.'),
        ],
      );
    }

    final rowsAsMaps = await _decodeFileToNormalizedMaps(ext, rawBytes);
    final existingPrompts =
        await GkProgressService.instance.getExistingNormalizedPrompts(
      GkQuestionBank.allBuiltIn,
    );
    return validateAndClassifyGkMaps(rowsAsMaps, ext, existingPrompts);
  }

  static QuestionImportPreview<GkQuestion> validateAndClassifyGkMaps(
    List<Map<String, dynamic>> rawMaps,
    String format,
    Set<String> existingPrompts,
  ) {
    final newItems = <GkQuestion>[];
    final dupItems = <GkQuestion>[];
    final errors = <ImportRowIssue>[];
    final seenInFile = Set<String>.from(existingPrompts);

    for (int i = 0; i < rawMaps.length; i++) {
      final rowNo = i + 1;
      final map = _lowerKeyMap(rawMaps[i]);
      final preview = _rowPreview(map);

      final qEnRaw = _firstNonEmpty(
          map, ['question_en', 'question', 'prompt', 'q', 'questiontext']);
      final qHiRaw = _firstNonEmpty(
          map, ['question_hi', 'hindi_question', 'question_hindi']);

      final optsEn = _extractOptions(map, hindi: false);
      final optsHi = _extractOptions(map, hindi: true);

      final effectiveEnQ = qEnRaw.isNotEmpty ? qEnRaw : qHiRaw;
      final effectiveHiQ = qHiRaw.isNotEmpty
          ? qHiRaw
          : (_containsDevanagari(qEnRaw) ? qEnRaw : '');

      final effectiveOptsEn = optsEn.length == 4 ? optsEn : optsHi;
      final effectiveOptsHi = optsHi.length == 4
          ? optsHi
          : (effectiveOptsEn.every(_containsDevanagari)
              ? effectiveOptsEn
              : const <String>[]);

      if (effectiveEnQ.isEmpty) {
        errors.add(ImportRowIssue(
          rowNumber: rowNo,
          preview: preview,
          reason:
              'Missing question text (question / question_en / question_hi).',
        ));
        continue;
      }

      if (effectiveOptsEn.length != 4 ||
          effectiveOptsEn.any((o) => o.trim().isEmpty)) {
        errors.add(ImportRowIssue(
          rowNumber: rowNo,
          preview: preview,
          reason:
              'All 4 options (A, B, C, D) are required and must be non-empty.',
        ));
        continue;
      }

      final ansRaw = _firstNonEmpty(
        map,
        [
          'correct_answer',
          'correct_index',
          'correct_option',
          'correct',
          'answer',
          'ans',
          'right_answer'
        ],
      );
      final correctIdx =
          _resolveCorrectIndex(ansRaw, effectiveOptsEn, effectiveOptsHi);
      if (correctIdx == null) {
        errors.add(ImportRowIssue(
          rowNumber: rowNo,
          preview: preview,
          reason:
              'Invalid or missing correct answer "$ansRaw" (use A-D, 0-3, 1-4, or exact option text).',
        ));
        continue;
      }

      final expEn = _firstNonEmpty(
          map, ['explanation_en', 'explanation', 'solution', 'exp']);
      final expHi = _firstNonEmpty(
          map, ['explanation_hi', 'solution_hi', 'hindi_explanation']);
      final catRaw = _firstNonEmpty(map, ['category', 'subject', 'topic']);
      final diffRaw = _firstNonEmpty(map, ['difficulty', 'level']);
      var langRaw = _firstNonEmpty(map, ['language', 'lang']).toLowerCase();

      if (langRaw.isEmpty) {
        if (qHiRaw.isNotEmpty && qEnRaw.isNotEmpty && qEnRaw != qHiRaw) {
          langRaw = 'both';
        } else if (effectiveHiQ.isNotEmpty && qEnRaw.isEmpty) {
          langRaw = 'hi';
        } else if (_containsDevanagari(effectiveEnQ)) {
          langRaw = 'hi';
        } else {
          langRaw = 'en';
        }
      } else if (langRaw.contains('hi') && langRaw.contains('en')) {
        langRaw = 'both';
      } else if (langRaw.startsWith('hi') || langRaw.contains('हिं')) {
        langRaw = 'hi';
      } else if (langRaw.contains('both') || langRaw.contains('bilingual')) {
        langRaw = 'both';
      } else {
        langRaw = 'en';
      }

      final cat = parseGkCategory(catRaw);
      final diff = _parseGkDifficulty(diffRaw);

      final item = GkQuestion(
        id: 'gk_imp_${DateTime.now().microsecondsSinceEpoch}_$i',
        questionEn: effectiveEnQ,
        questionHi: effectiveHiQ,
        optionsEn: effectiveOptsEn,
        optionsHi: effectiveOptsHi,
        correctIndex: correctIdx,
        explanationEn: expEn.isNotEmpty ? expEn : expHi,
        explanationHi: expHi.isNotEmpty
            ? expHi
            : (_containsDevanagari(expEn) ? expEn : ''),
        category: cat,
        difficulty: diff,
        language: langRaw,
        isImported: true,
        createdAt: DateTime.now().millisecondsSinceEpoch,
      );

      final nEn = GkProgressService.normalizePrompt(item.questionEn);
      final nHi = GkProgressService.normalizePrompt(item.questionHi);
      final isDup = (nEn.isNotEmpty && seenInFile.contains(nEn)) ||
          (nHi.isNotEmpty && seenInFile.contains(nHi));

      if (isDup) {
        dupItems.add(item);
      } else {
        if (nEn.isNotEmpty) seenInFile.add(nEn);
        if (nHi.isNotEmpty) seenInFile.add(nHi);
        newItems.add(item);
      }
    }

    return QuestionImportPreview<GkQuestion>(
      format: format,
      newItems: newItems,
      duplicateItems: dupItems,
      errors: errors,
    );
  }

  // ==================== REASONING IMPORT PIPELINE ====================

  static Future<QuestionImportPreview<ReasoningQuestion>>
      previewReasoningFromFile({
    required String filename,
    Uint8List? bytes,
    String? filePath,
  }) async {
    final ext = p.extension(filename).replaceFirst('.', '').toLowerCase();
    final rawBytes = bytes ??
        (filePath != null ? await File(filePath).readAsBytes() : Uint8List(0));
    if (rawBytes.isEmpty) {
      return QuestionImportPreview(
        format: ext,
        newItems: const [],
        duplicateItems: const [],
        errors: const [
          ImportRowIssue(
              rowNumber: 0,
              preview: '',
              reason: 'File is empty or unreadable.'),
        ],
      );
    }

    final rowsAsMaps = await _decodeFileToNormalizedMaps(ext, rawBytes);
    final existingPrompts =
        await ReasoningProgressService.instance.getExistingNormalizedPrompts(
      ReasoningQuestionBank.curatedBuiltIn,
    );
    return validateAndClassifyReasoningMaps(rowsAsMaps, ext, existingPrompts);
  }

  static QuestionImportPreview<ReasoningQuestion>
      validateAndClassifyReasoningMaps(
    List<Map<String, dynamic>> rawMaps,
    String format,
    Set<String> existingPrompts,
  ) {
    final newItems = <ReasoningQuestion>[];
    final dupItems = <ReasoningQuestion>[];
    final errors = <ImportRowIssue>[];
    final seenInFile = Set<String>.from(existingPrompts);

    for (int i = 0; i < rawMaps.length; i++) {
      final rowNo = i + 1;
      final map = _lowerKeyMap(rawMaps[i]);
      final preview = _rowPreview(map);

      final qEnRaw = _firstNonEmpty(
          map, ['question_en', 'question', 'prompt', 'q', 'questiontext']);
      final qHiRaw = _firstNonEmpty(
          map, ['question_hi', 'hindi_question', 'question_hindi']);

      final optsEn = _extractOptions(map, hindi: false);
      final optsHi = _extractOptions(map, hindi: true);

      final effectiveEnQ = qEnRaw.isNotEmpty ? qEnRaw : qHiRaw;
      final effectiveHiQ = qHiRaw.isNotEmpty
          ? qHiRaw
          : (_containsDevanagari(qEnRaw) ? qEnRaw : '');

      final effectiveOptsEn = optsEn.length == 4 ? optsEn : optsHi;
      final effectiveOptsHi = optsHi.length == 4
          ? optsHi
          : (effectiveOptsEn.every(_containsDevanagari)
              ? effectiveOptsEn
              : const <String>[]);

      if (effectiveEnQ.isEmpty) {
        errors.add(ImportRowIssue(
          rowNumber: rowNo,
          preview: preview,
          reason:
              'Missing question text (question / question_en / question_hi).',
        ));
        continue;
      }

      if (effectiveOptsEn.length != 4 ||
          effectiveOptsEn.any((o) => o.trim().isEmpty)) {
        errors.add(ImportRowIssue(
          rowNumber: rowNo,
          preview: preview,
          reason:
              'All 4 options (A, B, C, D) are required and must be non-empty.',
        ));
        continue;
      }

      final ansRaw = _firstNonEmpty(
        map,
        [
          'correct_answer',
          'correct_index',
          'correct_option',
          'correct',
          'answer',
          'ans',
          'right_answer'
        ],
      );
      final correctIdx =
          _resolveCorrectIndex(ansRaw, effectiveOptsEn, effectiveOptsHi);
      if (correctIdx == null) {
        errors.add(ImportRowIssue(
          rowNumber: rowNo,
          preview: preview,
          reason:
              'Invalid or missing correct answer "$ansRaw" (use A-D, 0-3, 1-4, or exact option text).',
        ));
        continue;
      }

      final expEn = _firstNonEmpty(
          map, ['explanation_en', 'explanation', 'solution', 'exp']);
      final expHi = _firstNonEmpty(
          map, ['explanation_hi', 'solution_hi', 'hindi_explanation']);
      final hintEn = _firstNonEmpty(map, ['hint_en', 'hint']);
      final hintHi = _firstNonEmpty(map, ['hint_hi', 'hindi_hint']);
      final trickEn = _firstNonEmpty(map, ['trick_en', 'trick']);
      final trickHi = _firstNonEmpty(map, ['trick_hi', 'hindi_trick']);

      final catRaw = _firstNonEmpty(map, ['category', 'topic', 'subject']);
      final diffRaw = _firstNonEmpty(map, ['difficulty', 'level']);
      final examRaw = _firstNonEmpty(map, ['exam_type', 'exam']);
      var langRaw = _firstNonEmpty(map, ['language', 'lang']).toLowerCase();

      if (langRaw.isEmpty) {
        if (qHiRaw.isNotEmpty && qEnRaw.isNotEmpty && qEnRaw != qHiRaw) {
          langRaw = 'both';
        } else if (effectiveHiQ.isNotEmpty && qEnRaw.isEmpty) {
          langRaw = 'hi';
        } else if (_containsDevanagari(effectiveEnQ)) {
          langRaw = 'hi';
        } else {
          langRaw = 'en';
        }
      } else if (langRaw.contains('hi') && langRaw.contains('en')) {
        langRaw = 'both';
      } else if (langRaw.startsWith('hi') || langRaw.contains('हिं')) {
        langRaw = 'hi';
      } else if (langRaw.contains('both') || langRaw.contains('bilingual')) {
        langRaw = 'both';
      } else {
        langRaw = 'en';
      }

      final cat =
          parseReasoningCategory(catRaw) ?? ReasoningCategory.logicalPuzzles;
      final diff = _parseReasoningDifficulty(diffRaw);
      final exam = ReasoningExamTypeExt.fromString(examRaw);

      final item = ReasoningQuestion(
        id: 'rq_imp_${DateTime.now().microsecondsSinceEpoch}_$i',
        question: effectiveEnQ,
        questionHi: effectiveHiQ,
        options: effectiveOptsEn,
        optionsHi: effectiveOptsHi,
        correctIndex: correctIdx,
        explanation: expEn.isNotEmpty ? expEn : expHi,
        explanationHi: expHi.isNotEmpty
            ? expHi
            : (_containsDevanagari(expEn) ? expEn : ''),
        hint: hintEn.isNotEmpty
            ? hintEn
            : (hintHi.isNotEmpty
                ? hintHi
                : 'Analyze pattern or eliminate wrong options.'),
        hintHi: hintHi,
        trick: trickEn.isNotEmpty ? trickEn : null,
        trickHi: trickHi,
        category: cat,
        difficulty: diff,
        examType: exam,
        timeLimitSeconds: diff.defaultSeconds,
        language: langRaw,
        isImported: true,
        createdAt: DateTime.now().millisecondsSinceEpoch,
      );

      final nEn = ReasoningProgressService.normalizePrompt(item.question);
      final nHi = ReasoningProgressService.normalizePrompt(item.questionHi);
      final isDup = (nEn.isNotEmpty && seenInFile.contains(nEn)) ||
          (nHi.isNotEmpty && seenInFile.contains(nHi));

      if (isDup) {
        dupItems.add(item);
      } else {
        if (nEn.isNotEmpty) seenInFile.add(nEn);
        if (nHi.isNotEmpty) seenInFile.add(nHi);
        newItems.add(item);
      }
    }

    return QuestionImportPreview<ReasoningQuestion>(
      format: format,
      newItems: newItems,
      duplicateItems: dupItems,
      errors: errors,
    );
  }

  // ==================== FILE PARSERS (CSV / XLSX / JSON) ====================

  static Future<List<Map<String, dynamic>>> _decodeFileToNormalizedMaps(
    String ext,
    Uint8List bytes,
  ) async {
    if (ext == 'json') {
      final text = utf8
          .decode(bytes, allowMalformed: true)
          .replaceFirst('\uFEFF', '')
          .trim();
      if (text.isEmpty) return const [];
      final decoded = jsonDecode(text);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
      if (decoded is Map) {
        final list =
            decoded['questions'] ?? decoded['data'] ?? decoded['items'];
        if (list is List) {
          return list
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        }
      }
      return const [];
    }

    if (ext == 'xlsx') {
      final rows = parseXlsxRows(bytes);
      return _tableRowsToMaps(rows);
    }

    // CSV / TSV / TXT
    final text =
        utf8.decode(bytes, allowMalformed: true).replaceFirst('\uFEFF', '');
    final rows = parseCsvRows(text);
    return _tableRowsToMaps(rows);
  }

  static List<Map<String, dynamic>> _tableRowsToMaps(List<List<String>> rows) {
    final cleaned =
        rows.where((r) => r.any((c) => c.trim().isNotEmpty)).toList();
    if (cleaned.length < 2) return const [];

    final headers = cleaned.first.map((h) => h.trim()).toList();
    final out = <Map<String, dynamic>>[];
    for (int i = 1; i < cleaned.length; i++) {
      final row = cleaned[i];
      final map = <String, dynamic>{};
      for (int c = 0; c < headers.length && c < row.length; c++) {
        if (headers[c].isEmpty) continue;
        map[headers[c]] = row[c].trim();
      }
      if (map.values.any((v) => v.toString().trim().isNotEmpty)) {
        out.add(map);
      }
    }
    return out;
  }

  static List<List<String>> parseXlsxRows(Uint8List bytes) {
    final archive = ZipDecoder().decodeBytes(bytes);
    final files = <String, ArchiveFile>{};
    for (final f in archive) {
      files[f.name.replaceAll('\\', '/').toLowerCase()] = f;
    }

    // 1. Parse SharedStrings
    final sharedStrings = <String>[];
    final ssFile = files['xl/sharedstrings.xml'];
    if (ssFile != null && ssFile.content is List<int>) {
      final ssText =
          utf8.decode(ssFile.content as List<int>, allowMalformed: true);
      final ssDoc = XmlDocument.parse(ssText);
      for (final si in ssDoc.findAllElements('si')) {
        final buf = StringBuffer();
        for (final t in si.findAllElements('t')) {
          buf.write(t.innerText);
        }
        sharedStrings.add(buf.toString());
      }
    }

    // 2. Find first worksheet XML
    final sheetCandidates = files.keys
        .where((k) => k.startsWith('xl/worksheets/sheet') && k.endsWith('.xml'))
        .toList()
      ..sort();
    if (sheetCandidates.isEmpty) return const [];

    final sheetFile = files[sheetCandidates.first];
    if (sheetFile == null || sheetFile.content is! List<int>) return const [];

    final xmlStr =
        utf8.decode(sheetFile.content as List<int>, allowMalformed: true);
    final doc = XmlDocument.parse(xmlStr);

    final out = <List<String>>[];
    for (final rowEl in doc.findAllElements('row')) {
      final rowMap = <int, String>{};
      int maxCol = 0;
      for (final cEl in rowEl.findElements('c')) {
        final ref = cEl.getAttribute('r') ?? '';
        final colIdx = ref.isNotEmpty ? _colRefToIndex(ref) : (rowMap.length);
        if (colIdx > maxCol) maxCol = colIdx;

        final type = cEl.getAttribute('t') ?? '';
        String val = '';
        if (type == 'inlineStr') {
          val = cEl.findAllElements('t').map((t) => t.innerText).join();
        } else {
          final vEl = cEl.getElement('v');
          final rawV = vEl?.innerText ?? '';
          if (type == 's') {
            final idx = int.tryParse(rawV.trim());
            if (idx != null && idx >= 0 && idx < sharedStrings.length) {
              val = sharedStrings[idx];
            }
          } else {
            val = rawV;
          }
        }
        rowMap[colIdx] = val.trim();
      }
      if (rowMap.isNotEmpty) {
        final row = List<String>.filled(maxCol + 1, '');
        rowMap.forEach((k, v) {
          if (k >= 0 && k < row.length) row[k] = v;
        });
        out.add(row);
      }
    }
    return out;
  }

  static int _colRefToIndex(String ref) {
    int col = 0;
    for (int i = 0; i < ref.length; i++) {
      final code = ref.codeUnitAt(i);
      if (code >= 65 && code <= 90) {
        col = col * 26 + (code - 64);
      } else if (code >= 97 && code <= 122) {
        col = col * 26 + (code - 96);
      } else {
        break;
      }
    }
    return col > 0 ? col - 1 : 0;
  }

  static List<List<String>> parseCsvRows(String input) {
    final rows = <List<String>>[];
    final currentRow = <String>[];
    final buf = StringBuffer();
    bool inQuotes = false;

    final s = input.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    for (int i = 0; i < s.length; i++) {
      final ch = s[i];
      if (inQuotes) {
        if (ch == '"') {
          if (i + 1 < s.length && s[i + 1] == '"') {
            buf.write('"');
            i++;
          } else {
            inQuotes = false;
          }
        } else {
          buf.write(ch);
        }
      } else {
        if (ch == '"') {
          inQuotes = true;
        } else if (ch == ',') {
          currentRow.add(buf.toString().trim());
          buf.clear();
        } else if (ch == '\n') {
          currentRow.add(buf.toString().trim());
          buf.clear();
          rows.add(List<String>.from(currentRow));
          currentRow.clear();
        } else {
          buf.write(ch);
        }
      }
    }
    if (buf.isNotEmpty || currentRow.isNotEmpty) {
      currentRow.add(buf.toString().trim());
      rows.add(currentRow);
    }
    return rows;
  }

  static String _rowsToCsv(List<List<String>> rows) {
    String esc(String v) {
      if (v.contains(',') || v.contains('"') || v.contains('\n')) {
        return '"${v.replaceAll('"', '""')}"';
      }
      return v;
    }

    return rows.map((r) => r.map(esc).join(',')).join('\n');
  }

  // ==================== FIELD EXTRACTION HELPERS ====================

  static Map<String, dynamic> _lowerKeyMap(Map<String, dynamic> input) {
    final out = <String, dynamic>{};
    input.forEach((k, v) {
      out[k.trim().toLowerCase().replaceAll(' ', '_')] = v;
    });
    return out;
  }

  static String _rowPreview(Map<String, dynamic> m) {
    final text = _firstNonEmpty(
        m, ['question_en', 'question_hi', 'question', 'prompt', 'q']);
    if (text.isEmpty) return m.values.take(3).join(' | ');
    return text.length > 56 ? '${text.substring(0, 56)}...' : text;
  }

  static String _firstNonEmpty(Map<String, dynamic> map, List<String> keys) {
    for (final k in keys) {
      final v = map[k]?.toString().trim() ?? '';
      if (v.isNotEmpty) return v;
    }
    return '';
  }

  static List<String> _extractOptions(Map<String, dynamic> map,
      {required bool hindi}) {
    if (hindi) {
      final arr = map['options_hi'] ?? map['hindi_options'];
      if (arr is List && arr.length == 4) {
        return arr.map((e) => e.toString().trim()).toList();
      }
      final a = _firstNonEmpty(map, [
        'option_a_hi',
        'optiona_hi',
        'a_hi',
        'hindi_a',
        'विकल्प_1',
        'विकल्प_a'
      ]);
      final b = _firstNonEmpty(map, [
        'option_b_hi',
        'optionb_hi',
        'b_hi',
        'hindi_b',
        'विकल्प_2',
        'विकल्प_b'
      ]);
      final c = _firstNonEmpty(map, [
        'option_c_hi',
        'optionc_hi',
        'c_hi',
        'hindi_c',
        'विकल्प_3',
        'विकल्प_c'
      ]);
      final d = _firstNonEmpty(map, [
        'option_d_hi',
        'optiond_hi',
        'd_hi',
        'hindi_d',
        'विकल्प_4',
        'विकल्प_d'
      ]);
      if (a.isNotEmpty && b.isNotEmpty && c.isNotEmpty && d.isNotEmpty) {
        return [a, b, c, d];
      }
      return const [];
    }

    final arr = map['options_en'] ?? map['options'];
    if (arr is List && arr.length == 4) {
      return arr.map((e) => e.toString().trim()).toList();
    }
    final a = _firstNonEmpty(map, [
      'option_a_en',
      'option_a',
      'optiona',
      'opt_a',
      'a',
      'option_1',
      'option1'
    ]);
    final b = _firstNonEmpty(map, [
      'option_b_en',
      'option_b',
      'optionb',
      'opt_b',
      'b',
      'option_2',
      'option2'
    ]);
    final c = _firstNonEmpty(map, [
      'option_c_en',
      'option_c',
      'optionc',
      'opt_c',
      'c',
      'option_3',
      'option3'
    ]);
    final d = _firstNonEmpty(map, [
      'option_d_en',
      'option_d',
      'optiond',
      'opt_d',
      'd',
      'option_4',
      'option4'
    ]);
    if (a.isNotEmpty && b.isNotEmpty && c.isNotEmpty && d.isNotEmpty) {
      return [a, b, c, d];
    }
    return const [];
  }

  static int? _resolveCorrectIndex(
    String raw,
    List<String> optsEn,
    List<String> optsHi,
  ) {
    final s = raw.trim();
    if (s.isEmpty) return null;
    final lower = s.toLowerCase();

    // Letter forms: A..D, Option A..D, (A)
    if (lower == 'a' || lower == 'option a' || lower == '(a)') return 0;
    if (lower == 'b' || lower == 'option b' || lower == '(b)') return 1;
    if (lower == 'c' || lower == 'option c' || lower == '(c)') return 2;
    if (lower == 'd' || lower == 'option d' || lower == '(d)') return 3;

    // Exact text match in EN or HI options BEFORE numeric check (e.g., if option text itself is "1" or "2")
    for (int i = 0; i < optsEn.length; i++) {
      if (optsEn[i].trim().toLowerCase() == lower) return i;
    }
    for (int i = 0; i < optsHi.length; i++) {
      if (optsHi[i].trim().toLowerCase() == lower) return i;
    }

    final numVal = int.tryParse(lower);
    if (numVal != null) {
      if (numVal >= 0 && numVal <= 3) return numVal;
      if (numVal == 4) return 3; // 1-based fallback when "4"
    }
    return null;
  }

  static GkDifficulty _parseGkDifficulty(String raw) {
    final s = raw.trim().toLowerCase();
    if (s.contains('easy') || s.contains('आसान') || s == '1') {
      return GkDifficulty.easy;
    }
    if (s.contains('hard') || s.contains('कठिन') || s == '3') {
      return GkDifficulty.hard;
    }
    return GkDifficulty.medium;
  }

  static ReasoningDifficulty _parseReasoningDifficulty(String raw) {
    final s = raw.trim().toLowerCase();
    if (s.contains('expert') || s.contains('विशेषज्ञ') || s == '4') {
      return ReasoningDifficulty.expert;
    }
    if (s.contains('hard') || s.contains('कठिन') || s == '3') {
      return ReasoningDifficulty.hard;
    }
    if (s.contains('med') || s.contains('मध्यम') || s == '2') {
      return ReasoningDifficulty.medium;
    }
    return ReasoningDifficulty.easy;
  }

  static bool _containsDevanagari(String text) {
    return RegExp(r'[\u0900-\u097F]').hasMatch(text);
  }
}
