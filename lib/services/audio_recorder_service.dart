import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class VoiceMemoItem {
  final String id;
  final String title;
  final String filePath;
  final int durationMs;
  final int createdAtMs;
  final String qualityLabel;
  final String? linkedNoteTitle;

  const VoiceMemoItem({
    required this.id,
    required this.title,
    required this.filePath,
    required this.durationMs,
    required this.createdAtMs,
    this.qualityLabel = 'High',
    this.linkedNoteTitle,
  });

  VoiceMemoItem copyWith({String? title, int? durationMs}) => VoiceMemoItem(
        id: id,
        title: title ?? this.title,
        filePath: filePath,
        durationMs: durationMs ?? this.durationMs,
        createdAtMs: createdAtMs,
        qualityLabel: qualityLabel,
        linkedNoteTitle: linkedNoteTitle,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'filePath': filePath,
        'durationMs': durationMs,
        'createdAtMs': createdAtMs,
        'qualityLabel': qualityLabel,
        if (linkedNoteTitle != null) 'linkedNoteTitle': linkedNoteTitle,
      };

  factory VoiceMemoItem.fromJson(Map<String, dynamic> json) => VoiceMemoItem(
        id: (json['id'] as String?) ?? '',
        title: (json['title'] as String?) ?? 'Voice Note',
        filePath: (json['filePath'] as String?) ?? '',
        durationMs: (json['durationMs'] as num?)?.toInt() ?? 0,
        createdAtMs: (json['createdAtMs'] as num?)?.toInt() ?? 0,
        qualityLabel: (json['qualityLabel'] as String?) ?? 'High',
        linkedNoteTitle: json['linkedNoteTitle'] as String?,
      );
}

enum AudioRecordingState { idle, recording, paused, preview }

class AudioRecorderService extends ChangeNotifier {
  AudioRecorderService._() {
    _channel.setMethodCallHandler(_handleNativeCall);
  }
  static final AudioRecorderService instance = AudioRecorderService._();

  static const MethodChannel _channel =
      MethodChannel('com.studyvault.app/audio');
  static const String _memosPrefsKey = 'gyansetu_voice_memos_v1';

  AudioRecordingState _state = AudioRecordingState.idle;
  String? _draftPath;
  bool _isStartingLock = false;
  bool _highQuality = true;
  int _accumulatedMs = 0;
  int? _segmentStartEpochMs;
  String? _lastError;
  List<VoiceMemoItem> _memos = [];

  AudioRecordingState get state => _state;
  String? get draftPath => _draftPath;
  bool get highQuality => _highQuality;
  String? get lastError => _lastError;
  List<VoiceMemoItem> get memos => List.unmodifiable(_memos);

  int get elapsedMs {
    if (_state == AudioRecordingState.recording &&
        _segmentStartEpochMs != null) {
      final delta =
          (DateTime.now().millisecondsSinceEpoch - _segmentStartEpochMs!)
              .clamp(0, 86400000);
      return _accumulatedMs + delta;
    }
    return _accumulatedMs;
  }

  Future<void> _handleNativeCall(MethodCall call) async {
    if (call.method == 'onRecordingStoppedFromNotification') {
      final args = call.arguments;
      String? path;
      int nativeMs = 0;
      if (args is Map) {
        path = args['path']?.toString();
        nativeMs = (args['elapsedMs'] as num?)?.toInt() ?? 0;
      }
      if (path != null && path.isNotEmpty) {
        _draftPath = path;
      }
      if (nativeMs > 0) _accumulatedMs = nativeMs;
      _segmentStartEpochMs = null;
      _state = (_draftPath != null && File(_draftPath!).existsSync())
          ? AudioRecordingState.preview
          : AudioRecordingState.idle;
      notifyListeners();
    }
  }

  void setQuality(bool high) {
    if (_state != AudioRecordingState.idle) return;
    _highQuality = high;
    notifyListeners();
  }

