import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class WeatherSnapshot {
  final String city;
  final double latitude;
  final double longitude;
  final double temperatureC;
  final int weatherCode;
  final bool isDay;
  final int fetchedAtMs;

  const WeatherSnapshot({
    required this.city,
    required this.latitude,
    required this.longitude,
    required this.temperatureC,
    required this.weatherCode,
    required this.isDay,
    required this.fetchedAtMs,
  });

  Map<String, dynamic> toJson() => {
        'city': city,
        'latitude': latitude,
        'longitude': longitude,
        'temperatureC': temperatureC,
        'weatherCode': weatherCode,
        'isDay': isDay,
        'fetchedAtMs': fetchedAtMs,
      };

  factory WeatherSnapshot.fromJson(Map<String, dynamic> json) {
    return WeatherSnapshot(
      city: (json['city'] as String?) ?? 'Delhi',
      latitude: (json['latitude'] as num?)?.toDouble() ?? 28.6139,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 77.2090,
      temperatureC: (json['temperatureC'] as num?)?.toDouble() ?? 26.0,
      weatherCode: (json['weatherCode'] as num?)?.toInt() ?? 0,
      isDay: (json['isDay'] as bool?) ?? true,
      fetchedAtMs: (json['fetchedAtMs'] as num?)?.toInt() ?? 0,
    );
  }

  String get conditionLabel {
    if (weatherCode == 0) return isDay ? 'Clear Sky' : 'Clear Night';
    if (weatherCode <= 3) return 'Partly Cloudy';
    if (weatherCode == 45 || weatherCode == 48) return 'Foggy';
    if (weatherCode >= 51 && weatherCode <= 67) return 'Rainy';
    if (weatherCode >= 71 && weatherCode <= 77) return 'Snowy';
    if (weatherCode >= 80 && weatherCode <= 82) return 'Showers';
    if (weatherCode >= 95) return 'Thunderstorm';
    return 'Cloudy';
  }

  IconData get iconData {
    if (weatherCode == 0) return isDay ? Icons.wb_sunny_rounded : Icons.nightlight_round;
    if (weatherCode <= 3) return isDay ? Icons.wb_cloudy_rounded : Icons.nights_stay_rounded;
    if (weatherCode == 45 || weatherCode == 48) return Icons.foggy;
    if ((weatherCode >= 51 && weatherCode <= 67) || (weatherCode >= 80 && weatherCode <= 82)) {
      return Icons.water_drop_rounded;
    }
    if (weatherCode >= 71 && weatherCode <= 77) return Icons.ac_unit_rounded;
    if (weatherCode >= 95) return Icons.thunderstorm_rounded;
    return Icons.cloud_rounded;
  }

  Color get iconColor {
    if (weatherCode == 0) return isDay ? const Color(0xFFF59E0B) : const Color(0xFF6366F1);
    if (weatherCode <= 3) return const Color(0xFF0EA5E9);
    if ((weatherCode >= 51 && weatherCode <= 67) || (weatherCode >= 80 && weatherCode <= 82)) {
      return const Color(0xFF2563EB);
    }
    if (weatherCode >= 95) return const Color(0xFF7C3AED);
    return const Color(0xFF64748B);
  }
}

class WeatherCityMatch {
  final String name;
  final String admin1;
  final String country;
  final double latitude;
  final double longitude;

  const WeatherCityMatch({
    required this.name,
    required this.admin1,
    required this.country,
    required this.latitude,
    required this.longitude,
  });

  String get displayLabel {
    final parts = [name, if (admin1.isNotEmpty) admin1, if (country.isNotEmpty) country];
    return parts.join(', ');
  }
}

class WeatherService {
  WeatherService._();

  static const String _cacheKey = 'medhavi_weather_cache_v1';
  static const String _cityKey = 'medhavi_weather_saved_city_v1';

