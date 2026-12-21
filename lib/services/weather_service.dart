import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
  final int? aqi;
  final double? pm25;
  final double? pm10;
  final int? humidity;
  final double? windSpeedKmh;
  final double? feelsLikeC;
  final String aqiStandard;
  final String aqiSource;

  const WeatherSnapshot({
    required this.city,
    required this.latitude,
    required this.longitude,
    required this.temperatureC,
    required this.weatherCode,
    required this.isDay,
    required this.fetchedAtMs,
    this.aqi,
    this.pm25,
    this.pm10,
    this.humidity,
    this.windSpeedKmh,
    this.feelsLikeC,
    this.aqiStandard = 'India NAQI',
    this.aqiSource = '',
  });

  Map<String, dynamic> toJson() => {
        'city': city,
        'latitude': latitude,
        'longitude': longitude,
        'temperatureC': temperatureC,
        'weatherCode': weatherCode,
        'isDay': isDay,
        'fetchedAtMs': fetchedAtMs,
        if (aqi != null) 'aqi': aqi,
        if (pm25 != null) 'pm25': pm25,
        if (pm10 != null) 'pm10': pm10,
        if (humidity != null) 'humidity': humidity,
        if (windSpeedKmh != null) 'windSpeedKmh': windSpeedKmh,
        if (feelsLikeC != null) 'feelsLikeC': feelsLikeC,
        'aqiStandard': aqiStandard,
        if (aqiSource.isNotEmpty) 'aqiSource': aqiSource,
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
      aqi: (json['aqi'] as num?)?.toInt(),
      pm25: (json['pm25'] as num?)?.toDouble(),
      pm10: (json['pm10'] as num?)?.toDouble(),
      humidity: (json['humidity'] as num?)?.toInt(),
      windSpeedKmh: (json['windSpeedKmh'] as num?)?.toDouble(),
      feelsLikeC: (json['feelsLikeC'] as num?)?.toDouble(),
      aqiStandard: (json['aqiStandard'] as String?) ?? 'India NAQI',
      aqiSource: (json['aqiSource'] as String?) ?? '',
    );
  }

  String get aqiLabel {
    final val = aqi;
    if (val == null) return 'N/A';
    if (aqiStandard == 'India NAQI') {
      if (val <= 50) return 'Good';
      if (val <= 100) return 'Satisfactory';
      if (val <= 200) return 'Moderate';
      if (val <= 300) return 'Poor';
      if (val <= 400) return 'Very Poor';
      return 'Severe';
    }
    if (val <= 50) return 'Good';
    if (val <= 100) return 'Moderate';
    if (val <= 150) return 'Sensitive';
    if (val <= 200) return 'Unhealthy';
    if (val <= 300) return 'Very Poor';
    return 'Hazardous';
  }

  Color get aqiColor {
    final val = aqi;
    if (val == null) return const Color(0xFF64748B);
    if (aqiStandard == 'India NAQI') {
      if (val <= 50) return const Color(0xFF16A34A);
      if (val <= 100) return const Color(0xFF65A30D);
      if (val <= 200) return const Color(0xFFEAB308);
      if (val <= 300) return const Color(0xFFF97316);
      if (val <= 400) return const Color(0xFFEF4444);
      return const Color(0xFF991B1B);
    }
    if (val <= 50) return const Color(0xFF22C55E);
    if (val <= 100) return const Color(0xFFEAB308);
    if (val <= 150) return const Color(0xFFF97316);
    if (val <= 200) return const Color(0xFFEF4444);
    if (val <= 300) return const Color(0xFF9333EA);
    return const Color(0xFF991B1B);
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
    if (weatherCode == 0) {
      return isDay ? Icons.wb_sunny_rounded : Icons.nightlight_round;
    }
    if (weatherCode <= 3) {
      return isDay ? Icons.wb_cloudy_rounded : Icons.nights_stay_rounded;
    }
    if (weatherCode == 45 || weatherCode == 48) return Icons.foggy;
    if ((weatherCode >= 51 && weatherCode <= 67) ||
        (weatherCode >= 80 && weatherCode <= 82)) {
      return Icons.water_drop_rounded;
    }
    if (weatherCode >= 71 && weatherCode <= 77) return Icons.ac_unit_rounded;
    if (weatherCode >= 95) return Icons.thunderstorm_rounded;
    return Icons.cloud_rounded;
  }

  Color get iconColor {
    if (weatherCode == 0) {
      return isDay ? const Color(0xFFF59E0B) : const Color(0xFF6366F1);
    }
    if (weatherCode <= 3) return const Color(0xFF0EA5E9);
    if ((weatherCode >= 51 && weatherCode <= 67) ||
        (weatherCode >= 80 && weatherCode <= 82)) {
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
    final parts = [
      name,
      if (admin1.isNotEmpty) admin1,
      if (country.isNotEmpty) country
    ];
    return parts.join(', ');
  }
}

