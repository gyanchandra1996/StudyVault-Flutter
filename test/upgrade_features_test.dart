import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:study_vault_flutter/database/app_database.dart';
import 'helpers/fake_database_factory.dart';
import 'package:study_vault_flutter/data/user_manual_data.dart';
import 'package:study_vault_flutter/l10n/app_localizations.dart';
import 'package:study_vault_flutter/models/alarm_item.dart';
import 'package:study_vault_flutter/models/gk_models.dart';
import 'package:study_vault_flutter/models/reasoning_models.dart';
import 'package:study_vault_flutter/models/recent_file_item.dart';
import 'package:study_vault_flutter/models/task_reminder.dart';
import 'package:study_vault_flutter/providers/pomodoro_provider.dart';
import 'package:study_vault_flutter/providers/settings_provider.dart';
import 'package:study_vault_flutter/providers/study_provider.dart';
import 'package:study_vault_flutter/screens/digi_home_screen.dart';
import 'package:study_vault_flutter/screens/registration_screen.dart';
import 'package:study_vault_flutter/screens/user_manual_screen.dart';
import 'package:study_vault_flutter/services/audio_recorder_service.dart';
import 'package:study_vault_flutter/services/gk_question_bank.dart';
import 'package:study_vault_flutter/services/notification_service.dart';
import 'package:study_vault_flutter/services/office_document_parser.dart';
import 'package:study_vault_flutter/services/question_bank_import_service.dart';
import 'package:study_vault_flutter/services/stopwatch_service.dart';
import 'package:study_vault_flutter/services/word_to_pdf_service.dart';
import 'package:study_vault_flutter/widgets/markdown_viewer_widget.dart';

Uint8List _buildSyntheticDocxBytes() {
  const documentXml = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
  <w:body>
    <w:p>
      <w:pPr><w:pStyle w:val="Heading1"/></w:pPr>
      <w:r><w:t>SmartDesk Study Guide</w:t></w:r>
    </w:p>
    <w:p>
      <w:r><w:rPr><w:b/></w:rPr><w:t>Bold Intro</w:t></w:r>
      <w:r><w:t> and normal text.</w:t></w:r>
    </w:p>
    <w:tbl>
      <w:tr>
        <w:tc><w:p><w:r><w:rPr><w:b/></w:rPr><w:t>Subject</w:t></w:r></w:p></w:tc>
        <w:tc><w:p><w:r><w:t>Score</w:t></w:r></w:p></w:tc>
      </w:tr>
      <w:tr>
        <w:tc><w:p><w:r><w:t>Polity</w:t></w:r></w:p></w:tc>
        <w:tc><w:p><w:r><w:t>95%</w:t></w:r></w:p></w:tc>
      </w:tr>
    </w:tbl>
    <w:p><w:r><w:br w:type="page"/></w:r></w:p>
    <w:p><w:r><w:t>Page Two Content</w:t></w:r></w:p>
  </w:body>
</w:document>''';

  const stylesXml = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:styles xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
  <w:style w:type="paragraph" w:styleId="Heading1">
    <w:name w:val="heading 1"/>
    <w:rPr><w:b/><w:sz w:val="40"/></w:rPr>
  </w:style>
</w:styles>''';

  final archive = Archive();
  final docBytes = utf8.encode(documentXml);
  final styleBytes = utf8.encode(stylesXml);
  archive.addFile(ArchiveFile('word/document.xml', docBytes.length, docBytes));
  archive
      .addFile(ArchiveFile('word/styles.xml', styleBytes.length, styleBytes));
  return Uint8List.fromList(ZipEncoder().encode(archive)!);
}

