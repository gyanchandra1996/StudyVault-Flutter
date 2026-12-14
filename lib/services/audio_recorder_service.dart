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

  VoiceMemoItem copyWith({String? title}) => VoiceMemoItem(
        id: id,
        title: title ?? this.title,
        filePath: filePath,
        durationMs: durationMs,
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

class AudioRecorderService {
  AudioRecorderService._();
  static final AudioRecorderService instance = AudioRecorderService._();

  static const MethodChannel _channel = MethodChannel('com.studyvault.app/audio');
  static const String _memosPrefsKey = 'gyansetu_voice_memos_v1';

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

  Future<bool> startPlayback(String path) async {
    if (kIsWeb || !Platform.isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('startPlayback', {'path': path}) ?? false;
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

  Future<void> stopPlayback() async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      await _channel.invokeMethod('stopPlayback');
    } catch (_) {}
  }

  Future<({bool isPlaying, int positionMs, int durationMs})> getPlaybackState() async {
    if (kIsWeb || !Platform.isAndroid) {
      return (isPlaying: false, positionMs: 0, durationMs: 0);
    }
    try {
      final res = await _channel.invokeMethod<dynamic>('getPlaybackState');
      if (res is Map) {
        return (
          isPlaying: (res['isPlaying'] as bool?) ?? false,
          positionMs: (res['positionMs'] as num?)?.toInt() ?? 0,
          durationMs: (res['durationMs'] as num?)?.toInt() ?? 0,
        );
      }
    } catch (_) {}
    return (isPlaying: false, positionMs: 0, durationMs: 0);
  }

  Future<List<VoiceMemoItem>> loadMemos() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_memosPrefsKey);
      if (raw == null || raw.isEmpty) return [];
      final decoded = jsonDecode(raw) as List<dynamic>;
      final list = decoded
          .map((e) => VoiceMemoItem.fromJson(e as Map<String, dynamic>))
          .where((item) => item.filePath.isNotEmpty && File(item.filePath).existsSync())
          .toList();
      list.sort((a, b) => b.createdAtMs.compareTo(a.createdAtMs));
      return list;
    } catch (_) {
      return [];
    }
  }

  Future<void> saveMemo(VoiceMemoItem memo) async {
    final memos = await loadMemos();
    memos.removeWhere((m) => m.id == memo.id);
    memos.insert(0, memo);
    await _persistMemos(memos);
  }

  Future<void> renameMemo(String id, String newTitle) async {
    final clean = newTitle.trim();
    if (clean.isEmpty) return;
    final memos = await loadMemos();
    final updated = memos.map((m) => m.id == id ? m.copyWith(title: clean) : m).toList();
    await _persistMemos(updated);
  }

  Future<void> deleteMemo(String id) async {
    final memos = await loadMemos();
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
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_memosPrefsKey, jsonEncode(memos.map((m) => m.toJson()).toList()));
  }

  static String formatDuration(int ms) {
    final totalSec = (ms / 1000).floor().clamp(0, 359999);
    final mins = (totalSec ~/ 60).toString().padLeft(2, '0');
    final secs = (totalSec % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }
}