  Future<void> syncFromNative() async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      final res = await _channel.invokeMethod<dynamic>('getRecordingState');
      if (res is Map) {
        final rec = res['isRecording'] == true;
        final paused = res['isPaused'] == true;
        final path = res['path']?.toString();
        final nativeMs = (res['elapsedMs'] as num?)?.toInt() ?? 0;
        final err = res['error']?.toString();
        _lastError = err;
        if (rec) {
          _draftPath = path;
          _accumulatedMs = nativeMs;
          _segmentStartEpochMs =
              paused ? null : DateTime.now().millisecondsSinceEpoch;
          _state = paused
              ? AudioRecordingState.paused
              : AudioRecordingState.recording;
          notifyListeners();
        } else if (_state == AudioRecordingState.recording ||
            _state == AudioRecordingState.paused) {
          _segmentStartEpochMs = null;
          if (_draftPath != null && File(_draftPath!).existsSync()) {
            final measured = await getMediaDurationMs(_draftPath!);
            if (measured > 0) _accumulatedMs = measured;
            _state = AudioRecordingState.preview;
          } else {
            _state = AudioRecordingState.idle;
          }
          notifyListeners();
        }
      }
    } catch (_) {}
  }

  Future<Directory> _getAudioDir() async {
    final appDir = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(appDir.path, 'audio_notes'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<String> generateNewRecordingPath() async {
    final dir = await _getAudioDir();
    final ts = DateTime.now().millisecondsSinceEpoch;
    return p.join(dir.path, 'voice_memo_$ts.m4a');
  }

  Future<bool> hasPermission() async {
    if (kIsWeb || !Platform.isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('hasPermission') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> startSession({int? bitRate}) async {
    if (_isStartingLock ||
        _state == AudioRecordingState.recording ||
        _state == AudioRecordingState.paused) {
      return false;
    }
    _isStartingLock = true;
    _lastError = null;
    try {
      await stopPlayback();
      final path = await generateNewRecordingPath();
      final rate = bitRate ?? (_highQuality ? 128000 : 64000);
      final ok = await startRecording(path, bitRate: rate);
      if (!ok) {
        final permNow = await hasPermission();
        _lastError = permNow
            ? 'Could not start microphone recorder. Close other audio apps and retry.'
            : 'Microphone permission required to record audio.';
        return false;
      }
      _draftPath = path;
      _accumulatedMs = 0;
      _segmentStartEpochMs = DateTime.now().millisecondsSinceEpoch;
      _state = AudioRecordingState.recording;
      notifyListeners();
      return true;
    } finally {
      _isStartingLock = false;
    }
  }

  Future<bool> pauseSession() async {
    if (_state != AudioRecordingState.recording) return false;
    final ok = await pauseRecording();
    if (!ok) {
      _lastError = 'Pause is not supported on this device.';
      return false;
    }
    if (_segmentStartEpochMs != null) {
      _accumulatedMs +=
          (DateTime.now().millisecondsSinceEpoch - _segmentStartEpochMs!)
              .clamp(0, 86400000);
      _segmentStartEpochMs = null;
    }
    _state = AudioRecordingState.paused;
    notifyListeners();
    return true;
  }

  Future<bool> resumeSession() async {
    if (_state != AudioRecordingState.paused) return false;
    final ok = await resumeRecording();
    if (!ok) {
      _lastError = 'Could not resume recording.';
      return false;
    }
    _segmentStartEpochMs = DateTime.now().millisecondsSinceEpoch;
    _state = AudioRecordingState.recording;
    notifyListeners();
    return true;
  }

  Future<bool> stopSession() async {
    if (_state != AudioRecordingState.recording &&
        _state != AudioRecordingState.paused) {
      return false;
    }
    if (_state == AudioRecordingState.recording &&
        _segmentStartEpochMs != null) {
      _accumulatedMs +=
          (DateTime.now().millisecondsSinceEpoch - _segmentStartEpochMs!)
              .clamp(0, 86400000);
    }
    _segmentStartEpochMs = null;
    final savedPath = await stopRecording();
    if (savedPath == null || !File(savedPath).existsSync()) {
      _draftPath = null;
      _accumulatedMs = 0;
      _state = AudioRecordingState.idle;
      notifyListeners();
      return false;
    }
    _draftPath = savedPath;
    final trueDuration = await getMediaDurationMs(savedPath);
    if (trueDuration > 0) {
      _accumulatedMs = trueDuration;
    }
    _state = AudioRecordingState.preview;
    notifyListeners();
    return true;
  }

  Future<void> discardSession() async {
    await stopPlayback();
    if (_state == AudioRecordingState.recording ||
        _state == AudioRecordingState.paused) {
      await cancelRecording();
    } else if (_draftPath != null) {
      try {
        final f = File(_draftPath!);
        if (await f.exists()) await f.delete();
      } catch (_) {}
    }
    _draftPath = null;
    _accumulatedMs = 0;
    _segmentStartEpochMs = null;
    _state = AudioRecordingState.idle;
    notifyListeners();
  }

  Future<VoiceMemoItem?> saveDraft({
    required String title,
    String? linkedNoteTitle,
  }) async {
    final path = _draftPath;
    if (path == null) return null;
    await stopPlayback();
    final measuredMs = await getMediaDurationMs(path);
    final finalDuration = measuredMs > 0 ? measuredMs : elapsedMs;
    final now = DateTime.now().millisecondsSinceEpoch;
    final memo = VoiceMemoItem(
      id: 'vm_$now',
      title: title.trim().isEmpty ? 'Study Voice Note' : title.trim(),
      filePath: path,
      durationMs: finalDuration,
      createdAtMs: now,
      qualityLabel: _highQuality ? 'High (128k)' : 'Standard (64k)',
      linkedNoteTitle: linkedNoteTitle,
    );
    await saveMemo(memo);
    _draftPath = null;
    _accumulatedMs = 0;
    _segmentStartEpochMs = null;
    _state = AudioRecordingState.idle;
    notifyListeners();
    return memo;
  }

  Future<bool> startRecording(String path, {int bitRate = 128000}) async {
    if (kIsWeb || !Platform.isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('startRecording', {
            'path': path,
            'bitRate': bitRate,
          }) ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> pauseRecording() async {
    if (kIsWeb || !Platform.isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('pauseRecording') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> resumeRecording() async {
    if (kIsWeb || !Platform.isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('resumeRecording') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<String?> stopRecording() async {
    if (kIsWeb || !Platform.isAndroid) return null;
    try {
      return await _channel.invokeMethod<String>('stopRecording');
    } catch (_) {
      return null;
    }
  }

  Future<void> cancelRecording() async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      await _channel.invokeMethod('cancelRecording');
    } catch (_) {}
  }

  Future<int> getMaxAmplitude() async {
    if (kIsWeb || !Platform.isAndroid) return 0;
    try {
      return await _channel.invokeMethod<int>('getMaxAmplitude') ?? 0;
    } catch (_) {
      return 0;
    }
  }

  Future<int> getMediaDurationMs(String path) async {
    if (kIsWeb || !Platform.isAndroid) return 0;
    try {
      return await _channel
              .invokeMethod<int>('getMediaDuration', {'path': path}) ??
          0;
    } catch (_) {
      return 0;
    }
  }

  Future<bool> startPlayback(String path) async {
    if (kIsWeb || !Platform.isAndroid) return false;
    try {
      return await _channel
              .invokeMethod<bool>('startPlayback', {'path': path}) ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<void> pausePlayback() async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      await _channel.invokeMethod('pausePlayback');
    } catch (_) {}
  }

  Future<void> resumePlayback() async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      await _channel.invokeMethod('resumePlayback');
    } catch (_) {}
  }

  Future<void> seekPlayback(int positionMs) async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      await _channel.invokeMethod('seekPlayback', {'positionMs': positionMs});
    } catch (_) {}
  }

  Future<void> setPlaybackSpeed(double speed) async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      await _channel.invokeMethod('setPlaybackSpeed', {'speed': speed});
    } catch (_) {}
  }

  Future<void> stopPlayback() async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      await _channel.invokeMethod('stopPlayback');
    } catch (_) {}
  }

  Future<
      ({
        bool isPlaying,
        int positionMs,
        int durationMs,
        bool completed,
        double speed
      })> getPlaybackState() async {
    if (kIsWeb || !Platform.isAndroid) {
      return (
        isPlaying: false,
        positionMs: 0,
        durationMs: 0,
        completed: false,
        speed: 1.0
      );
    }
    try {
      final res = await _channel.invokeMethod<dynamic>('getPlaybackState');
      if (res is Map) {
        return (
          isPlaying: (res['isPlaying'] as bool?) ?? false,
          positionMs: (res['positionMs'] as num?)?.toInt() ?? 0,
          durationMs: (res['durationMs'] as num?)?.toInt() ?? 0,
          completed: (res['completed'] as bool?) ?? false,
          speed: (res['speed'] as num?)?.toDouble() ?? 1.0,
        );
      }
    } catch (_) {}
    return (
      isPlaying: false,
      positionMs: 0,
      durationMs: 0,
      completed: false,
      speed: 1.0
    );
  }

  Future<List<VoiceMemoItem>> loadMemos({bool includeMissing = false}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_memosPrefsKey);
      if (raw == null || raw.isEmpty) {
        _memos = [];
        return [];
      }
      final decoded = jsonDecode(raw) as List<dynamic>;
      final list = decoded
          .map((e) =>
              VoiceMemoItem.fromJson(Map<String, dynamic>.from(e as Map)))
          .where((item) =>
              includeMissing ||
              (item.filePath.isNotEmpty && File(item.filePath).existsSync()))
          .toList();
      list.sort((a, b) => b.createdAtMs.compareTo(a.createdAtMs));
      _memos = list;
      return list;
    } catch (_) {
      return [];
    }
  }

  Future<void> saveMemo(VoiceMemoItem memo) async {
    final memos = await loadMemos(includeMissing: true);
    memos.removeWhere((m) => m.id == memo.id);
    memos.insert(0, memo);
    await _persistMemos(memos);
  }

  Future<void> renameMemo(String id, String newTitle) async {
    final clean = newTitle.trim();
    if (clean.isEmpty) return;
    final memos = await loadMemos(includeMissing: true);
    final updated =
        memos.map((m) => m.id == id ? m.copyWith(title: clean) : m).toList();
    await _persistMemos(updated);
  }

  Future<void> deleteMemo(String id) async {
    final memos = await loadMemos(includeMissing: true);
    final target = memos.where((m) => m.id == id).toList();
    for (final t in target) {
      try {
        final f = File(t.filePath);
        if (await f.exists()) await f.delete();
      } catch (_) {}
    }
    memos.removeWhere((m) => m.id == id);
    await _persistMemos(memos);
  }

  Future<void> _persistMemos(List<VoiceMemoItem> memos) async {
    _memos = memos;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _memosPrefsKey, jsonEncode(memos.map((m) => m.toJson()).toList()));
    notifyListeners();
  }

  /// Displays recording duration in strict HH:MM:SS format.
  static String formatDuration(int ms) {
    final totalSec = (ms / 1000).floor().clamp(0, 359999);
    final hrs = (totalSec ~/ 3600).toString().padLeft(2, '0');
    final mins = ((totalSec % 3600) ~/ 60).toString().padLeft(2, '0');
    final secs = (totalSec % 60).toString().padLeft(2, '0');
    return '$hrs:$mins:$secs';
  }
}
