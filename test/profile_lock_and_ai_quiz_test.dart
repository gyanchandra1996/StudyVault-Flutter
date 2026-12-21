import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:study_vault_flutter/database/app_database.dart';
import 'package:study_vault_flutter/database/user_profile_repo.dart';
import 'package:study_vault_flutter/providers/settings_provider.dart';
import 'package:study_vault_flutter/services/ai_service.dart';
import 'helpers/fake_database_factory.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    AppDatabase.setTestDatabase(FakeDatabase());
  });

  tearDownAll(() {
    AppDatabase.setTestDatabase(null);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    UserProfileRepo().clearCache();
  });

  group('Multi-profile lock, biometric & data isolation', () {
    test(
        'AppDatabase isolates db files and prefs keys per profile while keeping default legacy',
        () async {
      await AppDatabase.instance.switchForProfile('default');
      expect(AppDatabase.dbFileNameForProfile('default'), 'study_vault_v2.db');
      expect(AppDatabase.profileScopedKey('category_quizzes_v1'),
          'category_quizzes_v1');

      await AppDatabase.instance.switchForProfile('profile_12345');
      expect(AppDatabase.dbFileNameForProfile('profile_12345'),
          'study_vault_profile_profile_12345.db');
      expect(
        AppDatabase.profileScopedKey('category_quizzes_v1'),
        'category_quizzes_v1__profile_profile_12345',
      );
      await AppDatabase.instance.switchForProfile('default');
    });

    test(
        'Per-profile PIN/biometric flags stay independent and switching while logged out never auto-logs-in',
        () async {
      final settings = SettingsProvider();
      await Future<void>.delayed(const Duration(milliseconds: 80));

      // Create profile A with PIN 1111 and PIN lock ON
      await settings.registerUser(
        name: 'Alice',
        pin: '1111',
        targetExam: 'UPSC',
        createNew: false,
        enablePinLock: true,
        enableBiometric: false,
      );
      final aliceId = settings.userProfile.id;
      expect(settings.isRegistered, isTrue);
      expect(settings.isLockEnabled, isTrue);
      expect(settings.isBiometricEnabled, isFalse);

      // Create profile B with PIN 2222, PIN lock OFF, biometric ON
      await settings.registerUser(
        name: 'Bob',
        pin: '2222',
        targetExam: 'SSC',
        createNew: true,
        enablePinLock: false,
        enableBiometric: true,
      );
      final bobId = settings.userProfile.id;
      expect(bobId, isNot(equals(aliceId)));
      expect(settings.allProfiles.length, 2);
      expect(settings.userProfile.targetExams, ['SSC']);
      expect(settings.isLockEnabled, isFalse);
      expect(settings.isBiometricEnabled, isTrue);

      // Logout from Bob
      await settings.logout();
      expect(settings.isRegistered, isFalse);
      expect(settings.isAppUnlocked, isFalse);

      // Switch to Alice while logged out -> MUST stay logged out and require Alice's PIN (1111)
      await settings.switchProfile(aliceId, keepLoggedOut: true);
      expect(settings.isRegistered, isFalse);
      expect(settings.userProfile.id, aliceId);
      expect(settings.isLockEnabled, isTrue);
      expect(settings.isBiometricEnabled, isFalse);

      // Bob's PIN must NOT open Alice's profile
      final wrongLogin = await settings.loginWithPin('2222');
      expect(wrongLogin, isFalse);
      expect(settings.isRegistered, isFalse);

      // Alice's PIN MUST open Alice's profile
      final rightLogin = await settings.loginWithPin('1111');
      expect(rightLogin, isTrue);
      expect(settings.isRegistered, isTrue);
      expect(settings.isAppUnlocked, isTrue);
      expect(settings.userProfile.id, aliceId);

      // Toggle Alice's PIN off without affecting Bob's settings
      await settings.setLockPin(false, '1111');
      expect(settings.isLockEnabled, isFalse);

      // Switch back to Bob -> Bob still has biometric ON and PIN OFF
      await settings.switchProfile(bobId, keepLoggedOut: true);
      expect(settings.isLockEnabled, isFalse);
      expect(settings.isBiometricEnabled, isTrue);
      expect(settings.isRegistered, isFalse);

      await AppDatabase.instance.switchForProfile('default');
    });

    test(
        'Editing existing profile keeps same id and does not duplicate profiles',
        () async {
      final settings = SettingsProvider();
      await Future<void>.delayed(const Duration(milliseconds: 80));

      await settings.registerUser(
        name: 'Gyan',
        pin: '4321',
        targetExam: 'DSSSB',
        createNew: false,
        enablePinLock: true,
      );
      expect(settings.allProfiles.length, 1);

      final updated = settings.userProfile.copyWith(name: 'Gyan Updated');
      await settings.updateUserProfile(updated);
      expect(settings.allProfiles.length, 1);
      expect(settings.userProfile.name, 'Gyan Updated');
      expect(settings.userProfile.pin, '4321');
      expect(settings.userProfile.isLockEnabled, isTrue);
    });
  });

  group('AiService quiz JSON parsing', () {
    test(
        'Parses markdown-fenced array, wrapper object, alternate keys, and letter answers',
        () {
      const fenced = '''
Here are your questions:
```json
[
  {
    "question": "What is FIFO?",
    "optionA": "Stack",
    "optionB": "Queue",
    "optionC": "Tree",
    "optionD": "Graph",
    "correctIndex": "B",
    "explanation": "Queue follows FIFO."
  }
]
```
''';
      final q1 = AiService.parseQuizQuestionsFromResponse(fenced,
          fallbackSubject: 'DSA', count: 5);
      expect(q1.length, 1);
      expect(q1.first.questionText, 'What is FIFO?');
      expect(q1.first.correctOptionIndex, 1);
      expect(q1.first.subject, 'DSA');

      const wrapped = '''
{
  "questions": [
    {
      "question_text": "What is 2+2?",
      "options": ["2", "3", "4", "5"],
      "correct_index": "2",
      "explanation": "Simple math {check}."
    }
  ]
}
''';
      final q2 = AiService.parseQuizQuestionsFromResponse(wrapped,
          fallbackSubject: 'Math', count: 5);
      expect(q2.length, 1);
      expect(q2.first.optionC, '4');
      expect(q2.first.correctOptionIndex, 2);
    });

    test(
        'Recovers complete objects from truncated JSON array with nested braces',
        () {
      const truncated = '''
[
  {
    "question": "In C, what does {0} mean?",
    "optionA": "Zero-init",
    "optionB": "Error",
    "optionC": "Null",
    "optionD": "EOF",
    "correctIndex": 0,
    "explanation": "Initializes aggregate to {0}."
  },
  {
    "question": "Incomplete question...
''';
      final parsed = AiService.parseQuizQuestionsFromResponse(truncated,
          fallbackSubject: 'C', count: 5);
      expect(parsed.length, 1);
      expect(parsed.first.questionText, contains('{0}'));
      expect(parsed.first.correctOptionIndex, 0);
    });
  });
}
