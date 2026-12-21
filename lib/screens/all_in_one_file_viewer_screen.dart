import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:open_file/open_file.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import '../database/document_repo.dart';
import '../database/ebook_repo.dart';
import '../database/pdf_repo.dart';
import '../database/recent_files_repo.dart';
import '../models/pdf_document.dart';
import '../services/continue_reading_service.dart';
import '../services/office_document_parser.dart';
import '../services/share_service.dart';
import '../widgets/document_viewer_art.dart';
import '../widgets/markdown_viewer_widget.dart';
import '../widgets/pdf_tools_modal.dart';
import 'camera_to_pdf_screen.dart';
import 'document_vault_screen.dart';
import 'favorites_screen.dart';
import 'pdf_reader_screen.dart';

/// All-in-One Document Viewer supporting PDF, PPTX, PPT, DOCX, DOC, XLSX, XLS, CSV, TXT, Images & Any File.
class AllInOneFileViewerScreen extends StatefulWidget {
  final String? initialFilePath;
  final int? initialPage;
  final double? initialScrollOffset;

  const AllInOneFileViewerScreen({
    super.key,
    this.initialFilePath,
    this.initialPage,
    this.initialScrollOffset,
  });

  @override
  State<AllInOneFileViewerScreen> createState() =>
      _AllInOneFileViewerScreenState();
}

class _AllInOneFileViewerScreenState extends State<AllInOneFileViewerScreen> {
  static const String _recentPrefsKey = 'all_in_one_recent_files_v1';
  static const String _favPrefsKey = 'all_in_one_fav_files_v1';
  static const Color _purple = Color(0xFF5B3DF5);

  final PdfRepo _pdfRepo = PdfRepo();
  final EbookRepo _ebookRepo = EbookRepo();
  final DocumentRepo _docRepo = DocumentRepo();

  String? _currentPath;
  String? _currentName;
  String _currentExt = '';
  int _fileSizeBytes = 0;
  bool _isLoading = false;
  String? _error;
  double _zoomScale = 1.0;
  bool _isMinimized = false;
  bool _isPptxFullscreen = false;
  final TransformationController _imageZoomController =
      TransformationController();

  // Search & Library Index for Document Viewer Landing
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String _formatFilter =
      'all'; // 'all' | 'pdf' | 'excel' | 'ppt' | 'word' | 'txt'
  List<String> _recentPaths = [];
  List<String> _favoritePaths = [];
  List<String> _knownAppFilePaths = [];

  // Parsed content states
  List<PptxSlideData> _pptxSlides = [];
  bool _pptxPageMode =
      true; // Slide Mode matching modern PPTX presentation viewer
  int _currentSlideIndex = 0;
  final PageController _pptxPageController = PageController();
  final ScrollController _pptxVerticalScrollController = ScrollController();
  bool _isLandscape = false;
  bool _isInverted = false;
  bool _showInDocSearch = false;
  final TextEditingController _inDocSearchCtrl = TextEditingController();
  String _inDocSearchQuery = '';
  List<int> _matchingSlideIndices = [];
  int _matchingSlideCursor = 0;
  List<DocxBlock> _docBlocks = [];
  Map<String, XlsxSheetData> _excelSheets = {};
  String? _selectedSheetName;
  String? _plainText;
  bool _isImage = false;
  bool _isUnsupportedBinary = false;
  bool _showRawMarkdown = false;

  @override
  void initState() {
    super.initState();
    _pptxVerticalScrollController.addListener(_onVerticalSlidesScroll);
    _initViewerAsync();
  }

  Future<void> _initViewerAsync() async {
    await _loadViewerIndex();
    if (mounted &&
        widget.initialFilePath != null &&
        widget.initialFilePath!.isNotEmpty) {
      await _openFilePath(widget.initialFilePath!);
    }
  }

