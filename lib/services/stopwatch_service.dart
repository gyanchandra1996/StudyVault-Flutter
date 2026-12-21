import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class StopwatchLap {
  final int lapNumber;
  final int splitMs;
  final int cumulativeMs;

  const StopwatchLap({
    required this.lapNumber,
    required this.splitMs,
    required this.cumulativeMs,
  });

  Map<String, dynamic> toJson() => {
        'lapNumber': lapNumber,
        'splitMs': splitMs,
        'cumulativeMs': cumulativeMs,
      };

  factory StopwatchLap.fromJson(Map<String, dynamic> json) => StopwatchLap(
        lapNumber: (json['lapNumber'] as num?)?.toInt() ?? 1,
        splitMs: (json['splitMs'] as num?)?.toInt() ?? 0,
        cumulativeMs: (json['cumulativeMs'] as num?)?.toInt() ?? 0,
      );
}

class StopwatchService extends ChangeNotifier {
  StopwatchService._();
  static final StopwatchService instance = StopwatchService._();

  static const String _activeStateKey = 'smartdesk_stopwatch_active_v2';
  static const String _sessionsKey = 'smartdesk_stopwatch_sessions_v1';

  bool _isRunning = false;
  int _accumulatedMs = 0;
  int? _startEpochMs;
  List<StopwatchLap> _laps = [];
  List<Map<String, dynamic>> _savedSessions = [];
  bool _initialized = false;

  bool get isRunning => _isRunning;
  List<StopwatchLap> get laps => List.unmodifiable(_laps);
  List<Map<String, dynamic>> get savedSessions =>
      List.unmodifiable(_savedSessions);

  int get elapsedMs {
    if (_isRunning && _startEpochMs != null) {
      final delta = (DateTime.now().millisecondsSinceEpoch - _startEpochMs!)
          .clamp(0, 864000000);
      return _accumulatedMs + delta;
    }
    return _accumulatedMs;
  }

  StopwatchLap? get fastestLap {
    if (_laps.isEmpty) return null;
    return _laps.reduce((a, b) => a.splitMs <= b.splitMs ? a : b);
  }

  StopwatchLap? get slowestLap {
    if (_laps.isEmpty) return null;
    return _laps.reduce((a, b) => a.splitMs >= b.splitMs ? a : b);
  }

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    await _loadState();
  }

  Future<void> _loadState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final activeRaw = prefs.getString(_activeStateKey);
      if (activeRaw != null && activeRaw.isNotEmpty) {
        final m = Map<String, dynamic>.from(jsonDecode(activeRaw) as Map);
        _isRunning = m['isRunning'] == true;
        _accumulatedMs = (m['accumulatedMs'] as num?)?.toInt() ?? 0;
        _startEpochMs = (m['startEpochMs'] as num?)?.toInt();
        final rawLaps = (m['laps'] as List<dynamic>?) ?? const [];
        _laps = rawLaps
            .map((e) =>
                StopwatchLap.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      }

      final sessRaw = prefs.getString(_sessionsKey);
      if (sessRaw != null && sessRaw.isNotEmpty) {
        final decoded = jsonDecode(sessRaw) as List<dynamic>;
        _savedSessions =
            decoded.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      }
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _persistActive() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _activeStateKey,
        jsonEncode({
          'isRunning': _isRunning,
          'accumulatedMs': _accumulatedMs,
          'startEpochMs': _startEpochMs,
          'laps': _laps.map((l) => l.toJson()).toList(),
        }),
      );
    } catch (_) {}
  }

  void start() {
    if (_isRunning) return;
    _startEpochMs = DateTime.now().millisecondsSinceEpoch;
    _isRunning = true;
    _persistActive();
    notifyListeners();
  }

  void pause() {
    if (!_isRunning) return;
    if (_startEpochMs != null) {
      _accumulatedMs += (DateTime.now().millisecondsSinceEpoch - _startEpochMs!)
          .clamp(0, 864000000);
      _startEpochMs = null;
    }
    _isRunning = false;
    _persistActive();
    notifyListeners();
  }

  void toggleRun() {
    if (_isRunning) {
      pause();
    } else {
      start();
    }
  }

  void addLap() {
    final totalNow = elapsedMs;
    if (totalNow <= 0) return;
    final prevCumulative = _laps.isNotEmpty ? _laps.first.cumulativeMs : 0;
    final split = (totalNow - prevCumulative).clamp(1, totalNow);
    _laps.insert(
      0,
      StopwatchLap(
        lapNumber: _laps.length + 1,
        splitMs: split,
        cumulativeMs: totalNow,
      ),
    );
    _persistActive();
    notifyListeners();
  }

  void reset() {
    _isRunning = false;
    _accumulatedMs = 0;
    _startEpochMs = null;
    _laps.clear();
    _persistActive();
    notifyListeners();
  }

  Future<void> saveSession(String label) async {
    final totalMs = elapsedMs;
    if (totalMs < 100) return;
    final cleanLabel = label.trim().isEmpty ? 'Study Session' : label.trim();
    final fastest = fastestLap?.splitMs;
    final slowest = slowestLap?.splitMs;
    final entry = {
      'label': cleanLabel,
      'seconds': (totalMs / 1000).round(),
      'durationMs': totalMs,
      'laps': _laps.length,
      'lapSplitsMs': _laps.map((l) => l.splitMs).toList(),
      'fastestLapMs': fastest,
      'slowestLapMs': slowest,
      'savedAt': DateTime.now().toIso8601String(),
    };
    _savedSessions.insert(0, entry);
    if (_savedSessions.length > 30) {
      _savedSessions = _savedSessions.take(30).toList();
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_sessionsKey, jsonEncode(_savedSessions));
    } catch (_) {}
    notifyListeners();
  }

  Future<void> deleteSavedSession(int index) async {
    if (index < 0 || index >= _savedSessions.length) return;
    _savedSessions.removeAt(index);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_sessionsKey, jsonEncode(_savedSessions));
    } catch (_) {}
    notifyListeners();
  }

  /// Exact HH:MM:SS.mmm formatter (Requirement #6: hours, minutes, seconds, milliseconds).
  static String formatMs(int totalMs) {
    final clamped = totalMs.clamp(0, 359999999);
    final hrs = (clamped ~/ 3600000).toString().padLeft(2, '0');
    final mins = ((clamped % 3600000) ~/ 60000).toString().padLeft(2, '0');
    final secs = ((clamped % 60000) ~/ 1000).toString().padLeft(2, '0');
    final millis = (clamped % 1000).toString().padLeft(3, '0');
    return '$hrs:$mins:$secs.$millis';
  }
}
