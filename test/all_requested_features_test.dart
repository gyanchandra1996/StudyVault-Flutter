import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:study_vault_flutter/data/handbook_data.dart';
import 'package:study_vault_flutter/data/handbook_hi_data.dart';
import 'package:study_vault_flutter/database/app_database.dart';
import 'package:study_vault_flutter/l10n/app_localizations.dart';
import 'package:study_vault_flutter/providers/pomodoro_provider.dart';
import 'package:study_vault_flutter/providers/settings_provider.dart';
import 'package:study_vault_flutter/providers/study_provider.dart';
import 'package:study_vault_flutter/screens/all_in_one_file_viewer_screen.dart';
import 'package:study_vault_flutter/screens/digi_home_screen.dart';
import 'package:study_vault_flutter/screens/qr_scanner_screen.dart';
import 'package:study_vault_flutter/services/daily_briefing_service.dart';
import 'package:study_vault_flutter/widgets/ai_assistant_modal.dart';
import 'package:study_vault_flutter/widgets/daily_briefing_dialog.dart';
import 'package:study_vault_flutter/widgets/quick_revision_handbook_modal.dart';
import 'package:study_vault_flutter/widgets/study_utility_tools_dialogs.dart';
import 'helpers/fake_database_factory.dart';

void main() {
  setUpAll(() {
    AppDatabase.setTestDatabase(FakeDatabase());
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('HandbookHiData translates every core entry across all 5 non-Hindi tabs',
      () {
    final maps = {
      'math': HandbookData.mathFormulas,
      'english': HandbookData.englishGrammar,
      'science': HandbookData.generalScience,
      'polity': HandbookData.polityArticles,
      'history': HandbookData.historyTimeline,
    };

    maps.forEach((tabId, entries) {
      for (final item in entries) {
        final title = item['title']!;
        final desc = item['desc']!;
        final hiTitle = HandbookHiData.translateTitle(tabId, title, true);
        final hiDesc = HandbookHiData.translateDesc(tabId, title, desc, true);
        expect(hiDesc, isNot(equals(desc)),
            reason: 'Missing Hindi desc for $tabId -> $title');
        if (tabId != 'history') {
          expect(hiTitle, isNot(equals(title)),
              reason: 'Missing Hindi title for $tabId -> $title');
        }
      }
    });
  });

  test(
      'DailyBriefingService supports add, bulk import with author, edit, and delete',
      () async {
    await DailyBriefingService.instance.reloadFromPrefs();
    final added = await DailyBriefingService.instance.addBulkCustomEntries(
      rawText:
          'Consistency wins exams | SmartDesk\nRevise daily to remember longer\nConsistency wins exams | Dup',
      type: 'quote',
      topic: 'Motivation',
    );
    expect(added, 2);
    final items = DailyBriefingService.instance.customItems;
    expect(items.length, greaterThanOrEqualTo(2));

    final target = items.firstWhere((e) => e.text == 'Consistency wins exams');
    expect(target.subtitle, 'SmartDesk');

    await DailyBriefingService.instance.updateCustomEntry(
      id: target.id,
      type: 'quote',
      topic: 'Motivation',
      text: 'Discipline beats motivation',
      subtitle: 'Updated Author',
    );
    final updated = DailyBriefingService.instance.customItems
        .firstWhere((e) => e.id == target.id);
    expect(updated.text, 'Discipline beats motivation');
    expect(updated.subtitle, 'Updated Author');

    await DailyBriefingService.instance.deleteCustomEntry(target.id);
    expect(
        DailyBriefingService.instance.customItems.any((e) => e.id == target.id),
        isFalse);
  });

  testWidgets('QR Code Generator handles long English and Hindi text',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => showQrCodeToolDialog(ctx),
                child: const Text('Open QR'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open QR'));
    await tester.pumpAndSettle();

    final longHindiText = List.filled(
      6,
      'स्मार्टडेस्क अध्ययन ऐप में अब लंबा हिन्दी व अंग्रेज़ी टेक्स्ट QR कोड आसानी से बन सकता है। ',
    ).join();
    expect(utf8.encode(longHindiText).length, greaterThan(300));

    await tester.enterText(find.byType(TextField).first, longHindiText);
    await tester.pumpAndSettle();

    expect(find.textContaining('Text too long'), findsNothing);
    expect(find.textContaining('/ 2953 UTF-8 bytes'), findsOneWidget);
  });

  testWidgets(
      'Home Instant Study Actions sits above Reminder and orders File Viewer, Audio Recorder, QR Scanner first',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(412, 915));
    addTearDown(() => tester.binding.setSurfaceSize(null));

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
    await tester.pumpAndSettle();

    final actionsDy = tester.getTopLeft(find.text('Instant Study Actions')).dy;
    final reminderDy = tester.getTopLeft(find.text('Reminder')).dy;
    expect(actionsDy, lessThan(reminderDy));

    final fileViewerDx = tester.getTopLeft(find.text('File Viewer')).dx;
    final audioDx = tester.getTopLeft(find.text('Audio Recorder')).dx;
    final qrScannerDx = tester.getTopLeft(find.text('QR Scanner')).dx;
    final aiQuizRect = tester.getRect(find.text('AI Create Quiz'));

    expect(fileViewerDx, lessThan(audioDx));
    expect(audioDx, lessThan(qrScannerDx));
    expect(aiQuizRect.right, lessThanOrEqualTo(412.0 - 14.0),
        reason: '4th Instant Study Action tile should fit inside card width');
  });

  testWidgets('Manage Startup Quotes sheet shows Create with AI option cleanly',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final settings = SettingsProvider();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: settings,
        child: MaterialApp(
          home: Builder(
            builder: (ctx) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => showManageQuotesSheet(ctx),
                  child: const Text('Open Quotes'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open Quotes'));
    await tester.pumpAndSettle();

    expect(find.text('Create with AI'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'AiAssistantModal header keeps status badge separate from action buttons on 360dp light & dark',
      (tester) async {
    for (final brightness in [Brightness.light, Brightness.dark]) {
      await tester.binding.setSurfaceSize(const Size(360, 800));
      final settings = SettingsProvider();
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: settings,
          child: MaterialApp(
            theme: ThemeData(brightness: brightness),
            home: const Scaffold(body: AiAssistantModal()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final badgeFinder = find.textContaining(
        RegExp(r'Online|Built-in Offline'),
      );
      expect(badgeFinder, findsOneWidget);
      final badgeRect = tester.getRect(badgeFinder);
      final voiceRect =
          tester.getRect(find.byTooltip('Voice & Speech Settings'));
      final profileRect = tester.getRect(find.byTooltip('About Me & Memory'));
      final closeRect = tester.getRect(find.byTooltip('Close'));

      expect(badgeRect.overlaps(voiceRect), isFalse,
          reason: 'Status badge overlaps Voice button in $brightness');
      expect(badgeRect.overlaps(profileRect), isFalse,
          reason: 'Status badge overlaps Profile button in $brightness');
      expect(badgeRect.overlaps(closeRect), isFalse,
          reason: 'Status badge overlaps Close button in $brightness');
      expect(tester.takeException(), isNull);
    }
    addTearDown(() => tester.binding.setSurfaceSize(null));
  });

  testWidgets('QuickRevisionHandbookModal renders bilingual Hindi mode cleanly',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(412, 915));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    SharedPreferences.setMockInitialValues({'appLocaleCode': 'hi'});
    final settings = SettingsProvider();
    await settings.reloadFromPrefs();

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: settings,
        child: const MaterialApp(
          locale: Locale('hi'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: QuickRevisionHandbookModal(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('परीक्षा रिविज़न एवं हैंडबुक'), findsOneWidget);
    expect(find.text('गणित सूत्र'), findsOneWidget);
    expect(find.text('संख्या पद्धति एवं विभाज्यता नियम'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('QrScannerScreen uses transparent AppBar and renders cleanly',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: QrScannerScreen()));
    await tester.pump();
    final appBar = tester.widget<AppBar>(find.byType(AppBar));
    expect(appBar.backgroundColor, Colors.transparent);
    expect(tester.takeException(), isNull);
  });

  testWidgets('AllInOneFileViewerScreen renders exact reference layout cleanly',
      (tester) async {
    for (final size in [const Size(360, 800), const Size(412, 915)]) {
      await tester.binding.setSurfaceSize(size);
      await tester
          .pumpWidget(const MaterialApp(home: AllInOneFileViewerScreen()));
      await tester.pumpAndSettle();

      expect(find.text('My Document Viewer'), findsOneWidget);
      expect(find.text('Hello!'), findsOneWidget);
      expect(find.text('All Files'), findsOneWidget);
      expect(find.text('My Documents'), findsOneWidget);
      expect(find.text('Study Material'), findsOneWidget);
      expect(find.text('Excel Sheets'), findsOneWidget);
      expect(find.text('Presentations'), findsOneWidget);
      expect(find.text('Documents'), findsOneWidget);
      expect(find.text('Quick Access'), findsOneWidget);
      expect(find.text('Folders'), findsOneWidget);
      expect(find.text('Recent Files'), findsOneWidget);
      expect(find.text('Favourites'), findsOneWidget);
      expect(find.text('My Creation'), findsOneWidget);
      expect(find.text('Images to PDF'), findsOneWidget);
      expect(find.text('Start Now'), findsOneWidget);
      expect(find.text('PDF Tools'), findsOneWidget);
      expect(find.text('Merge PDF'), findsOneWidget);
      expect(find.text('Compress PDF'), findsOneWidget);
      expect(
        tester.getBottomLeft(find.text('PDF Tools')).dy,
        lessThanOrEqualTo(size.height - 68),
        reason: 'PDF Tools footer row should fit with zero scroll at $size',
      );
      final regions = tester
          .widgetList<AnnotatedRegion<SystemUiOverlayStyle>>(
            find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
          )
          .toList();
      expect(
        regions.any((r) => r.value.statusBarIconBrightness == Brightness.light),
        isTrue,
        reason: 'Expected light status bar icons on purple wavy header',
      );
      expect(tester.takeException(), isNull,
          reason: 'Overflow or error at $size');
    }
    addTearDown(() => tester.binding.setSurfaceSize(null));
  });
}
