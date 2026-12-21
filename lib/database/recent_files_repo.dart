import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import '../models/recent_file_item.dart';
import 'app_database.dart';

class RecentFilesRepo {
  RecentFilesRepo._();
  static final RecentFilesRepo instance = RecentFilesRepo._();

  static const String legacyRecentPrefsKey = 'all_in_one_recent_files_v1';
  static const String legacyFavPrefsKey = 'all_in_one_fav_files_v1';
  static const String _migratedPrefsFlag = 'recent_files_migrated_sql_v12';

  Future<void> migrateLegacyIfNeeded() async {
    if (!AppDatabase.isDefaultProfile) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final done = prefs.getBool(_migratedPrefsFlag) ?? false;
      if (done) return;
      final list =
          prefs.getStringList(legacyRecentPrefsKey) ?? const <String>[];
      final db = await AppDatabase.instance.database;
      final baseTs = DateTime.now().millisecondsSinceEpoch;
      for (int i = 0; i < list.length; i++) {
        final path = list[i];
        if (path.isEmpty || !File(path).existsSync()) continue;
        final ext = p.extension(path).replaceFirst('.', '').toLowerCase();
        final title = p.basename(path);
        await db.insert(
          'recent_files',
          RecentFileItem(
            path: path,
            title: title,
            fileType: ext.isEmpty ? 'file' : ext,
            lastPositionLabel: 'Opened',
            openedAt: baseTs - (i * 1000),
          ).toMap(),
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
      await prefs.setBool(_migratedPrefsFlag, true);
    } catch (_) {}
  }

  Future<void> upsertOpenedFile({
    required String path,
    String? title,
    String? fileType,
    int lastPage = 1,
    int totalPages = 1,
    double scrollOffset = 0.0,
    double? progressPercent,
    String? lastPositionLabel,
    String sourceType = 'file',
    int? sourceId,
  }) async {
    await migrateLegacyIfNeeded();
    final db = await AppDatabase.instance.database;
    final existing = await getByPath(path);
    final ext =
        (fileType ?? p.extension(path).replaceFirst('.', '')).toLowerCase();
    final safeTotal = totalPages > 0 ? totalPages : (existing?.totalPages ?? 1);
    final safePage = lastPage > 0 ? lastPage : (existing?.lastPage ?? 1);
    final computedPct = progressPercent ??
        (safeTotal > 1
            ? ((safePage / safeTotal) * 100.0).clamp(0.0, 100.0)
            : (existing?.progressPercent ?? 0.0));

    final item = RecentFileItem(
      path: path,
      title: (title != null && title.isNotEmpty)
          ? title
          : (existing?.title ?? p.basename(path)),
      fileType: ext.isNotEmpty ? ext : 'file',
      lastPage: safePage,
      totalPages: safeTotal,
      scrollOffset:
          scrollOffset > 0 ? scrollOffset : (existing?.scrollOffset ?? 0.0),
      progressPercent: computedPct.clamp(0.0, 100.0),
      lastPositionLabel: lastPositionLabel ??
          (existing?.lastPositionLabel.isNotEmpty == true
              ? existing!.lastPositionLabel
              : 'Page $safePage'),
      openedAt: DateTime.now().millisecondsSinceEpoch,
      removedFromRecent: false,
      sourceType: sourceType,
      sourceId: sourceId ?? existing?.sourceId,
    );

    await db.insert('recent_files', item.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
    await _syncLegacyPrefsList(addPath: path);
  }

  Future<void> updateProgress({
    required String path,
    int? lastPage,
    int? totalPages,
    double? scrollOffset,
    double? progressPercent,
    String? lastPositionLabel,
  }) async {
    final existing = await getByPath(path);
    if (existing == null) {
      await upsertOpenedFile(
        path: path,
        lastPage: lastPage ?? 1,
        totalPages: totalPages ?? 1,
        scrollOffset: scrollOffset ?? 0.0,
        progressPercent: progressPercent,
        lastPositionLabel: lastPositionLabel,
      );
      return;
    }
    final safeTotal = (totalPages != null && totalPages > 0)
        ? totalPages
        : existing.totalPages;
    final safePage =
        (lastPage != null && lastPage > 0) ? lastPage : existing.lastPage;
    final pct = progressPercent ??
        (safeTotal > 1
            ? ((safePage / safeTotal) * 100.0).clamp(0.0, 100.0)
            : existing.progressPercent);
    final updated = existing.copyWith(
      lastPage: safePage,
      totalPages: safeTotal,
      scrollOffset: scrollOffset ?? existing.scrollOffset,
      progressPercent: pct.clamp(0.0, 100.0),
      lastPositionLabel: lastPositionLabel ?? existing.lastPositionLabel,
      openedAt: DateTime.now().millisecondsSinceEpoch,
      removedFromRecent: false,
    );
    final db = await AppDatabase.instance.database;
    await db.update('recent_files', updated.toMap(),
        where: 'path = ?', whereArgs: [path]);
  }

  Future<RecentFileItem?> getByPath(String path) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query('recent_files',
        where: 'path = ?', whereArgs: [path], limit: 1);
    if (rows.isEmpty) return null;
    return RecentFileItem.fromMap(rows.first);
  }

  Future<List<RecentFileItem>> getActiveRecentFiles({
    int limit = 40,
    bool checkFileExists = true,
  }) async {
    await migrateLegacyIfNeeded();
    final db = await AppDatabase.instance.database;
    final rows = await db.query(
      'recent_files',
      where: 'removed_from_recent = 0',
      orderBy: 'opened_at DESC',
      limit: limit,
    );
    final results = <RecentFileItem>[];
    final missingPaths = <String>[];
    for (final row in rows) {
      final item = RecentFileItem.fromMap(row);
      if (checkFileExists &&
          item.path.isNotEmpty &&
          !File(item.path).existsSync()) {
        missingPaths.add(item.path);
        continue;
      }
      results.add(item);
    }
    if (missingPaths.isNotEmpty) {
      for (final mp in missingPaths) {
        await removeFromRecentOnly(mp);
      }
    }
    return results;
  }

  /// Removes a file from Recent / Continue Reading WITHOUT touching the file on disk.
  Future<void> removeFromRecentOnly(String path) async {
    final db = await AppDatabase.instance.database;
    await db.update(
      'recent_files',
      {'removed_from_recent': 1},
      where: 'path = ?',
      whereArgs: [path],
    );
    await _syncLegacyPrefsList(removePath: path);
  }

  Future<void> markItemRemovedFromRecent(RecentFileItem item) async {
    final db = await AppDatabase.instance.database;
    await db.insert(
      'recent_files',
      item.copyWith(removedFromRecent: true).toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    await _syncLegacyPrefsList(removePath: item.path);
  }

  Future<Set<String>> getRemovedPaths() async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query(
      'recent_files',
      columns: ['path'],
      where: 'removed_from_recent = 1',
    );
    return rows
        .map((r) => r['path']?.toString() ?? '')
        .where((s) => s.isNotEmpty)
        .toSet();
  }

  /// Removes stale references across DB and SharedPreferences when original file is deleted.
  Future<void> removeAfterFileDeleted(String path) async {
    final db = await AppDatabase.instance.database;
    await db.delete('recent_files', where: 'path = ?', whereArgs: [path]);
    await _syncLegacyPrefsList(removePath: path, removeFavoriteToo: true);
  }

  Future<void> _syncLegacyPrefsList({
    String? addPath,
    String? removePath,
    bool removeFavoriteToo = false,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = List<String>.from(
          prefs.getStringList(legacyRecentPrefsKey) ?? const []);
      if (addPath != null) {
        list.remove(addPath);
        list.insert(0, addPath);
        if (list.length > 30) list.removeRange(30, list.length);
      }
      if (removePath != null) {
        list.remove(removePath);
      }
      await prefs.setStringList(legacyRecentPrefsKey, list);

      if (removeFavoriteToo && removePath != null) {
        final favs = List<String>.from(
            prefs.getStringList(legacyFavPrefsKey) ?? const []);
        favs.remove(removePath);
        await prefs.setStringList(legacyFavPrefsKey, favs);
      }
    } catch (_) {}
  }
}
