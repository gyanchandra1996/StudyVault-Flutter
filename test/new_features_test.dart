import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:study_vault_flutter/providers/settings_provider.dart';
import 'package:study_vault_flutter/screens/registration_screen.dart';
import 'package:study_vault_flutter/services/audio_recorder_service.dart';
import 'package:study_vault_flutter/services/daily_briefing_service.dart';
import 'package:study_vault_flutter/services/weather_service.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('SettingsProvider clamps and persists fontScale safely', () async {
    final provider = SettingsProvider();
    expect(provider.fontScale, 1.0);
    await provider.setFontScale(1.25);
    expect(provider.fontScale, 1.25);
    await provider.setFontScale(2.5);
    expect(provider.fontScale, 1.30);
    await provider.setFontScale(0.4);
    expect(provider.fontScale, 0.85);
    await provider.resetFontScale();
    expect(provider.fontScale, 1.0);
  });

  test('WeatherSnapshot supports India NAQI labels and JSON roundtrip', () {
    const snap = WeatherSnapshot(
      city: 'Noida',
      latitude: 28.5355,
      longitude: 77.3910,
      temperatureC: 20,
      weatherCode: 1,
      isDay: true,
      fetchedAtMs: 1700000000,
      aqi: 188,
      aqiStandard: 'India NAQI',
      aqiSource: 'WAQI • Sector 62',
    );
    expect(snap.aqiLabel, 'Moderate');
    final decoded = WeatherSnapshot.fromJson(snap.toJson());
    expect(decoded.city, 'Noida');
    expect(decoded.aqiStandard, 'India NAQI');
    expect(decoded.aqiSource, 'WAQI • Sector 62');
    expect(decoded.aqi, 188);
  });

  test('DailyBriefingService manages topics, custom items, and daily goals',
      () async {
    final service = DailyBriefingService.instance;
    await service.initialize();
    await service.setSelectedTopics(['Indian Polity']);
    expect(service.selectedTopics, ['Indian Polity']);
    await service.addCustomEntry(
      type: 'gk',
      topic: 'Indian Polity',
      text: 'Article 44 relates to Uniform Civil Code.',
    );
    expect(service.getFilteredFeed().any((e) => e.text.contains('Article 44')),
        isTrue);

    await service.addGoal('Complete 50 Polity MCQs');
    final added =
        service.goals.firstWhere((g) => g.title == 'Complete 50 Polity MCQs');
    expect(added.isCompleted, isFalse);
    await service.toggleGoal(added.id);
    expect(
        service.goals.firstWhere((g) => g.id == added.id).isCompleted, isTrue);

    await service.setNotifyContentMode('quote');
    expect(service.notifyContentMode, 'quote');
    final picked = service.pickEntryForNotification();
    expect(picked.type, 'quote');
    await service.setNotifyTime(9, 30);
    expect(service.notifyHour, 9);
    expect(service.notifyMinute, 30);
  });

  test('AudioRecorderService formats duration cleanly', () {
    expect(AudioRecorderService.formatDuration(0), '00:00:00');
    expect(AudioRecorderService.formatDuration(65000), '00:01:05');
  });

  testWidgets(
      'RegistrationScreen renders dark onboarding showcase and transitions to form',
      (tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => SettingsProvider(),
        child: const MaterialApp(home: RegistrationScreen()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Next'), findsOneWidget);
    expect(find.text('Your Smart\nStudy Desk'), findsOneWidget);
    expect(find.text('SmartDesk'), findsOneWidget);

    await tester.tap(find.text('Next'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Organized Notes,\nTopics & PDFs'), findsOneWidget);

    await tester.tap(find.text('Skip'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Create Your Study Profile'), findsOneWidget);

    final pinSwitch =
        tester.widget<SwitchListTile>(find.byType(SwitchListTile));
    expect(pinSwitch.activeColor, Colors.white);
    expect(pinSwitch.activeTrackColor, const Color(0xFF5B3DF5));
  });
}
