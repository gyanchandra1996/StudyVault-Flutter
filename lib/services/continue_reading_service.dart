import 'dart:io';
import 'package:flutter/foundation.dart';
import '../database/ebook_repo.dart';
import '../database/pdf_repo.dart';
import '../database/recent_files_repo.dart';
import '../models/recent_file_item.dart';

class ContinueReadingService extends ChangeNotifier {
  ContinueReadingService._();
  static final ContinueReadingService instance = ContinueReadingService._();

  final PdfRepo _pdfRepo = PdfRepo();
  final EbookRepo _ebookRepo = EbookRepo();
  final RecentFilesRepo _recentRepo = RecentFilesRepo.instance;

  List<RecentFileItem> _items = [];
  bool _loading = false;

  List<RecentFileItem> get items => List.unmodifiable(_items);
  bool get isLoading => _loading;

  Future<void> refresh({bool checkFileExists = true}) async {
    if (_loading) return;
    _loading = true;
    try {
      final byPath = <String, RecentFileItem>{};

      // 1. Supported documents & viewer-tracked items from SQLite recent_files
      final viewerFiles = await _recentRepo.getActiveRecentFiles(
        limit: 40,
        checkFileExists: checkFileExists,
      );
      final removedRows = await _recentRepo.getRemovedPaths();
      for (final item in viewerFiles) {
        byPath[item.path] = item;
      }

      // 2. Study PDFs (exclude items explicitly removed or missing from disk)
      final pdfs = await _pdfRepo.getRecentPdfs(limit: 20);
      for (final pdf in pdfs) {
        if (pdf.localPath.isEmpty || removedRows.contains(pdf.localPath)) {
          continue;
        }
        if (checkFileExists && !File(pdf.localPath).existsSync()) continue;
        final total = pdf.totalPages > 0 ? pdf.totalPages : 1;
        final page = pdf.lastPage.clamp(1, total);
        final pct =
            total > 0 ? ((page / total) * 100.0).clamp(0.0, 100.0) : 0.0;
        final candidate = RecentFileItem(
          path: pdf.localPath,
          title: pdf.title,
          fileType: 'pdf',
          lastPage: page,
          totalPages: total,
          progressPercent: pct,
          lastPositionLabel: 'Page $page / $total',
          openedAt: pdf.lastOpenedAt,
          sourceType: 'pdf_repo',
          sourceId: pdf.id,
        );
        final existing = byPath[pdf.localPath];
        if (existing == null || candidate.openedAt >= existing.openedAt) {
          byPath[pdf.localPath] = candidate;
        }
      }

      // 3. E-Books
      final ebooks = await _ebookRepo.getRecentEbooks(limit: 20);
      for (final eb in ebooks) {
        final keyPath =
            eb.filePath.isNotEmpty ? eb.filePath : 'ebook://${eb.id}';
        if (removedRows.contains(keyPath)) continue;
        if (checkFileExists &&
            eb.filePath.isNotEmpty &&
            !File(eb.filePath).existsSync()) {
          continue;
        }
        final total = eb.totalPages > 0 ? eb.totalPages : 1;
        final page = eb.lastPage.clamp(1, total);
        final pct = ((page / total) * 100.0).clamp(0.0, 100.0);
        final ts = eb.lastOpenedAt > 0 ? eb.lastOpenedAt : eb.createdAt;
        final candidate = RecentFileItem(
          path: keyPath,
          title: eb.title,
          fileType: eb.isPdf ? 'ebook_pdf' : 'ebook',
          lastPage: page,
          totalPages: total,
          progressPercent: pct,
          lastPositionLabel: eb.lastPosition.isNotEmpty
              ? eb.lastPosition
              : 'Page $page / $total',
          openedAt: ts,
          sourceType: 'ebook_repo',
          sourceId: eb.id,
          coverPath: eb.coverPath,
        );
        final existing = byPath[keyPath];
        if (existing == null || ts >= existing.openedAt) {
          byPath[keyPath] = candidate;
        }
      }

      final merged = byPath.values.toList()
        ..sort((a, b) => b.openedAt.compareTo(a.openedAt));
      _items = merged;
      notifyListeners();
    } catch (_) {
    } finally {
      _loading = false;
    }
  }

  /// Removes item from Continue Reading without deleting original file.
  Future<void> removeItem(RecentFileItem item) async {
    await _recentRepo.markItemRemovedFromRecent(item);
    _items.removeWhere((e) => e.path == item.path);
    notifyListeners();
  }
}
