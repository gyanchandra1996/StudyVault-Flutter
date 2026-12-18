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
    Key? key,
    this.initialFilePath,
    this.initialPage,
    this.initialScrollOffset,
  }) : super(key: key);

  @override
  State<AllInOneFileViewerScreen> createState() => _AllInOneFileViewerScreenState();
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
  final TransformationController _imageZoomController = TransformationController();

  // Search & Library Index for Document Viewer Landing
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String _formatFilter = 'all'; // 'all' | 'pdf' | 'excel' | 'ppt' | 'word' | 'txt'
  List<String> _recentPaths = [];
  List<String> _favoritePaths = [];
  List<String> _knownAppFilePaths = [];

  // Parsed content states
  List<PptxSlideData> _pptxSlides = [];
  bool _pptxPageMode = true; // Slide Mode matching modern PPTX presentation viewer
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
    if (mounted && widget.initialFilePath != null && widget.initialFilePath!.isNotEmpty) {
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
    final ratio = (_pptxVerticalScrollController.offset / maxScroll).clamp(0.0, 1.0);
    final approxIdx = (ratio * (_pptxSlides.length - 1)).round().clamp(0, _pptxSlides.length - 1);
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
        const SnackBar(content: Text('Could not open share sheet for this file')),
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
    final activeDbRecents = await RecentFilesRepo.instance.getActiveRecentFiles(limit: 40, checkFileExists: true);
    final rawRecents = prefs.getStringList(_recentPrefsKey) ?? [];

    final mergedRecents = <String>[];
    for (final r in activeDbRecents) {
      if (!mergedRecents.contains(r.path)) mergedRecents.add(r.path);
    }
    for (final r in rawRecents) {
      if (!removedSet.contains(r) && !mergedRecents.contains(r) && File(r).existsSync()) {
        mergedRecents.add(r);
      }
    }
    if (mergedRecents.length != rawRecents.length) {
      await prefs.setStringList(_recentPrefsKey, mergedRecents.take(30).toList());
    }

    final favs = (prefs.getStringList(_favPrefsKey) ?? []).where((f) => File(f).existsSync()).toList();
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

  Future<void> _saveRecentPath(String path, {int totalPages = 1, String? positionLabel}) async {
    final prefs = await SharedPreferences.getInstance();
    final updated = [path, ..._recentPaths.where((e) => e != path)].take(30).toList();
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
        _knownAppFilePaths = _knownAppFilePaths.where((e) => e != path).toList();
      });
    }
  }

  Future<void> _deleteOriginalFile(String path) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Original File?'),
        content: Text('Permanently delete "${p.basename(path)}" from device storage? This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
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
        _knownAppFilePaths = _knownAppFilePaths.where((e) => e != path).toList();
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
        final initialSlide = ((widget.initialPage ?? 1) - 1).clamp(0, slides.isEmpty ? 0 : slides.length - 1);
        await _saveRecentPath(
          filePath,
          totalPages: slides.isEmpty ? 1 : slides.length,
          positionLabel: slides.isEmpty ? 'Opened' : 'Slide ${initialSlide + 1} / ${slides.length}',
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
        final rows = _parseDelimitedRows(text, delimiter: ext == '.tsv' ? '\t' : ',');
        setState(() {
          if (rows.isNotEmpty) {
            final sheetName = ext == '.tsv' ? 'TSV Sheet' : 'CSV Sheet';
            _excelSheets = {
              sheetName: XlsxSheetData(
                name: sheetName,
                rows: rows.map((r) => r.map((v) => XlsxCellData(value: v)).toList()).toList(),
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

      if (['.txt', '.md', '.markdown', '.json', '.xml', '.yaml', '.yml', '.log', '.html', '.htm', '.dart', '.py', '.js']
          .contains(ext)) {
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

  static List<List<String>> _parseDelimitedRows(String text, {String delimiter = ','}) {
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
        .map((r) => r.length < maxCols ? [...r, ...List.filled(maxCols - r.length, '')] : r)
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
    return out.length > 15000 ? '${out.substring(0, 15000)}\n\n... (truncated)' : out;
  }

  List<String> _filesForExtensions(List<String>? exts) {
    if (exts == null) return _knownAppFilePaths;
    return _knownAppFilePaths.where((path) {
      final ext = p.extension(path).toLowerCase().replaceFirst('.', '');
      return exts.contains(ext);
    }).toList();
  }

  void _openCategorySheet({
    required String title,
    required List<String>? extensions,
    required Color badgeColor,
  }) {
    final files = _filesForExtensions(extensions);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.65,
        minChildSize: 0.4,
        maxChildSize: 0.92,
        expand: false,
        builder: (ctx, scrollCtrl) => Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade400,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                        ),
                        Text(
                          '${files.length} indexed file${files.length == 1 ? '' : 's'}',
                          style: const TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: badgeColor,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.folder_open_rounded, size: 17),
                    label: const Text('Browse Device', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
                    onPressed: () {
                      Navigator.pop(ctx);
                      _pickFile(allowedExtensions: extensions);
                    },
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: files.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.folder_open_rounded, size: 48, color: badgeColor.withOpacity(0.5)),
                            const SizedBox(height: 10),
                            Text(
                              'No $title opened or saved yet.\nTap "Browse Device" to pick from storage!',
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.grey, fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.builder(
                      controller: scrollCtrl,
                      padding: const EdgeInsets.all(14),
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
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final viewingActive = _currentPath != null && !_isMinimized;

    if (viewingActive && _isPptxFullscreen && _pptxSlides.isNotEmpty) {
      return _buildPptxFullscreenView();
    }

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF121417) : const Color(0xFFF6F5FF),
      appBar: AppBar(
        backgroundColor: isDark ? const Color(0xFF1B1E23) : Colors.white,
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
            if (_currentPath != null && !_isMinimized) {
              setState(() {
                _currentPath = null;
                _currentName = null;
                _error = null;
                _isMinimized = false;
                _isPptxFullscreen = false;
              });
            } else {
              Navigator.pop(context);
            }
          },
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              viewingActive ? (_currentName ?? 'Document Viewer') : 'Document Viewer',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 16.5,
                color: isDark ? Colors.white : const Color(0xFF1E293B),
              ),
            ),
            if (viewingActive)
              Text(
                '${_currentExt.replaceFirst('.', '').toUpperCase()} • ${_formatBytes(_fileSizeBytes)}',
                style: const TextStyle(fontSize: 9.5, color: Colors.grey),
              ),
          ],
        ),
        actions: [
          if (viewingActive) ...[
            if (_pptxSlides.isNotEmpty)
              IconButton(
                icon: Icon(Icons.fullscreen_rounded, color: isDark ? Colors.white : _purple),
                tooltip: 'Presentation Fullscreen',
                onPressed: () => setState(() => _isPptxFullscreen = true),
              ),
            IconButton(
              icon: Icon(
                _favoritePaths.contains(_currentPath) ? Icons.star_rounded : Icons.star_outline_rounded,
                color: _favoritePaths.contains(_currentPath)
                    ? const Color(0xFFF59E0B)
                    : (isDark ? Colors.white70 : _purple),
              ),
              tooltip: 'Favourite',
              onPressed: () {
                if (_currentPath != null) _toggleFavoritePath(_currentPath!);
              },
            ),
            IconButton(
              icon: Icon(Icons.share_rounded, color: isDark ? Colors.white70 : _purple),
              tooltip: 'Share File',
              onPressed: () => _shareCurrentFile(),
            ),
            IconButton(
              icon: Icon(Icons.minimize_rounded, color: isDark ? Colors.white70 : _purple),
              tooltip: 'Minimize File',
              onPressed: () => setState(() => _isMinimized = true),
            ),
            IconButton(
              icon: Icon(Icons.open_in_new_rounded, color: isDark ? Colors.white70 : _purple),
              tooltip: 'Open in External App',
              onPressed: () => _openExternal(),
            ),
          ] else
            IconButton(
              icon: Icon(Icons.folder_open_rounded, color: isDark ? Colors.white : _purple),
              tooltip: 'Browse Any File',
              onPressed: () => _pickFile(),
            ),
        ],
      ),
      body: Stack(
        children: [
          Column(
            children: [
              if (viewingActive && !_isLoading && _error == null)
                _buildViewerControlsBar(isDark),
              if (viewingActive && _showInDocSearch)
                _buildInDocSearchBar(isDark),
              Expanded(
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator(color: _purple))
                    : _error != null
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Text(_error!, style: const TextStyle(color: Colors.red)),
                            ),
                          )
                        : (!viewingActive
                            ? _buildDocumentViewerHome(isDark)
                            : _wrapWithInvertFilter(_buildFileContentView(isDark))),
              ),
              if (viewingActive && !_isLoading && _error == null)
                _buildViewerBottomActionBar(isDark),
            ],
          ),
          if (viewingActive && !_isLoading && _error == null && _pptxSlides.isNotEmpty && !_pptxPageMode)
            Positioned(
              left: 14,
              bottom: 74,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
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
              child: _buildMinimizedFileBar(isDark),
            ),
        ],
      ),
    );
  }

  Widget _wrapWithInvertFilter(Widget child) {
    if (!_isInverted) return child;
    return ColorFiltered(
      colorFilter: const ColorFilter.matrix(<double>[
        -1, 0, 0, 0, 255,
        0, -1, 0, 0, 255,
        0, 0, -1, 0, 255,
        0, 0, 0, 1, 0,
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
              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: _purple),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.keyboard_arrow_up_rounded, size: 20),
              onPressed: _matchingSlideIndices.isEmpty
                  ? null
                  : () {
                      final prev = (_matchingSlideCursor - 1 + _matchingSlideIndices.length) %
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
                      final next = (_matchingSlideCursor + 1) % _matchingSlideIndices.length;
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
            top: BorderSide(color: isDark ? Colors.white10 : const Color(0xFFE2E8F0)),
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
              icon: _pptxPageMode ? Icons.view_carousel_outlined : Icons.view_agenda_outlined,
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

  // ==================== REDESIGNED DOCUMENT VIEWER HOME (MATCHES SCREENSHOT 2) ====================

  Widget _buildDocumentViewerHome(bool isDark) {
    final cardBg = isDark ? const Color(0xFF1E2229) : Colors.white;
    final searchBg = isDark ? const Color(0xFF252932) : Colors.white;
    final titleColor = isDark ? Colors.white : const Color(0xFF1E293B);
    final subColor = isDark ? Colors.white60 : const Color(0xFF64748B);
    final borderCol = isDark ? Colors.white10 : const Color(0xFFE9E5FF);

    final allFiles = _filesForExtensions(null);
    final pdfFiles = _filesForExtensions(['pdf']);
    final wordFiles = _filesForExtensions(['doc', 'docx']);
    final excelFiles = _filesForExtensions(['xls', 'xlsx', 'csv', 'tsv']);
    final pptFiles = _filesForExtensions(['ppt', 'pptx']);
    final txtFiles = _filesForExtensions(['txt', 'md', 'json', 'xml', 'log', 'yaml', 'yml']);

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
        : baseFiltered.where((path) => p.basename(path).toLowerCase().contains(query)).toList();
    final filteredRecent = _recentPaths.where((path) {
      if (_formatFilter == 'all') return true;
      return baseFiltered.contains(path);
    }).toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Search Bar
          Container(
            decoration: BoxDecoration(
              color: searchBg,
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: borderCol),
            ),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _searchQuery = v),
              style: TextStyle(color: titleColor, fontSize: 12.5),
              decoration: InputDecoration(
                hintText: 'Search',
                hintStyle: TextStyle(color: subColor, fontSize: 12.5),
                prefixIcon: Icon(Icons.search_rounded, color: isDark ? Colors.white70 : _purple),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close_rounded, size: 19),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _searchQuery = '');
                        },
                      )
                    : null,
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
              ),
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final item in [
                  ('all', 'All (${allFiles.length})', _purple),
                  ('pdf', 'PDF (${pdfFiles.length})', const Color(0xFFEF4444)),
                  ('excel', 'Excel (${excelFiles.length})', const Color(0xFF10B981)),
                  ('ppt', 'PPT (${pptFiles.length})', const Color(0xFFF97316)),
                  ('word', 'DOC (${wordFiles.length})', const Color(0xFF2563EB)),
                  ('txt', 'TXT (${txtFiles.length})', const Color(0xFF64748B)),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(item.$2, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                      selected: _formatFilter == item.$1,
                      selectedColor: item.$3,
                      labelStyle: TextStyle(
                        color: _formatFilter == item.$1 ? Colors.white : titleColor,
                      ),
                      backgroundColor: cardBg,
                      side: BorderSide(color: borderCol),
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) => setState(() => _formatFilter = item.$1),
                    ),
                  ),
              ],
            ),
          ),

          if (query.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              'Search Results (${searchMatches.length})',
              style: TextStyle(fontSize: 13.2, fontWeight: FontWeight.bold, color: titleColor),
            ),
            const SizedBox(height: 10),
            if (searchMatches.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(color: cardBg, borderRadius: BorderRadius.circular(16)),
                child: Column(
                  children: [
                    Text('No indexed files matching "$_searchQuery"', style: TextStyle(color: subColor)),
                    const SizedBox(height: 10),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(backgroundColor: _purple, foregroundColor: Colors.white),
                      icon: const Icon(Icons.folder_open_rounded, size: 17),
                      label: const Text('Browse Device Storage'),
                      onPressed: () => _pickFile(),
                    ),
                  ],
                ),
              )
            else
              ...searchMatches.map((path) => _buildFileItemTile(path, isDark)),
          ] else ...[
            const SizedBox(height: 20),
            Text(
              'Categories',
              style: TextStyle(fontSize: 13.2, fontWeight: FontWeight.bold, color: titleColor),
            ),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 2.35,
              children: [
                _buildCategoryTile(
                  label: 'All files',
                  countText: '${allFiles.length} files',
                  badgeText: 'ALL',
                  badgeColor: const Color(0xFF38BDF8),
                  cardBg: cardBg,
                  borderCol: borderCol,
                  titleColor: titleColor,
                  subColor: subColor,
                  onTap: () => _openCategorySheet(
                    title: 'All files',
                    extensions: null,
                    badgeColor: const Color(0xFF38BDF8),
                  ),
                ),
                _buildCategoryTile(
                  label: 'PDF files',
                  countText: '${pdfFiles.length} files',
                  badgeText: 'PDF',
                  badgeColor: const Color(0xFFEF4444),
                  cardBg: cardBg,
                  borderCol: borderCol,
                  titleColor: titleColor,
                  subColor: subColor,
                  onTap: () => _openCategorySheet(
                    title: 'PDF files',
                    extensions: ['pdf'],
                    badgeColor: const Color(0xFFEF4444),
                  ),
                ),
                _buildCategoryTile(
                  label: 'Word files',
                  countText: '${wordFiles.length} files',
                  badgeText: 'DOC',
                  badgeColor: const Color(0xFF2563EB),
                  cardBg: cardBg,
                  borderCol: borderCol,
                  titleColor: titleColor,
                  subColor: subColor,
                  onTap: () => _openCategorySheet(
                    title: 'Word files',
                    extensions: ['doc', 'docx'],
                    badgeColor: const Color(0xFF2563EB),
                  ),
                ),
                _buildCategoryTile(
                  label: 'Excel files',
                  countText: '${excelFiles.length} files',
                  badgeText: 'XLS',
                  badgeColor: const Color(0xFF10B981),
                  cardBg: cardBg,
                  borderCol: borderCol,
                  titleColor: titleColor,
                  subColor: subColor,
                  onTap: () => _openCategorySheet(
                    title: 'Excel files',
                    extensions: ['xls', 'xlsx', 'csv', 'tsv'],
                    badgeColor: const Color(0xFF10B981),
                  ),
                ),
                _buildCategoryTile(
                  label: 'PPT files',
                  countText: '${pptFiles.length} files',
                  badgeText: 'PPT',
                  badgeColor: const Color(0xFFF97316),
                  cardBg: cardBg,
                  borderCol: borderCol,
                  titleColor: titleColor,
                  subColor: subColor,
                  onTap: () => _openCategorySheet(
                    title: 'PPT files',
                    extensions: ['ppt', 'pptx'],
                    badgeColor: const Color(0xFFF97316),
                  ),
                ),
                _buildCategoryTile(
                  label: 'TXT files',
                  countText: '${txtFiles.length} files',
                  badgeText: 'TXT',
                  badgeColor: const Color(0xFF64748B),
                  cardBg: cardBg,
                  borderCol: borderCol,
                  titleColor: titleColor,
                  subColor: subColor,
                  onTap: () => _openCategorySheet(
                    title: 'TXT files',
                    extensions: ['txt', 'md', 'json', 'xml', 'log'],
                    badgeColor: const Color(0xFF64748B),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 22),
            Text(
              'Places',
              style: TextStyle(fontSize: 13.2, fontWeight: FontWeight.bold, color: titleColor),
            ),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 2.55,
              children: [
                _buildPlaceTile(
                  label: 'Folder files',
                  icon: Icons.folder_rounded,
                  iconColor: const Color(0xFFFBBF24),
                  cardBg: cardBg,
                  borderCol: borderCol,
                  titleColor: titleColor,
                  onTap: () => _pickFile(),
                ),
                _buildPlaceTile(
                  label: 'Recent files',
                  icon: Icons.access_time_filled_rounded,
                  iconColor: const Color(0xFF3B82F6),
                  cardBg: cardBg,
                  borderCol: borderCol,
                  titleColor: titleColor,
                  onTap: () => _openCustomListSheet(
                    title: 'Recent files',
                    paths: _recentPaths,
                    emptyText: 'No recently opened files yet.',
                  ),
                ),
                _buildPlaceTile(
                  label: 'Favourites',
                  icon: Icons.star_rounded,
                  iconColor: const Color(0xFFA78BFA),
                  cardBg: cardBg,
                  borderCol: borderCol,
                  titleColor: titleColor,
                  onTap: () {
                    if (_favoritePaths.isNotEmpty) {
                      _openCustomListSheet(
                        title: 'Favourites',
                        paths: _favoritePaths,
                        emptyText: 'No favourite documents yet.',
                      );
                    } else {
                      Navigator.push(context, MaterialPageRoute(builder: (_) => const FavoritesScreen()));
                    }
                  },
                ),
                _buildPlaceTile(
                  label: 'My Creation',
                  icon: Icons.article_rounded,
                  iconColor: const Color(0xFFF97316),
                  cardBg: cardBg,
                  borderCol: borderCol,
                  titleColor: titleColor,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const DocumentVaultScreen()),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 22),
            Text(
              'PDF Operation',
              style: TextStyle(fontSize: 13.2, fontWeight: FontWeight.bold, color: titleColor),
            ),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 2.55,
              children: [
                _buildPlaceTile(
                  label: 'Images to PDF',
                  icon: Icons.photo_library_rounded,
                  iconColor: const Color(0xFFEF4444),
                  cardBg: cardBg,
                  borderCol: borderCol,
                  titleColor: titleColor,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const CameraToPdfScreen()),
                  ),
                ),
                _buildPlaceTile(
                  label: 'PDF Tools',
                  icon: Icons.picture_as_pdf_rounded,
                  iconColor: const Color(0xFF94A3B8),
                  cardBg: cardBg,
                  borderCol: borderCol,
                  titleColor: titleColor,
                  onTap: () => showDialog(
                    context: context,
                    builder: (_) => PdfToolsModal(onUpdated: _loadViewerIndex),
                  ),
                ),
                _buildPlaceTile(
                  label: 'Merge PDF',
                  icon: Icons.merge_type_rounded,
                  iconColor: const Color(0xFF3B82F6),
                  cardBg: cardBg,
                  borderCol: borderCol,
                  titleColor: titleColor,
                  onTap: () => showDialog(
                    context: context,
                    builder: (_) => PdfToolsModal(onUpdated: _loadViewerIndex),
                  ),
                ),
                _buildPlaceTile(
                  label: 'Compress PDF',
                  icon: Icons.compress_rounded,
                  iconColor: const Color(0xFF10B981),
                  cardBg: cardBg,
                  borderCol: borderCol,
                  titleColor: titleColor,
                  onTap: () => showDialog(
                    context: context,
                    builder: (_) => PdfToolsModal(onUpdated: _loadViewerIndex),
                  ),
                ),
              ],
            ),

            if (filteredRecent.isNotEmpty) ...[
              const SizedBox(height: 22),
              Row(
                children: [
                  Text(
                    _formatFilter == 'all' ? 'Quick Recent' : 'Filtered Recent',
                    style: TextStyle(fontSize: 13.2, fontWeight: FontWeight.bold, color: titleColor),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () => _openCustomListSheet(
                      title: 'Recent files',
                      paths: filteredRecent,
                      emptyText: 'No recent files.',
                    ),
                    child: const Text('See All', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
              ...filteredRecent.take(4).map((path) => _buildFileItemTile(path, isDark)),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildCategoryTile({
    required String label,
    required String countText,
    required String badgeText,
    required Color badgeColor,
    required Color cardBg,
    required Color borderCol,
    required Color titleColor,
    required Color subColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderCol),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: badgeColor.withOpacity(0.16),
                borderRadius: BorderRadius.circular(12),
              ),
              alignment: Alignment.center,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                decoration: BoxDecoration(
                  color: badgeColor,
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Text(
                  badgeText,
                  style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800),
                ),
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.0, fontWeight: FontWeight.w700, color: titleColor),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    countText,
                    style: TextStyle(fontSize: 9.5, color: subColor),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlaceTile({
    required String label,
    required IconData icon,
    required Color iconColor,
    required Color cardBg,
    required Color borderCol,
    required Color titleColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderCol),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: iconColor.withOpacity(0.16),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: iconColor, size: 22),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: titleColor),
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
                decoration: BoxDecoration(color: Colors.grey.shade400, borderRadius: BorderRadius.circular(2)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                child: Row(
                  children: [
                    Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                    const Spacer(),
                    Text('${sheetPaths.length} files', style: const TextStyle(fontSize: 12, color: Colors.grey)),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: sheetPaths.isEmpty
                    ? Center(child: Text(emptyText, style: const TextStyle(color: Colors.grey)))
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
    final ext = p.extension(path).toLowerCase().replaceFirst('.', '').toUpperCase();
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
        border: Border.all(color: isDark ? Colors.white10 : const Color(0xFFE9E5FF)),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        leading: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(color: badgeColor, borderRadius: BorderRadius.circular(12)),
          alignment: Alignment.center,
          child: Text(
            ext.isEmpty ? 'FILE' : ext,
            style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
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
          icon: const Icon(Icons.more_vert_rounded, size: 18, color: Colors.grey),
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
              child: Text(_favoritePaths.contains(path) ? 'Remove Favourite' : 'Add to Favourites'),
            ),
            const PopupMenuItem(value: 'ext', child: Text('Open Externally')),
            const PopupMenuItem(value: 'remove', child: Text('Remove from Recent')),
            const PopupMenuItem(
              value: 'delete_disk',
              child: Text('Delete Original File', style: TextStyle(color: Colors.red)),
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
        border: Border.all(color: isDark ? Colors.white10 : _purple.withOpacity(0.18)),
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
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: _purple),
                  ),
                  const SizedBox(width: 2),
                  const Icon(Icons.arrow_drop_down_rounded, size: 16, color: _purple),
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
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                decoration: BoxDecoration(
                  color: _pptxPageMode ? _purple : (isDark ? Colors.white10 : Colors.grey.shade200),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_pptxPageMode) ...[
                      const Icon(Icons.check_rounded, size: 14, color: Colors.white),
                      const SizedBox(width: 4),
                    ],
                    Text(
                      _pptxPageMode ? 'Slide Mode' : 'List Mode',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: _pptxPageMode ? Colors.white : (isDark ? Colors.white70 : const Color(0xFF334155)),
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
                  style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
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
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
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
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () => setState(() => _isMinimized = false),
                child: const Text('Open', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.close_rounded, color: Colors.white, size: 19),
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
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: _purple),
                  ),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: () => setState(() => _showRawMarkdown = !_showRawMarkdown),
                    icon: Icon(_showRawMarkdown ? Icons.preview_rounded : Icons.code_rounded, size: 16),
                    label: Text(_showRawMarkdown ? 'Preview' : 'Raw Source', style: const TextStyle(fontSize: 11.5)),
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
                        style: TextStyle(fontFamily: 'monospace', fontSize: 12.5 * _zoomScale, height: 1.45),
                      ),
                    )
                  : MarkdownViewerWidget(
                      markdown: _plainText!,
                      baseDirectory: _currentPath != null ? p.dirname(_currentPath!) : null,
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
            style: TextStyle(fontFamily: 'monospace', fontSize: 12.5 * _zoomScale, height: 1.45),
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
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.insert_drive_file_rounded, size: 32, color: _purple),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(_currentName ?? '', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                            Text(
                              '${_currentExt.toUpperCase()} • ${_formatBytes(_fileSizeBytes)}',
                              style: const TextStyle(fontSize: 12, color: Colors.grey),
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
                      style: ElevatedButton.styleFrom(backgroundColor: _purple, foregroundColor: Colors.white),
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
            const Text('EXTRACTED TEXT PREVIEW', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey)),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E2229) : Colors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              child: SelectableText(_plainText!, style: const TextStyle(fontSize: 12.5, height: 1.4)),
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
            title: Text(title, style: const TextStyle(fontSize: 15, color: Colors.white)),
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
                    label: Text(name, style: TextStyle(fontSize: 12, color: sel ? Colors.white : null)),
                    selected: sel,
                    selectedColor: const Color(0xFF059669),
                    onSelected: (_) => setState(() => _selectedSheetName = name),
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
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                              alignment: Alignment.center,
                              child: const Text('#', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey)),
                            ),
                            ...List.generate(colCount, (c) {
                              return Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                                alignment: Alignment.center,
                                constraints: const BoxConstraints(minWidth: 72, maxWidth: 260),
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
                                      ? (isDark ? Colors.white.withOpacity(0.02) : const Color(0xFFF8FAFC))
                                      : (isDark ? const Color(0xFF14181F) : Colors.white)),
                            ),
                            children: [
                              Container(
                                color: headerBg,
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                alignment: Alignment.center,
                                child: Text('${rIdx + 1}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.grey)),
                              ),
                              ...List.generate(colCount, (cIdx) {
                                final cell = cIdx < row.length ? row[cIdx] : const XlsxCellData(value: '');
                                final bg = cell.style.fillColor;
                                Color? textColor = cell.style.textColor;
                                if (bg != null && textColor == null) {
                                  textColor = bg.computeLuminance() < 0.45 ? Colors.white : const Color(0xFF0F172A);
                                }
                                return Container(
                                  color: bg,
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                  constraints: const BoxConstraints(minWidth: 72, maxWidth: 260),
                                  child: SelectableText(
                                    cell.value,
                                    style: TextStyle(
                                      fontSize: 12.5 * _zoomScale,
                                      fontWeight: (cell.style.bold || isFirstRow) ? FontWeight.bold : FontWeight.normal,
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
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      'Slide ${slide.slideNumber} / ${_pptxSlides.length}',
                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    style: IconButton.styleFrom(backgroundColor: Colors.black54),
                    icon: const Icon(Icons.fullscreen_exit_rounded, color: Colors.white),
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
          final isMatch = _inDocSearchQuery.isNotEmpty && _matchingSlideIndices.contains(idx);
          return TweenAnimationBuilder<double>(
            key: ValueKey('vslide_${_pptxSlides[idx].slideNumber}_$_currentPath'),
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
                  final page = _pptxPageController.page ?? _currentSlideIndex.toDouble();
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
            border: Border(top: BorderSide(color: isDark ? Colors.white10 : const Color(0xFFE2E8F0))),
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
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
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
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: sel
                                    ? _purple.withOpacity(0.12)
                                    : (isDark ? const Color(0xFF262B33) : const Color(0xFFF8FAFC)),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: sel ? _purple : (isDark ? Colors.white12 : const Color(0xFFE2E8F0)),
                                  width: sel ? 1.4 : 1.0,
                                ),
                              ),
                              child: Text(
                                '${idx + 1}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: sel ? _purple : (isDark ? Colors.white70 : const Color(0xFF1E293B)),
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
                          color: isDark ? const Color(0xFF262B33) : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isDark ? Colors.white12 : const Color(0xFFE2E8F0),
                          ),
                        ),
                        child: Icon(
                          Icons.chevron_right_rounded,
                          size: 19,
                          color: _currentSlideIndex < _pptxSlides.length - 1
                              ? (isDark ? Colors.white : const Color(0xFF1E293B))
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
                            color: sel ? _purple : (isDark ? Colors.white12 : Colors.grey.shade300),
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
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                decoration: BoxDecoration(
                                  color: sel ? _purple : Colors.black.withOpacity(0.68),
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
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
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
                      style: const TextStyle(color: _purple, fontWeight: FontWeight.w700, fontSize: 11.5),
                    ),
                  ],
                ),
              ),
              if (slide.totalImageCount > 0) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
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
                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: _purple),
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
            border: Border.all(color: isDark ? Colors.white12 : Colors.grey.shade300),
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
          final ptScale = (boxW / slideWidthPt) * (isThumbnail ? 1.0 : _zoomScale);

          final canvasContainer = Container(
              width: boxW,
              height: boxH,
              decoration: BoxDecoration(
                color: slideBg,
                gradient: slide.backgroundGradient != null && slide.backgroundGradient!.length >= 2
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
                    final width = ((el.w / slide.widthEmu) * boxW).clamp(4.0, boxW);
                    final height = ((el.h / slide.heightEmu) * boxH).clamp(4.0, boxH);

                    if (el.type == PptxElementType.image && el.imageBytes != null) {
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

                    if (el.type == PptxElementType.table && el.tableRows != null) {
                      final rows = el.tableRows!;
                      return Positioned(
                        left: left,
                        top: top,
                        width: width,
                        height: height,
                        child: SingleChildScrollView(
                          child: Table(
                            border: TableBorder.all(color: Colors.grey.shade400, width: 0.6),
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
                                              fontSize: (10.5 * ptScale).clamp(6.0, 22.0),
                                              fontWeight: isHeader ? FontWeight.bold : FontWeight.normal,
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
                        (minDim * (el.roundRadiusFraction ?? 0.25)).clamp(3.0, 9999.0),
                      );
                    }

                    final shapeDark = el.fillColor != null
                        ? el.fillColor!.computeLuminance() < 0.45
                        : darkSlideBg;
                    final defaultTextColor = shapeDark ? Colors.white : const Color(0xFF0F172A);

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
                          gradient: el.gradientColors != null && el.gradientColors!.length >= 2
                              ? LinearGradient(colors: el.gradientColors!)
                              : null,
                          borderRadius: radius,
                          border: el.borderColor != null
                              ? Border.all(
                                  color: el.borderColor!,
                                  width: (el.borderWidthPt * ptScale).clamp(0.6, 4.0),
                                )
                              : null,
                        ),
                        child: el.paragraphs.isEmpty
                            ? const SizedBox.shrink()
                            : FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: el.verticalAnchor,
                                child: SizedBox(
                                  width: (width - padL.clamp(1.0, 14.0) - padR.clamp(1.0, 14.0)).clamp(8.0, boxW),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    mainAxisSize: MainAxisSize.min,
                                    children: el.paragraphs.map((p) {
                                      return Padding(
                                        padding: const EdgeInsets.only(bottom: 1.5),
                                        child: RichText(
                                          textAlign: p.align,
                                          softWrap: true,
                                          text: TextSpan(
                                            children: [
                                              if (p.isBullet)
                                                TextSpan(
                                                  text: '• ',
                                                  style: TextStyle(
                                                    fontSize: (14 * ptScale).clamp(5.5, 36.0),
                                                    color: defaultTextColor,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                              ...p.spans.map((sp) => TextSpan(
                                                    text: sp.text,
                                                    style: TextStyle(
                                                      fontSize: (sp.fontSizePt * ptScale).clamp(5.5, 48.0),
                                                      fontWeight: sp.bold ? FontWeight.bold : FontWeight.normal,
                                                      fontStyle: sp.italic ? FontStyle.italic : FontStyle.normal,
                                                      color: sp.color ?? defaultTextColor,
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
    final defaultTextColor = isDark ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A);
    final query = _inDocSearchQuery.trim().toLowerCase();

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 16),
      decoration: BoxDecoration(
        color: paperColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: isDark ? Colors.white10 : Colors.grey.shade300),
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
                  Expanded(child: Divider(color: Colors.grey.withOpacity(0.35))),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10),
                    child: Text('Page Break', style: TextStyle(fontSize: 10, color: Colors.grey, fontWeight: FontWeight.w600)),
                  ),
                  Expanded(child: Divider(color: Colors.grey.withOpacity(0.35))),
                ],
              ),
            );
          }

          if (block.type == DocxBlockType.header || block.type == DocxBlockType.footer) {
            return Container(
              margin: const EdgeInsets.symmetric(vertical: 6),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: isDark ? Colors.white.withOpacity(0.05) : const Color(0xFFF8FAFC),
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
                onTap: () => _showFullScreenImage(block.imageBytes!, title: _currentName ?? 'Document Image'),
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
                        final cellFg = (bg != null && bg.computeLuminance() < 0.45)
                            ? Colors.white
                            : (bg != null && isDark ? const Color(0xFF0F172A) : defaultTextColor);
                        return Container(
                          color: bg,
                          constraints: const BoxConstraints(minWidth: 72, maxWidth: 250),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (final img in cell.images)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 4),
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(maxHeight: 120),
                                    child: Image.memory(img, fit: BoxFit.contain),
                                  ),
                                ),
                              if (cell.text.isNotEmpty)
                                SelectableText(
                                  cell.text,
                                  style: TextStyle(
                                    fontSize: 13 * _zoomScale,
                                    fontWeight: (cell.isBold || isHeader) ? FontWeight.bold : FontWeight.normal,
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

          final paraTextColor = (block.shadingColor != null && block.shadingColor!.computeLuminance() < 0.45)
              ? Colors.white
              : (block.shadingColor != null && isDark ? const Color(0xFF0F172A) : defaultTextColor);
          final bool isSearchHit = query.isNotEmpty && block.plainText.toLowerCase().contains(query);

          return Container(
            margin: EdgeInsets.only(top: topPad, bottom: bottomPad),
            padding: (block.shadingColor != null || block.leftBorderColor != null || isSearchHit)
                ? const EdgeInsets.symmetric(horizontal: 10, vertical: 8)
                : EdgeInsets.only(left: block.isBullet ? (12.0 + block.listIndentLevel * 12.0) : 0),
            decoration: BoxDecoration(
              color: isSearchHit ? Colors.amber.withOpacity(0.22) : block.shadingColor,
              border: block.leftBorderColor != null
                  ? Border(left: BorderSide(color: block.leftBorderColor!, width: 3.5))
                  : null,
              borderRadius: (block.shadingColor != null || isSearchHit) ? BorderRadius.circular(8) : null,
            ),
            child: SelectableText.rich(
              TextSpan(
                children: [
                  if (block.isBullet)
                    TextSpan(
                      text: block.listMarker.isNotEmpty ? '${block.listMarker} ' : '•  ',
                      style: TextStyle(
                        fontSize: baseSize * _zoomScale,
                        fontWeight: FontWeight.bold,
                        color: _purple,
                      ),
                    ),
                  ...block.runs.map((r) {
                    Color? runColor = r.color;
                    if (isDark && runColor != null && runColor.computeLuminance() < 0.12 && block.shadingColor == null) {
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
                        fontWeight: (r.bold || block.headingLevel > 0) ? FontWeight.bold : defaultWeight,
                        fontStyle: r.italic ? FontStyle.italic : FontStyle.normal,
                        decoration: decos.isEmpty ? null : TextDecoration.combine(decos),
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
