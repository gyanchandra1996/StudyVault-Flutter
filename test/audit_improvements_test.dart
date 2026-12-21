import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:study_vault_flutter/database/app_database.dart';
import 'helpers/fake_database_factory.dart';
import 'package:study_vault_flutter/models/target_exam_reminder.dart';
import 'package:study_vault_flutter/models/task_reminder.dart';
import 'package:study_vault_flutter/models/user_profile.dart';
import 'package:study_vault_flutter/providers/pomodoro_provider.dart';
import 'package:study_vault_flutter/providers/settings_provider.dart';
import 'package:study_vault_flutter/screens/utility_hub_screen.dart';
import 'package:study_vault_flutter/services/aarna_local_service.dart';
import 'package:study_vault_flutter/services/ai_service.dart';
import 'package:study_vault_flutter/services/csv_question_service.dart';
import 'package:study_vault_flutter/services/master_excel_service.dart';
import 'package:study_vault_flutter/services/offline_quiz_generator.dart';
import 'package:study_vault_flutter/services/task_reminder_service.dart';
import 'package:study_vault_flutter/widgets/study_calendar_sheet.dart';

void main() {
  setUpAll(() {
    AppDatabase.setTestDatabase(FakeDatabase());
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Phase 1: Study Calendar Event Highlighting & Reminders', () {
    testWidgets(
        'StudyCalendarSheet highlights exams and task reminders and shows selected date schedule',
        (tester) async {
      final now = DateTime.now();
      final examDay = DateTime(now.year, now.month, now.day == 15 ? 16 : 15);
      final examDateStr =
          '${examDay.year}-${examDay.month.toString().padLeft(2, '0')}-${examDay.day.toString().padLeft(2, '0')}';

      final reminder = TaskReminder(
        id: 'rem_cal_1',
        title: 'Revise Constitutional Articles',
        scheduledAt:
            DateTime(now.year, now.month, now.day == 18 ? 19 : 18, 9, 30),
      );
      await tester.runAsync(() async {
        await TaskReminderService.instance.addReminder(reminder);
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StudyCalendarSheet(
              initialDate: examDay,
              exams: [
                TargetExamReminder(
                  id: 1,
                  title: 'UPSC CSE Prelims',
                  examDate: examDateStr,
                  category: 'UPSC',
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Legend & selected exam schedule must be visible
      expect(find.text('Target Exam'), findsOneWidget);
      expect(find.text('Active Reminder'), findsOneWidget);
      expect(find.text('UPSC CSE Prelims'), findsOneWidget);

      // Tap the reminder day on the grid and confirm reminder appears
      final remDayLabel = '${reminder.scheduledAt.day}';
      await tester.tap(find.text(remDayLabel).last);
      await tester.pumpAndSettle();
      expect(find.text('Revise Constitutional Articles'), findsOneWidget);

      await tester.runAsync(() async {
        await TaskReminderService.instance.deleteReminder('rem_cal_1');
      });
    });
  });

  group('Phase 2: Utility Hub New Row', () {
    testWidgets(
        'UtilityHubScreen displays Voice & Exam Utilities row with Voice Recorder and 3 tools',
        (tester) async {
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => SettingsProvider()),
            ChangeNotifierProvider(create: (_) => PomodoroProvider()),
          ],
          child: const MaterialApp(
            home: UtilityHubScreen(),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Voice & Exam Utilities'), findsOneWidget);
      expect(find.text('Audio Recorder'), findsOneWidget);
      expect(find.text('Cam Scanner'), findsOneWidget);
      expect(find.text('Photo & Resize'), findsOneWidget);
      expect(find.text('Stopwatch'), findsOneWidget);
    });
  });

  group('Phase 4: CSV & Master Excel Import Hardening', () {
    test(
        'CsvQuestionService parses unquoted inch marks, Opt A/B headers, and banner rows',
        () {
      const csv = 'Practice Question Bank Export\n'
          'Stem,Opt A,Opt B,Opt C,Opt D,Answer,Category\n'
          'What is size of 5" display?,5 inch,6 inch,7 inch,8 inch,OPT A,Computer Science\n'
          'Which data structure is LIFO?,Queue,Stack,Tree,Graph,Stack,Data Structures\n'
          'Incomplete row missing opt B,Only A,,,,A,Computer Science\n';

      final res = CsvQuestionService.parseCsvQuestions(csv);
      expect(res.validCount, 2);
      expect(res.skippedCount, 1);
      expect(res.questions[0].optionA, '5 inch');
      expect(res.questions[0].correctOptionIndex, 0);
      expect(res.questions[1].correctOptionIndex,
          1); // matched option text 'Stack'
    });

    test(
        'MasterExcelService preserves empty C/D options and avoids Study Note prefix duplication',
        () {
      const csv = '--- Quiz ---\n'
          'Banner Title Row\n'
          'Question,Option A,Option B,Option C,Option D,Correct Option,Category\n'
          'Sun rises in east?,True,False,,,A,Geography\n'
          '--- Notes ---\n'
          'Title / Topic,Note Content\n'
          'Study Note,Revise Polity Art 32 daily\n';

      final parsed = MasterExcelService.parseCsvContent(csv);
      expect(parsed.quizItems.length, 1);
      expect(parsed.quizItems.first.optionC, '');
      expect(parsed.quizItems.first.optionD, '');
      expect(parsed.noteItems.length, 1);
      expect(parsed.noteItems.first.content, 'Revise Polity Art 32 daily');
    });
  });

  group('Phase 5: AI Reliability & Offline Subject Purity', () {
    test(
        'OfflineQuizGenerator does not bleed Computer/DSA into Polity or Geography into Geometry',
        () {
      final polityQs = OfflineQuizGenerator.generateOfflineQuestions(
        topic: 'Polity Practice',
        category: 'Indian Polity',
        count: 5,
      );
      expect(polityQs.length, 5);
      for (final q in polityQs) {
        final lower = q.questionText.toLowerCase();
        expect(lower.contains('lifo'), isFalse);
        expect(lower.contains('binary search'), isFalse);
        expect(lower.contains('tcp'), isFalse);
      }

      final geometryQs = OfflineQuizGenerator.generateOfflineQuestions(
        topic: 'Geometry & Mensuration',
        category: 'Math',
        count: 3,
      );
      expect(geometryQs.length, 3);
      for (final q in geometryQs) {
        final lower = q.questionText.toLowerCase();
        expect(lower.contains('narmada'), isFalse);
        expect(lower.contains('kaziranga'), isFalse);
      }
    });

    test(
        'AarnaLocalService prioritizes subject match over generic exam keyword',
        () {
      final profile = UserProfile(
        name: 'Gyan',
        targetExams: const ['UPSC CSE'],
        focusSubjects: const ['Polity'],
        strongAreas: 'Polity',
        weakAreas: 'Economics',
      );
      final polityResp = AarnaLocalService.generateOfflineResponse(
        query: 'How to revise Indian Polity for my exam?',
        profile: profile,
      );
      expect(polityResp, contains('Indian Polity'));

      final geoResp = AarnaLocalService.generateOfflineResponse(
        query: 'Indian geography river notes',
        profile: profile,
      );
      expect(geoResp, contains('Indian Geography'));
    });

    test(
        'AiService fails explicitly when API key is missing or DeepSeek Vision is requested',
        () async {
      expect(
        () => AiService.generateQuestions(
          provider: AiService.providerGemini,
          apiKey: '',
          model: 'gemini-2.5-flash',
          prompt: 'Polity',
        ),
        throwsException,
      );

      expect(
        () => AiService.solveDoubtWithImage(
          provider: AiService.providerDeepSeek,
          apiKey: 'sk-test',
          model: 'deepseek-chat',
          base64Image: 'AAAA',
        ),
        throwsException,
      );

      final models = AiService.getModelsForProvider(AiService.providerGemini);
      expect(models.any((m) => m['id'] == 'gemini-2.5-flash'), isTrue);
    });

    test(
        'SettingsProvider respects intentionally cleared API keys across reloads',
        () async {
      SharedPreferences.setMockInitialValues({'geminiApiKey': ''});
      final provider = SettingsProvider();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(provider.geminiApiKey, '');
    });
  });
}
