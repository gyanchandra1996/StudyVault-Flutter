import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:study_vault_flutter/services/weather_service.dart';
import 'package:study_vault_flutter/widgets/cloudy_hero_banner.dart';

void main() {
  const sampleWeather = WeatherSnapshot(
    city: 'New Delhi',
    latitude: 28.6139,
    longitude: 77.2090,
    temperatureC: 13.0,
    weatherCode: 2,
    isDay: true,
    fetchedAtMs: 1700000000000,
    aqi: 339,
  );

  Widget wrap(Widget child, {Brightness brightness = Brightness.light}) {
    return MaterialApp(
      theme: ThemeData(brightness: brightness),
      home: Scaffold(
        backgroundColor: brightness == Brightness.dark
            ? const Color(0xFF0F172A)
            : const Color(0xFFF6F5FF),
        body: Center(child: child),
      ),
    );
  }

  testWidgets(
      'SmartDeskCloudyHeroBanner renders details and handles all 4 taps',
      (tester) async {
    int weatherTaps = 0;
    int dateTaps = 0;
    int aqiTaps = 0;
    int greetingTaps = 0;

    await tester.binding.setSurfaceSize(const Size(393, 852));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      wrap(
        SmartDeskCloudyHeroBanner(
          weather: sampleWeather,
          greetingPrefix: 'Good Evening',
          userName: 'Gyan',
          hasTodayReminder: true,
          isDark: false,
          onWeatherTap: () => weatherTaps++,
          onDateTimeTap: () => dateTaps++,
          onAqiTap: () => aqiTaps++,
          onGreetingTap: () => greetingTaps++,
        ),
      ),
    );
    await tester.pump();

    expect(find.text('13°C'), findsOneWidget);
    expect(find.text('New Delhi'), findsOneWidget);
    expect(find.text('AQI'), findsOneWidget);
    expect(find.text('339'), findsOneWidget);
    expect(find.text('Very Poor'), findsOneWidget);
    expect(find.text('Good Evening'), findsOneWidget);
    expect(find.text('Gyan'), findsOneWidget);
    expect(find.text('👋'), findsOneWidget);

    await tester.tap(find.text('13°C'));
    await tester.tap(find.byIcon(Icons.calendar_today_outlined));
    await tester.tap(find.text('339'));
    await tester.tap(find.text('Gyan'));
    await tester.pump();

    expect(weatherTaps, 1);
    expect(dateTaps, 1);
    expect(aqiTaps, 1);
    expect(greetingTaps, 1);
  });

  testWidgets(
      'SmartDeskCloudyHeroBanner has no overflow across phone widths and dark/Hindi',
      (tester) async {
    for (final width in [320.0, 360.0, 393.0, 412.0]) {
      await tester.binding.setSurfaceSize(Size(width, 800));
      await tester.pumpWidget(
        wrap(
          SmartDeskCloudyHeroBanner(
            weather: sampleWeather.copyWithCity('Thiruvananthapuram'),
            greetingPrefix: 'शुभ संध्या',
            userName: 'Gyaneshwar',
            hasTodayReminder: true,
            isDark: width == 360.0,
            onWeatherTap: () {},
            onDateTimeTap: () {},
            onAqiTap: () {},
            onGreetingTap: () {},
          ),
          brightness: width == 360.0 ? Brightness.dark : Brightness.light,
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull,
          reason: 'Overflow or error at width $width');
    }
    addTearDown(() => tester.binding.setSurfaceSize(null));
  });

  testWidgets('Custom icons render cleanly for every weather condition',
      (tester) async {
    final codes = [
      (0, true),
      (0, false),
      (2, true),
      (2, false),
      (45, true),
      (61, true),
      (73, true),
      (95, true),
    ];

    await tester.pumpWidget(
      wrap(
        Wrap(
          spacing: 8,
          children: [
            const SmartDeskBooksCapIcon(size: 36),
            const SmartDeskBooksCapIcon(size: 36, isDark: true),
            const TargetDartIcon(size: 20),
            for (final (code, isDay) in codes)
              CloudyWeatherIcon(
                weather: WeatherSnapshot(
                  city: 'Delhi',
                  latitude: 28.6,
                  longitude: 77.2,
                  temperatureC: 18,
                  weatherCode: code,
                  isDay: isDay,
                  fetchedAtMs: 0,
                  aqi: 120,
                ),
              ),
          ],
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}

extension on WeatherSnapshot {
  WeatherSnapshot copyWithCity(String newCity) => WeatherSnapshot(
        city: newCity,
        latitude: latitude,
        longitude: longitude,
        temperatureC: temperatureC,
        weatherCode: weatherCode,
        isDay: isDay,
        fetchedAtMs: fetchedAtMs,
        aqi: aqi,
      );
}