  static Future<WeatherSnapshot?> getCachedWeather() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_cacheKey);
      if (raw == null || raw.isEmpty) return null;
      return WeatherSnapshot.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  static Future<WeatherSnapshot?> loadWeather({bool forceRefresh = false}) async {
    final cached = await getCachedWeather();
    if (!forceRefresh && cached != null) {
      final ageMinutes = DateTime.now()
          .difference(DateTime.fromMillisecondsSinceEpoch(cached.fetchedAtMs))
          .inMinutes;
      if (ageMinutes < 45) {
        return cached;
      }
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      String city = 'New Delhi';
      double lat = 28.6139;
      double lon = 77.2090;

      final savedCityRaw = prefs.getString(_cityKey);
      if (savedCityRaw != null && savedCityRaw.isNotEmpty) {
        final decoded = jsonDecode(savedCityRaw) as Map<String, dynamic>;
        city = (decoded['city'] as String?) ?? city;
        lat = (decoded['lat'] as num?)?.toDouble() ?? lat;
        lon = (decoded['lon'] as num?)?.toDouble() ?? lon;
      } else {
        // Auto-detect approximate city via IP without requiring GPS permission
        try {
          final ipResp = await http
              .get(Uri.parse('https://ipwho.is/'))
              .timeout(const Duration(seconds: 5));
          if (ipResp.statusCode == 200) {
            final ipJson = jsonDecode(ipResp.body) as Map<String, dynamic>;
            if (ipJson['success'] == true) {
              final detectedCity = (ipJson['city'] as String?)?.trim();
              final dLat = (ipJson['latitude'] as num?)?.toDouble();
              final dLon = (ipJson['longitude'] as num?)?.toDouble();
              if (detectedCity != null && detectedCity.isNotEmpty && dLat != null && dLon != null) {
                city = detectedCity;
                lat = dLat;
                lon = dLon;
              }
            }
          }
        } catch (_) {}
      }

      return await fetchAndSaveForLocation(city: city, latitude: lat, longitude: lon, saveAsDefault: false);
    } catch (_) {
      return cached;
    }
  }

  static Future<WeatherSnapshot?> fetchAndSaveForLocation({
    required String city,
    required double latitude,
    required double longitude,
    bool saveAsDefault = true,
  }) async {
    try {
      final uri = Uri.parse(
        'https://api.open-meteo.com/v1/forecast'
        '?latitude=$latitude&longitude=$longitude'
        '&current=temperature_2m,weather_code,is_day&timezone=auto',
      );
      final resp = await http.get(uri).timeout(const Duration(seconds: 8));
      if (resp.statusCode != 200) return await getCachedWeather();

      final json = jsonDecode(resp.body) as Map<String, dynamic>;
      final current = json['current'] as Map<String, dynamic>?;
      if (current == null) return await getCachedWeather();

      final snapshot = WeatherSnapshot(
        city: city,
        latitude: latitude,
        longitude: longitude,
        temperatureC: (current['temperature_2m'] as num?)?.toDouble() ?? 26.0,
        weatherCode: (current['weather_code'] as num?)?.toInt() ?? 0,
        isDay: ((current['is_day'] as num?)?.toInt() ?? 1) == 1,
        fetchedAtMs: DateTime.now().millisecondsSinceEpoch,
      );

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_cacheKey, jsonEncode(snapshot.toJson()));
      if (saveAsDefault) {
        await prefs.setString(
          _cityKey,
          jsonEncode({'city': city, 'lat': latitude, 'lon': longitude}),
        );
      }
      return snapshot;
    } catch (_) {
      return await getCachedWeather();
    }
  }

  static Future<List<WeatherCityMatch>> searchCities(String query) async {
    final trimmed = query.trim();
    if (trimmed.length < 2) return [];
    try {
      final uri = Uri.parse(
        'https://geocoding-api.open-meteo.com/v1/search'
        '?name=${Uri.encodeQueryComponent(trimmed)}&count=6&language=en&format=json',
      );
      final resp = await http.get(uri).timeout(const Duration(seconds: 7));
      if (resp.statusCode != 200) return [];
      final json = jsonDecode(resp.body) as Map<String, dynamic>;
      final results = json['results'] as List<dynamic>?;
      if (results == null) return [];
      return results.map((e) {
        final m = e as Map<String, dynamic>;
        return WeatherCityMatch(
          name: (m['name'] as String?) ?? '',
          admin1: (m['admin1'] as String?) ?? '',
          country: (m['country'] as String?) ?? '',
          latitude: (m['latitude'] as num).toDouble(),
          longitude: (m['longitude'] as num).toDouble(),
        );
      }).toList();
    } catch (_) {
      return [];
    }
  }
}
