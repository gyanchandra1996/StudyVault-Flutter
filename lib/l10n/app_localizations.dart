import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_hi.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale) : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate = _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates = <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('hi')
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'SmartDesk'**
  String get appTitle;

  /// No description provided for @appSubtitle.
  ///
  /// In en, this message translates to:
  /// **'SMART STUDY WORKSPACE'**
  String get appSubtitle;

  /// No description provided for @languageName.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageName;

  /// No description provided for @hindiName.
  ///
  /// In en, this message translates to:
  /// **'हिन्दी'**
  String get hindiName;

  /// No description provided for @switchLanguage.
  ///
  /// In en, this message translates to:
  /// **'Switch Language'**
  String get switchLanguage;

  /// No description provided for @chooseLanguage.
  ///
  /// In en, this message translates to:
  /// **'Choose App Language'**
  String get chooseLanguage;

  /// No description provided for @navHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// No description provided for @navStudy.
  ///
  /// In en, this message translates to:
  /// **'Study'**
  String get navStudy;

  /// No description provided for @navAiTutor.
  ///
  /// In en, this message translates to:
  /// **'AI Tutor'**
  String get navAiTutor;

  /// No description provided for @navUtility.
  ///
  /// In en, this message translates to:
  /// **'Utility'**
  String get navUtility;

  /// No description provided for @navSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get navSettings;

  /// No description provided for @goodMorning.
  ///
  /// In en, this message translates to:
  /// **'Good Morning'**
  String get goodMorning;

  /// No description provided for @goodAfternoon.
  ///
  /// In en, this message translates to:
  /// **'Good Afternoon'**
  String get goodAfternoon;

  /// No description provided for @goodEvening.
  ///
  /// In en, this message translates to:
  /// **'Good Evening'**
  String get goodEvening;

  /// No description provided for @setTargetExam.
  ///
  /// In en, this message translates to:
  /// **'Set Target Exam'**
  String get setTargetExam;

  /// No description provided for @seeAll.
  ///
  /// In en, this message translates to:
  /// **'See All'**
  String get seeAll;

  /// No description provided for @reminderSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Reminder'**
  String get reminderSectionTitle;

  /// No description provided for @activeAlarmsTitle.
  ///
  /// In en, this message translates to:
  /// **'Active Alarms'**
  String get activeAlarmsTitle;

  /// No description provided for @nextAlarm.
  ///
  /// In en, this message translates to:
  /// **'Next Alarm'**
  String get nextAlarm;

  /// No description provided for @noActiveAlarms.
  ///
  /// In en, this message translates to:
  /// **'No active alarms set'**
  String get noActiveAlarms;

  /// No description provided for @setAlarm.
  ///
  /// In en, this message translates to:
  /// **'Set Alarm'**
  String get setAlarm;

  /// No description provided for @weeklyReadingReport.
  ///
  /// In en, this message translates to:
  /// **'Weekly Reading Report'**
  String get weeklyReadingReport;

  /// No description provided for @continueReadingTitle.
  ///
  /// In en, this message translates to:
  /// **'Continue Reading'**
  String get continueReadingTitle;

  /// No description provided for @continueReadingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Pick up where you left off'**
  String get continueReadingSubtitle;

  /// No description provided for @noRecentReading.
  ///
  /// In en, this message translates to:
  /// **'No recent books or documents yet'**
  String get noRecentReading;

  /// No description provided for @removeFromContinueReading.
  ///
  /// In en, this message translates to:
  /// **'Remove from Continue Reading'**
  String get removeFromContinueReading;

  /// No description provided for @vaultTitle.
  ///
  /// In en, this message translates to:
  /// **'Vault'**
  String get vaultTitle;

  /// No description provided for @vaultSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your Study Locker'**
  String get vaultSubtitle;

  /// No description provided for @ebookTitle.
  ///
  /// In en, this message translates to:
  /// **'E Book'**
  String get ebookTitle;

  /// No description provided for @ebookSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Read & Learn'**
  String get ebookSubtitle;

  /// No description provided for @brainGamesTitle.
  ///
  /// In en, this message translates to:
  /// **'Brain Games'**
  String get brainGamesTitle;

  /// No description provided for @brainGamesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Play & Boost'**
  String get brainGamesSubtitle;

  /// No description provided for @flashcardsTitle.
  ///
  /// In en, this message translates to:
  /// **'Flashcards'**
  String get flashcardsTitle;

  /// No description provided for @flashcardsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Revise & Memorize'**
  String get flashcardsSubtitle;

  /// No description provided for @instantStudyActions.
  ///
  /// In en, this message translates to:
  /// **'Instant Study Actions'**
  String get instantStudyActions;

  /// No description provided for @actionAudioRecorder.
  ///
  /// In en, this message translates to:
  /// **'Audio Recorder'**
  String get actionAudioRecorder;

  /// No description provided for @actionAudioRecorderSub.
  ///
  /// In en, this message translates to:
  /// **'Voice Notes'**
  String get actionAudioRecorderSub;

  /// No description provided for @actionAiCreateQuiz.
  ///
  /// In en, this message translates to:
  /// **'AI Create Quiz'**
  String get actionAiCreateQuiz;

  /// No description provided for @actionAiCreateQuizSub.
  ///
  /// In en, this message translates to:
  /// **'Topic to Quiz'**
  String get actionAiCreateQuizSub;

  /// No description provided for @actionImportCsv.
  ///
  /// In en, this message translates to:
  /// **'Import CSV'**
  String get actionImportCsv;

  /// No description provided for @actionImportCsvSub.
  ///
  /// In en, this message translates to:
  /// **'Question Bank'**
  String get actionImportCsvSub;

  /// No description provided for @actionFileViewer.
  ///
  /// In en, this message translates to:
  /// **'File Viewer'**
  String get actionFileViewer;

  /// No description provided for @actionFileViewerSub.
  ///
  /// In en, this message translates to:
  /// **'PDF, XLS, PPT, MD'**
  String get actionFileViewerSub;

  /// No description provided for @actionPracticeQuiz.
  ///
  /// In en, this message translates to:
  /// **'Practice Quiz'**
  String get actionPracticeQuiz;

  /// No description provided for @sidebarSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search any tool or screen...'**
  String get sidebarSearchHint;

  /// No description provided for @sidebarGroupHome.
  ///
  /// In en, this message translates to:
  /// **'HOME'**
  String get sidebarGroupHome;

  /// No description provided for @sidebarGroupStudyExams.
  ///
  /// In en, this message translates to:
  /// **'STUDY & EXAMS'**
  String get sidebarGroupStudyExams;

  /// No description provided for @sidebarGroupStudyTools.
  ///
  /// In en, this message translates to:
  /// **'STUDY TOOLS'**
  String get sidebarGroupStudyTools;

  /// No description provided for @sidebarGroupUtilities.
  ///
  /// In en, this message translates to:
  /// **'UTILITIES'**
  String get sidebarGroupUtilities;

  /// No description provided for @sidebarGroupDocuments.
  ///
  /// In en, this message translates to:
  /// **'DOCUMENT & FILE TOOLS'**
  String get sidebarGroupDocuments;

  /// No description provided for @sidebarGroupReminders.
  ///
  /// In en, this message translates to:
  /// **'REMINDERS & PRODUCTIVITY'**
  String get sidebarGroupReminders;

  /// No description provided for @sidebarGroupSecurity.
  ///
  /// In en, this message translates to:
  /// **'SECURITY & STORAGE'**
  String get sidebarGroupSecurity;

  /// No description provided for @sidebarGroupHelp.
  ///
  /// In en, this message translates to:
  /// **'HELP & SUPPORT'**
  String get sidebarGroupHelp;

  /// No description provided for @sidebarGroupSettings.
  ///
  /// In en, this message translates to:
  /// **'SETTINGS'**
  String get sidebarGroupSettings;

  /// No description provided for @menuHomeDashboard.
  ///
  /// In en, this message translates to:
  /// **'Home Dashboard'**
  String get menuHomeDashboard;

  /// No description provided for @menuContinueReading.
  ///
  /// In en, this message translates to:
  /// **'Continue Reading'**
  String get menuContinueReading;

  /// No description provided for @menuWeeklyReport.
  ///
  /// In en, this message translates to:
  /// **'Weekly Reading Report'**
  String get menuWeeklyReport;

  /// No description provided for @menuStudyDashboard.
  ///
  /// In en, this message translates to:
  /// **'Study Dashboard'**
  String get menuStudyDashboard;

  /// No description provided for @menuTargetExam.
  ///
  /// In en, this message translates to:
  /// **'Target Exam'**
  String get menuTargetExam;

  /// No description provided for @menuSyllabusTracker.
  ///
  /// In en, this message translates to:
  /// **'Syllabus Tracker'**
  String get menuSyllabusTracker;

  /// No description provided for @menuPracticeQuiz.
  ///
  /// In en, this message translates to:
  /// **'Practice Quiz'**
  String get menuPracticeQuiz;

  /// No description provided for @menuAiCreateQuiz.
  ///
  /// In en, this message translates to:
  /// **'AI Create Quiz'**
  String get menuAiCreateQuiz;

  /// No description provided for @menuQuestionBank.
  ///
  /// In en, this message translates to:
  /// **'Question Bank'**
  String get menuQuestionBank;

  /// No description provided for @menuFlashcards.
  ///
  /// In en, this message translates to:
  /// **'Flashcards'**
  String get menuFlashcards;

  /// No description provided for @menuEbookLibrary.
  ///
  /// In en, this message translates to:
  /// **'E-Book Library'**
  String get menuEbookLibrary;

  /// No description provided for @menuGkGames.
  ///
  /// In en, this message translates to:
  /// **'GK Games'**
  String get menuGkGames;

  /// No description provided for @menuReasoningGames.
  ///
  /// In en, this message translates to:
  /// **'Reasoning Games'**
  String get menuReasoningGames;

  /// No description provided for @menuAudioRecorder.
  ///
  /// In en, this message translates to:
  /// **'Audio Recorder'**
  String get menuAudioRecorder;

  /// No description provided for @menuReadingHistory.
  ///
  /// In en, this message translates to:
  /// **'Reading History'**
  String get menuReadingHistory;

  /// No description provided for @menuStopwatch.
  ///
  /// In en, this message translates to:
  /// **'Stopwatch'**
  String get menuStopwatch;

  /// No description provided for @menuStudyTimer.
  ///
  /// In en, this message translates to:
  /// **'Study Timer'**
  String get menuStudyTimer;

  /// No description provided for @menuCurrencyConverter.
  ///
  /// In en, this message translates to:
  /// **'Currency Converter'**
  String get menuCurrencyConverter;

  /// No description provided for @menuQrGenerator.
  ///
  /// In en, this message translates to:
  /// **'QR Code Generator'**
  String get menuQrGenerator;

  /// No description provided for @menuAgeCalculator.
  ///
  /// In en, this message translates to:
  /// **'Age Calculator'**
  String get menuAgeCalculator;

  /// No description provided for @menuBmiCalculator.
  ///
  /// In en, this message translates to:
  /// **'BMI Calculator'**
  String get menuBmiCalculator;

  /// No description provided for @menuCalculator.
  ///
  /// In en, this message translates to:
  /// **'Calculator'**
  String get menuCalculator;

  /// No description provided for @menuFileViewer.
  ///
  /// In en, this message translates to:
  /// **'File Viewer'**
  String get menuFileViewer;

  /// No description provided for @menuPdfViewer.
  ///
  /// In en, this message translates to:
  /// **'PDF Viewer'**
  String get menuPdfViewer;

  /// No description provided for @menuPdfEditLibrary.
  ///
  /// In en, this message translates to:
  /// **'PDF Edit Library'**
  String get menuPdfEditLibrary;

  /// No description provided for @menuWordViewer.
  ///
  /// In en, this message translates to:
  /// **'Word Viewer'**
  String get menuWordViewer;

  /// No description provided for @menuExcelViewer.
  ///
  /// In en, this message translates to:
  /// **'Excel Viewer'**
  String get menuExcelViewer;

  /// No description provided for @menuPptViewer.
  ///
  /// In en, this message translates to:
  /// **'PowerPoint Viewer'**
  String get menuPptViewer;

  /// No description provided for @menuMarkdownViewer.
  ///
  /// In en, this message translates to:
  /// **'Markdown Viewer'**
  String get menuMarkdownViewer;

  /// No description provided for @menuWordToPdf.
  ///
  /// In en, this message translates to:
  /// **'Word to PDF Converter'**
  String get menuWordToPdf;

  /// No description provided for @menuImportCsv.
  ///
  /// In en, this message translates to:
  /// **'Import CSV'**
  String get menuImportCsv;

  /// No description provided for @menuBackupRestore.
  ///
  /// In en, this message translates to:
  /// **'Backup & Restore'**
  String get menuBackupRestore;

  /// No description provided for @menuReminders.
  ///
  /// In en, this message translates to:
  /// **'Reminders'**
  String get menuReminders;

  /// No description provided for @menuAlarms.
  ///
  /// In en, this message translates to:
  /// **'Alarms'**
  String get menuAlarms;

  /// No description provided for @menuNotifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get menuNotifications;

  /// No description provided for @menuStudyPlanner.
  ///
  /// In en, this message translates to:
  /// **'Study Planner'**
  String get menuStudyPlanner;

  /// No description provided for @menuVault.
  ///
  /// In en, this message translates to:
  /// **'Vault'**
  String get menuVault;

  /// No description provided for @menuBiometricAuth.
  ///
  /// In en, this message translates to:
  /// **'Biometric Authentication'**
  String get menuBiometricAuth;

  /// No description provided for @menuBackup.
  ///
  /// In en, this message translates to:
  /// **'Backup'**
  String get menuBackup;

  /// No description provided for @menuRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get menuRestore;

  /// No description provided for @menuUserManual.
  ///
  /// In en, this message translates to:
  /// **'User Manual'**
  String get menuUserManual;

  /// No description provided for @menuHindiManual.
  ///
  /// In en, this message translates to:
  /// **'Hindi Manual'**
  String get menuHindiManual;

  /// No description provided for @menuEnglishManual.
  ///
  /// In en, this message translates to:
  /// **'English Manual'**
  String get menuEnglishManual;

  /// No description provided for @menuAboutApp.
  ///
  /// In en, this message translates to:
  /// **'About App'**
  String get menuAboutApp;

  /// No description provided for @menuHelpSupport.
  ///
  /// In en, this message translates to:
  /// **'Help & Support'**
  String get menuHelpSupport;

  /// No description provided for @menuLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get menuLanguage;

  /// No description provided for @menuDarkLightMode.
  ///
  /// In en, this message translates to:
  /// **'Light Mode / Dark Mode'**
  String get menuDarkLightMode;

  /// No description provided for @menuNotificationSettings.
  ///
  /// In en, this message translates to:
  /// **'Notification Settings'**
  String get menuNotificationSettings;

  /// No description provided for @menuPrivacySettings.
  ///
  /// In en, this message translates to:
  /// **'Privacy Settings'**
  String get menuPrivacySettings;

  /// No description provided for @menuAppLock.
  ///
  /// In en, this message translates to:
  /// **'App Lock'**
  String get menuAppLock;

  /// No description provided for @menuDataManagement.
  ///
  /// In en, this message translates to:
  /// **'Data Management'**
  String get menuDataManagement;

  /// No description provided for @regCreateProfile.
  ///
  /// In en, this message translates to:
  /// **'Create Your Study Profile'**
  String get regCreateProfile;

  /// No description provided for @regSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Personalize SmartDesk for your exams'**
  String get regSubtitle;

  /// No description provided for @regFullName.
  ///
  /// In en, this message translates to:
  /// **'Full Name *'**
  String get regFullName;

  /// No description provided for @regPinLabel.
  ///
  /// In en, this message translates to:
  /// **'4-Digit Security PIN *'**
  String get regPinLabel;

  /// No description provided for @regStreamLabel.
  ///
  /// In en, this message translates to:
  /// **'Target Stream / Exam'**
  String get regStreamLabel;

  /// No description provided for @regSubmit.
  ///
  /// In en, this message translates to:
  /// **'Register & Access SmartDesk'**
  String get regSubmit;

  /// No description provided for @regSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get regSkip;

  /// No description provided for @regNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get regNext;

  /// No description provided for @regGetStarted.
  ///
  /// In en, this message translates to:
  /// **'Get Started'**
  String get regGetStarted;

  /// No description provided for @notifActionStopAlarm.
  ///
  /// In en, this message translates to:
  /// **'Stop Alarm'**
  String get notifActionStopAlarm;

  /// No description provided for @notifActionDismiss.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get notifActionDismiss;

  /// No description provided for @notifActionSnooze.
  ///
  /// In en, this message translates to:
  /// **'Snooze'**
  String get notifActionSnooze;

  /// No description provided for @notifActionTurnOff.
  ///
  /// In en, this message translates to:
  /// **'Turn Off Reminder'**
  String get notifActionTurnOff;

  /// No description provided for @notifActionMarkCompleted.
  ///
  /// In en, this message translates to:
  /// **'Mark as Completed'**
  String get notifActionMarkCompleted;

  /// No description provided for @remindersUpcoming.
  ///
  /// In en, this message translates to:
  /// **'Upcoming'**
  String get remindersUpcoming;

  /// No description provided for @remindersCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get remindersCompleted;

  /// No description provided for @remindersMissed.
  ///
  /// In en, this message translates to:
  /// **'Missed'**
  String get remindersMissed;

  /// No description provided for @remindersHistory.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get remindersHistory;

  /// No description provided for @recurrenceNone.
  ///
  /// In en, this message translates to:
  /// **'Once'**
  String get recurrenceNone;

  /// No description provided for @recurrenceDaily.
  ///
  /// In en, this message translates to:
  /// **'Daily'**
  String get recurrenceDaily;

  /// No description provided for @recurrenceWeekly.
  ///
  /// In en, this message translates to:
  /// **'Weekly'**
  String get recurrenceWeekly;

  /// No description provided for @recurrenceMonthly.
  ///
  /// In en, this message translates to:
  /// **'Monthly'**
  String get recurrenceMonthly;

  /// No description provided for @recurrenceCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom Days'**
  String get recurrenceCustom;

  /// No description provided for @catStudy.
  ///
  /// In en, this message translates to:
  /// **'Study'**
  String get catStudy;

  /// No description provided for @catExam.
  ///
  /// In en, this message translates to:
  /// **'Exam'**
  String get catExam;

  /// No description provided for @catRevision.
  ///
  /// In en, this message translates to:
  /// **'Revision'**
  String get catRevision;

  /// No description provided for @catPersonal.
  ///
  /// In en, this message translates to:
  /// **'Personal'**
  String get catPersonal;

  /// No description provided for @catCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get catCustom;

  /// No description provided for @stopwatchTitle.
  ///
  /// In en, this message translates to:
  /// **'Stopwatch'**
  String get stopwatchTitle;

  /// No description provided for @stopwatchStart.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get stopwatchStart;

  /// No description provided for @stopwatchPause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get stopwatchPause;

  /// No description provided for @stopwatchResume.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get stopwatchResume;

  /// No description provided for @stopwatchReset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get stopwatchReset;

  /// No description provided for @stopwatchLap.
  ///
  /// In en, this message translates to:
  /// **'Lap'**
  String get stopwatchLap;

  /// No description provided for @stopwatchFastest.
  ///
  /// In en, this message translates to:
  /// **'Fastest'**
  String get stopwatchFastest;

  /// No description provided for @stopwatchSlowest.
  ///
  /// In en, this message translates to:
  /// **'Slowest'**
  String get stopwatchSlowest;

  /// No description provided for @commonSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get commonSave;

  /// No description provided for @commonCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get commonCancel;

  /// No description provided for @commonDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get commonDelete;

  /// No description provided for @commonEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get commonEdit;

  /// No description provided for @commonShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get commonShare;

  /// No description provided for @commonClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get commonClose;

  /// No description provided for @commonSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get commonSearch;

  /// No description provided for @commonYes.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get commonYes;

  /// No description provided for @commonNo.
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get commonNo;

  /// No description provided for @darkMode.
  ///
  /// In en, this message translates to:
  /// **'Dark Mode'**
  String get darkMode;

  /// No description provided for @lightMode.
  ///
  /// In en, this message translates to:
  /// **'Light Mode'**
  String get lightMode;
}

class _AppLocalizationsDelegate extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>['en', 'hi'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {


  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en': return AppLocalizationsEn();
    case 'hi': return AppLocalizationsHi();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.'
  );
}