class WeatherService {
  WeatherService._();

  static const String _cacheKey = 'medhavi_weather_cache_v1';
  static const String _cityKey = 'medhavi_weather_saved_city_v1';
  static const String _manualCityKey = 'medhavi_weather_manual_city_v1';
  static const String _waqiTokenKey = 'smartdesk_waqi_token_v1';
  static const String _aqiProviderKey =
      'smartdesk_aqi_provider_v1'; // 'auto' | 'waqi' | 'open_meteo_24h'
  static const MethodChannel _locationChannel =
      MethodChannel('com.studyvault.app/location');

  static Future<String> getWaqiToken() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return (prefs.getString(_waqiTokenKey) ?? '').trim();
    } catch (_) {
      return '';
    }
  }

  static Future<void> setWaqiToken(String token) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final clean = token.trim();
      if (clean.isEmpty) {
        await prefs.remove(_waqiTokenKey);
      } else {
        await prefs.setString(_waqiTokenKey, clean);
      }
      await prefs.remove(_cacheKey);
    } catch (_) {}
  }

  static Future<String> getAqiProviderPreference() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_aqiProviderKey) ?? 'auto';
    } catch (_) {
      return 'auto';
    }
  }

  static Future<void> setAqiProviderPreference(String mode) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_aqiProviderKey, mode);
      await prefs.remove(_cacheKey);
    } catch (_) {}
  }

  static Future<bool> isManualLocationMode() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_manualCityKey) ?? false;
    } catch (_) {
      return false;
    }
  }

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

  static Future<WeatherSnapshot?> loadWeather(
      {bool forceRefresh = false}) async {
    final cached = await getCachedWeather();
    try {
      final prefs = await SharedPreferences.getInstance();
      final isManual = prefs.getBool(_manualCityKey) ?? false;
      final savedCityRaw = prefs.getString(_cityKey);

      if (isManual && savedCityRaw != null && savedCityRaw.isNotEmpty) {
        if (!forceRefresh && cached != null && cached.aqi != null) {
          final ageMinutes = DateTime.now()
              .difference(
                  DateTime.fromMillisecondsSinceEpoch(cached.fetchedAtMs))
              .inMinutes;
          if (ageMinutes < 20) {
            return cached;
          }
        }
        final decoded = jsonDecode(savedCityRaw) as Map<String, dynamic>;
        final city = (decoded['city'] as String?) ?? 'Delhi';
        final lat = (decoded['lat'] as num?)?.toDouble() ?? 28.6139;
        final lon = (decoded['lon'] as num?)?.toDouble() ?? 77.2090;
        return await fetchAndSaveForLocation(
          city: city,
          latitude: lat,
          longitude: lon,
          saveAsDefault: false,
        );
      }

      // Auto current-location mode: always prefer live GPS/network location first
      final detected = await _detectCurrentLocation(
        requestPermission: forceRefresh || cached == null,
      );

      if (detected != null) {
        if (!forceRefresh && cached != null && cached.aqi != null) {
          final ageMinutes = DateTime.now()
              .difference(
                  DateTime.fromMillisecondsSinceEpoch(cached.fetchedAtMs))
              .inMinutes;
          final sameCoords =
              (detected.latitude - cached.latitude).abs() < 0.015 &&
                  (detected.longitude - cached.longitude).abs() < 0.015;
          final sameCity =
              detected.name.toLowerCase() == cached.city.toLowerCase();
          if (ageMinutes < 12 && sameCoords && sameCity) {
            return cached;
          }
        }
        return await fetchAndSaveForLocation(
          city: detected.name,
          latitude: detected.latitude,
          longitude: detected.longitude,
          saveAsDefault: false,
        );
      }

      if (!forceRefresh && cached != null && cached.aqi != null) {
        final ageMinutes = DateTime.now()
            .difference(DateTime.fromMillisecondsSinceEpoch(cached.fetchedAtMs))
            .inMinutes;
        if (ageMinutes < 20) {
          return cached;
        }
      }

      String city = cached?.city ?? 'Delhi';
      double lat = cached?.latitude ?? 28.6139;
      double lon = cached?.longitude ?? 77.2090;
      if (savedCityRaw != null && savedCityRaw.isNotEmpty) {
        final decoded = jsonDecode(savedCityRaw) as Map<String, dynamic>;
        city = (decoded['city'] as String?) ?? city;
        lat = (decoded['lat'] as num?)?.toDouble() ?? lat;
        lon = (decoded['lon'] as num?)?.toDouble() ?? lon;
      }

      return await fetchAndSaveForLocation(
        city: city,
        latitude: lat,
        longitude: lon,
        saveAsDefault: false,
      );
    } catch (_) {
      return cached;
    }
  }

  static Future<WeatherSnapshot?> autoDetectAndReload() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_cityKey);
      await prefs.setBool(_manualCityKey, false);
    } catch (_) {}
    return loadWeather(forceRefresh: true);
  }

  static Future<WeatherCityMatch?> _detectCurrentLocation(
      {bool requestPermission = false}) async {
    final deviceLoc =
        await _detectDeviceLocation(requestPermission: requestPermission);
    if (deviceLoc != null) return deviceLoc;
    return await _detectAreaByIp();
  }

  static Future<WeatherCityMatch?> _detectDeviceLocation(
      {bool requestPermission = false}) async {
    if (kIsWeb || !Platform.isAndroid) return null;
    try {
      final res = await _locationChannel.invokeMethod<dynamic>(
        'getCurrentLocation',
        {'requestPermission': requestPermission},
      );
      if (res is! Map) return null;
      final lat = (res['latitude'] as num?)?.toDouble();
      final lon = (res['longitude'] as num?)?.toDouble();
      if (lat == null || lon == null) return null;

      String city = ((res['city'] as String?) ?? '').trim();
      String admin1 = '';
      String country = '';
      if (city.isEmpty) {
        final rev = await _reverseGeocode(lat, lon);
        if (rev != null) {
          city = rev.name;
          admin1 = rev.admin1;
          country = rev.country;
        }
      }
      if (city.isEmpty) {
        city = 'Current Area';
      }
      return WeatherCityMatch(
        name: city,
        admin1: admin1,
        country: country,
        latitude: lat,
        longitude: lon,
      );
    } catch (_) {
      return null;
    }
  }

  static Future<WeatherCityMatch?> _reverseGeocode(
      double lat, double lon) async {
    try {
      final uri = Uri.parse(
        'https://api.bigdatacloud.net/data/reverse-geocode-client'
        '?latitude=$lat&longitude=$lon&localityLanguage=en',
      );
      final resp = await http.get(uri).timeout(const Duration(seconds: 5));
      if (resp.statusCode == 200) {
        final json = jsonDecode(resp.body) as Map<String, dynamic>;
        final city = ((json['city'] as String?)?.trim().isNotEmpty == true
                ? json['city'] as String
                : (json['locality'] as String?) ?? '')
            .trim();
        if (city.isNotEmpty) {
          return WeatherCityMatch(
            name: city,
            admin1: (json['principalSubdivision'] as String?) ?? '',
            country: (json['countryName'] as String?) ?? '',
            latitude: lat,
            longitude: lon,
          );
        }
      }
    } catch (_) {}

    try {
      final uri = Uri.parse(
        'https://nominatim.openstreetmap.org/reverse?format=jsonv2&lat=$lat&lon=$lon&zoom=10',
      );
      final resp = await http.get(uri, headers: {
        'User-Agent': 'SmartDeskStudyApp/3.0'
      }).timeout(const Duration(seconds: 5));
      if (resp.statusCode == 200) {
        final json = jsonDecode(resp.body) as Map<String, dynamic>;
        final addr = json['address'] as Map<String, dynamic>?;
        final city = ((addr?['city'] ??
                    addr?['town'] ??
                    addr?['village'] ??
                    addr?['state_district'] ??
                    addr?['state']) as String? ??
                '')
            .trim();
        if (city.isNotEmpty) {
          return WeatherCityMatch(
            name: city,
            admin1: (addr?['state'] as String?) ?? '',
            country: (addr?['country'] as String?) ?? '',
            latitude: lat,
            longitude: lon,
          );
        }
      }
    } catch (_) {}
    return null;
  }

  static Future<WeatherCityMatch?> _detectAreaByIp() async {
    // Primary: ipwho.is (no API key required)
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
          if (detectedCity != null &&
              detectedCity.isNotEmpty &&
              dLat != null &&
              dLon != null) {
            return WeatherCityMatch(
              name: detectedCity,
              admin1: (ipJson['region'] as String?) ?? '',
              country: (ipJson['country'] as String?) ?? '',
              latitude: dLat,
              longitude: dLon,
            );
          }
        }
      }
    } catch (_) {}

    // Fallback: ipapi.co
    try {
      final resp = await http
          .get(Uri.parse('https://ipapi.co/json/'))
          .timeout(const Duration(seconds: 5));
      if (resp.statusCode == 200) {
        final json = jsonDecode(resp.body) as Map<String, dynamic>;
        final detectedCity = (json['city'] as String?)?.trim();
        final dLat = (json['latitude'] as num?)?.toDouble();
        final dLon = (json['longitude'] as num?)?.toDouble();
        if (detectedCity != null &&
            detectedCity.isNotEmpty &&
            dLat != null &&
            dLon != null) {
          return WeatherCityMatch(
            name: detectedCity,
            admin1: (json['region'] as String?) ?? '',
            country: (json['country_name'] as String?) ?? '',
            latitude: dLat,
            longitude: dLon,
          );
        }
      }
    } catch (_) {}

    // Fallback 3: get.geojs.io
    try {
      final resp = await http
          .get(Uri.parse('https://get.geojs.io/v1/ip/geo.json'))
          .timeout(const Duration(seconds: 5));
      if (resp.statusCode == 200) {
        final json = jsonDecode(resp.body) as Map<String, dynamic>;
        final detectedCity = (json['city'] as String?)?.trim();
        final dLat = double.tryParse((json['latitude'] ?? '').toString());
        final dLon = double.tryParse((json['longitude'] ?? '').toString());
        if (detectedCity != null &&
            detectedCity.isNotEmpty &&
            dLat != null &&
            dLon != null) {
          return WeatherCityMatch(
            name: detectedCity,
            admin1: (json['region'] as String?) ?? '',
            country: (json['country'] as String?) ?? '',
            latitude: dLat,
            longitude: dLon,
          );
        }
      }
    } catch (_) {}

    return null;
  }

  static int? _computeSubIndex(
      double val, List<(double, double, int, int)> breakpoints) {
    if (val < 0) return null;
    for (final (cLo, cHi, iLo, iHi) in breakpoints) {
      if (val >= cLo && val <= cHi) {
        return (((iHi - iLo) / (cHi - cLo)) * (val - cLo) + iLo).round();
      }
    }
    return val > breakpoints.last.$2 ? 500 : null;
  }

  static int? _computeUsAqiFromPm25(double pm25) {
    final c = (pm25 * 10).floor() / 10.0;
    const breakpoints = [
      (0.0, 12.0, 0, 50),
      (12.1, 35.4, 51, 100),
      (35.5, 55.4, 101, 150),
      (55.5, 150.4, 151, 200),
      (150.5, 250.4, 201, 300),
      (250.5, 500.4, 301, 500),
    ];
    return _computeSubIndex(c, breakpoints);
  }

  /// Indian CPCB National Air Quality Index (NAQI) from PM2.5, PM10, NO2, SO2, O3.
  static int? _computeIndiaNaqi({
    double? pm25,
    double? pm10,
    double? no2,
    double? so2,
    double? o3,
  }) {
    const pm25Bp = [
      (0.0, 30.0, 0, 50),
      (30.0, 60.0, 51, 100),
      (60.0, 90.0, 101, 200),
      (90.0, 120.0, 201, 300),
      (120.0, 250.0, 301, 400),
      (250.0, 500.0, 401, 500),
    ];
    const pm10Bp = [
      (0.0, 50.0, 0, 50),
      (50.0, 100.0, 51, 100),
      (100.0, 250.0, 101, 200),
      (250.0, 350.0, 201, 300),
      (350.0, 430.0, 301, 400),
      (430.0, 800.0, 401, 500),
    ];
    const no2Bp = [
      (0.0, 40.0, 0, 50),
      (40.0, 80.0, 51, 100),
      (80.0, 180.0, 101, 200),
      (180.0, 280.0, 201, 300),
      (280.0, 400.0, 301, 400),
      (400.0, 800.0, 401, 500),
    ];
    const o3Bp = [
      (0.0, 50.0, 0, 50),
      (50.0, 100.0, 51, 100),
      (100.0, 168.0, 101, 200),
      (168.0, 208.0, 201, 300),
      (208.0, 748.0, 301, 400),
      (748.0, 1200.0, 401, 500),
    ];
    const so2Bp = [
      (0.0, 40.0, 0, 50),
      (40.0, 80.0, 51, 100),
      (80.0, 380.0, 101, 200),
      (380.0, 800.0, 201, 300),
      (800.0, 1600.0, 301, 400),
      (1600.0, 2400.0, 401, 500),
    ];

    final subIndices = <int>[];
    if (pm25 != null) {
      final idx = _computeSubIndex(pm25, pm25Bp);
      if (idx != null) subIndices.add(idx);
    }
    if (pm10 != null) {
      final idx = _computeSubIndex(pm10, pm10Bp);
      if (idx != null) subIndices.add(idx);
    }
    if (no2 != null) {
      final idx = _computeSubIndex(no2, no2Bp);
      if (idx != null) subIndices.add(idx);
    }
    if (o3 != null) {
      final idx = _computeSubIndex(o3, o3Bp);
      if (idx != null) subIndices.add(idx);
    }
    if (so2 != null) {
      final idx = _computeSubIndex(so2, so2Bp);
      if (idx != null) subIndices.add(idx);
    }
    if (subIndices.isEmpty) return null;
    subIndices.sort();
    return subIndices.last;
  }

  static bool _isIndiaCoordinates(double lat, double lon) {
    return lat >= 6.0 && lat <= 37.5 && lon >= 68.0 && lon <= 97.5;
  }

  static Future<
      ({
        int aqi,
        double? pm25,
        double? pm10,
        String standard,
        String source
      })?> _fetchWaqiStationAqi({
    required String city,
    required double latitude,
    required double longitude,
    required String token,
  }) async {
    if (token.isEmpty) return null;
    final urls = [
      'https://api.waqi.info/feed/geo:$latitude;$longitude/?token=${Uri.encodeQueryComponent(token)}',
      if (city.trim().isNotEmpty && city != 'Current Area')
        'https://api.waqi.info/feed/${Uri.encodeComponent(city.trim())}/?token=${Uri.encodeQueryComponent(token)}',
    ];

    for (final url in urls) {
      try {
        final resp =
            await http.get(Uri.parse(url)).timeout(const Duration(seconds: 7));
        if (resp.statusCode != 200) continue;
        final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
        if (decoded['status'] != 'ok') continue;
        final data = decoded['data'] as Map<String, dynamic>?;
        if (data == null) continue;
        final rawAqi = data['aqi'];
        final int? stationAqi =
            rawAqi is num ? rawAqi.round() : int.tryParse('$rawAqi');
        if (stationAqi == null || stationAqi < 0) continue;

        final iaqi = data['iaqi'] as Map<String, dynamic>?;
        final pm25 = (iaqi?['pm25']?['v'] as num?)?.toDouble();
        final pm10 = (iaqi?['pm10']?['v'] as num?)?.toDouble();
        final stationName = ((data['city']?['name'] as String?) ?? city).trim();
        final shortStation = stationName.split(',').first.trim();

        return (
          aqi: stationAqi,
          pm25: pm25,
          pm10: pm10,
          standard: 'WAQI Station',
          source: shortStation.isNotEmpty
              ? 'WAQI • $shortStation'
              : 'WAQI Ground Station',
        );
      } catch (_) {}
    }
    return null;
  }

  static double? _averageRecentHourly(
      List<dynamic>? times, List<dynamic>? values, DateTime now) {
    if (times == null || values == null || times.isEmpty || values.isEmpty) {
      return null;
    }
    final len = times.length < values.length ? times.length : values.length;
    final cutoff = now.subtract(const Duration(hours: 24));
    double sum = 0;
    int count = 0;
    for (int i = 0; i < len; i++) {
      final t = DateTime.tryParse('${times[i]}');
      final v = (values[i] as num?)?.toDouble();
      if (t == null || v == null) continue;
      if (!t.isAfter(now.add(const Duration(minutes: 30))) &&
          !t.isBefore(cutoff)) {
        sum += v;
        count++;
      }
    }
    if (count == 0) return null;
    return sum / count;
  }

  static Future<WeatherSnapshot?> fetchAndSaveForLocation({
    required String city,
    required double latitude,
    required double longitude,
    bool saveAsDefault = true,
  }) async {
    try {
      final waqiToken = await getWaqiToken();
      final providerPref = await getAqiProviderPreference();

      final weatherUri = Uri.parse(
        'https://api.open-meteo.com/v1/forecast'
        '?latitude=$latitude&longitude=$longitude'
        '&current=temperature_2m,relative_humidity_2m,apparent_temperature,weather_code,wind_speed_10m,is_day&timezone=auto',
      );
      final aqiUri = Uri.parse(
        'https://air-quality-api.open-meteo.com/v1/air-quality'
        '?latitude=$latitude&longitude=$longitude'
        '&current=us_aqi,european_aqi,pm2_5,pm10,nitrogen_dioxide,sulphur_dioxide,ozone'
        '&hourly=pm2_5,pm10,nitrogen_dioxide,sulphur_dioxide,ozone,us_aqi'
        '&past_days=1&forecast_days=1&timezone=auto',
      );

      final weatherFuture = http
          .get(weatherUri)
          .timeout(const Duration(seconds: 8))
          .then<http.Response?>((r) => r)
          .catchError((_) => null);
      final openMeteoAqiFuture = http
          .get(aqiUri)
          .timeout(const Duration(seconds: 8))
          .then<http.Response?>((r) => r)
          .catchError((_) => null);
      final waqiFuture =
          (providerPref != 'open_meteo_24h' && waqiToken.isNotEmpty)
              ? _fetchWaqiStationAqi(
                  city: city,
                  latitude: latitude,
                  longitude: longitude,
                  token: waqiToken,
                )
              : Future<
                  ({
                    int aqi,
                    double? pm25,
                    double? pm10,
                    String standard,
                    String source
                  })?>.value(null);

      final weatherResp = await weatherFuture;
      if (weatherResp == null || weatherResp.statusCode != 200) {
        return await getCachedWeather();
      }

      final json = jsonDecode(weatherResp.body) as Map<String, dynamic>;
      final current = json['current'] as Map<String, dynamic>?;
      if (current == null) return await getCachedWeather();

      final isIndia = _isIndiaCoordinates(latitude, longitude);
      int? aqi;
      double? pm25;
      double? pm10;
      String aqiStandard = isIndia ? 'India NAQI' : 'US AQI';
      String aqiSource = '';

      final waqiResult = await waqiFuture;
      final aqiResp = await openMeteoAqiFuture;

      if (waqiResult != null) {
        aqi = waqiResult.aqi;
        pm25 = waqiResult.pm25;
        pm10 = waqiResult.pm10;
        aqiStandard = waqiResult.standard;
        aqiSource = waqiResult.source;
      }

      if (aqiResp != null && aqiResp.statusCode == 200) {
        try {
          final aqiJson = jsonDecode(aqiResp.body) as Map<String, dynamic>;
          final aqiCurrent = aqiJson['current'] as Map<String, dynamic>?;
          final aqiHourly = aqiJson['hourly'] as Map<String, dynamic>?;
          final nowLocal = DateTime.now();

          final curPm25 = (aqiCurrent?['pm2_5'] as num?)?.toDouble();
          final curPm10 = (aqiCurrent?['pm10'] as num?)?.toDouble();
          pm25 ??= curPm25;
          pm10 ??= curPm10;

          if (aqi == null) {
            final times = aqiHourly?['time'] as List<dynamic>?;
            final avg24Pm25 = _averageRecentHourly(
                    times, aqiHourly?['pm2_5'] as List<dynamic>?, nowLocal) ??
                curPm25;
            final avg24Pm10 = _averageRecentHourly(
                    times, aqiHourly?['pm10'] as List<dynamic>?, nowLocal) ??
                curPm10;
            final avg24No2 = _averageRecentHourly(
                    times,
                    aqiHourly?['nitrogen_dioxide'] as List<dynamic>?,
                    nowLocal) ??
                (aqiCurrent?['nitrogen_dioxide'] as num?)?.toDouble();
            final avg24So2 = _averageRecentHourly(
                    times,
                    aqiHourly?['sulphur_dioxide'] as List<dynamic>?,
                    nowLocal) ??
                (aqiCurrent?['sulphur_dioxide'] as num?)?.toDouble();
            final avg24O3 = _averageRecentHourly(
                    times, aqiHourly?['ozone'] as List<dynamic>?, nowLocal) ??
                (aqiCurrent?['ozone'] as num?)?.toDouble();

            if (isIndia) {
              aqi = _computeIndiaNaqi(
                pm25: avg24Pm25,
                pm10: avg24Pm10,
                no2: avg24No2,
                so2: avg24So2,
                o3: avg24O3,
              );
              aqiSource = 'Open-Meteo (24h CPCB Avg)';
            }
            if (aqi == null) {
              aqi = (aqiCurrent?['us_aqi'] as num?)?.round();
              if (aqi != null) {
                aqiStandard = 'US AQI';
                aqiSource = 'Open-Meteo (US AQI)';
              }
            }
            if (aqi == null && curPm25 != null) {
              aqi = _computeUsAqiFromPm25(curPm25);
              aqiStandard = 'US AQI';
              aqiSource = 'Open-Meteo (PM2.5)';
            }
            aqi ??= (aqiCurrent?['european_aqi'] as num?)?.round();
          }
        } catch (_) {}
      }

      final snapshot = WeatherSnapshot(
        city: city,
        latitude: latitude,
        longitude: longitude,
        temperatureC: (current['temperature_2m'] as num?)?.toDouble() ?? 26.0,
        weatherCode: (current['weather_code'] as num?)?.toInt() ?? 0,
        isDay: ((current['is_day'] as num?)?.toInt() ?? 1) == 1,
        fetchedAtMs: DateTime.now().millisecondsSinceEpoch,
        aqi: aqi,
        pm25: pm25,
        pm10: pm10,
        humidity: (current['relative_humidity_2m'] as num?)?.round(),
        windSpeedKmh: (current['wind_speed_10m'] as num?)?.toDouble(),
        feelsLikeC: (current['apparent_temperature'] as num?)?.toDouble(),
        aqiStandard: aqiStandard,
        aqiSource: aqiSource,
      );

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_cacheKey, jsonEncode(snapshot.toJson()));
      if (saveAsDefault) {
        await prefs.setBool(_manualCityKey, true);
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