  @override
  void didUpdateWidget(covariant AllInOneFileViewerScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialFilePath != null &&
        widget.initialFilePath!.isNotEmpty &&
        widget.initialFilePath != oldWidget.initialFilePath) {
      _openFilePath(widget.initialFilePath!);
    }
  }

  @override
  void dispose() {
    if (_isLandscape) {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
        DeviceOrientation.portraitDown,
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    }
    _pptxVerticalScrollController.removeListener(_onVerticalSlidesScroll);
    _pptxVerticalScrollController.dispose();
    _imageZoomController.dispose();
    _pptxPageController.dispose();
    _searchCtrl.dispose();
    _inDocSearchCtrl.dispose();
    super.dispose();
  }

  void _onVerticalSlidesScroll() {
    if (_pptxSlides.isEmpty || _pptxPageMode) return;
    if (!_pptxVerticalScrollController.hasClients) return;
    final maxScroll = _pptxVerticalScrollController.position.maxScrollExtent;
    if (maxScroll <= 0) return;
    final ratio =
        (_pptxVerticalScrollController.offset / maxScroll).clamp(0.0, 1.0);
    final approxIdx = (ratio * (_pptxSlides.length - 1))
        .round()
        .clamp(0, _pptxSlides.length - 1);
    if (approxIdx != _currentSlideIndex && mounted) {
      setState(() => _currentSlideIndex = approxIdx);
    }
  }

  Future<void> _toggleOrientation() async {
    final nextLandscape = !_isLandscape;
    setState(() => _isLandscape = nextLandscape);
    if (nextLandscape) {
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    } else {
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
      ]);
    }
  }

  Future<void> _shareCurrentFile([String? overridePath]) async {
    final targetPath = overridePath ?? _currentPath;
    if (targetPath == null || targetPath.isEmpty) return;
    final ok = await ShareService.shareDocument(
      targetPath,
      title: p.basename(targetPath),
    );
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Could not open share sheet for this file')),
      );
    }
  }

  void _runInDocSearch(String query) {
    final q = query.trim().toLowerCase();
    final matches = <int>[];
    if (q.isNotEmpty && _pptxSlides.isNotEmpty) {
      for (int i = 0; i < _pptxSlides.length; i++) {
        final slideText = _extractSlidePlainText(_pptxSlides[i]).toLowerCase();
        if (slideText.contains(q)) {
          matches.add(i);
        }
      }
    }
    setState(() {
      _inDocSearchQuery = q;
      _matchingSlideIndices = matches;
      _matchingSlideCursor = 0;
    });
    if (matches.isNotEmpty) {
      _jumpToSlide(matches.first);
    }
  }

  String _extractSlidePlainText(PptxSlideData slide) {
    final buf = StringBuffer();
    for (final el in slide.elements) {
      for (final para in el.paragraphs) {
        for (final span in para.spans) {
          buf.write(span.text);
          buf.write(' ');
        }
      }
    }
    return buf.toString();
  }

  void _jumpToSlide(int index) {
    if (_pptxSlides.isEmpty) return;
    final clamped = index.clamp(0, _pptxSlides.length - 1);
    setState(() => _currentSlideIndex = clamped);
    if (_currentPath != null) {
      RecentFilesRepo.instance.updateProgress(
        path: _currentPath!,
        lastPage: clamped + 1,
        totalPages: _pptxSlides.length,
        lastPositionLabel: 'Slide ${clamped + 1} / ${_pptxSlides.length}',
      );
    }
    if (_pptxPageMode && _pptxPageController.hasClients) {
      _pptxPageController.animateToPage(
        clamped,
        duration: const Duration(milliseconds: 360),
        curve: Curves.easeOutCubic,
      );
    } else if (!_pptxPageMode && _pptxVerticalScrollController.hasClients) {
      final maxScroll = _pptxVerticalScrollController.position.maxScrollExtent;
      final target = _pptxSlides.length <= 1
          ? 0.0
          : (clamped / (_pptxSlides.length - 1)) * maxScroll;
      _pptxVerticalScrollController.animateTo(
        target,
        duration: const Duration(milliseconds: 360),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Future<void> _loadViewerIndex() async {
    await RecentFilesRepo.instance.migrateLegacyIfNeeded();
    final prefs = await SharedPreferences.getInstance();
    final removedSet = await RecentFilesRepo.instance.getRemovedPaths();
    final activeDbRecents = await RecentFilesRepo.instance
        .getActiveRecentFiles(limit: 40, checkFileExists: true);
    final rawRecents = prefs.getStringList(_recentPrefsKey) ?? [];

    final mergedRecents = <String>[];
    for (final r in activeDbRecents) {
      if (!mergedRecents.contains(r.path)) mergedRecents.add(r.path);
    }
    for (final r in rawRecents) {
      if (!removedSet.contains(r) &&
          !mergedRecents.contains(r) &&
          File(r).existsSync()) {
        mergedRecents.add(r);
      }
    }
    if (mergedRecents.length != rawRecents.length) {
      await prefs.setStringList(
          _recentPrefsKey, mergedRecents.take(30).toList());
    }

    final favs = (prefs.getStringList(_favPrefsKey) ?? [])
        .where((f) => File(f).existsSync())
        .toList();
    final indexed = <String>{...mergedRecents};
    try {
      final pdfs = await _pdfRepo.getAllPdfs();
      for (final item in pdfs) {
        if (item.localPath.isNotEmpty &&
            !removedSet.contains(item.localPath) &&
            File(item.localPath).existsSync()) {
          indexed.add(item.localPath);
        }
      }
    } catch (_) {}
    try {
      final ebooks = await _ebookRepo.getAllEbooks();
      for (final eb in ebooks) {
        if (eb.filePath.isNotEmpty &&
            !removedSet.contains(eb.filePath) &&
            File(eb.filePath).existsSync()) {
          indexed.add(eb.filePath);
        }
      }
    } catch (_) {}
    try {
      final docs = await _docRepo.getAllDocuments();
      for (final d in docs) {
        if (d.filePath.isNotEmpty &&
            !removedSet.contains(d.filePath) &&
            File(d.filePath).existsSync()) {
          indexed.add(d.filePath);
        }
      }
    } catch (_) {}

    if (mounted) {
      setState(() {
        _recentPaths = mergedRecents.take(30).toList();
        _favoritePaths = favs;
        _knownAppFilePaths = indexed.toList();
      });
    }
  }

  void _updateZoom(double nextScale) {
    final clamped = nextScale.clamp(0.7, 2.5);
    setState(() {
      _zoomScale = clamped;
      _imageZoomController.value = Matrix4.identity()..scale(clamped);
    });
  }

  Future<void> _saveRecentPath(String path,
      {int totalPages = 1, String? positionLabel}) async {
    final prefs = await SharedPreferences.getInstance();
    final updated =
        [path, ..._recentPaths.where((e) => e != path)].take(30).toList();
    await prefs.setStringList(_recentPrefsKey, updated);
    final ext = p.extension(path).replaceFirst('.', '').toLowerCase();
    await RecentFilesRepo.instance.upsertOpenedFile(
      path: path,
      title: p.basename(path),
      fileType: ext.isEmpty ? 'file' : ext,
      lastPage: widget.initialPage ?? 1,
      totalPages: totalPages,
      lastPositionLabel: positionLabel ?? 'Opened',
      sourceType: 'viewer',
    );
    await ContinueReadingService.instance.refresh(checkFileExists: false);
    if (mounted) {
      setState(() {
        _recentPaths = updated;
        if (!_knownAppFilePaths.contains(path)) {
          _knownAppFilePaths = [path, ..._knownAppFilePaths];
        }
      });
    }
  }

  /// Removes a file from Recent Files immediately without deleting the original file on disk.
  Future<void> _removeRecentPath(String path) async {
    final prefs = await SharedPreferences.getInstance();
    final updated = _recentPaths.where((e) => e != path).toList();
    await prefs.setStringList(_recentPrefsKey, updated);
    await RecentFilesRepo.instance.removeFromRecentOnly(path);
    await ContinueReadingService.instance.refresh(checkFileExists: false);
    if (mounted) {
      setState(() {
        _recentPaths = updated;
        _knownAppFilePaths =
            _knownAppFilePaths.where((e) => e != path).toList();
      });
    }
  }

  Future<void> _deleteOriginalFile(String path) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Original File?'),
        content: Text(
            'Permanently delete "${p.basename(path)}" from device storage? This cannot be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete File'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      final f = File(path);
      if (await f.exists()) await f.delete();
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    final updated = _recentPaths.where((e) => e != path).toList();
    final updatedFavs = _favoritePaths.where((e) => e != path).toList();
    await prefs.setStringList(_recentPrefsKey, updated);
    await prefs.setStringList(_favPrefsKey, updatedFavs);
    await RecentFilesRepo.instance.removeAfterFileDeleted(path);
    await ContinueReadingService.instance.refresh(checkFileExists: false);
    if (mounted) {
      setState(() {
        _recentPaths = updated;
        _favoritePaths = updatedFavs;
        _knownAppFilePaths =
            _knownAppFilePaths.where((e) => e != path).toList();
        if (_currentPath == path) {
          _currentPath = null;
          _currentName = null;
        }
      });
    }
  }

  Future<void> _toggleFavoritePath(String path) async {
    final prefs = await SharedPreferences.getInstance();
    final updated = List<String>.from(_favoritePaths);
    if (updated.contains(path)) {
      updated.remove(path);
    } else {
      updated.insert(0, path);
    }
    await prefs.setStringList(_favPrefsKey, updated);
    if (mounted) setState(() => _favoritePaths = updated);
  }

  Future<void> _pickFile({List<String>? allowedExtensions}) async {
    try {
      final res = await FilePicker.platform.pickFiles(
        type: allowedExtensions != null ? FileType.custom : FileType.any,
        allowedExtensions: allowedExtensions,
      );
      if (res == null || res.files.single.path == null) return;
      await _openFilePath(res.files.single.path!);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not pick file: $e')),
        );
      }
    }
  }

  Future<void> _openFilePath(String filePath) async {
    final file = File(filePath);
    if (!await file.exists()) {
      setState(() => _error = 'File not found: $filePath');
      return;
    }

    final ext = p.extension(filePath).toLowerCase();
    final name = p.basename(filePath);

    if (ext == '.pdf') {
      final size = await file.length();
      await _saveRecentPath(filePath);
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PdfReaderScreen(
            pdf: PdfDocument(
              title: p.basenameWithoutExtension(filePath),
              localPath: filePath,
              fileSize: size,
            ),
          ),
        ),
      );
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
      _currentPath = filePath;
      _currentName = name;
      _currentExt = ext;
      _zoomScale = 1.0;
      _isMinimized = false;
      _isPptxFullscreen = false;
      _imageZoomController.value = Matrix4.identity();
      _pptxSlides = [];
      _currentSlideIndex = 0;
      _pptxPageMode = true;
      _docBlocks = [];
      _excelSheets = {};
      _selectedSheetName = null;
      _plainText = null;
      _isImage = false;
      _isUnsupportedBinary = false;
    });

    try {
      final bytes = await file.readAsBytes();
      await _saveRecentPath(filePath);

      if (!mounted) return;
      setState(() => _fileSizeBytes = bytes.length);

      if (['.png', '.jpg', '.jpeg', '.webp', '.gif', '.bmp'].contains(ext)) {
        setState(() {
          _isImage = true;
          _isLoading = false;
        });
        return;
      }

      if (ext == '.pptx') {
        final slides = PptxParser.parse(bytes);
        final initialSlide = ((widget.initialPage ?? 1) - 1)
            .clamp(0, slides.isEmpty ? 0 : slides.length - 1);
        await _saveRecentPath(
          filePath,
          totalPages: slides.isEmpty ? 1 : slides.length,
          positionLabel: slides.isEmpty
              ? 'Opened'
              : 'Slide ${initialSlide + 1} / ${slides.length}',
        );
        if (!mounted) return;
        setState(() {
          _pptxSlides = slides;
          _currentSlideIndex = initialSlide;
          _isLoading = false;
          if (slides.isEmpty) _isUnsupportedBinary = true;
        });
        if (slides.isNotEmpty && initialSlide > 0) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (_pptxPageController.hasClients) {
              _pptxPageController.jumpToPage(initialSlide);
            }
          });
        }
        return;
      }

      if (ext == '.docx') {
        final blocks = await compute(DocxParser.parse, bytes);
        if (!mounted) return;
        setState(() {
          _docBlocks = blocks;
          _isLoading = false;
          if (blocks.isEmpty) _isUnsupportedBinary = true;
        });
        return;
      }

      if (ext == '.xlsx') {
        final sheets = XlsxParser.parse(bytes);
        setState(() {
          _excelSheets = sheets;
          _selectedSheetName = sheets.isNotEmpty ? sheets.keys.first : null;
          _isLoading = false;
          if (sheets.isEmpty) _isUnsupportedBinary = true;
        });
        return;
      }

      if (ext == '.csv' || ext == '.tsv') {
        final text = utf8.decode(bytes, allowMalformed: true);
        final rows =
            _parseDelimitedRows(text, delimiter: ext == '.tsv' ? '\t' : ',');
        setState(() {
          if (rows.isNotEmpty) {
            final sheetName = ext == '.tsv' ? 'TSV Sheet' : 'CSV Sheet';
            _excelSheets = {
              sheetName: XlsxSheetData(
                name: sheetName,
                rows: rows
                    .map((r) => r.map((v) => XlsxCellData(value: v)).toList())
                    .toList(),
              ),
            };
            _selectedSheetName = sheetName;
          } else {
            _plainText = text;
          }
          _isLoading = false;
        });
        return;
      }

      if ([
        '.txt',
        '.md',
        '.markdown',
        '.json',
        '.xml',
        '.yaml',
        '.yml',
        '.log',
        '.html',
        '.htm',
        '.dart',
        '.py',
        '.js'
      ].contains(ext)) {
        final text = utf8.decode(bytes, allowMalformed: true);
        setState(() {
          _plainText = text;
          _showRawMarkdown = false;
          _isLoading = false;
        });
        return;
      }

      final extracted = _extractReadableStrings(bytes);
      setState(() {
        _isUnsupportedBinary = true;
        _plainText = extracted.isNotEmpty ? extracted : null;
        _isLoading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _error = 'Failed to read file: $e';
        });
      }
    }
  }

  Future<void> _openExternal([String? pathOverride]) async {
    final target = pathOverride ?? _currentPath;
    if (target == null) return;
    final res = await OpenFile.open(target);
    if (res.type != ResultType.done && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('External app unavailable: ${res.message}')),
      );
    }
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  String _formatCountAndSize(List<String> paths, bool isHi) {
    int totalBytes = 0;
    for (final path in paths) {
      try {
        final f = File(path);
        if (f.existsSync()) totalBytes += f.lengthSync();
      } catch (_) {}
    }
    final count = paths.length;
    final unit = isHi ? 'फ़ाइलें' : (count == 1 ? 'File' : 'Files');
    return '$count $unit • ${_formatBytes(totalBytes)}';
  }

  void _showFormatFilterSheet(
    List<String> allFiles,
    List<String> pdfFiles,
    List<String> excelFiles,
    List<String> pptFiles,
    List<String> wordFiles,
    List<String> txtFiles,
    bool isHi,
  ) {
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.tune_rounded, color: _purple),
                const SizedBox(width: 8),
                Text(
                  isHi
                      ? 'फ़ाइल प्रकार से फ़िल्टर करें'
                      : 'Filter by File Format',
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final entry in [
                  (
                    'all',
                    isHi
                        ? 'सभी (${allFiles.length})'
                        : 'All (${allFiles.length})'
                  ),
                  ('pdf', 'PDF (${pdfFiles.length})'),
                  ('excel', 'Excel (${excelFiles.length})'),
                  ('ppt', 'PPT (${pptFiles.length})'),
                  ('word', 'DOC (${wordFiles.length})'),
                  ('txt', 'TXT (${txtFiles.length})'),
                ])
                  ChoiceChip(
                    label: Text(entry.$2,
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    selected: _formatFilter == entry.$1,
                    selectedColor: _purple,
                    labelStyle: TextStyle(
                      color: _formatFilter == entry.$1 ? Colors.white : null,
                    ),
                    onSelected: (_) {
                      setState(() => _formatFilter = entry.$1);
                      Navigator.pop(ctx);
                    },
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static List<List<String>> _parseDelimitedRows(String text,
      {String delimiter = ','}) {
    final lines = const LineSplitter().convert(text);
    final rows = <List<String>>[];
    int maxCols = 0;

    for (final line in lines) {
      if (line.trim().isEmpty) continue;
      final cells = <String>[];
      final buf = StringBuffer();
      bool inQuotes = false;
      for (int i = 0; i < line.length; i++) {
        final ch = line[i];
        if (ch == '"') {
          if (inQuotes && i + 1 < line.length && line[i + 1] == '"') {
            buf.write('"');
            i++;
          } else {
            inQuotes = !inQuotes;
          }
        } else if (ch == delimiter && !inQuotes) {
          cells.add(buf.toString().trim());
          buf.clear();
        } else {
          buf.write(ch);
        }
      }
      cells.add(buf.toString().trim());
      if (cells.length > maxCols) maxCols = cells.length;
      rows.add(cells);
    }

    return rows
        .map((r) => r.length < maxCols
            ? [...r, ...List.filled(maxCols - r.length, '')]
            : r)
        .toList();
  }

  static String _extractReadableStrings(Uint8List bytes) {
    final sb = StringBuffer();
    final current = StringBuffer();
    for (final b in bytes) {
      if ((b >= 32 && b <= 126) || b == 10 || b == 13 || b == 9) {
        current.writeCharCode(b);
      } else {
        if (current.length >= 6) sb.writeln(current.toString().trim());
        current.clear();
      }
    }
    if (current.length >= 6) sb.writeln(current.toString().trim());
    final out = sb.toString().trim();
    return out.length > 15000
        ? '${out.substring(0, 15000)}\n\n... (truncated)'
        : out;
  }

  List<String> _filesForExtensions(List<String>? exts) {
    if (exts == null) return _knownAppFilePaths;
    return _knownAppFilePaths.where((path) {
      final ext = p.extension(path).toLowerCase().replaceFirst('.', '');
      return exts.contains(ext);
    }).toList();
  }

  Widget _buildBrowseDeviceBanner({
    required BuildContext ctx,
    required List<String>? extensions,
    required Color accentColor,
    required bool isDark,
    required bool isHi,
    required String formatHint,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            Navigator.pop(ctx);
            _pickFile(allowedExtensions: extensions);
          },
          borderRadius: BorderRadius.circular(18),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  accentColor,
                  Color.lerp(accentColor, const Color(0xFF7C3AED), 0.45) ??
                      accentColor,
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: accentColor.withOpacity(0.28),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.22),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.folder_open_rounded,
                    color: Colors.white,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        isHi
                            ? 'फ़ोन स्टोरेज से चुनें'
                            : 'Browse Device Storage',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13.2,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 1.5),
                      Text(
                        formatHint,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.86),
                          fontSize: 10.6,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.20),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.arrow_forward_rounded,
                    color: Colors.white,
                    size: 16,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openCategorySheet({
    required String title,
    required List<String>? extensions,
    required Color badgeColor,
  }) {
    final files = _filesForExtensions(extensions);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isHi = Localizations.localeOf(context).languageCode == 'hi';
    final extHint = extensions == null
        ? (isHi
            ? 'PDF, Word, Excel, PPT, TXT, इमेज खोलें'
            : 'Open PDF, Word, Excel, PPT, TXT or images')
        : (isHi
            ? '${extensions.map((e) => e.toUpperCase()).join(", ")} फ़ाइलें चुनें'
            : 'Pick ${extensions.map((e) => e.toUpperCase()).join(", ")} files from phone');
    final badgeType = extensions == null
        ? null
        : (extensions.contains('pdf')
            ? 'pdf'
            : (extensions.contains('xlsx')
                ? 'excel'
                : (extensions.contains('pptx')
                    ? 'ppt'
                    : (extensions.contains('docx') ? 'word' : 'txt'))));

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? const Color(0xFF171C28) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => SafeArea(
        top: false,
        child: DraggableScrollableSheet(
          initialChildSize: 0.68,
          minChildSize: 0.42,
          maxChildSize: 0.92,
          expand: false,
          builder: (ctx, scrollCtrl) => Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 42,
                height: 4.5,
                decoration: BoxDecoration(
                  color: isDark ? Colors.white24 : const Color(0xFFD6D3E6),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              Container(
                margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark
                      ? badgeColor.withOpacity(0.14)
                      : badgeColor.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: badgeColor.withOpacity(0.16)),
                ),
                child: Row(
                  children: [
                    if (badgeType != null)
                      DocFormatBadge(type: badgeType, size: 42)
                    else
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              badgeColor,
                              const Color(0xFF7C3AED),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.folder_copy_rounded,
                          color: Colors.white,
                          size: 22,
                        ),
                      ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w900,
                              color: isDark
                                  ? Colors.white
                                  : const Color(0xFF171636),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 7, vertical: 1.5),
                            decoration: BoxDecoration(
                              color: badgeColor.withOpacity(0.14),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              isHi
                                  ? '${files.length} सेव फ़ाइलें'
                                  : '${files.length} indexed file${files.length == 1 ? '' : 's'}',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: badgeColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: Icon(
                        Icons.close_rounded,
                        color: isDark ? Colors.white60 : Colors.grey.shade600,
                      ),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
              ),
              _buildBrowseDeviceBanner(
                ctx: ctx,
                extensions: extensions,
                accentColor: badgeColor,
                isDark: isDark,
                isHi: isHi,
                formatHint: extHint,
              ),
              Expanded(
                child: files.isEmpty
                    ? Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 20, vertical: 24),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? Colors.white.withOpacity(0.04)
                                  : const Color(0xFFF8F6FF),
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(
                                color: badgeColor.withOpacity(0.16),
                              ),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 68,
                                  height: 68,
                                  decoration: BoxDecoration(
                                    color: badgeColor.withOpacity(0.13),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    Icons.file_open_rounded,
                                    size: 34,
                                    color: badgeColor,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  isHi
                                      ? 'अभी कोई $title नहीं है'
                                      : 'No $title saved yet',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: isDark
                                        ? Colors.white
                                        : const Color(0xFF1E1B4B),
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  isHi
                                      ? 'ऊपर "फ़ोन स्टोरेज से चुनें" दबाएं और कोई भी फ़ाइल तुरंत पढ़ें।'
                                      : 'Tap "Browse Device Storage" above to pick and open any file instantly.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: isDark
                                        ? Colors.white60
                                        : const Color(0xFF64748B),
                                    fontSize: 12,
                                    height: 1.35,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      )
                    : ListView.builder(
                        controller: scrollCtrl,
                        padding: const EdgeInsets.fromLTRB(14, 2, 14, 16),
                        itemCount: files.length,
                        itemBuilder: (_, i) => _buildFileItemTile(
                          files[i],
                          isDark,
                          onOpen: () {
                            Navigator.pop(ctx);
                            _openFilePath(files[i]);
                          },
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final viewingActive = _currentPath != null && !_isMinimized;

    final isHi = Localizations.localeOf(context).languageCode == 'hi';

    if (viewingActive && _isPptxFullscreen && _pptxSlides.isNotEmpty) {
      return _buildPptxFullscreenView();
    }

    final overlayStyle = viewingActive
        ? SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness:
                isDark ? Brightness.light : Brightness.dark,
            statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
            systemNavigationBarColor:
                isDark ? const Color(0xFF1B1E23) : Colors.white,
            systemNavigationBarIconBrightness:
                isDark ? Brightness.light : Brightness.dark,
          )
        : SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: Brightness.light,
            statusBarBrightness: Brightness.dark,
            systemNavigationBarColor:
                isDark ? const Color(0xFF0F172A) : Colors.white,
            systemNavigationBarIconBrightness:
                isDark ? Brightness.light : Brightness.dark,
          );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: Scaffold(
        backgroundColor:
            isDark ? const Color(0xFF0F172A) : const Color(0xFFF6F3FF),
        floatingActionButton: null,
        appBar: viewingActive
            ? AppBar(
                backgroundColor:
                    isDark ? const Color(0xFF1B1E23) : Colors.white,
                elevation: 0,
                leading: IconButton(
                  icon: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white10 : const Color(0xFFEDE9FE),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.arrow_back_rounded,
                      size: 19,
                      color: isDark ? Colors.white : _purple,
                    ),
                  ),
                  onPressed: () {
                    setState(() {
                      _currentPath = null;
                      _currentName = null;
                      _error = null;
                      _isMinimized = false;
                      _isPptxFullscreen = false;
                    });
                  },
                ),
                title: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _currentName ?? 'Document Viewer',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16.5,
                        color: isDark ? Colors.white : const Color(0xFF1E293B),
                      ),
                    ),
                    Text(
                      '${_currentExt.replaceFirst('.', '').toUpperCase()} • ${_formatBytes(_fileSizeBytes)}',
                      style: const TextStyle(fontSize: 9.5, color: Colors.grey),
                    ),
                  ],
                ),
                actions: [
                  if (_pptxSlides.isNotEmpty)
                    IconButton(
                      icon: Icon(Icons.fullscreen_rounded,
                          color: isDark ? Colors.white : _purple),
                      tooltip: 'Presentation Fullscreen',
                      onPressed: () => setState(() => _isPptxFullscreen = true),
                    ),
                  IconButton(
                    icon: Icon(
                      _favoritePaths.contains(_currentPath)
                          ? Icons.star_rounded
                          : Icons.star_outline_rounded,
                      color: _favoritePaths.contains(_currentPath)
                          ? const Color(0xFFF59E0B)
                          : (isDark ? Colors.white70 : _purple),
                    ),
                    tooltip: 'Favourite',
                    onPressed: () {
                      if (_currentPath != null) {
                        _toggleFavoritePath(_currentPath!);
                      }
                    },
                  ),
                  IconButton(
                    icon: Icon(Icons.share_rounded,
                        color: isDark ? Colors.white70 : _purple),
                    tooltip: 'Share File',
                    onPressed: () => _shareCurrentFile(),
                  ),
                  IconButton(
                    icon: Icon(Icons.minimize_rounded,
                        color: isDark ? Colors.white70 : _purple),
                    tooltip: 'Minimize File',
                    onPressed: () => setState(() => _isMinimized = true),
                  ),
                  IconButton(
                    icon: Icon(Icons.open_in_new_rounded,
                        color: isDark ? Colors.white70 : _purple),
                    tooltip: 'Open in External App',
                    onPressed: () => _openExternal(),
                  ),
                ],
              )
            : null,
        body: Stack(
          children: [
            if (!viewingActive)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: SafeArea(
                  top: false,
                  child: IgnorePointer(
                    child: DocumentViewerBottomWave(isDark: isDark),
                  ),
                ),
              ),
            SafeArea(
              top: false,
              bottom: true,
              child: Column(
                children: [
                  if (!viewingActive)
                    DocumentViewerWavyHeader(
                      title: isHi
                          ? 'मेरा डॉक्यूमेंट व्यूअर'
                          : 'My Document Viewer',
                      isDark: isDark,
                      onBack: () => Navigator.pop(context),
                      actions: [
                        IconButton(
                          icon: const Icon(Icons.folder_rounded,
                              color: Colors.white, size: 25),
                          tooltip: isHi
                              ? 'डिवाइस से फ़ाइल खोलें'
                              : 'Browse Any File',
                          onPressed: () => _pickFile(),
                        ),
                      ],
                    ),
                  if (viewingActive && !_isLoading && _error == null)
                    _buildViewerControlsBar(isDark),
                  if (viewingActive && _showInDocSearch)
                    _buildInDocSearchBar(isDark),
                  Expanded(
                    child: _isLoading
                        ? const Center(
                            child: CircularProgressIndicator(color: _purple))
                        : _error != null
                            ? Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(24),
                                  child: Text(_error!,
                                      style:
                                          const TextStyle(color: Colors.red)),
                                ),
                              )
                            : (!viewingActive
                                ? _buildDocumentViewerHome(isDark)
                                : _wrapWithInvertFilter(
                                    _buildFileContentView(isDark))),
                  ),
                  if (viewingActive && !_isLoading && _error == null)
                    _buildViewerBottomActionBar(isDark),
                ],
              ),
            ),
            if (viewingActive &&
                !_isLoading &&
                _error == null &&
                _pptxSlides.isNotEmpty &&
                !_pptxPageMode)
              Positioned(
                left: 14,
                bottom: 74,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E293B).withOpacity(0.88),
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.22),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Text(
                    '${_currentSlideIndex + 1} / ${_pptxSlides.length}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            if (_currentPath != null && _isMinimized)
              Positioned(
                left: 16,
                right: 16,
                bottom: 16,
                child: SafeArea(
                  top: false,
                  child: _buildMinimizedFileBar(isDark),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _wrapWithInvertFilter(Widget child) {
    if (!_isInverted) return child;
    return ColorFiltered(
      colorFilter: const ColorFilter.matrix(<double>[
        -1,
        0,
        0,
        0,
        255,
        0,
        -1,
        0,
        0,
        255,
        0,
        0,
        -1,
        0,
        255,
        0,
        0,
        0,
        1,
        0,
      ]),
      child: child,
    );
  }

  Widget _buildInDocSearchBar(bool isDark) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 2, 12, 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E2229) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _purple.withOpacity(0.25)),
      ),
      child: Row(
        children: [
          const Icon(Icons.search_rounded, size: 18, color: _purple),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _inDocSearchCtrl,
              autofocus: true,
              decoration: const InputDecoration(
                hintText: 'Search inside file...',
                border: InputBorder.none,
                isDense: true,
              ),
              style: const TextStyle(fontSize: 13),
              onChanged: _runInDocSearch,
            ),
          ),
          if (_inDocSearchQuery.isNotEmpty && _pptxSlides.isNotEmpty) ...[
            Text(
              _matchingSlideIndices.isEmpty
                  ? '0'
                  : '${_matchingSlideCursor + 1}/${_matchingSlideIndices.length}',
              style: const TextStyle(
                  fontSize: 11.5, fontWeight: FontWeight.bold, color: _purple),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.keyboard_arrow_up_rounded, size: 20),
              onPressed: _matchingSlideIndices.isEmpty
                  ? null
                  : () {
                      final prev = (_matchingSlideCursor -
                              1 +
                              _matchingSlideIndices.length) %
                          _matchingSlideIndices.length;
                      setState(() => _matchingSlideCursor = prev);
                      _jumpToSlide(_matchingSlideIndices[prev]);
                    },
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 20),
              onPressed: _matchingSlideIndices.isEmpty
                  ? null
                  : () {
                      final next = (_matchingSlideCursor + 1) %
                          _matchingSlideIndices.length;
                      setState(() => _matchingSlideCursor = next);
                      _jumpToSlide(_matchingSlideIndices[next]);
                    },
            ),
          ],
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.close_rounded, size: 18),
            onPressed: () {
              _inDocSearchCtrl.clear();
              setState(() {
                _showInDocSearch = false;
                _inDocSearchQuery = '';
                _matchingSlideIndices = [];
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _buildViewerBottomActionBar(bool isDark) {
    final bg = isDark ? const Color(0xFF1B1E23) : Colors.white;
    final fg = isDark ? Colors.white : const Color(0xFF1E293B);
    return SafeArea(
      top: false,
      child: Container(
        height: 62,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          color: bg,
          border: Border(
            top: BorderSide(
                color: isDark ? Colors.white10 : const Color(0xFFE2E8F0)),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.06),
              blurRadius: 8,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _buildBottomBarAction(
              icon: _pptxPageMode
                  ? Icons.view_carousel_outlined
                  : Icons.view_agenda_outlined,
              label: _pptxPageMode ? 'Slide' : 'Vertical',
              active: _pptxSlides.isNotEmpty,
              fg: fg,
              onTap: () {
                if (_pptxSlides.isEmpty) return;
                setState(() => _pptxPageMode = !_pptxPageMode);
              },
            ),
            _buildBottomBarAction(
              icon: Icons.screen_rotation_rounded,
              label: 'Rotate',
              active: _isLandscape,
              fg: fg,
              onTap: _toggleOrientation,
            ),
            _buildBottomBarAction(
              icon: Icons.manage_search_rounded,
              label: 'Search',
              active: _showInDocSearch,
              fg: fg,
              onTap: () => setState(() => _showInDocSearch = !_showInDocSearch),
            ),
            _buildBottomBarAction(
              icon: Icons.contrast_rounded,
              label: 'Invert',
              active: _isInverted,
              fg: fg,
              onTap: () => setState(() => _isInverted = !_isInverted),
            ),
            _buildBottomBarAction(
              icon: Icons.share_outlined,
              label: 'Share',
              active: false,
              fg: fg,
              onTap: () => _shareCurrentFile(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomBarAction({
    required IconData icon,
    required String label,
    required bool active,
    required Color fg,
    required VoidCallback onTap,
  }) {
    final color = active ? _purple : fg;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 21, color: color),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==================== REDESIGNED DOCUMENT VIEWER HOME (EXACT REFERENCE DESIGN) ====================

  Widget _buildDocumentViewerHome(bool isDark) {
    final isHi = Localizations.localeOf(context).languageCode == 'hi';
    final cardBg = isDark ? const Color(0xFF1E2229) : Colors.white;
    final titleColor = isDark ? Colors.white : const Color(0xFF171636);
    final subColor = isDark ? Colors.white60 : const Color(0xFF64748B);
    final borderCol = isDark ? Colors.white10 : const Color(0xFFE7E2FF);

    final allFiles = _filesForExtensions(null);
    final pdfFiles = _filesForExtensions(['pdf']);
    final wordFiles = _filesForExtensions(['doc', 'docx']);
    final excelFiles = _filesForExtensions(['xls', 'xlsx', 'csv', 'tsv']);
    final pptFiles = _filesForExtensions(['ppt', 'pptx']);
    final txtFiles =
        _filesForExtensions(['txt', 'md', 'json', 'xml', 'log', 'yaml', 'yml']);

    final query = _searchQuery.trim().toLowerCase();
    final baseFiltered = switch (_formatFilter) {
      'pdf' => pdfFiles,
      'excel' => excelFiles,
      'ppt' => pptFiles,
      'word' => wordFiles,
      'txt' => txtFiles,
      _ => allFiles,
    };
    final searchMatches = query.isEmpty
        ? const <String>[]
        : baseFiltered
            .where((path) => p.basename(path).toLowerCase().contains(query))
            .toList();
    final filteredRecent = _recentPaths.where((path) {
      if (_formatFilter == 'all') return true;
      return baseFiltered.contains(path);
    }).toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Hello Welcome Hero Card + Purple "All Files" Counter Badge
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: isDark
                    ? const [Color(0xFF1E1B4B), Color(0xFF2E1E6B)]
                    : const [Color(0xFFEDE7FF), Color(0xFFE1D6FF)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: isDark ? Colors.white12 : Colors.white.withOpacity(0.85),
                width: 1.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: _purple.withOpacity(isDark ? 0.20 : 0.10),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              children: [
                const DocumentViewerFolderMagnifierArt(size: 46),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              isHi ? 'नमस्ते!' : 'Hello!',
                              style: TextStyle(
                                fontSize: 15.8,
                                fontWeight: FontWeight.w900,
                                color: isDark
                                    ? Colors.white
                                    : const Color(0xFF171636),
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Text('👋', style: TextStyle(fontSize: 15)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        isHi
                            ? 'अपने दस्तावेज़ आसानी से खोजें और प्रबंधित करें'
                            : 'Find and manage your documents easily',
                        maxLines: 2,
                        style: TextStyle(
                          fontSize: 9.8,
                          fontWeight: FontWeight.w600,
                          color:
                              isDark ? Colors.white70 : const Color(0xFF334155),
                          height: 1.2,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                InkWell(
                  onTap: () => _openCategorySheet(
                    title: isHi ? 'सभी फ़ाइलें' : 'All files',
                    extensions: null,
                    badgeColor: _purple,
                  ),
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF5D34F5), Color(0xFF7B42FA)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF5B3DF5).withOpacity(0.28),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          isHi ? 'सभी फ़ाइलें' : 'All Files',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9.2,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.description_rounded,
                                color: Colors.white70, size: 14),
                            const SizedBox(width: 3),
                            Text(
                              '${allFiles.length}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                                height: 1.0,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 7),

          // 2. Search Bar + Filter Tune Button
          Row(
            children: [
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: borderCol, width: 1.0),
                    boxShadow: [
                      BoxShadow(
                        color: _purple.withOpacity(0.05),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (v) => setState(() => _searchQuery = v),
                    style: TextStyle(color: titleColor, fontSize: 12),
                    decoration: InputDecoration(
                      hintText:
                          isHi ? 'दस्तावेज़ खोजें...' : 'Search documents...',
                      hintStyle: TextStyle(
                          color: subColor,
                          fontSize: 12,
                          fontWeight: FontWeight.w500),
                      prefixIcon: const Icon(Icons.search_rounded,
                          color: Color(0xFF4B37A8), size: 19),
                      prefixIconConstraints:
                          const BoxConstraints(minWidth: 36, minHeight: 36),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.close_rounded, size: 17),
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() => _searchQuery = '');
                              },
                            )
                          : null,
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 9),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 7),
              InkWell(
                onTap: () => _showFormatFilterSheet(
                  allFiles,
                  pdfFiles,
                  excelFiles,
                  pptFiles,
                  wordFiles,
                  txtFiles,
                  isHi,
                ),
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF28204A)
                        : const Color(0xFFECE6FF),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: borderCol),
                  ),
                  child:
                      const Icon(Icons.tune_rounded, color: _purple, size: 19),
                ),
              ),
            ],
          ),

          const SizedBox(height: 7),

          // 3. Horizontal Format Pills with Mini Colored Badges
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: [
                _buildFormatPillChip(
                  id: 'all',
                  label: isHi
                      ? 'सभी (${allFiles.length})'
                      : 'All (${allFiles.length})',
                  isDark: isDark,
                  titleColor: titleColor,
                  borderCol: borderCol,
                ),
                const SizedBox(width: 7),
                _buildFormatPillChip(
                  id: 'pdf',
                  label: 'PDF (${pdfFiles.length})',
                  badgeType: 'pdf',
                  isDark: isDark,
                  titleColor: titleColor,
                  borderCol: borderCol,
                ),
                const SizedBox(width: 7),
                _buildFormatPillChip(
                  id: 'excel',
                  label: 'Excel (${excelFiles.length})',
                  badgeType: 'excel',
                  isDark: isDark,
                  titleColor: titleColor,
                  borderCol: borderCol,
                ),
                const SizedBox(width: 7),
                _buildFormatPillChip(
                  id: 'ppt',
                  label: 'PPT (${pptFiles.length})',
                  badgeType: 'ppt',
                  isDark: isDark,
                  titleColor: titleColor,
                  borderCol: borderCol,
                ),
                const SizedBox(width: 7),
                _buildFormatPillChip(
                  id: 'word',
                  label: 'DOC (${wordFiles.length})',
                  badgeType: 'word',
                  isDark: isDark,
                  titleColor: titleColor,
                  borderCol: borderCol,
                ),
                const SizedBox(width: 7),
                _buildFormatPillChip(
                  id: 'txt',
                  label: 'TXT (${txtFiles.length})',
                  badgeType: 'txt',
                  isDark: isDark,
                  titleColor: titleColor,
                  borderCol: borderCol,
                ),
              ],
            ),
          ),

          if (query.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              isHi
                  ? 'खोज परिणाम (${searchMatches.length})'
                  : 'Search Results (${searchMatches.length})',
              style: TextStyle(
                  fontSize: 13.8,
                  fontWeight: FontWeight.w800,
                  color: titleColor),
            ),
            const SizedBox(height: 10),
            if (searchMatches.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                    color: cardBg, borderRadius: BorderRadius.circular(18)),
                child: Column(
                  children: [
                    Text(
                      isHi
                          ? '"$_searchQuery" से मिलती कोई फ़ाइल नहीं मिली'
                          : 'No indexed files matching "$_searchQuery"',
                      style: TextStyle(color: subColor),
                    ),
                    const SizedBox(height: 10),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                          backgroundColor: _purple,
                          foregroundColor: Colors.white),
                      icon: const Icon(Icons.folder_open_rounded, size: 17),
                      label: Text(isHi
                          ? 'डिवाइस स्टोरेज ब्राउज़ करें'
                          : 'Browse Device Storage'),
                      onPressed: () => _pickFile(),
                    ),
                  ],
                ),
              )
            else
              ...searchMatches.map((path) => _buildFileItemTile(path, isDark)),
          ] else ...[
            const SizedBox(height: 8),

            // 4. "My Documents" Header + 2x2 Soft Pastel Cards
            _buildSectionHeaderRow(
              title: isHi ? 'मेरे दस्तावेज़' : 'My Documents',
              actionLabel: isHi ? 'सभी देखें' : 'View All',
              titleColor: titleColor,
              onTap: () => _openCategorySheet(
                title: isHi ? 'सभी फ़ाइलें' : 'All files',
                extensions: null,
                badgeColor: _purple,
              ),
            ),
            const SizedBox(height: 5),
            Row(
              children: [
                Expanded(
                  child: _buildPastelDocCard(
                    type: 'pdf',
                    title: isHi ? 'अध्ययन सामग्री' : 'Study Material',
                    subtitle: _formatCountAndSize(pdfFiles, isHi),
                    bgStart: isDark
                        ? const Color(0xFF2B1A22)
                        : const Color(0xFFFFF1F2),
                    bgEnd: isDark
                        ? const Color(0xFF22151C)
                        : const Color(0xFFFCE4E8),
                    accentColor: const Color(0xFFE11D2A),
                    titleColor: titleColor,
                    subColor: subColor,
                    onTap: () => _openCategorySheet(
                      title: isHi ? 'PDF फ़ाइलें' : 'PDF files',
                      extensions: ['pdf'],
                      badgeColor: const Color(0xFFEF4444),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildPastelDocCard(
                    type: 'excel',
                    title: isHi ? 'एक्सेल शीट्स' : 'Excel Sheets',
                    subtitle: _formatCountAndSize(excelFiles, isHi),
                    bgStart: isDark
                        ? const Color(0xFF142921)
                        : const Color(0xFFECFBF2),
                    bgEnd: isDark
                        ? const Color(0xFF10201A)
                        : const Color(0xFFD9F5E5),
                    accentColor: const Color(0xFF15803D),
                    titleColor: titleColor,
                    subColor: subColor,
                    onTap: () => _openCategorySheet(
                      title: isHi ? 'एक्सेल फ़ाइलें' : 'Excel files',
                      extensions: ['xls', 'xlsx', 'csv', 'tsv'],
                      badgeColor: const Color(0xFF10B981),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: _buildPastelDocCard(
                    type: 'ppt',
                    title: isHi ? 'प्रस्तुतियाँ' : 'Presentations',
                    subtitle: _formatCountAndSize(pptFiles, isHi),
                    bgStart: isDark
                        ? const Color(0xFF2B2016)
                        : const Color(0xFFFFF5E8),
                    bgEnd: isDark
                        ? const Color(0xFF211810)
                        : const Color(0xFFFCEAD4),
                    accentColor: const Color(0xFFEA580C),
                    titleColor: titleColor,
                    subColor: subColor,
                    onTap: () => _openCategorySheet(
                      title: isHi ? 'PPT फ़ाइलें' : 'PPT files',
                      extensions: ['ppt', 'pptx'],
                      badgeColor: const Color(0xFFF97316),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildPastelDocCard(
                    type: 'word',
                    title: isHi ? 'दस्तावेज़' : 'Documents',
                    subtitle: _formatCountAndSize(wordFiles, isHi),
                    bgStart: isDark
                        ? const Color(0xFF162136)
                        : const Color(0xFFEEF4FF),
                    bgEnd: isDark
                        ? const Color(0xFF111A2B)
                        : const Color(0xFFDCE8FF),
                    accentColor: const Color(0xFF2563EB),
                    titleColor: titleColor,
                    subColor: subColor,
                    onTap: () => _openCategorySheet(
                      title: isHi ? 'वर्ड फ़ाइलें' : 'Word files',
                      extensions: ['doc', 'docx'],
                      badgeColor: const Color(0xFF2563EB),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 8),

            // 5. "Quick Access" Header + 4 Equal Square Pastel Tiles
            _buildSectionHeaderRow(
              title: isHi ? 'त्वरित पहुँच' : 'Quick Access',
              actionLabel: isHi ? 'सभी देखें' : 'View All',
              titleColor: titleColor,
              onTap: () => _openCustomListSheet(
                title: isHi ? 'हालिया फ़ाइलें' : 'Recent files',
                paths: _recentPaths,
                emptyText: isHi
                    ? 'अभी कोई हालिया फ़ाइल नहीं है।'
                    : 'No recently opened files yet.',
              ),
            ),
            const SizedBox(height: 5),
            Row(
              children: [
                Expanded(
                  child: _buildQuickAccessSquare(
                    icon: Icons.folder_rounded,
                    iconColor: const Color(0xFFFBBF24),
                    bgColor: isDark
                        ? const Color(0xFF2B2416)
                        : const Color(0xFFFFF5E3),
                    label: isHi ? 'फ़ोल्डर' : 'Folders',
                    titleColor: titleColor,
                    onTap: () => _pickFile(),
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: _buildQuickAccessSquare(
                    icon: Icons.schedule_rounded,
                    iconColor: const Color(0xFF2563EB),
                    bgColor: isDark
                        ? const Color(0xFF17223B)
                        : const Color(0xFFECF3FF),
                    label: isHi ? 'हालिया' : 'Recent Files',
                    titleColor: titleColor,
                    onTap: () => _openCustomListSheet(
                      title: isHi ? 'हालिया फ़ाइलें' : 'Recent files',
                      paths: _recentPaths,
                      emptyText: isHi
                          ? 'अभी कोई हालिया फ़ाइल नहीं है।'
                          : 'No recently opened files yet.',
                    ),
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: _buildQuickAccessSquare(
                    icon: Icons.favorite_rounded,
                    iconColor: const Color(0xFFEC4899),
                    bgColor: isDark
                        ? const Color(0xFF2E1A26)
                        : const Color(0xFFFFEFF3),
                    label: isHi ? 'पसंदीदा' : 'Favourites',
                    titleColor: titleColor,
                    onTap: () {
                      if (_favoritePaths.isNotEmpty) {
                        _openCustomListSheet(
                          title: isHi ? 'पसंदीदा' : 'Favourites',
                          paths: _favoritePaths,
                          emptyText: isHi
                              ? 'अभी कोई पसंदीदा फ़ाइल नहीं है।'
                              : 'No favourite documents yet.',
                        );
                      } else {
                        Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const FavoritesScreen()));
                      }
                    },
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: _buildQuickAccessSquare(
                    icon: Icons.add_rounded,
                    iconColor: Colors.white,
                    filledCircleColor: const Color(0xFF6B39F5),
                    bgColor: isDark
                        ? const Color(0xFF241B40)
                        : const Color(0xFFF2EDFF),
                    label: isHi ? 'मेरी रचना' : 'My Creation',
                    titleColor: titleColor,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const DocumentVaultScreen()),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 8),

            // 6. Featured "Images to PDF" Promo Card
            InkWell(
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const CameraToPdfScreen()),
              ),
              borderRadius: BorderRadius.circular(18),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: isDark
                        ? const [Color(0xFF24194D), Color(0xFF311F68)]
                        : const [Color(0xFFF1ECFF), Color(0xFFE3D8FF)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: isDark ? Colors.white12 : const Color(0xFFE0D5FF),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: _purple.withOpacity(isDark ? 0.18 : 0.08),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 7, vertical: 2.5),
                            decoration: BoxDecoration(
                              color: const Color(0xFF5D34F5),
                              borderRadius: BorderRadius.circular(7),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.grid_view_rounded,
                                    color: Colors.white, size: 11),
                                const SizedBox(width: 3),
                                Flexible(
                                  child: Text(
                                    isHi ? 'PDF ऑपरेशन्स' : 'PDF Operations',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 9.0,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            isHi ? 'इमेज से PDF' : 'Images to PDF',
                            style: TextStyle(
                              fontSize: 15.8,
                              fontWeight: FontWeight.w900,
                              color: isDark
                                  ? Colors.white
                                  : const Color(0xFF171636),
                              height: 1.08,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            isHi
                                ? 'अपनी तस्वीरों को आसानी से PDF में बदलें'
                                : 'Convert your images to PDF easily',
                            style: TextStyle(
                              fontSize: 9.8,
                              fontWeight: FontWeight.w500,
                              color: isDark
                                  ? Colors.white70
                                  : const Color(0xFF475569),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 11, vertical: 5),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFF5D34F5), Color(0xFF7B3FF6)],
                              ),
                              borderRadius: BorderRadius.circular(18),
                              boxShadow: [
                                BoxShadow(
                                  color: _purple.withOpacity(0.24),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  isHi ? 'शुरू करें' : 'Start Now',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10.8,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const Icon(Icons.arrow_forward_rounded,
                                    color: Colors.white, size: 13),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const DocumentViewerImagesToPdfArt(width: 88, height: 58),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 8),

            // Footer PDF tools row + inline Add Document (+) button (zero overlap!)
            Row(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    child: Row(
                      children: [
                        _buildCompactToolChip(
                          icon: Icons.picture_as_pdf_rounded,
                          label: isHi ? 'PDF टूल्स' : 'PDF Tools',
                          color: _purple,
                          isDark: isDark,
                          onTap: () => showDialog(
                            context: context,
                            builder: (_) =>
                                PdfToolsModal(onUpdated: _loadViewerIndex),
                          ),
                        ),
                        const SizedBox(width: 6),
                        _buildCompactToolChip(
                          icon: Icons.merge_type_rounded,
                          label: isHi ? 'PDF जोड़ें' : 'Merge PDF',
                          color: const Color(0xFF2563EB),
                          isDark: isDark,
                          onTap: () => showDialog(
                            context: context,
                            builder: (_) =>
                                PdfToolsModal(onUpdated: _loadViewerIndex),
                          ),
                        ),
                        const SizedBox(width: 6),
                        _buildCompactToolChip(
                          icon: Icons.compress_rounded,
                          label: isHi ? 'कम्प्रेस PDF' : 'Compress PDF',
                          color: const Color(0xFF059669),
                          isDark: isDark,
                          onTap: () => showDialog(
                            context: context,
                            builder: (_) =>
                                PdfToolsModal(onUpdated: _loadViewerIndex),
                          ),
                        ),
                        const SizedBox(width: 6),
                        _buildCompactToolChip(
                          icon: Icons.text_snippet_rounded,
                          label: 'TXT (${txtFiles.length})',
                          color: const Color(0xFF64748B),
                          isDark: isDark,
                          onTap: () => _openCategorySheet(
                            title: isHi ? 'TXT फ़ाइलें' : 'TXT files',
                            extensions: ['txt', 'md', 'json', 'xml', 'log'],
                            badgeColor: const Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Tooltip(
                  message:
                      isHi ? 'फ़ाइल खोलें / जोड़ें' : 'Open / Add Document',
                  child: InkWell(
                    onTap: () => _pickFile(),
                    borderRadius: BorderRadius.circular(22),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF5D34F5), Color(0xFF7B42FA)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: _purple.withOpacity(0.32),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.add_rounded,
                        color: Colors.white,
                        size: 23,
                      ),
                    ),
                  ),
                ),
              ],
            ),

            if (filteredRecent.isNotEmpty) ...[
              const SizedBox(height: 18),
              _buildSectionHeaderRow(
                title: _formatFilter == 'all'
                    ? (isHi ? 'हाल की फ़ाइलें' : 'Quick Recent')
                    : (isHi ? 'फ़िल्टर की गई फ़ाइलें' : 'Filtered Recent'),
                actionLabel: isHi ? 'सभी देखें' : 'See All',
                titleColor: titleColor,
                onTap: () => _openCustomListSheet(
                  title: isHi ? 'हालिया फ़ाइलें' : 'Recent files',
                  paths: filteredRecent,
                  emptyText:
                      isHi ? 'कोई हालिया फ़ाइल नहीं।' : 'No recent files.',
                ),
              ),
              const SizedBox(height: 8),
              ...filteredRecent
                  .take(4)
                  .map((path) => _buildFileItemTile(path, isDark)),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildSectionHeaderRow({
    required String title,
    required String actionLabel,
    required Color titleColor,
    required VoidCallback onTap,
  }) {
    return Row(
      children: [
        Container(
          width: 3.4,
          height: 15,
          decoration: BoxDecoration(
            color: const Color(0xFF4F2EE5),
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            title,
            style: TextStyle(
                fontSize: 13.8, fontWeight: FontWeight.w900, color: titleColor),
          ),
        ),
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  actionLabel,
                  style: const TextStyle(
                    fontSize: 12.2,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF4F2EE5),
                  ),
                ),
                const SizedBox(width: 3),
                const Icon(Icons.arrow_forward_rounded,
                    size: 15, color: Color(0xFF4F2EE5)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFormatPillChip({
    required String id,
    required String label,
    String? badgeType,
    required bool isDark,
    required Color titleColor,
    required Color borderCol,
  }) {
    final selected = _formatFilter == id;
    return InkWell(
      onTap: () => setState(() => _formatFilter = id),
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5.5),
        decoration: BoxDecoration(
          gradient: selected
              ? const LinearGradient(
                  colors: [Color(0xFF5D34F5), Color(0xFF7B42FA)])
              : null,
          color: selected
              ? null
              : (isDark ? const Color(0xFF1E2229) : Colors.white),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? Colors.transparent : borderCol,
            width: 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: selected
                  ? _purple.withOpacity(0.22)
                  : Colors.black.withOpacity(0.03),
              blurRadius: 5,
              offset: const Offset(0, 1.5),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (badgeType != null)
              DocFormatBadge(type: badgeType, size: 15)
            else
              Icon(
                Icons.grid_view_rounded,
                size: 14,
                color: selected ? Colors.white : _purple,
              ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 10.4,
                fontWeight: FontWeight.w800,
                color: selected ? Colors.white : titleColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPastelDocCard({
    required String type,
    required String title,
    required String subtitle,
    required Color bgStart,
    required Color bgEnd,
    required Color accentColor,
    required Color titleColor,
    required Color subColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [bgStart, bgEnd],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: accentColor.withOpacity(0.14), width: 0.9),
          boxShadow: [
            BoxShadow(
              color: accentColor.withOpacity(0.06),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            DocFormatBadge(type: type, size: 34),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.3,
                      fontWeight: FontWeight.w800,
                      color: titleColor,
                    ),
                  ),
                  const SizedBox(height: 1.5),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 9.0,
                      fontWeight: FontWeight.w600,
                      color: subColor,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded,
                size: 16, color: titleColor.withOpacity(0.75)),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickAccessSquare({
    required IconData icon,
    required Color iconColor,
    required Color bgColor,
    Color? filledCircleColor,
    required String label,
    required Color titleColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        height: 64,
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: (filledCircleColor ?? iconColor).withOpacity(0.14),
            width: 0.9,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 5,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (filledCircleColor != null)
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: filledCircleColor,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: filledCircleColor.withOpacity(0.28),
                      blurRadius: 5,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Icon(icon, color: iconColor, size: 18),
              )
            else
              Icon(icon, color: iconColor, size: 28),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 9.8,
                fontWeight: FontWeight.w800,
                color: titleColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCompactToolChip({
    required IconData icon,
    required String label,
    required Color color,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E2229) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withOpacity(0.22)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.white : const Color(0xFF1E293B),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openCustomListSheet({
    required String title,
    required List<String> paths,
    required String emptyText,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sheetPaths = List<String>.from(paths);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => DraggableScrollableSheet(
          initialChildSize: 0.65,
          minChildSize: 0.4,
          maxChildSize: 0.9,
          expand: false,
          builder: (ctx, scrollCtrl) => Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                    color: Colors.grey.shade400,
                    borderRadius: BorderRadius.circular(2)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                child: Row(
                  children: [
                    Text(title,
                        style: const TextStyle(
                            fontSize: 17, fontWeight: FontWeight.bold)),
                    const Spacer(),
                    Text('${sheetPaths.length} files',
                        style:
                            const TextStyle(fontSize: 12, color: Colors.grey)),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: sheetPaths.isEmpty
                    ? Center(
                        child: Text(emptyText,
                            style: const TextStyle(color: Colors.grey)))
                    : ListView.builder(
                        controller: scrollCtrl,
                        padding: const EdgeInsets.all(14),
                        itemCount: sheetPaths.length,
                        itemBuilder: (_, i) {
                          final itemPath = sheetPaths[i];
                          return _buildFileItemTile(
                            itemPath,
                            isDark,
                            onOpen: () {
                              Navigator.pop(ctx);
                              _openFilePath(itemPath);
                            },
                            onAfterRemove: () {
                              setSheetState(() => sheetPaths.remove(itemPath));
                            },
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFileItemTile(
    String path,
    bool isDark, {
    VoidCallback? onOpen,
    VoidCallback? onAfterRemove,
  }) {
    final ext =
        p.extension(path).toLowerCase().replaceFirst('.', '').toUpperCase();
    final Color badgeColor;
    switch (ext) {
      case 'PDF':
        badgeColor = const Color(0xFFEF4444);
        break;
      case 'DOCX':
      case 'DOC':
        badgeColor = const Color(0xFF2563EB);
        break;
      case 'PPTX':
      case 'PPT':
        badgeColor = const Color(0xFFF97316);
        break;
      case 'XLSX':
      case 'XLS':
      case 'CSV':
        badgeColor = const Color(0xFF10B981);
        break;
      default:
        badgeColor = _purple;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E2229) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: isDark ? Colors.white10 : const Color(0xFFE9E5FF)),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        leading: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
              color: badgeColor, borderRadius: BorderRadius.circular(12)),
          alignment: Alignment.center,
          child: Text(
            ext.isEmpty ? 'FILE' : ext,
            style: const TextStyle(
                color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
          ),
        ),
        title: Text(
          p.basename(path),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
        ),
        subtitle: Text(
          path,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 11, color: Colors.grey),
        ),
        trailing: PopupMenuButton<String>(
          icon:
              const Icon(Icons.more_vert_rounded, size: 18, color: Colors.grey),
          onSelected: (val) async {
            if (val == 'open') (onOpen ?? () => _openFilePath(path))();
            if (val == 'share') _shareCurrentFile(path);
            if (val == 'fav') _toggleFavoritePath(path);
            if (val == 'ext') _openExternal(path);
            if (val == 'remove') {
              await _removeRecentPath(path);
              onAfterRemove?.call();
            }
            if (val == 'delete_disk') {
              await _deleteOriginalFile(path);
              if (!File(path).existsSync()) {
                onAfterRemove?.call();
              }
            }
          },
          itemBuilder: (_) => [
            const PopupMenuItem(value: 'open', child: Text('Open in Viewer')),
            const PopupMenuItem(value: 'share', child: Text('Share File')),
            PopupMenuItem(
              value: 'fav',
              child: Text(_favoritePaths.contains(path)
                  ? 'Remove Favourite'
                  : 'Add to Favourites'),
            ),
            const PopupMenuItem(value: 'ext', child: Text('Open Externally')),
            const PopupMenuItem(
                value: 'remove', child: Text('Remove from Recent')),
            const PopupMenuItem(
              value: 'delete_disk',
              child: Text('Delete Original File',
                  style: TextStyle(color: Colors.red)),
            ),
          ],
        ),
        onTap: onOpen ?? () => _openFilePath(path),
      ),
    );
  }

  // ==================== VIEWER CONTROLS & MINIMIZED BAR ====================

  Widget _buildViewerControlsBar(bool isDark) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 6, 12, 4),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E2229) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color: isDark ? Colors.white10 : _purple.withOpacity(0.18)),
      ),
      child: Row(
        children: [
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.zoom_out_rounded, color: _purple, size: 20),
            tooltip: 'Zoom Out',
            onPressed: () => _updateZoom(_zoomScale - 0.15),
          ),
          PopupMenuButton<double>(
            tooltip: 'Zoom Level',
            onSelected: _updateZoom,
            itemBuilder: (_) => const [
              PopupMenuItem(value: 0.75, child: Text('75%')),
              PopupMenuItem(value: 1.0, child: Text('100%')),
              PopupMenuItem(value: 1.25, child: Text('125%')),
              PopupMenuItem(value: 1.5, child: Text('150%')),
              PopupMenuItem(value: 2.0, child: Text('200%')),
            ],
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: _purple.withOpacity(0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${(_zoomScale * 100).round()}%',
                    style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                        color: _purple),
                  ),
                  const SizedBox(width: 2),
                  const Icon(Icons.arrow_drop_down_rounded,
                      size: 16, color: _purple),
                ],
              ),
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.zoom_in_rounded, color: _purple, size: 20),
            tooltip: 'Zoom In',
            onPressed: () => _updateZoom(_zoomScale + 0.15),
          ),
          const Spacer(),
          if (_pptxSlides.isNotEmpty) ...[
            InkWell(
              onTap: () => setState(() => _pptxPageMode = !_pptxPageMode),
              borderRadius: BorderRadius.circular(14),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                decoration: BoxDecoration(
                  color: _pptxPageMode
                      ? _purple
                      : (isDark ? Colors.white10 : Colors.grey.shade200),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_pptxPageMode) ...[
                      const Icon(Icons.check_rounded,
                          size: 14, color: Colors.white),
                      const SizedBox(width: 4),
                    ],
                    Text(
                      _pptxPageMode ? 'Slide Mode' : 'List Mode',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: _pptxPageMode
                            ? Colors.white
                            : (isDark
                                ? Colors.white70
                                : const Color(0xFF334155)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 4),
          ],
          InkWell(
            onTap: () => setState(() {
              _currentPath = null;
              _currentName = null;
              _isMinimized = false;
              _isPptxFullscreen = false;
            }),
            borderRadius: BorderRadius.circular(10),
            child: const Padding(
              padding: EdgeInsets.all(4),
              child: Icon(Icons.close_rounded, size: 18, color: Colors.grey),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMinimizedFileBar(bool isDark) {
    final ext = _currentExt.replaceFirst('.', '').toUpperCase();
    return Material(
      elevation: 8,
      borderRadius: BorderRadius.circular(20),
      color: isDark ? const Color(0xFF1E1B4B) : _purple,
      child: InkWell(
        onTap: () => setState(() => _isMinimized = false),
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  ext.isEmpty ? 'FILE' : ext,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _currentName ?? 'Opened File',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 13),
                    ),
                    const Text(
                      'Minimized • Tap to restore',
                      style: TextStyle(color: Colors.white70, fontSize: 10.5),
                    ),
                  ],
                ),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: _purple,
                  visualDensity: VisualDensity.compact,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () => setState(() => _isMinimized = false),
                child: const Text('Open',
                    style:
                        TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.close_rounded,
                    color: Colors.white, size: 19),
                onPressed: () => setState(() {
                  _currentPath = null;
                  _currentName = null;
                  _isMinimized = false;
                }),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==================== CONTENT ROUTER ====================

  Widget _buildFileContentView(bool isDark) {
    if (_isImage && _currentPath != null) {
      return InteractiveViewer(
        transformationController: _imageZoomController,
        minScale: 0.5,
        maxScale: 5.0,
        child: Center(child: Image.file(File(_currentPath!))),
      );
    }

    if (_excelSheets.isNotEmpty) {
      return _buildExcelView(isDark);
    }

    if (_pptxSlides.isNotEmpty) {
      return _buildPptxSlidesView(isDark);
    }

    if (_docBlocks.isNotEmpty) {
      return _buildDocxDocumentView(isDark);
    }

    if (_plainText != null && !_isUnsupportedBinary) {
      if (_currentExt == '.md' || _currentExt == '.markdown') {
        return Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              color: isDark ? const Color(0xFF1E2229) : const Color(0xFFF3EFFF),
              child: Row(
                children: [
                  Text(
                    _showRawMarkdown ? 'Raw Markdown' : 'Formatted Markdown',
                    style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: _purple),
                  ),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: () =>
                        setState(() => _showRawMarkdown = !_showRawMarkdown),
                    icon: Icon(
                        _showRawMarkdown
                            ? Icons.preview_rounded
                            : Icons.code_rounded,
                        size: 16),
                    label: Text(_showRawMarkdown ? 'Preview' : 'Raw Source',
                        style: const TextStyle(fontSize: 11.5)),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _showRawMarkdown
                  ? SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: SelectableText(
                        _plainText!,
                        style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 12.5 * _zoomScale,
                            height: 1.45),
                      ),
                    )
                  : MarkdownViewerWidget(
                      markdown: _plainText!,
                      baseDirectory: _currentPath != null
                          ? p.dirname(_currentPath!)
                          : null,
                      zoomScale: _zoomScale,
                      forceDark: isDark,
                    ),
            ),
          ],
        );
      }

      return SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E2229) : Colors.white,
            borderRadius: BorderRadius.circular(16),
          ),
          child: SelectableText(
            _plainText!,
            style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 12.5 * _zoomScale,
                height: 1.45),
          ),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Card(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.insert_drive_file_rounded,
                          size: 32, color: _purple),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(_currentName ?? '',
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold, fontSize: 15)),
                            Text(
                              '${_currentExt.toUpperCase()} • ${_formatBytes(_fileSizeBytes)}',
                              style: const TextStyle(
                                  fontSize: 12, color: Colors.grey),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                          backgroundColor: _purple,
                          foregroundColor: Colors.white),
                      icon: const Icon(Icons.open_in_new),
                      label: const Text('Open in System Viewer'),
                      onPressed: () => _openExternal(),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_plainText != null && _plainText!.isNotEmpty) ...[
            const SizedBox(height: 14),
            const Text('EXTRACTED TEXT PREVIEW',
                style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey)),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E2229) : Colors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              child: SelectableText(_plainText!,
                  style: const TextStyle(fontSize: 12.5, height: 1.4)),
            ),
          ],
        ],
      ),
    );
  }

  void _showFullScreenImage(Uint8List bytes, {String title = 'Image Preview'}) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
            title: Text(title,
                style: const TextStyle(fontSize: 15, color: Colors.white)),
          ),
          body: InteractiveViewer(
            minScale: 0.5,
            maxScale: 6.0,
            child: Center(child: Image.memory(bytes, fit: BoxFit.contain)),
          ),
        ),
      ),
    );
  }

  // ==================== EXCEL VIEWER ====================

  Widget _buildExcelView(bool isDark) {
    final activeSheet = _selectedSheetName ?? _excelSheets.keys.first;
    final sheetData = _excelSheets[activeSheet];
    final rows = sheetData?.rows ?? [];
    final colCount = rows.isEmpty ? 0 : rows.first.length;
    final gridBorder = isDark ? Colors.white12 : Colors.grey.shade300;
    final headerBg = isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0);

    return Column(
      children: [
        if (_excelSheets.length > 1)
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              children: _excelSheets.keys.map((name) {
                final sel = name == activeSheet;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(name,
                        style: TextStyle(
                            fontSize: 12, color: sel ? Colors.white : null)),
                    selected: sel,
                    selectedColor: const Color(0xFF059669),
                    onSelected: (_) =>
                        setState(() => _selectedSheetName = name),
                  ),
                );
              }).toList(),
            ),
          ),
        Expanded(
          child: rows.isEmpty
              ? const Center(child: Text('Empty worksheet'))
              : InteractiveViewer(
                  minScale: 0.6,
                  maxScale: 3.0,
                  constrained: false,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Table(
                      defaultColumnWidth: const IntrinsicColumnWidth(),
                      border: TableBorder.all(color: gridBorder, width: 0.8),
                      children: [
                        TableRow(
                          decoration: BoxDecoration(color: headerBg),
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 7),
                              alignment: Alignment.center,
                              child: const Text('#',
                                  style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.grey)),
                            ),
                            ...List.generate(colCount, (c) {
                              return Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 7),
                                alignment: Alignment.center,
                                constraints: const BoxConstraints(
                                    minWidth: 72, maxWidth: 260),
                                child: Text(
                                  XlsxParser.columnLabel(c),
                                  style: TextStyle(
                                    fontSize: 11.5 * _zoomScale,
                                    fontWeight: FontWeight.bold,
                                    color: const Color(0xFF059669),
                                  ),
                                ),
                              );
                            }),
                          ],
                        ),
                        ...List.generate(rows.length, (rIdx) {
                          final row = rows[rIdx];
                          final isFirstRow = rIdx == 0;
                          return TableRow(
                            decoration: BoxDecoration(
                              color: isFirstRow
                                  ? const Color(0xFF059669).withOpacity(0.10)
                                  : (rIdx.isOdd
                                      ? (isDark
                                          ? Colors.white.withOpacity(0.02)
                                          : const Color(0xFFF8FAFC))
                                      : (isDark
                                          ? const Color(0xFF14181F)
                                          : Colors.white)),
                            ),
                            children: [
                              Container(
                                color: headerBg,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 8),
                                alignment: Alignment.center,
                                child: Text('${rIdx + 1}',
                                    style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.grey)),
                              ),
                              ...List.generate(colCount, (cIdx) {
                                final cell = cIdx < row.length
                                    ? row[cIdx]
                                    : const XlsxCellData(value: '');
                                final bg = cell.style.fillColor;
                                Color? textColor = cell.style.textColor;
                                if (bg != null && textColor == null) {
                                  textColor = bg.computeLuminance() < 0.45
                                      ? Colors.white
                                      : const Color(0xFF0F172A);
                                }
                                return Container(
                                  color: bg,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 8),
                                  constraints: const BoxConstraints(
                                      minWidth: 72, maxWidth: 260),
                                  child: SelectableText(
                                    cell.value,
                                    style: TextStyle(
                                      fontSize: 12.5 * _zoomScale,
                                      fontWeight:
                                          (cell.style.bold || isFirstRow)
                                              ? FontWeight.bold
                                              : FontWeight.normal,
                                      color: textColor,
                                    ),
                                  ),
                                );
                              }),
                            ],
                          );
                        }),
                      ],
                    ),
                  ),
                ),
        ),
      ],
    );
  }

  // ==================== PPTX PRESENTATION VIEWER ====================

  Widget _buildPptxFullscreenView() {
    final slide = _pptxSlides[_currentSlideIndex];
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            PageView.builder(
              controller: _pptxPageController,
              itemCount: _pptxSlides.length,
              onPageChanged: (i) => setState(() => _currentSlideIndex = i),
              itemBuilder: (ctx, idx) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: _buildSlideCanvas(_pptxSlides[idx]),
                ),
              ),
            ),
            Positioned(
              top: 10,
              left: 12,
              right: 12,
              child: Row(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      'Slide ${slide.slideNumber} / ${_pptxSlides.length}',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.bold),
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    style:
                        IconButton.styleFrom(backgroundColor: Colors.black54),
                    icon: const Icon(Icons.fullscreen_exit_rounded,
                        color: Colors.white),
                    onPressed: () => setState(() => _isPptxFullscreen = false),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPptxSlidesView(bool isDark) {
    if (!_pptxPageMode) {
      return ListView.builder(
        controller: _pptxVerticalScrollController,
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 70),
        itemCount: _pptxSlides.length,
        itemBuilder: (ctx, idx) {
          final isMatch = _inDocSearchQuery.isNotEmpty &&
              _matchingSlideIndices.contains(idx);
          return TweenAnimationBuilder<double>(
            key: ValueKey(
                'vslide_${_pptxSlides[idx].slideNumber}_$_currentPath'),
            tween: Tween(begin: 0.0, end: 1.0),
            duration: const Duration(milliseconds: 340),
            curve: Curves.easeOutCubic,
            builder: (context, anim, child) {
              return Opacity(
                opacity: anim,
                child: Transform.translate(
                  offset: Offset(0, 18 * (1 - anim)),
                  child: child,
                ),
              );
            },
            child: Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Container(
                decoration: isMatch
                    ? BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.amber, width: 2.5),
                      )
                    : null,
                child: _buildSlideCard(_pptxSlides[idx], isDark),
              ),
            ),
          );
        },
      );
    }

    return Column(
      children: [
        Expanded(
          child: PageView.builder(
            controller: _pptxPageController,
            itemCount: _pptxSlides.length,
            onPageChanged: (i) => setState(() => _currentSlideIndex = i),
            itemBuilder: (ctx, idx) => AnimatedBuilder(
              animation: _pptxPageController,
              builder: (context, child) {
                double delta = 0.0;
                if (_pptxPageController.position.haveDimensions) {
                  final page =
                      _pptxPageController.page ?? _currentSlideIndex.toDouble();
                  delta = (page - idx).clamp(-1.0, 1.0);
                }
                final scale = 1.0 - (delta.abs() * 0.08);
                final opacity = (1.0 - (delta.abs() * 0.35)).clamp(0.4, 1.0);
                return Opacity(
                  opacity: opacity,
                  child: Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()
                      ..setEntry(3, 2, 0.0012)
                      ..rotateY(delta * 0.16)
                      ..scale(scale),
                    child: child,
                  ),
                );
              },
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                child: _buildSlideCard(_pptxSlides[idx], isDark),
              ),
            ),
          ),
        ),
        // Bottom Slide Number Pills + Miniature Thumbnail Strip (matching modern presentation viewer)
        Container(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1B1E23) : Colors.white,
            border: Border(
                top: BorderSide(
                    color: isDark ? Colors.white10 : const Color(0xFFE2E8F0))),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Row 1: "1 / 17" purple pill + 1, 2, 3, 4 number pills + ">" arrow
              SizedBox(
                height: 32,
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: _purple,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        '${_currentSlideIndex + 1} / ${_pptxSlides.length}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _pptxSlides.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 6),
                        itemBuilder: (ctx, idx) {
                          final sel = idx == _currentSlideIndex;
                          return InkWell(
                            onTap: () => _pptxPageController.animateToPage(
                              idx,
                              duration: const Duration(milliseconds: 220),
                              curve: Curves.easeOut,
                            ),
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              constraints: const BoxConstraints(minWidth: 42),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: sel
                                    ? _purple.withOpacity(0.12)
                                    : (isDark
                                        ? const Color(0xFF262B33)
                                        : const Color(0xFFF8FAFC)),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: sel
                                      ? _purple
                                      : (isDark
                                          ? Colors.white12
                                          : const Color(0xFFE2E8F0)),
                                  width: sel ? 1.4 : 1.0,
                                ),
                              ),
                              child: Text(
                                '${idx + 1}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: sel
                                      ? _purple
                                      : (isDark
                                          ? Colors.white70
                                          : const Color(0xFF1E293B)),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(width: 6),
                    InkWell(
                      onTap: _currentSlideIndex < _pptxSlides.length - 1
                          ? () => _pptxPageController.nextPage(
                                duration: const Duration(milliseconds: 220),
                                curve: Curves.easeOut,
                              )
                          : null,
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        width: 34,
                        height: 32,
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF262B33)
                              : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isDark
                                ? Colors.white12
                                : const Color(0xFFE2E8F0),
                          ),
                        ),
                        child: Icon(
                          Icons.chevron_right_rounded,
                          size: 19,
                          color: _currentSlideIndex < _pptxSlides.length - 1
                              ? (isDark
                                  ? Colors.white
                                  : const Color(0xFF1E293B))
                              : Colors.grey,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              // Row 2: Miniature Slide Thumbnails with corner slide badge
              SizedBox(
                height: 54,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _pptxSlides.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (ctx, idx) {
                    final s = _pptxSlides[idx];
                    final sel = idx == _currentSlideIndex;
                    return InkWell(
                      onTap: () => _pptxPageController.animateToPage(
                        idx,
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOut,
                      ),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        width: 86,
                        height: 54,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: sel
                                ? _purple
                                : (isDark
                                    ? Colors.white12
                                    : Colors.grey.shade300),
                            width: sel ? 2.2 : 1.0,
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            FittedBox(
                              fit: BoxFit.cover,
                              child: SizedBox(
                                width: 320,
                                child: _buildSlideCanvas(s, isThumbnail: true),
                              ),
                            ),
                            Positioned(
                              left: 4,
                              bottom: 4,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 1.5),
                                decoration: BoxDecoration(
                                  color: sel
                                      ? _purple
                                      : Colors.black.withOpacity(0.68),
                                  borderRadius: BorderRadius.circular(5),
                                ),
                                child: Text(
                                  '${s.slideNumber}',
                                  style: const TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSlideCard(PptxSlideData slide, bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8, left: 2, right: 2),
          child: Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: _purple.withOpacity(0.11),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.layers_rounded, size: 13, color: _purple),
                    const SizedBox(width: 4),
                    Text(
                      'Slide ${slide.slideNumber} of ${_pptxSlides.length}',
                      style: const TextStyle(
                          color: _purple,
                          fontWeight: FontWeight.w700,
                          fontSize: 11.5),
                    ),
                  ],
                ),
              ),
              if (slide.totalImageCount > 0) ...[
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: _purple.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.image_rounded, size: 13, color: _purple),
                      const SizedBox(width: 4),
                      Text(
                        '${slide.totalImageCount} image${slide.totalImageCount > 1 ? "s" : ""}',
                        style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: _purple),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
                color: isDark ? Colors.white12 : Colors.grey.shade300),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.12),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: _buildSlideCanvas(slide),
        ),
        if (slide.unplacedImages.isNotEmpty) ...[
          const SizedBox(height: 10),
          SizedBox(
            height: 66,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: slide.unplacedImages.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (ctx, i) {
                final imgBytes = slide.unplacedImages[i];
                return InkWell(
                  onTap: () => _showFullScreenImage(
                    imgBytes,
                    title: 'Slide ${slide.slideNumber} • Media ${i + 1}',
                  ),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    width: 88,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: _purple.withOpacity(0.28)),
                      color: Colors.grey.shade200,
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(9),
                      child: Image.memory(imgBytes, fit: BoxFit.cover),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildSlideCanvas(PptxSlideData slide, {bool isThumbnail = false}) {
    final aspectRatio = (slide.widthEmu / slide.heightEmu).clamp(1.1, 2.2);
    final slideBg = slide.backgroundColor ?? Colors.white;
    final darkSlideBg = slideBg.computeLuminance() < 0.4;
    final slideWidthPt = slide.widthEmu / 12700.0; // e.g. 960pt for 16:9

    return AspectRatio(
      aspectRatio: aspectRatio,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final boxW = constraints.maxWidth;
          final boxH = constraints.maxHeight;
          final ptScale =
              (boxW / slideWidthPt) * (isThumbnail ? 1.0 : _zoomScale);

          final canvasContainer = Container(
            width: boxW,
            height: boxH,
            decoration: BoxDecoration(
              color: slideBg,
              gradient: slide.backgroundGradient != null &&
                      slide.backgroundGradient!.length >= 2
                  ? LinearGradient(
                      colors: slide.backgroundGradient!,
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    )
                  : null,
            ),
            child: Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                if (slide.backgroundImage != null)
                  Positioned.fill(
                    child: Image.memory(
                      slide.backgroundImage!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                    ),
                  ),
                ...slide.elements.map((el) {
                  final left = (el.x / slide.widthEmu) * boxW;
                  final top = (el.y / slide.heightEmu) * boxH;
                  final width =
                      ((el.w / slide.widthEmu) * boxW).clamp(4.0, boxW);
                  final height =
                      ((el.h / slide.heightEmu) * boxH).clamp(4.0, boxH);

                  if (el.type == PptxElementType.image &&
                      el.imageBytes != null) {
                    return Positioned(
                      left: left,
                      top: top,
                      width: width,
                      height: height,
                      child: GestureDetector(
                        onTap: isThumbnail
                            ? null
                            : () => _showFullScreenImage(
                                  el.imageBytes!,
                                  title: 'Slide ${slide.slideNumber} Image',
                                ),
                        child: Image.memory(
                          el.imageBytes!,
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                        ),
                      ),
                    );
                  }

                  if (el.type == PptxElementType.table &&
                      el.tableRows != null) {
                    final rows = el.tableRows!;
                    return Positioned(
                      left: left,
                      top: top,
                      width: width,
                      height: height,
                      child: SingleChildScrollView(
                        child: Table(
                          border: TableBorder.all(
                              color: Colors.grey.shade400, width: 0.6),
                          children: rows.asMap().entries.map((entry) {
                            final isHeader = entry.key == 0;
                            return TableRow(
                              decoration: BoxDecoration(
                                color: isHeader
                                    ? _purple.withOpacity(0.18)
                                    : Colors.white.withOpacity(0.88),
                              ),
                              children: entry.value
                                  .map((c) => Padding(
                                        padding: const EdgeInsets.all(3),
                                        child: Text(
                                          c,
                                          style: TextStyle(
                                            fontSize: (10.5 * ptScale)
                                                .clamp(6.0, 22.0),
                                            fontWeight: isHeader
                                                ? FontWeight.bold
                                                : FontWeight.normal,
                                            color: const Color(0xFF0F172A),
                                          ),
                                        ),
                                      ))
                                  .toList(),
                            );
                          }).toList(),
                        ),
                      ),
                    );
                  }

                  // Shape / TextBox
                  BorderRadius? radius;
                  if (el.geometry == PptxShapeGeometry.ellipse) {
                    radius = BorderRadius.circular(9999);
                  } else if (el.geometry == PptxShapeGeometry.roundRect) {
                    final minDim = math.min(width, height);
                    radius = BorderRadius.circular(
                      (minDim * (el.roundRadiusFraction ?? 0.25))
                          .clamp(3.0, 9999.0),
                    );
                  }

                  final shapeDark = el.fillColor != null
                      ? el.fillColor!.computeLuminance() < 0.45
                      : darkSlideBg;
                  final defaultTextColor =
                      shapeDark ? Colors.white : const Color(0xFF0F172A);

                  final padL = (el.insetsEmu.left / 12700.0) * ptScale;
                  final padR = (el.insetsEmu.right / 12700.0) * ptScale;
                  final padT = (el.insetsEmu.top / 12700.0) * ptScale;
                  final padB = (el.insetsEmu.bottom / 12700.0) * ptScale;

                  return Positioned(
                    left: left,
                    top: top,
                    width: width,
                    height: height,
                    child: Container(
                      padding: EdgeInsets.fromLTRB(
                        padL.clamp(1.0, 14.0),
                        padT.clamp(0.5, 10.0),
                        padR.clamp(1.0, 14.0),
                        padB.clamp(0.5, 10.0),
                      ),
                      alignment: el.verticalAnchor,
                      decoration: BoxDecoration(
                        color: el.gradientColors == null ? el.fillColor : null,
                        gradient: el.gradientColors != null &&
                                el.gradientColors!.length >= 2
                            ? LinearGradient(colors: el.gradientColors!)
                            : null,
                        borderRadius: radius,
                        border: el.borderColor != null
                            ? Border.all(
                                color: el.borderColor!,
                                width: (el.borderWidthPt * ptScale)
                                    .clamp(0.6, 4.0),
                              )
                            : null,
                      ),
                      child: el.paragraphs.isEmpty
                          ? const SizedBox.shrink()
                          : FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: el.verticalAnchor,
                              child: SizedBox(
                                width: (width -
                                        padL.clamp(1.0, 14.0) -
                                        padR.clamp(1.0, 14.0))
                                    .clamp(8.0, boxW),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  mainAxisSize: MainAxisSize.min,
                                  children: el.paragraphs.map((p) {
                                    return Padding(
                                      padding:
                                          const EdgeInsets.only(bottom: 1.5),
                                      child: RichText(
                                        textAlign: p.align,
                                        softWrap: true,
                                        text: TextSpan(
                                          children: [
                                            if (p.isBullet)
                                              TextSpan(
                                                text: '• ',
                                                style: TextStyle(
                                                  fontSize: (14 * ptScale)
                                                      .clamp(5.5, 36.0),
                                                  color: defaultTextColor,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ...p.spans.map((sp) => TextSpan(
                                                  text: sp.text,
                                                  style: TextStyle(
                                                    fontSize: (sp.fontSizePt *
                                                            ptScale)
                                                        .clamp(5.5, 48.0),
                                                    fontWeight: sp.bold
                                                        ? FontWeight.bold
                                                        : FontWeight.normal,
                                                    fontStyle: sp.italic
                                                        ? FontStyle.italic
                                                        : FontStyle.normal,
                                                    color: sp.color ??
                                                        defaultTextColor,
                                                    height: 1.2,
                                                  ),
                                                )),
                                          ],
                                        ),
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ),
                            ),
                    ),
                  );
                }),
              ],
            ),
          );

          if (isThumbnail) {
            return IgnorePointer(child: canvasContainer);
          }
          return InteractiveViewer(
            minScale: 1.0,
            maxScale: 4.0,
            child: canvasContainer,
          );
        },
      ),
    );
  }

  // ==================== DOCX MS-WORD-STYLE VIEWER ====================

  Widget _buildDocxDocumentView(bool isDark) {
    final paperColor = isDark ? const Color(0xFF1E2229) : Colors.white;
    final defaultTextColor =
        isDark ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A);
    final query = _inDocSearchQuery.trim().toLowerCase();

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 16),
      decoration: BoxDecoration(
        color: paperColor,
        borderRadius: BorderRadius.circular(16),
        border:
            Border.all(color: isDark ? Colors.white10 : Colors.grey.shade300),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.25 : 0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
        itemCount: _docBlocks.length,
        itemBuilder: (ctx, idx) {
          final block = _docBlocks[idx];

          if (block.type == DocxBlockType.pageBreak) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Row(
                children: [
                  Expanded(
                      child: Divider(color: Colors.grey.withOpacity(0.35))),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10),
                    child: Text('Page Break',
                        style: TextStyle(
                            fontSize: 10,
                            color: Colors.grey,
                            fontWeight: FontWeight.w600)),
                  ),
                  Expanded(
                      child: Divider(color: Colors.grey.withOpacity(0.35))),
                ],
              ),
            );
          }

          if (block.type == DocxBlockType.header ||
              block.type == DocxBlockType.footer) {
            return Container(
              margin: const EdgeInsets.symmetric(vertical: 6),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withOpacity(0.05)
                    : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey.withOpacity(0.2)),
              ),
              child: Text(
                block.plainText,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11 * _zoomScale,
                  fontStyle: FontStyle.italic,
                  color: isDark ? Colors.white60 : Colors.grey.shade600,
                ),
              ),
            );
          }

          if (block.type == DocxBlockType.image && block.imageBytes != null) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: GestureDetector(
                onTap: () => _showFullScreenImage(block.imageBytes!,
                    title: _currentName ?? 'Document Image'),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 340),
                    child: Image.memory(
                      block.imageBytes!,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                    ),
                  ),
                ),
              ),
            );
          }

          if (block.type == DocxBlockType.table && block.tableRows != null) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Table(
                  defaultColumnWidth: const IntrinsicColumnWidth(),
                  border: TableBorder.all(
                    color: isDark ? Colors.white24 : Colors.grey.shade400,
                    width: 0.9,
                  ),
                  children: block.tableRows!.asMap().entries.map((entry) {
                    final isHeader = entry.key == 0;
                    return TableRow(
                      decoration: BoxDecoration(
                        color: isHeader ? _purple.withOpacity(0.12) : null,
                      ),
                      children: entry.value.map((cell) {
                        final bg = cell.shadingColor;
                        final cellFg =
                            (bg != null && bg.computeLuminance() < 0.45)
                                ? Colors.white
                                : (bg != null && isDark
                                    ? const Color(0xFF0F172A)
                                    : defaultTextColor);
                        return Container(
                          color: bg,
                          constraints:
                              const BoxConstraints(minWidth: 72, maxWidth: 250),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (final img in cell.images)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 4),
                                  child: ConstrainedBox(
                                    constraints:
                                        const BoxConstraints(maxHeight: 120),
                                    child:
                                        Image.memory(img, fit: BoxFit.contain),
                                  ),
                                ),
                              if (cell.text.isNotEmpty)
                                SelectableText(
                                  cell.text,
                                  style: TextStyle(
                                    fontSize: 13 * _zoomScale,
                                    fontWeight: (cell.isBold || isHeader)
                                        ? FontWeight.bold
                                        : FontWeight.normal,
                                    color: cellFg,
                                  ),
                                ),
                            ],
                          ),
                        );
                      }).toList(),
                    );
                  }).toList(),
                ),
              ),
            );
          }

          double baseSize = 14.0;
          FontWeight defaultWeight = FontWeight.normal;
          double topPad = 0;
          double bottomPad = 8;
          if (block.headingLevel == 1) {
            baseSize = 20.0;
            defaultWeight = FontWeight.bold;
            topPad = 10;
            bottomPad = 8;
          } else if (block.headingLevel == 2) {
            baseSize = 17.5;
            defaultWeight = FontWeight.bold;
            topPad = 8;
            bottomPad = 6;
          } else if (block.headingLevel == 3) {
            baseSize = 15.5;
            defaultWeight = FontWeight.w700;
            topPad = 6;
            bottomPad = 5;
          } else if (block.headingLevel == 4) {
            baseSize = 14.5;
            defaultWeight = FontWeight.w600;
            topPad = 4;
          }

          final paraTextColor = (block.shadingColor != null &&
                  block.shadingColor!.computeLuminance() < 0.45)
              ? Colors.white
              : (block.shadingColor != null && isDark
                  ? const Color(0xFF0F172A)
                  : defaultTextColor);
          final bool isSearchHit =
              query.isNotEmpty && block.plainText.toLowerCase().contains(query);

          return Container(
            margin: EdgeInsets.only(top: topPad, bottom: bottomPad),
            padding: (block.shadingColor != null ||
                    block.leftBorderColor != null ||
                    isSearchHit)
                ? const EdgeInsets.symmetric(horizontal: 10, vertical: 8)
                : EdgeInsets.only(
                    left: block.isBullet
                        ? (12.0 + block.listIndentLevel * 12.0)
                        : 0),
            decoration: BoxDecoration(
              color: isSearchHit
                  ? Colors.amber.withOpacity(0.22)
                  : block.shadingColor,
              border: block.leftBorderColor != null
                  ? Border(
                      left:
                          BorderSide(color: block.leftBorderColor!, width: 3.5))
                  : null,
              borderRadius: (block.shadingColor != null || isSearchHit)
                  ? BorderRadius.circular(8)
                  : null,
            ),
            child: SelectableText.rich(
              TextSpan(
                children: [
                  if (block.isBullet)
                    TextSpan(
                      text: block.listMarker.isNotEmpty
                          ? '${block.listMarker} '
                          : '•  ',
                      style: TextStyle(
                        fontSize: baseSize * _zoomScale,
                        fontWeight: FontWeight.bold,
                        color: _purple,
                      ),
                    ),
                  ...block.runs.map((r) {
                    Color? runColor = r.color;
                    if (isDark &&
                        runColor != null &&
                        runColor.computeLuminance() < 0.12 &&
                        block.shadingColor == null) {
                      runColor = defaultTextColor;
                    }
                    final decos = <TextDecoration>[
                      if (r.underline) TextDecoration.underline,
                      if (r.strike) TextDecoration.lineThrough,
                    ];
                    return TextSpan(
                      text: r.text,
                      style: TextStyle(
                        fontFamily: r.fontFamily,
                        fontSize: (r.fontSizePt ?? baseSize) * _zoomScale,
                        fontWeight: (r.bold || block.headingLevel > 0)
                            ? FontWeight.bold
                            : defaultWeight,
                        fontStyle:
                            r.italic ? FontStyle.italic : FontStyle.normal,
                        decoration: decos.isEmpty
                            ? null
                            : TextDecoration.combine(decos),
                        backgroundColor: r.highlightColor,
                        color: runColor ?? paraTextColor,
                        height: 1.5,
                      ),
                    );
                  }),
                ],
              ),
              textAlign: block.align,
            ),
          );
        },
      ),
    );
  }
}