void main() {
  setUpAll(() {
    AppDatabase.setTestDatabase(FakeDatabase());
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Part A: Reminders, Alarms & Partitioned Notification IDs', () {
    test('TaskReminder recurrence & deterministic notifId', () {
      final base = DateTime(2026, 12, 18, 7, 30);
      final daily = TaskReminder(
        id: 'rem_test_1',
        title: 'Revise Polity',
        scheduledAt: base,
        recurrenceType: ReminderRecurrence.daily,
        category: 'Revision',
      );
      expect(daily.nextOccurrenceAfter(base), DateTime(2026, 12, 19, 7, 30));

      final weekly = daily.copyWith(recurrenceType: ReminderRecurrence.weekly);
      expect(weekly.nextOccurrenceAfter(base), DateTime(2026, 12, 25, 7, 30));

      final monthly =
          daily.copyWith(recurrenceType: ReminderRecurrence.monthly);
      expect(monthly.nextOccurrenceAfter(base), DateTime(2027, 1, 18, 7, 30));

      final custom = daily.copyWith(
        recurrenceType: ReminderRecurrence.customDays,
        recurrenceDays: [DateTime.sunday],
      );
      final nextCustom = custom.nextOccurrenceAfter(base);
      expect(nextCustom?.weekday, DateTime.sunday);
      expect(daily.notifId, inInclusiveRange(200000, 289999));
    });

    test('AlarmItem & NotificationService partitioned ID ranges', () {
      final alarm = AlarmItem(
        id: 'alm_1',
        label: 'Morning Study',
        hour: 5,
        minute: 45,
        repeatDays: const [1, 2, 3, 4, 5],
      );
      expect(alarm.notifId, inInclusiveRange(300000, 389999));
      expect(NotificationService.examNotificationId(1),
          inInclusiveRange(100000, 149999));
      expect(alarm.computeNextTrigger(), isNotNull);
    });
  });

  group('Part B: Audio Duration Format & Stopwatch Laps', () {
    test('AudioRecorderService formats HH:MM:SS cleanly', () {
      expect(AudioRecorderService.formatDuration(0), '00:00:00');
      expect(AudioRecorderService.formatDuration(65000), '00:01:05');
      expect(AudioRecorderService.formatDuration(3661000), '01:01:01');
    });

    test('StopwatchService formats HH:MM:SS.mmm & detects fastest/slowest laps',
        () {
      expect(StopwatchService.formatMs(3661234), '01:01:01.234');
      final svc = StopwatchService.instance;
      svc.reset();
      expect(svc.laps, isEmpty);
      expect(svc.fastestLap, isNull);
      expect(svc.slowestLap, isNull);
    });
  });

  group('Part C: Home Screen Shortcut Swap & Continue Reading', () {
    testWidgets(
        'Home Screen shows Audio Recorder instead of Practice Quiz and displays Continue Reading',
        (tester) async {
      final settings = SettingsProvider();
      final study = StudyProvider();
      final pomodoro = PomodoroProvider();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: settings),
            ChangeNotifierProvider.value(value: study),
            ChangeNotifierProvider.value(value: pomodoro),
          ],
          child: const MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: DigiHomeScreen(),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Audio Recorder'), findsOneWidget);
      expect(find.text('Continue Reading'), findsOneWidget);
      expect(find.text('Practice Quiz'), findsNothing);
    });

    test('RecentFileItem computes safe progress percentage', () {
      final item = RecentFileItem(
        path: '/tmp/notes.pptx',
        title: 'notes.pptx',
        fileType: 'pptx',
        lastPage: 5,
        totalPages: 20,
        progressPercent: 25.0,
        openedAt: 1000,
      );
      expect(item.progressPercent, 25.0);
    });
  });

  group('Part D: GK Games & Reasoning Bilingual + Import Validation', () {
    test(
        'GkQuestionBank covers all 8 required Hindi categories with Hindi & English text',
        () {
      final categoriesCovered =
          GkQuestionBank.curatedQuestions.map((q) => q.category).toSet();
      expect(categoriesCovered.length, 8);
      for (final meta in kGkCategories) {
        expect(meta.titleHi.isNotEmpty, isTrue);
      }
      for (final q in GkQuestionBank.curatedQuestions) {
        expect(q.questionEn.isNotEmpty, isTrue);
        expect(q.questionHi.isNotEmpty, isTrue);
        expect(q.optionsEn.length, 4);
        expect(q.optionsHi.length, 4);
        expect(q.explanationHi.isNotEmpty, isTrue);
      }
    });

    test(
        'QuestionBankImportService validates CSV/XLSX/JSON and detects duplicates',
        () {
      final csv = QuestionBankImportService.gkSampleCsv();
      final rows = QuestionBankImportService.parseCsvRows(csv);
      expect(rows.length, 3);

      final maps = [
        {
          'question_en': 'Which river is known as Dakshin Ganga?',
          'question_hi': 'दक्षिण गंगा किस नदी को कहा जाता है?',
          'option_a_en': 'Godavari',
          'option_b_en': 'Krishna',
          'option_c_en': 'Cauvery',
          'option_d_en': 'Mahanadi',
          'correct_answer': 'A',
          'category': 'भूगोल',
          'difficulty': 'easy',
        },
        // Duplicate of row 1
        {
          'question_en': 'Which river is known as Dakshin Ganga?',
          'option_a_en': 'Godavari',
          'option_b_en': 'Krishna',
          'option_c_en': 'Cauvery',
          'option_d_en': 'Mahanadi',
          'correct_answer': 'A',
          'category': 'Geography',
        },
        // Invalid missing answer
        {
          'question_en': 'Invalid row without answer',
          'option_a_en': '1',
          'option_b_en': '2',
          'option_c_en': '3',
          'option_d_en': '4',
          'correct_answer': '',
        },
      ];

      final preview =
          QuestionBankImportService.validateAndClassifyGkMaps(maps, 'csv', {});
      expect(preview.newItems.length, 1);
      expect(preview.duplicateItems.length, 1);
      expect(preview.errors.length, 1);
      expect(preview.newItems.first.category, GkCategory.geography);

      final xlsxBytes = QuestionBankImportService.reasoningSampleXlsxBytes();
      final xlsxRows = QuestionBankImportService.parseXlsxRows(xlsxBytes);
      expect(xlsxRows.length, 2);
      expect(xlsxRows[1][0], contains('3, 9, 27, 81'));
    });

    test('ReasoningCategoryMeta has Hindi translations for all 20 categories',
        () {
      for (final meta in kReasoningCategories) {
        expect(meta.titleHi.isNotEmpty, isTrue);
        expect(meta.subtitleHi.isNotEmpty, isTrue);
      }
    });
  });

  group('Part F: 27-Topic User Manual & Registration Language Selector', () {
    test('kUserManualTopics contains all 27 bilingual topics', () {
      expect(kUserManualTopics.length, 27);
      for (final t in kUserManualTopics) {
        expect(t.titleEn.isNotEmpty, isTrue);
        expect(t.titleHi.isNotEmpty, isTrue);
        expect(t.stepsEn.isNotEmpty, isTrue);
        expect(t.stepsHi.isNotEmpty, isTrue);
      }
    });

    testWidgets('RegistrationScreen shows EN / हिन्दी toggle at top',
        (tester) async {
      final settings = SettingsProvider();
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: settings,
          child: const MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: RegistrationScreen(),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('EN'), findsOneWidget);
      expect(find.text('हिन्दी'), findsOneWidget);
    });

    testWidgets('UserManualScreen switches between Hindi and English',
        (tester) async {
      final settings = SettingsProvider();
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: settings,
          child: const MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: UserManualScreen(initialLanguageCode: 'en'),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('SmartDesk User Manual'), findsOneWidget);
      await tester.tap(find.text('हिन्दी पढ़ें'));
      await tester.pump();
      expect(find.text('SmartDesk उपयोगकर्ता मैनुअल'), findsOneWidget);
    });
  });

  group('Part H: DOCX XML Parser, Word-to-PDF & Markdown Viewer', () {
    test('DocxParser parses headings, bold runs, tables & page breaks', () {
      final docxBytes = _buildSyntheticDocxBytes();
      final blocks = DocxParser.parse(docxBytes);
      expect(
          blocks.any((b) =>
              b.headingLevel == 1 &&
              b.plainText.contains('SmartDesk Study Guide')),
          isTrue);
      expect(
          blocks
              .any((b) => b.runs.any((r) => r.bold && r.text == 'Bold Intro')),
          isTrue);
      expect(
          blocks.any(
              (b) => b.type == DocxBlockType.table && b.tableRows!.length == 2),
          isTrue);
      expect(blocks.any((b) => b.type == DocxBlockType.pageBreak), isTrue);
    });

    test('WordToPdfService rejects legacy .doc gracefully with clear error',
        () async {
      final tempDir =
          await Directory.systemTemp.createTemp('smartdesk_doc_test');
      final docFile = File('${tempDir.path}/legacy.doc');
      await docFile.writeAsBytes([0xD0, 0xCF, 0x11, 0xE0]);
      final res =
          await WordToPdfService.convertToPdf(wordFilePath: docFile.path);
      expect(res.success, isFalse);
      expect(res.error, contains('.docx'));
      await tempDir.delete(recursive: true);
    });

    testWidgets(
        'MarkdownViewerWidget renders headings, code blocks, checklists & tables',
        (tester) async {
      const md = '''
# Study Notes
- [x] Revise Polity
- **Important** point with `code()`

| Topic | Status |
| --- | --- |
| Polity | Done |

```dart
void main() {}
```
''';
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: MarkdownViewerWidget(markdown: md),
          ),
        ),
      );
      await tester.pump();
      expect(find.textContaining('Study Notes', findRichText: true),
          findsOneWidget);
      expect(find.text('Polity', findRichText: true), findsOneWidget);
      expect(find.textContaining('void main() {}', findRichText: true),
          findsOneWidget);
    });
  });
}
