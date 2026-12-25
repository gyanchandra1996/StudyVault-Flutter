import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import '../database/app_database.dart';
import '../database/user_profile_repo.dart';
import 'alarm_service.dart';
import 'continue_reading_service.dart';
import 'daily_briefing_service.dart';
import 'gk_progress_service.dart';
import 'reasoning_progress_service.dart';
import 'share_service.dart';
import 'task_reminder_service.dart';

class BackupResult {
  final bool success;
  final String? filePath;
  final int? fileSize;
  final Map<String, int> restoredCounts;
  final int restoredMediaCount;
  final String? error;

  const BackupResult({
    required this.success,
    this.filePath,
    this.fileSize,
    this.restoredCounts = const {},
    this.restoredMediaCount = 0,
    this.error,
  });
}

class BackupFileInfo {
  final String path;
  final String name;
  final int sizeBytes;
  final DateTime modifiedAt;
  final bool isBundle;

  const BackupFileInfo({
    required this.path,
    required this.name,
    required this.sizeBytes,
    required this.modifiedAt,
    required this.isBundle,
  });

  String get formattedSize {
    if (sizeBytes < 1024) return '$sizeBytes B';
    if (sizeBytes < 1024 * 1024) {
      return '${(sizeBytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(sizeBytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }
}

class BackupInspection {
  final bool isValid;
  final bool isEncrypted;
  final bool needsPassword;
  final bool checksumValid;
  final int version;
  final String exportedAt;
  final int fileSizeBytes;
  final Map<String, int> tableCounts;
  final int mediaCount;
  final int pdfCount;
  final String? error;

  const BackupInspection({
    required this.isValid,
    this.isEncrypted = false,
    this.needsPassword = false,
    this.checksumValid = true,
    this.version = 0,
    this.exportedAt = '',
    this.fileSizeBytes = 0,
    this.tableCounts = const {},
    this.mediaCount = 0,
    this.pdfCount = 0,
    this.error,
  });

  int get totalRecords => tableCounts.values.fold(0, (a, b) => a + b);
}

class BackupService {
  static const int currentFormatVersion = 6;
  static const String autoBackupFileName = 'SmartDesk_AutoBackup.zip';
  static DateTime? _lastAutoBackupAt;

  static const List<String> supportedTables = [
    'exams',
    'categories',
    'pdfs',
    'quiz_questions',
    'quiz_results',
    'flashcards',
    'personal_notes',
    'personal_documents',
    'reading_logs',
    'bookmarks',
    'study_sessions',
    'target_exam_reminders',
    'ebooks',
    'saved_qr_codes',
    'reasoning_questions',
    'reasoning_scores',
    'task_reminders',
    'reminder_history',
    'alarms',
    'recent_files',
    'gk_questions',
    'gk_scores',
  ];

  static const Map<String, List<String>> restoreCategoryTables = {
    'study_notes': [
      'exams',
      'categories',
      'pdfs',
      'personal_notes',
      'personal_documents',
      'flashcards'
    ],
    'quizzes_games': [
      'quiz_questions',
      'quiz_results',
      'reasoning_questions',
      'reasoning_scores',
      'gk_questions',
      'gk_scores'
    ],
    'reminders_alarms': [
      'task_reminders',
      'reminder_history',
      'alarms',
      'target_exam_reminders'
    ],
    'reading_ebooks': [
      'ebooks',
      'reading_logs',
      'bookmarks',
      'study_sessions',
      'recent_files'
    ],
    'utilities_qr': ['saved_qr_codes'],
  };

  static const List<String> _stringPrefKeys = [
    'user_local_profile_aarna_v1',
    'medhavi_gamification_v1',
    'revision_handbook_custom_tabs_v2',
    'syllabus_custom_exams_v2',
    'syllabus_custom_subjects_v2',
    'syllabus_selected_exam',
    'category_quizzes_v1',
    'task_reminders_v1',
    'gyansetu_voice_memos_v1',
    'medhavi_reasoning_stats_v1',
    'medhavi_gk_stats_v1',
    'smartdesk_stopwatch_state_v1',
    'daily_briefing_custom_items_v1',
    'daily_briefing_goals_v1',
    'appLocaleCode',
    'theme_mode',
    'reader_filter',
    'scroll_direction',
  ];

  static const List<String> _boolPrefKeys = [
    'user_is_registered_v1',
    'isDarkMode',
    'isLockEnabled',
    'isBiometricEnabled',
    'isEditMode',
    'isDeleteEnabled',
    'isFileControlEnabled',
  ];

  static const List<String> _intPrefKeys = [
    'accentColorValue',
    'pomodoro_work_minutes',
    'pomodoro_break_minutes',
  ];

  static const List<String> _stringListPrefKeys = [
    'syllabus_checked_topics',
    'syllabus_revision_stars_v1',
    'handbook_revised_items_v1',
    'handbook_bookmarked_items_v1',
    'daily_briefing_bookmarks_v1',
  ];

  static Future<Directory> getBackupDirectory() async {
    final appDir = await getApplicationDocumentsDirectory();
    final backupDir = Directory(p.join(appDir.path, 'StudyVault_Backups'));
    if (!await backupDir.exists()) {
      await backupDir.create(recursive: true);
    }
    return backupDir;
  }

  /// Exports all 22 SQLite tables, SharedPreferences, optional PDF files,
  /// optional audio recordings, SHA-256 checksum, and optional password encryption.
  static Future<File> exportBackup({
    bool includeAudio = false,
    bool includePdfs = false,
    String? password,
  }) async {
    final db = await AppDatabase.instance.database;
    final Map<String, List<Map<String, dynamic>>> tablesData = {};

    for (final table in supportedTables) {
      try {
        tablesData[table] = await db.query(table);
      } catch (_) {
        tablesData[table] = [];
      }
    }

    final prefs = await SharedPreferences.getInstance();
    final prefsPayload = <String, dynamic>{};
    for (final k in _stringPrefKeys) {
      final v = prefs.getString(k);
      if (v != null) prefsPayload[k] = v;
    }
    for (final k in _boolPrefKeys) {
      final v = prefs.getBool(k);
      if (v != null) prefsPayload[k] = v;
    }
    for (final k in _intPrefKeys) {
      final v = prefs.getInt(k);
      if (v != null) prefsPayload[k] = v;
    }
    for (final k in _stringListPrefKeys) {
      final v = prefs.getStringList(k);
      if (v != null) prefsPayload[k] = v;
    }
    // Preserve legacy aliases for backward compatibility with older importers
    prefsPayload['gamification'] = prefsPayload['medhavi_gamification_v1'];
    prefsPayload['custom_handbook'] =
        prefsPayload['revision_handbook_custom_tabs_v2'];

    final corePayload = {
      'app': 'StudyVault',
      'version': currentFormatVersion,
      'exported_at': DateTime.now().toIso8601String(),
      'tables': tablesData,
      'preferences': prefsPayload,
    };

    final canonicalCoreJson = jsonEncode(corePayload);
    final checksum = sha256.convert(utf8.encode(canonicalCoreJson)).toString();

    final Map<String, dynamic> finalEnvelope;
    if (password != null && password.isNotEmpty) {
      final salt = _randomSalt(16);
      final plainBytes = utf8.encode(canonicalCoreJson);
      final cipherBytes = _xorKeystream(plainBytes, password, salt);
      finalEnvelope = {
        'app': 'StudyVault',
        'version': currentFormatVersion,
        'exported_at': corePayload['exported_at'],
        'encrypted': true,
        'kdf': 'sha256-iter1000',
        'salt': base64Encode(salt),
        'checksum_sha256': checksum,
        'cipher_b64': base64Encode(cipherBytes),
      };
    } else {
      finalEnvelope = {
        ...corePayload,
        'encrypted': false,
        'checksum_sha256': checksum,
      };
    }

    final jsonString =
        const JsonEncoder.withIndent('  ').convert(finalEnvelope);
    final backupDir = await getBackupDirectory();
    final timestamp =
        DateFormat('yyyyMMdd_HHmmss', 'en_US').format(DateTime.now());

    if (!includeAudio && !includePdfs) {
      final file =
          File(p.join(backupDir.path, 'smartdesk_backup_$timestamp.json'));
      await file.writeAsString(jsonString, flush: true);
      return file;
    }

    // Build .zip bundle containing backup.json + optional PDFs & audio recordings
    final appDir = await getApplicationDocumentsDirectory();
    final outFile =
        File(p.join(backupDir.path, 'smartdesk_backup_$timestamp.zip'));

    final audioFilePaths = <String, String>{}; // baseName -> path
    if (includeAudio) {
      final audioPaths = _collectAudioFilePaths(
          prefsPayload['gyansetu_voice_memos_v1']?.toString());
      final audioDir = Directory(p.join(appDir.path, 'voice_memos'));
      if (await audioDir.exists()) {
        for (final entity in audioDir.listSync()) {
          if (entity is File) audioPaths.add(entity.path);
        }
      }
      for (final path in audioPaths) {
        final f = File(path);
        if (await f.exists()) {
          final baseName = p.basename(path);
          audioFilePaths.putIfAbsent(baseName, () => path);
        }
      }
    }

    final pdfFilePaths = <String, String>{}; // baseName -> path
    if (includePdfs) {
      final pdfPaths = _collectPdfFilePaths(tablesData['pdfs'], appDir);
      for (final path in pdfPaths) {
        final f = File(path);
        if (await f.exists()) {
          final baseName = p.basename(path);
          pdfFilePaths.putIfAbsent(baseName, () => path);
        }
      }
    }

    if (Platform.isAndroid) {
      final tempDir = await getTemporaryDirectory();
      final tempJsonFile =
          File(p.join(tempDir.path, 'smartdesk_backup_meta_$timestamp.json'));
      await tempJsonFile.writeAsString(jsonString, flush: true);
      try {
        final entries = <Map<String, String>>[
          {'name': 'backup.json', 'path': tempJsonFile.path},
          for (final e in audioFilePaths.entries)
            {'name': 'audio/${e.key}', 'path': e.value},
          for (final e in pdfFilePaths.entries)
            {'name': 'pdfs/${e.key}', 'path': e.value},
        ];
        await ShareService.createBackupZip(outFile.path, entries);
        return outFile;
      } finally {
        try {
          if (await tempJsonFile.exists()) await tempJsonFile.delete();
        } catch (_) {}
      }
    }

    // Fallback for non-Android / unit test environments
    final archive = Archive();
    final jsonBytes = utf8.encode(jsonString);
    archive.addFile(ArchiveFile('backup.json', jsonBytes.length, jsonBytes));
    for (final e in audioFilePaths.entries) {
      final bytes = await File(e.value).readAsBytes();
      archive.addFile(ArchiveFile('audio/${e.key}', bytes.length, bytes));
    }
    for (final e in pdfFilePaths.entries) {
      final bytes = await File(e.value).readAsBytes();
      archive.addFile(ArchiveFile('pdfs/${e.key}', bytes.length, bytes));
    }

    final zipBytes = ZipEncoder().encode(archive);
    await outFile.writeAsBytes(zipBytes, flush: true);
    return outFile;
  }

  static Set<String> _collectPdfFilePaths(
    List<Map<String, dynamic>>? pdfRows,
    Directory appDir,
  ) {
    final paths = <String>{};
    if (pdfRows != null) {
      for (final row in pdfRows) {
        final rawPath = row['local_path']?.toString().trim() ?? '';
        if (rawPath.isNotEmpty) paths.add(rawPath);
      }
    }
    final pdfDir = Directory(p.join(appDir.path, 'pdfs'));
    if (pdfDir.existsSync()) {
      for (final entity in pdfDir.listSync()) {
        if (entity is File) paths.add(entity.path);
      }
    }
    return paths;
  }

  static Set<String> _collectAudioFilePaths(String? memosJson) {
    final paths = <String>{};
    if (memosJson == null || memosJson.isEmpty) return paths;
    try {
      final list = jsonDecode(memosJson);
      if (list is List) {
        for (final item in list) {
          if (item is Map && item['filePath'] is String) {
            final fp = (item['filePath'] as String).trim();
            if (fp.isNotEmpty) paths.add(fp);
          }
        }
      }
    } catch (_) {}
    return paths;
  }

  /// Inspects a backup (.json or .zip), checks integrity, detects encryption, and previews counts.
  static Future<BackupInspection> inspectBackup(
    String filePath, {
    String? password,
  }) async {
    final file = File(filePath);
    if (!await file.exists()) {
      return const BackupInspection(
          isValid: false, error: 'Backup file does not exist.');
    }

    final sizeBytes = await file.length();
    try {
      final loaded = await _readEnvelope(file, password: password);
      if (loaded.needsPassword) {
        return BackupInspection(
          isValid: true,
          isEncrypted: true,
          needsPassword: true,
          version: loaded.version,
          exportedAt: loaded.exportedAt,
          fileSizeBytes: sizeBytes,
        );
      }
      if (loaded.error != null || loaded.payload == null) {
        return BackupInspection(
          isValid: false,
          isEncrypted: loaded.isEncrypted,
          checksumValid: loaded.checksumValid,
          fileSizeBytes: sizeBytes,
          error: loaded.error ?? 'Invalid backup structure.',
        );
      }

      final tables = loaded.payload!['tables'];
      final counts = <String, int>{};
      if (tables is Map) {
        tables.forEach((k, v) {
          if (v is List && v.isNotEmpty) {
            counts[k.toString()] = v.length;
          }
        });
      }

      return BackupInspection(
        isValid: true,
        isEncrypted: loaded.isEncrypted,
        needsPassword: false,
        checksumValid: loaded.checksumValid,
        version: loaded.version,
        exportedAt: loaded.exportedAt,
        fileSizeBytes: sizeBytes,
        tableCounts: counts,
        mediaCount: loaded.audioCount,
        pdfCount: loaded.pdfCount,
      );
    } catch (e) {
      return BackupInspection(
          isValid: false, fileSizeBytes: sizeBytes, error: '$e');
    }
  }

  /// Restores SQLite tables, SharedPreferences, and optional media files with integrity check.
  static Future<Map<String, int>> restoreBackup(
    String filePath, {
    String? password,
    Set<String>? selectedCategories,
    bool replaceExisting = false,
  }) async {
    final file = File(filePath);
    if (!await file.exists()) {
      throw Exception('Selected backup file does not exist on disk.');
    }

    final loaded = await _readEnvelope(file, password: password);
    if (loaded.needsPassword) {
      throw Exception(
          'Backup is password-protected. Please enter the backup password.');
    }
    if (!loaded.checksumValid) {
      throw Exception(
          'Backup integrity verification failed (SHA-256 checksum mismatch or wrong password).');
    }
    if (loaded.error != null || loaded.payload == null) {
      throw Exception(loaded.error ?? 'Invalid backup file.');
    }

    final decoded = loaded.payload!;
    final restoreAll = selectedCategories == null || selectedCategories.isEmpty;

    // 1. Restore SharedPreferences (only selected categories or all)
    if (decoded['preferences'] is Map &&
        (restoreAll ||
            selectedCategories.contains('profile_settings') ||
            selectedCategories.contains('study_notes') ||
            selectedCategories.contains('reminders_alarms'))) {
      final prefs = await SharedPreferences.getInstance();
      final pMap = Map<String, dynamic>.from(decoded['preferences'] as Map);

      Future<void> setStrIf(String key, [String? altKey]) async {
        final v = pMap[key] ?? (altKey != null ? pMap[altKey] : null);
        if (v != null) await prefs.setString(key, v.toString());
      }

      if (restoreAll || selectedCategories.contains('profile_settings')) {
        await setStrIf('user_local_profile_aarna_v1', 'user_profile');
        if (pMap['user_is_registered_v1'] is bool) {
          await prefs.setBool(
              'user_is_registered_v1', pMap['user_is_registered_v1'] as bool);
        }
        for (final k in [
          'appLocaleCode',
          'theme_mode',
          'reader_filter',
          'scroll_direction',
          'medhavi_gamification_v1'
        ]) {
          await setStrIf(
              k, k == 'medhavi_gamification_v1' ? 'gamification' : null);
        }
        for (final k in _boolPrefKeys) {
          if (pMap[k] is bool) await prefs.setBool(k, pMap[k] as bool);
        }
        for (final k in _intPrefKeys) {
          if (pMap[k] is num) await prefs.setInt(k, (pMap[k] as num).toInt());
        }
      }

      if (restoreAll || selectedCategories.contains('study_notes')) {
        await setStrIf('revision_handbook_custom_tabs_v2', 'custom_handbook');
        await setStrIf('syllabus_custom_exams_v2');
        await setStrIf('syllabus_custom_subjects_v2');
        await setStrIf('syllabus_selected_exam');
        await setStrIf('category_quizzes_v1');
        await setStrIf('daily_briefing_custom_items_v1');
        await setStrIf('daily_briefing_goals_v1');
        for (final k in _stringListPrefKeys) {
          if (pMap[k] is List) {
            await prefs.setStringList(
                k, (pMap[k] as List).map((e) => e.toString()).toList());
          }
        }
      }

      if (restoreAll || selectedCategories.contains('quizzes_games')) {
        await setStrIf('medhavi_reasoning_stats_v1');
        await setStrIf('medhavi_gk_stats_v1');
      }

      if (restoreAll || selectedCategories.contains('reminders_alarms')) {
        await setStrIf('task_reminders_v1');
      }

      if (restoreAll || selectedCategories.contains('media_files')) {
        await setStrIf('gyansetu_voice_memos_v1');
      }
    }

    // 2. Restore bundled PDF & audio files first via streaming on Android
    // (avoids loading 500 MB+ archives into RAM) so DB rows can remap local_path.
    final appDir = await getApplicationDocumentsDirectory();
    final pdfDir = Directory(p.join(appDir.path, 'pdfs'));
    final audioDir = Directory(p.join(appDir.path, 'voice_memos'));
    final wantPdfs = restoreAll || selectedCategories.contains('study_notes');
    final wantAudio = restoreAll || selectedCategories.contains('media_files');
    final restoredPdfPathMap = <String, String>{};
    final ext = p.extension(file.path).toLowerCase();
    final isZipBundle = ext == '.zip' || ext == '.sbak';
    bool extractedAudioStreaming = false;

    if (Platform.isAndroid && isZipBundle && (wantPdfs || wantAudio)) {
      final extracted = await ShareService.extractBackupZipMedia(
        zipPath: file.path,
        pdfDestDir: wantPdfs ? pdfDir.path : null,
        audioDestDir: wantAudio ? audioDir.path : null,
      );
      if (extracted != null) {
        restoredPdfPathMap.addAll(extracted.pdfPaths);
        extractedAudioStreaming = true;
      }
    } else if (wantPdfs && loaded.pdfEntries.isNotEmpty) {
      if (!await pdfDir.exists()) await pdfDir.create(recursive: true);
      for (final entry in loaded.pdfEntries.entries) {
        final baseName = p.basename(entry.key.replaceAll('\\', '/'));
        if (baseName.isEmpty) continue;
        final outFile = File(p.join(pdfDir.path, baseName));
        await outFile.writeAsBytes(entry.value, flush: true);
        restoredPdfPathMap[baseName] = outFile.path;
      }
    }

    // 3. Determine target SQLite tables
    final targetTables = <String>[];
    if (restoreAll) {
      targetTables.addAll(supportedTables);
    } else {
      for (final cat in selectedCategories) {
        final mapped = restoreCategoryTables[cat];
        if (mapped != null) targetTables.addAll(mapped);
      }
    }

    // 4. Restore SQLite tables in transaction with foreign keys disabled
    // so INSERT OR REPLACE / DELETE never triggers ON DELETE CASCADE on
    // exams -> categories -> pdfs or fails on parent_id insertion order.
    final Map<String, dynamic> tables =
        Map<String, dynamic>.from(decoded['tables'] as Map);
    final db = await AppDatabase.instance.database;
    final Map<String, int> restoredCounts = {};

    await db.execute('PRAGMA foreign_keys = OFF');
    try {
      await db.transaction((txn) async {
        for (final table in targetTables) {
          if (!tables.containsKey(table) || tables[table] is! List) continue;
          final rawRows = tables[table] as List;

          if (replaceExisting) {
            try {
              await txn.delete(table);
            } catch (_) {}
          }

          final rows = <Map<String, dynamic>>[];
          for (final item in rawRows) {
            if (item is! Map) continue;
            final map = Map<String, dynamic>.from(item);
            if (table == 'pdfs') {
              final rawPath = map['local_path']?.toString().trim() ?? '';
              if (rawPath.isNotEmpty) {
                final baseName = p.basename(rawPath.replaceAll('\\', '/'));
                final remapped = restoredPdfPathMap[baseName];
                if (remapped != null) {
                  map['local_path'] = remapped;
                } else {
                  final candidate = File(p.join(pdfDir.path, baseName));
                  if (candidate.existsSync()) {
                    map['local_path'] = candidate.path;
                  }
                }
              }
            }
            rows.add(map);
          }

          // Insert root categories before subcategories for clean hierarchy
          if (table == 'categories') {
            rows.sort((a, b) {
              final aIsRoot = a['parent_id'] == null ? 0 : 1;
              final bIsRoot = b['parent_id'] == null ? 0 : 1;
              return aIsRoot.compareTo(bIsRoot);
            });
          }

          int count = 0;
          final batch = txn.batch();
          for (final row in rows) {
            batch.insert(
              table,
              row,
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
            count++;
          }
          try {
            await batch.commit(noResult: true);
            restoredCounts[table] = count;
          } catch (_) {
            int rowSuccess = 0;
            for (final row in rows) {
              try {
                await txn.insert(
                  table,
                  row,
                  conflictAlgorithm: ConflictAlgorithm.replace,
                );
                rowSuccess++;
              } catch (_) {}
            }
            restoredCounts[table] = rowSuccess;
          }
        }
      });
    } finally {
      await db.execute('PRAGMA foreign_keys = ON');
    }

    // 5. Restore bundled audio files if present (non-Android fallback)
    if (!extractedAudioStreaming &&
        wantAudio &&
        loaded.audioEntries.isNotEmpty) {
      if (!await audioDir.exists()) await audioDir.create(recursive: true);
      for (final entry in loaded.audioEntries.entries) {
        final outFile = File(p.join(audioDir.path, p.basename(entry.key)));
        await outFile.writeAsBytes(entry.value, flush: true);
      }
    }

    // 6. Refresh live in-memory singletons so UI & native alarms stay synchronized
    await UserProfileRepo().reloadProfileCache();
    await DailyBriefingService.instance.reloadFromPrefs();
    await TaskReminderService.instance.reloadFromDb();
    await AlarmService.instance.reloadFromDb();
    await ContinueReadingService.instance.refresh();
    await GkProgressService.instance.reload();
    await ReasoningProgressService.instance.initialize();

    return restoredCounts;
  }

  static const String _prefLastExternalBackupMs = 'last_external_backup_ms_v1';
  static const String _prefLastExternalBackupLoc =
      'last_external_backup_location_v1';
  static const String _prefLastExternalBackupSize =
      'last_external_backup_size_v1';

  /// Records metadata of the latest backup saved to external public storage
  /// so the Exit dialog and Backup screen can warn if backups are outdated.
  static Future<void> recordExternalBackupSaved({
    required String location,
    required int sizeBytes,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(
          _prefLastExternalBackupMs, DateTime.now().millisecondsSinceEpoch);
      await prefs.setString(_prefLastExternalBackupLoc, location);
      await prefs.setInt(_prefLastExternalBackupSize, sizeBytes);
    } catch (_) {}
  }

  /// Returns metadata of the latest external backup, or null if none recorded.
  static Future<({int timestampMs, String location, int sizeBytes})?>
      getLastExternalBackupInfo() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final ms = prefs.getInt(_prefLastExternalBackupMs);
      if (ms == null || ms <= 0) return null;
      return (
        timestampMs: ms,
        location: prefs.getString(_prefLastExternalBackupLoc) ??
            'Documents/SmartDesk/$autoBackupFileName',
        sizeBytes: prefs.getInt(_prefLastExternalBackupSize) ?? 0,
      );
    } catch (_) {
      return null;
    }
  }

  /// Writes a rolling full SmartDesk backup into public `Documents/SmartDesk/SmartDesk_AutoBackup.zip`
  /// so user data survives app uninstall and can be restored after reinstalling.
  /// Throttled to once every 30 minutes (unless [force] is true) to protect battery on >500 MB vaults.
  static Future<String?> saveRollingAutoBackup({bool force = false}) async {
    final now = DateTime.now();
    if (!force &&
        _lastAutoBackupAt != null &&
        now.difference(_lastAutoBackupAt!).inMinutes < 30) {
      return null;
    }
    _lastAutoBackupAt = now;
    try {
      final zipFile = await exportBackup(includeAudio: true);
      if (!await zipFile.exists()) return null;
      final sizeBytes = await zipFile.length();
      if (sizeBytes == 0) return null;
      final location = await ShareService.saveBackupFileToPublicDocuments(
          zipFile.path, autoBackupFileName);
      if (location != null && location.isNotEmpty) {
        await recordExternalBackupSaved(
            location: location, sizeBytes: sizeBytes);
      }
      return location;
    } catch (_) {
      return null;
    }
  }

  /// Looks for an uninstall-surviving `Documents/SmartDesk/SmartDesk_AutoBackup.zip`
  /// (and falls back to the latest local backup file in `StudyVault_Backups/`).
  static Future<({String path, String location, BackupInspection inspection})?>
      findPublicAutoBackup() async {
    try {
      final tempDir = await getTemporaryDirectory();
      final tempPath = p.join(tempDir.path, autoBackupFileName);
      final remote = await ShareService.copyBackupFromPublicDocumentsToFile(
        autoBackupFileName,
        tempPath,
      );
      if (remote != null) {
        final inspection = await inspectBackup(remote.path);
        if (inspection.isValid) {
          return (
            path: remote.path,
            location: remote.location,
            inspection: inspection
          );
        }
      }
    } catch (_) {}
    return null;
  }

  static Future<List<BackupFileInfo>> listBackupEntries() async {
    try {
      final backupDir = await getBackupDirectory();
      final entities = backupDir.listSync().whereType<File>().toList();
      final out = <BackupFileInfo>[];
      for (final f in entities) {
        final stat = await f.stat();
        final ext = p.extension(f.path).toLowerCase();
        out.add(BackupFileInfo(
          path: f.path,
          name: p.basename(f.path),
          sizeBytes: stat.size,
          modifiedAt: stat.modified,
          isBundle: ext == '.zip' || ext == '.sbak',
        ));
      }
      out.sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));
      return out;
    } catch (_) {
      return [];
    }
  }

  static Future<List<FileSystemEntity>> listLocalBackups() async {
    final entries = await listBackupEntries();
    return entries.map((e) => File(e.path)).toList();
  }

  static Future<bool> deleteBackup(String filePath) async {
    try {
      final f = File(filePath);
      if (await f.exists()) {
        await f.delete();
        return true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  // ==================== ENVELOPE, CHECKSUM & KEYSTREAM HELPERS ====================

  static Future<_EnvelopeReadResult> _readEnvelope(File file,
      {String? password}) async {
    final ext = p.extension(file.path).toLowerCase();
    String jsonText;
    final audioEntries = <String, Uint8List>{};
    final pdfEntries = <String, Uint8List>{};
    int audioCount = 0;
    int pdfCount = 0;

    if (ext == '.zip' || ext == '.sbak') {
      if (Platform.isAndroid) {
        // Stream only backup.json out of the ZIP without loading 500 MB+ media into RAM
        final tempDir = await getTemporaryDirectory();
        final tempJsonPath = p.join(
          tempDir.path,
          'smartdesk_inspect_${DateTime.now().microsecondsSinceEpoch}.json',
        );
        final tempJsonFile = File(tempJsonPath);
        try {
          final info = await ShareService.inspectBackupZip(
            file.path,
            tempJsonPath,
          );
          if (info == null || !info.hasJson || !await tempJsonFile.exists()) {
            return const _EnvelopeReadResult(
                error: 'ZIP bundle does not contain backup.json.');
          }
          jsonText = await tempJsonFile.readAsString();
          audioCount = info.audioCount;
          pdfCount = info.pdfCount;
        } finally {
          try {
            if (await tempJsonFile.exists()) await tempJsonFile.delete();
          } catch (_) {}
        }
      } else {
        final bytes = await file.readAsBytes();
        final archive = ZipDecoder().decodeBytes(bytes);
        ArchiveFile? backupEntry;
        for (final entry in archive) {
          final lower = entry.name.replaceAll('\\', '/').toLowerCase();
          if (lower == 'backup.json' || lower.endsWith('/backup.json')) {
            backupEntry = entry;
          } else if (lower.startsWith('audio/')) {
            audioEntries[entry.name] = Uint8List.fromList(entry.content);
          } else if (lower.startsWith('pdfs/')) {
            pdfEntries[entry.name] = Uint8List.fromList(entry.content);
          }
        }
        if (backupEntry == null) {
          return const _EnvelopeReadResult(
              error: 'ZIP bundle does not contain backup.json.');
        }
        jsonText = utf8.decode(backupEntry.content, allowMalformed: true);
        audioCount = audioEntries.length;
        pdfCount = pdfEntries.length;
      }
    } else {
      jsonText = await file.readAsString();
    }

    final decoded = jsonDecode(jsonText);
    if (decoded is! Map<String, dynamic>) {
      return const _EnvelopeReadResult(error: 'Invalid JSON root object.');
    }

    final version = (decoded['version'] as num?)?.toInt() ?? 1;
    final exportedAt = decoded['exported_at']?.toString() ?? '';
    final isEncrypted = decoded['encrypted'] == true;

    if (isEncrypted) {
      if (password == null || password.isEmpty) {
        return _EnvelopeReadResult(
          isEncrypted: true,
          needsPassword: true,
          version: version,
          exportedAt: exportedAt,
          audioEntries: audioEntries,
          pdfEntries: pdfEntries,
          audioCount: audioCount,
          pdfCount: pdfCount,
        );
      }
      final saltB64 = decoded['salt']?.toString() ?? '';
      final cipherB64 = decoded['cipher_b64']?.toString() ?? '';
      final expectedSum = decoded['checksum_sha256']?.toString() ?? '';
      if (saltB64.isEmpty || cipherB64.isEmpty) {
        return const _EnvelopeReadResult(
            isEncrypted: true, error: 'Corrupted encrypted backup payload.');
      }
      final salt = base64Decode(saltB64);
      final cipherBytes = base64Decode(cipherB64);
      final plainBytes = _xorKeystream(cipherBytes, password, salt);
      final plainStr = utf8.decode(plainBytes, allowMalformed: true);
      final actualSum = sha256.convert(utf8.encode(plainStr)).toString();
      if (expectedSum.isNotEmpty && actualSum != expectedSum) {
        return _EnvelopeReadResult(
          isEncrypted: true,
          checksumValid: false,
          version: version,
          exportedAt: exportedAt,
          error: 'Wrong password or corrupted backup checksum.',
        );
      }
      final inner = jsonDecode(plainStr);
      if (inner is! Map<String, dynamic> || !inner.containsKey('tables')) {
        return const _EnvelopeReadResult(
            isEncrypted: true,
            checksumValid: false,
            error: 'Invalid decrypted backup payload.');
      }
      return _EnvelopeReadResult(
        isEncrypted: true,
        checksumValid: true,
        version: version,
        exportedAt: exportedAt,
        payload: inner,
        audioEntries: audioEntries,
        pdfEntries: pdfEntries,
        audioCount: audioCount,
        pdfCount: pdfCount,
      );
    }

    if (!decoded.containsKey('tables')) {
      return const _EnvelopeReadResult(
          error: 'Invalid backup: missing tables data.');
    }

    final expectedSum = decoded['checksum_sha256']?.toString();
    bool sumOk = true;
    if (expectedSum != null && expectedSum.isNotEmpty) {
      final core = {
        'app': decoded['app'] ?? 'StudyVault',
        'version': decoded['version'],
        'exported_at': decoded['exported_at'],
        'tables': decoded['tables'],
        'preferences': decoded['preferences'],
      };
      final actualSum =
          sha256.convert(utf8.encode(jsonEncode(core))).toString();
      sumOk = actualSum == expectedSum;
    }

    return _EnvelopeReadResult(
      isEncrypted: false,
      checksumValid: sumOk,
      version: version,
      exportedAt: exportedAt,
      payload: decoded,
      audioEntries: audioEntries,
      pdfEntries: pdfEntries,
      audioCount: audioCount,
      pdfCount: pdfCount,
    );
  }

  static Uint8List _randomSalt(int length) {
    final rng = Random.secure();
    return Uint8List.fromList(
        List<int>.generate(length, (_) => rng.nextInt(256)));
  }

  static Uint8List _xorKeystream(
      List<int> input, String password, List<int> salt) {
    // Derive 32-byte key via 1000 rounds of SHA-256(key || password || salt)
    List<int> key = utf8.encode(password) + salt;
    for (int i = 0; i < 1000; i++) {
      key = sha256.convert(key).bytes;
    }
    final out = Uint8List(input.length);
    int blockIdx = 0;
    List<int> block = const [];
    for (int i = 0; i < input.length; i++) {
      final offset = i % 32;
      if (offset == 0) {
        block = sha256.convert([...key, ...utf8.encode(':$blockIdx')]).bytes;
        blockIdx++;
      }
      out[i] = input[i] ^ block[offset];
    }
    return out;
  }
}

class _EnvelopeReadResult {
  final bool isEncrypted;
  final bool needsPassword;
  final bool checksumValid;
  final int version;
  final String exportedAt;
  final Map<String, dynamic>? payload;
  final Map<String, Uint8List> audioEntries;
  final Map<String, Uint8List> pdfEntries;
  final int audioCount;
  final int pdfCount;
  final String? error;

  const _EnvelopeReadResult({
    this.isEncrypted = false,
    this.needsPassword = false,
    this.checksumValid = true,
    this.version = 0,
    this.exportedAt = '',
    this.payload,
    this.audioEntries = const {},
    this.pdfEntries = const {},
    this.audioCount = 0,
    this.pdfCount = 0,
    this.error,
  });
}
