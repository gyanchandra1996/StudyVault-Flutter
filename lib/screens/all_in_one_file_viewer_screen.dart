import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:open_file/open_file.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/pdf_document.dart';
import '../services/office_document_parser.dart';
import 'pdf_reader_screen.dart';

/// All-in-One File Viewer supporting PDF, PPTX, PPT, DOCX, DOC, XLSX, XLS, CSV, TXT, Images & Any File.
class AllInOneFileViewerScreen extends StatefulWidget {
  final String? initialFilePath;

  const AllInOneFileViewerScreen({Key? key, this.initialFilePath}) : super(key: key);

  @override
  State<AllInOneFileViewerScreen> createState() => _AllInOneFileViewerScreenState();
}

class _AllInOneFileViewerScreenState extends State<AllInOneFileViewerScreen> {
  static const String _recentPrefsKey = 'all_in_one_recent_files_v1';
  static const Color _purple = Color(0xFF5B3DF5);

  String? _currentPath;
  String? _currentName;
  String _currentExt = '';
  int _fileSizeBytes = 0;
  bool _isLoading = false;
  String? _error;
  int _selectedFilterIdx = 0; // 0: All, 1: PPT, 2: DOC, 3: PDF, 4: Excel/CSV
  bool _showAllRecent = false;
  double _zoomScale = 1.0;
  bool _isMinimized = false;
  final TransformationController _imageZoomController = TransformationController();

  // Parsed content states
  List<PptxSlideData> _pptxSlides = [];
  bool _pptxPageMode = false;
  int _currentSlideIndex = 0;
  final PageController _pptxPageController = PageController();
  List<DocxBlock> _docBlocks = [];
  Map<String, XlsxSheetData> _excelSheets = {};
  String? _selectedSheetName;
  String? _plainText;
  bool _isImage = false;
  bool _isUnsupportedBinary = false;
  List<String> _recentPaths = [];

  @override
  void initState() {
    super.initState();
    _loadRecentPaths();
    if (widget.initialFilePath != null && widget.initialFilePath!.isNotEmpty) {
      _openFilePath(widget.initialFilePath!);
    }
  }

  @override
  void dispose() {
    _imageZoomController.dispose();
    _pptxPageController.dispose();
    super.dispose();
  }

  void _updateZoom(double nextScale) {
    final clamped = nextScale.clamp(0.7, 2.5);
    setState(() {
      _zoomScale = clamped;
      _imageZoomController.value = Matrix4.identity()..scale(clamped);
    });
  }

  Future<void> _loadRecentPaths() async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList(_recentPrefsKey) ?? [];
    if (mounted) {
      setState(() => _recentPaths = list);
    }
  }

  Future<void> _saveRecentPath(String path) async {
    final prefs = await SharedPreferences.getInstance();
    final updated = [path, ..._recentPaths.where((e) => e != path)].take(15).toList();
    await prefs.setStringList(_recentPrefsKey, updated);
    if (mounted) {
      setState(() => _recentPaths = updated);
    }
  }

  Future<void> _removeRecentPath(String path) async {
    final prefs = await SharedPreferences.getInstance();
    final updated = _recentPaths.where((e) => e != path).toList();
    await prefs.setStringList(_recentPrefsKey, updated);
    if (mounted) {
      setState(() => _recentPaths = updated);
    }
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
      _imageZoomController.value = Matrix4.identity();
      _pptxSlides = [];
      _currentSlideIndex = 0;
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
      setState(() {
        _fileSizeBytes = bytes.length;
      });

      if (['.png', '.jpg', '.jpeg', '.webp', '.gif', '.bmp'].contains(ext)) {
        setState(() {
          _isImage = true;
          _isLoading = false;
        });
        return;
      }

      if (ext == '.pptx') {
        final slides = PptxParser.parse(bytes);
        setState(() {
          _pptxSlides = slides;
          _isLoading = false;
          if (slides.isEmpty) _isUnsupportedBinary = true;
        });
        return;
      }

      if (ext == '.docx') {
        final blocks = DocxParser.parse(bytes);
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

      if (['.txt', '.md', '.json', '.xml', '.yaml', '.yml', '.log', '.html', '.htm', '.dart', '.py', '.js']
          .contains(ext)) {
        final text = utf8.decode(bytes, allowMalformed: true);
        setState(() {
          _plainText = text;
          _isLoading = false;
        });
        return;
      }

      // Legacy .doc / .ppt / .xls or unknown binary: try extracting readable ASCII/UTF-8 text runs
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

  // ==================== DELIMITED & BINARY HELPERS ====================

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
        if (current.length >= 6) {
          sb.writeln(current.toString().trim());
        }
        current.clear();
      }
    }
    if (current.length >= 6) sb.writeln(current.toString().trim());
    final out = sb.toString().trim();
    return out.length > 15000 ? '${out.substring(0, 15000)}\n\n... (truncated)' : out;
  }

  List<String> get _filteredRecentPaths {
    if (_selectedFilterIdx == 0) return _recentPaths;
    return _recentPaths.where((path) {
      final ext = p.extension(path).toLowerCase();
      switch (_selectedFilterIdx) {
        case 1:
          return ext == '.ppt' || ext == '.pptx';
        case 2:
          return ext == '.doc' || ext == '.docx';
        case 3:
          return ext == '.pdf';
        case 4:
          return ext == '.xlsx' || ext == '.xls' || ext == '.csv' || ext == '.tsv';
        default:
          return true;
      }
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF6F5FF),
      appBar: AppBar(
        backgroundColor: isDark ? const Color(0xFF1E293B) : const Color(0xFFF6F5FF),
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: isDark ? Colors.white : const Color(0xFF1E293B)),
          onPressed: () {
            if (_currentPath != null && !_isMinimized) {
              setState(() {
                _currentPath = null;
                _currentName = null;
                _error = null;
                _isMinimized = false;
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
              'All-in-One File Viewer',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 17,
                color: isDark ? Colors.white : const Color(0xFF1E293B),
              ),
            ),
            Text(
              (_currentPath != null && !_isMinimized)
                  ? (_currentName ?? '')
                  : 'PPTX, DOC, DOCX, PDF, XLSX, CSV, TXT & All Files',
              style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        actions: [
          if (_currentPath != null && !_isMinimized) ...[
            IconButton(
              icon: const Icon(Icons.minimize_rounded, color: _purple),
              tooltip: 'Minimize File',
              onPressed: () => setState(() => _isMinimized = true),
            ),
            IconButton(
              icon: const Icon(Icons.open_in_new_rounded, color: _purple),
              tooltip: 'Open in External App',
              onPressed: () => _openExternal(),
            ),
          ],
          IconButton(
            icon: const Icon(Icons.folder_outlined, color: _purple),
            tooltip: 'Browse Any File',
            onPressed: () => _pickFile(),
          ),
        ],
      ),
      body: Stack(
        children: [
          Column(
            children: [
              // Filter Pills Bar matching new design
              SizedBox(
                height: 46,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                  children: [
                    _buildFilterPill(
                      index: 0,
                      label: 'All Files',
                      icon: Icons.folder_rounded,
                      color: _purple,
                      onDoubleAction: () => _pickFile(),
                    ),
                    const SizedBox(width: 8),
                    _buildFilterPill(
                      index: 1,
                      label: 'PPT / PPTX',
                      icon: Icons.slideshow_rounded,
                      color: const Color(0xFFEA580C),
                      onDoubleAction: () => _pickFile(allowedExtensions: ['pptx', 'ppt']),
                    ),
                    const SizedBox(width: 8),
                    _buildFilterPill(
                      index: 2,
                      label: 'DOC / DOCX',
                      icon: Icons.description_rounded,
                      color: const Color(0xFF2563EB),
                      onDoubleAction: () => _pickFile(allowedExtensions: ['docx', 'doc']),
                    ),
                    const SizedBox(width: 8),
                    _buildFilterPill(
                      index: 3,
                      label: 'PDF',
                      icon: Icons.picture_as_pdf_rounded,
                      color: const Color(0xFFE11D48),
                      onDoubleAction: () => _pickFile(allowedExtensions: ['pdf']),
                    ),
                    const SizedBox(width: 8),
                    _buildFilterPill(
                      index: 4,
                      label: 'Excel / CSV',
                      icon: Icons.table_chart_rounded,
                      color: const Color(0xFF059669),
                      onDoubleAction: () => _pickFile(allowedExtensions: ['xlsx', 'xls', 'csv', 'tsv']),
                    ),
                  ],
                ),
              ),

              if (_currentPath != null && !_isMinimized && !_isLoading && _error == null)
                _buildViewerControlsBar(isDark),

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
                        : (_currentPath == null || _isMinimized)
                            ? _buildLandingView(isDark)
                            : _buildFileContentView(isDark),
              ),
            ],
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

  Widget _buildViewerControlsBar(bool isDark) {
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 4, 14, 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _purple.withOpacity(0.18)),
        boxShadow: [
          BoxShadow(
            color: _purple.withOpacity(0.06),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.zoom_out_rounded, color: _purple, size: 20),
            tooltip: 'Zoom Out',
            onPressed: () => _updateZoom(_zoomScale - 0.15),
          ),
          InkWell(
            onTap: () => _updateZoom(1.0),
            borderRadius: BorderRadius.circular(10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: _purple.withOpacity(0.10),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '${(_zoomScale * 100).round()}%',
                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: _purple),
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
          TextButton.icon(
            style: TextButton.styleFrom(
              backgroundColor: const Color(0xFFEDE9FE),
              foregroundColor: _purple,
              visualDensity: VisualDensity.compact,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            icon: const Icon(Icons.minimize_rounded, size: 16),
            label: const Text('Minimize', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
            onPressed: () => setState(() => _isMinimized = true),
          ),
          const SizedBox(width: 6),
          InkWell(
            onTap: () => setState(() {
              _currentPath = null;
              _currentName = null;
              _isMinimized = false;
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
      color: isDark ? const Color(0xFF1E1B4B) : const Color(0xFF5B3DF5),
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
              const SizedBox(width: 4),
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

  Widget _buildFilterPill({
    required int index,
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback onDoubleAction,
  }) {
    final isSelected = _selectedFilterIdx == index;
    return InkWell(
      onTap: () {
        if (isSelected) {
          onDoubleAction();
        } else {
          setState(() => _selectedFilterIdx = index);
        }
      },
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? _purple : color.withOpacity(0.10),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? _purple : color.withOpacity(0.28),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: isSelected ? Colors.white : color),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: isSelected ? Colors.white : color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLandingView(bool isDark) {
    final recentList = _filteredRecentPaths;
    final visibleRecent = _showAllRecent ? recentList : recentList.take(4).toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Blue-Purple Gradient Hero Card matching Image 2 (Right)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF3B4FE4), Color(0xFF6B46F6)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF5B3DF5).withOpacity(0.28),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              children: [
                // Floating File Badges (PDF, DOC, PPT, XLS) + Folder Icon
                SizedBox(
                  height: 82,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Positioned(
                        top: 2,
                        left: 52,
                        child: _miniFileBadge('PDF', const Color(0xFFEF4444), -0.15),
                      ),
                      Positioned(
                        top: 0,
                        left: 108,
                        child: _miniFileBadge('DOC', const Color(0xFF2563EB), -0.05),
                      ),
                      Positioned(
                        top: 0,
                        right: 108,
                        child: _miniFileBadge('PPT', const Color(0xFFF97316), 0.08),
                      ),
                      Positioned(
                        top: 6,
                        right: 52,
                        child: _miniFileBadge('XLS', const Color(0xFF10B981), 0.16),
                      ),
                      Positioned(
                        bottom: 0,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.92),
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.15),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: const Icon(Icons.folder_rounded, size: 32, color: Color(0xFF6366F1)),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'All-in-One Document Reader',
                  style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Text(
                  'Open PPTX slides, DOCX/DOC documents, PDFs, Excel/CSV, Text, Images & any file on your device.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white.withOpacity(0.90), fontSize: 12.5, height: 1.4),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF3B4FE4),
                    padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 12),
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  icon: const Icon(Icons.folder_open_rounded, size: 19),
                  label: const Text('Browse Any File', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  onPressed: () {
                    List<String>? exts;
                    if (_selectedFilterIdx == 1) exts = ['pptx', 'ppt'];
                    if (_selectedFilterIdx == 2) exts = ['docx', 'doc'];
                    if (_selectedFilterIdx == 3) exts = ['pdf'];
                    if (_selectedFilterIdx == 4) exts = ['xlsx', 'xls', 'csv', 'tsv'];
                    _pickFile(allowedExtensions: exts);
                  },
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // Recently Opened Files Header
          Row(
            children: [
              const Icon(Icons.access_time_rounded, size: 18, color: Color(0xFF475569)),
              const SizedBox(width: 6),
              Text(
                'Recently Opened Files',
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : const Color(0xFF1E293B),
                ),
              ),
              const Spacer(),
              if (recentList.length > 4)
                TextButton(
                  onPressed: () => setState(() => _showAllRecent = !_showAllRecent),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _showAllRecent ? 'Show Less' : 'View All',
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: _purple),
                      ),
                      const SizedBox(width: 2),
                      const Icon(Icons.arrow_forward_rounded, size: 15, color: _purple),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),

          if (visibleRecent.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : Colors.white,
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Column(
                children: [
                  Icon(Icons.insert_drive_file_outlined, size: 36, color: Colors.grey),
                  SizedBox(height: 8),
                  Text('No recently opened files yet', style: TextStyle(fontWeight: FontWeight.w600)),
                  SizedBox(height: 2),
                  Text(
                    'Tap "Browse Any File" above to open PDF, PPTX, DOCX, or Excel files.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ],
              ),
            )
          else
            ...visibleRecent.map((path) => _buildRecentFileCard(path, isDark)),

          const SizedBox(height: 14),

          // Quick Tip Card matching Image 2 (Right)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: isDark
                    ? [const Color(0xFF1E293B), const Color(0xFF312E81)]
                    : [const Color(0xFFEDE9FE), const Color(0xFFE0E7FF)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.lightbulb_rounded, color: Color(0xFFF59E0B), size: 18),
                          const SizedBox(width: 6),
                          Text(
                            'Quick Tip',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              color: isDark ? Colors.white : const Color(0xFF1E293B),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Tap on "Browse Any File" to open your study materials (PDF, PPTX, DOCX, Excel) instantly.',
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.35,
                          color: isDark ? Colors.white70 : const Color(0xFF475569),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _purple.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(Icons.menu_book_rounded, color: _purple, size: 28),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _miniFileBadge(String label, Color color, double angle) {
    return Transform.rotate(
      angle: angle,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(8),
          boxShadow: [
            BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 6, offset: const Offset(0, 3)),
          ],
        ),
        child: Text(
          label,
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 10),
        ),
      ),
    );
  }

  Widget _buildRecentFileCard(String path, bool isDark) {
    final ext = p.extension(path).toLowerCase().replaceFirst('.', '').toUpperCase();
    final Color badgeColor;
    switch (ext) {
      case 'PDF':
        badgeColor = const Color(0xFFE11D48);
        break;
      case 'DOCX':
      case 'DOC':
        badgeColor = const Color(0xFF2563EB);
        break;
      case 'PPTX':
      case 'PPT':
        badgeColor = const Color(0xFFEA580C);
        break;
      case 'XLSX':
      case 'XLS':
      case 'CSV':
        badgeColor = const Color(0xFF059669);
        break;
      default:
        badgeColor = _purple;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : const Color(0xFFFFFBF0),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: isDark ? Colors.white10 : const Color(0xFFF3E8D2)),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        leading: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: badgeColor,
            borderRadius: BorderRadius.circular(12),
          ),
          alignment: Alignment.center,
          child: Text(
            ext.isEmpty ? 'FILE' : ext,
            style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.bold),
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
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert_rounded, size: 18, color: Colors.grey),
              onSelected: (val) {
                if (val == 'open') _openFilePath(path);
                if (val == 'ext') _openExternal(path);
                if (val == 'remove') _removeRecentPath(path);
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'open', child: Text('Open in Viewer')),
                PopupMenuItem(value: 'ext', child: Text('Open Externally')),
                PopupMenuItem(value: 'remove', child: Text('Remove from Recent')),
              ],
            ),
            const Icon(Icons.chevron_right_rounded, color: Colors.grey),
          ],
        ),
        onTap: () => _openFilePath(path),
      ),
    );
  }

  Widget _buildFileContentView(bool isDark) {
    if (_isImage && _currentPath != null) {
      return InteractiveViewer(
        transformationController: _imageZoomController,
        minScale: 0.5,
        maxScale: 5.0,
        child: Center(
          child: Image.file(File(_currentPath!)),
        ),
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
      return SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: SelectableText(
          _plainText!,
          style: TextStyle(fontFamily: 'monospace', fontSize: 12.5 * _zoomScale, height: 1.45),
        ),
      );
    }

    // Legacy binary (.doc, .ppt, .xls, etc.) fallback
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
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _purple,
                        foregroundColor: Colors.white,
                      ),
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
            const Text(
              'EXTRACTED TEXT PREVIEW',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey),
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.withOpacity(0.25)),
              ),
              child: SelectableText(
                _plainText!,
                style: const TextStyle(fontSize: 12.5, height: 1.4),
              ),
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
            child: Center(
              child: Image.memory(bytes, fit: BoxFit.contain),
            ),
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
                      defaultColumnWidth: IntrinsicColumnWidth(),
                      border: TableBorder.all(color: gridBorder, width: 0.8),
                      children: [
                        // Top Excel A, B, C... column header row
                        TableRow(
                          decoration: BoxDecoration(color: headerBg),
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                              alignment: Alignment.center,
                              child: const Text(
                                '#',
                                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey),
                              ),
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
                        // Data rows with 1, 2, 3... row numbers
                        ...List.generate(rows.length, (rIdx) {
                          final row = rows[rIdx];
                          final isFirstRow = rIdx == 0;
                          return TableRow(
                            decoration: BoxDecoration(
                              color: isFirstRow
                                  ? const Color(0xFF059669).withOpacity(0.10)
                                  : (rIdx.isOdd
                                      ? (isDark ? Colors.white.withOpacity(0.02) : const Color(0xFFF8FAFC))
                                      : (isDark ? const Color(0xFF0F172A) : Colors.white)),
                            ),
                            children: [
                              Container(
                                color: headerBg,
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                alignment: Alignment.center,
                                child: Text(
                                  '${rIdx + 1}',
                                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.grey),
                                ),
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
                                      fontWeight: (cell.style.bold || isFirstRow)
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

  // ==================== PPTX VISUAL SLIDES + IMAGES VIEWER ====================

  Widget _buildPptxSlidesView(bool isDark) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 2, 14, 6),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.deepOrange.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  _pptxPageMode
                      ? 'Slide ${_currentSlideIndex + 1} / ${_pptxSlides.length}'
                      : '${_pptxSlides.length} Slides',
                  style: const TextStyle(color: Colors.deepOrange, fontWeight: FontWeight.bold, fontSize: 12),
                ),
              ),
              const Spacer(),
              ChoiceChip(
                label: Text(_pptxPageMode ? 'Slide Pager' : 'Scroll Deck', style: const TextStyle(fontSize: 11.5)),
                selected: _pptxPageMode,
                selectedColor: _purple,
                labelStyle: TextStyle(color: _pptxPageMode ? Colors.white : null, fontWeight: FontWeight.bold),
                visualDensity: VisualDensity.compact,
                onSelected: (v) => setState(() => _pptxPageMode = v),
              ),
            ],
          ),
        ),
        Expanded(
          child: _pptxPageMode
              ? Column(
                  children: [
                    Expanded(
                      child: PageView.builder(
                        controller: _pptxPageController,
                        itemCount: _pptxSlides.length,
                        onPageChanged: (i) => setState(() => _currentSlideIndex = i),
                        itemBuilder: (ctx, idx) => SingleChildScrollView(
                          padding: const EdgeInsets.all(14),
                          child: _buildSlideCard(_pptxSlides[idx], isDark),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          OutlinedButton.icon(
                            icon: const Icon(Icons.chevron_left_rounded),
                            label: const Text('Prev'),
                            onPressed: _currentSlideIndex > 0
                                ? () => _pptxPageController.previousPage(
                                      duration: const Duration(milliseconds: 220),
                                      curve: Curves.easeOut,
                                    )
                                : null,
                          ),
                          Text(
                            'Swipe or tap arrows',
                            style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
                          ),
                          OutlinedButton.icon(
                            icon: const Icon(Icons.chevron_right_rounded),
                            label: const Text('Next'),
                            onPressed: _currentSlideIndex < _pptxSlides.length - 1
                                ? () => _pptxPageController.nextPage(
                                      duration: const Duration(milliseconds: 220),
                                      curve: Curves.easeOut,
                                    )
                                : null,
                          ),
                        ],
                      ),
                    ),
                  ],
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
                  itemCount: _pptxSlides.length,
                  itemBuilder: (ctx, idx) => Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: _buildSlideCard(_pptxSlides[idx], isDark),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildSlideCard(PptxSlideData slide, bool isDark) {
    final aspectRatio = (slide.widthEmu / slide.heightEmu).clamp(1.1, 2.2);
    final slideBg = slide.backgroundColor ?? Colors.white;
    final darkSlideBg = slideBg.computeLuminance() < 0.4;

    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.deepOrange.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Slide ${slide.slideNumber} of ${_pptxSlides.length}',
                    style: const TextStyle(
                      color: Colors.deepOrange,
                      fontWeight: FontWeight.bold,
                      fontSize: 11.5,
                    ),
                  ),
                ),
                if (slide.allSlideImages.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: _purple.withOpacity(0.10),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.image_rounded, size: 13, color: _purple),
                        const SizedBox(width: 4),
                        Text(
                          '${slide.allSlideImages.length} image${slide.allSlideImages.length > 1 ? "s" : ""}',
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: _purple),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Container(
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.shade300),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: AspectRatio(
                  aspectRatio: aspectRatio,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final boxW = constraints.maxWidth;
                      final boxH = constraints.maxHeight;
                      // Standard PPTX slide width ~960px on screen reference
                      final fontScale = (boxW / 680.0).clamp(0.45, 1.8) * _zoomScale;

                      return InteractiveViewer(
                        minScale: 1.0,
                        maxScale: 3.5,
                        child: Container(
                          width: boxW,
                          height: boxH,
                          color: slideBg,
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
                                final width = ((el.w / slide.widthEmu) * boxW).clamp(8.0, boxW);
                                final height = ((el.h / slide.heightEmu) * boxH).clamp(8.0, boxH);

                                if (el.type == PptxElementType.image && el.imageBytes != null) {
                                  return Positioned(
                                    left: left,
                                    top: top,
                                    width: width,
                                    height: height,
                                    child: GestureDetector(
                                      onTap: () => _showFullScreenImage(
                                        el.imageBytes!,
                                        title: 'Slide ${slide.slideNumber} Image',
                                      ),
                                      child: Image.memory(
                                        el.imageBytes!,
                                        fit: BoxFit.contain,
                                        errorBuilder: (_, __, ___) => const Center(
                                          child: Icon(Icons.broken_image_outlined, color: Colors.grey),
                                        ),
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
                                                  ? _purple.withOpacity(0.14)
                                                  : Colors.white.withOpacity(0.85),
                                            ),
                                            children: entry.value
                                                .map((c) => Padding(
                                                      padding: const EdgeInsets.all(3),
                                                      child: Text(
                                                        c,
                                                        style: TextStyle(
                                                          fontSize: (9.5 * fontScale).clamp(7.0, 18.0),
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

                                // TextBox / Shape
                                final shapeDark = el.fillColor != null
                                    ? el.fillColor!.computeLuminance() < 0.45
                                    : darkSlideBg;
                                final defaultTextColor = shapeDark ? Colors.white : const Color(0xFF0F172A);

                                return Positioned(
                                  left: left,
                                  top: top,
                                  width: width,
                                  height: height,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: el.fillColor,
                                      border: el.borderColor != null
                                          ? Border.all(color: el.borderColor!, width: 1)
                                          : null,
                                    ),
                                    child: SingleChildScrollView(
                                      physics: const ClampingScrollPhysics(),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.stretch,
                                        mainAxisSize: MainAxisSize.min,
                                        children: el.paragraphs.map((p) {
                                          return Padding(
                                            padding: const EdgeInsets.only(bottom: 2),
                                            child: RichText(
                                              textAlign: p.align,
                                              text: TextSpan(
                                                children: [
                                                  if (p.isBullet)
                                                    TextSpan(
                                                      text: '• ',
                                                      style: TextStyle(
                                                        fontSize: (13 * fontScale).clamp(7.5, 28.0),
                                                        color: defaultTextColor,
                                                        fontWeight: FontWeight.bold,
                                                      ),
                                                    ),
                                                  ...p.spans.map((sp) => TextSpan(
                                                        text: sp.text,
                                                        style: TextStyle(
                                                          fontSize: (sp.fontSizePt * fontScale).clamp(7.5, 36.0),
                                                          fontWeight: sp.bold ? FontWeight.bold : FontWeight.normal,
                                                          fontStyle: sp.italic ? FontStyle.italic : FontStyle.normal,
                                                          color: sp.color ?? defaultTextColor,
                                                          height: 1.25,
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
                                );
                              }),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
            if (slide.allSlideImages.isNotEmpty) ...[
              const SizedBox(height: 10),
              SizedBox(
                height: 66,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: slide.allSlideImages.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (ctx, i) {
                    final imgBytes = slide.allSlideImages[i];
                    return InkWell(
                      onTap: () => _showFullScreenImage(
                        imgBytes,
                        title: 'Slide ${slide.slideNumber} • Image ${i + 1}',
                      ),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        width: 88,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: _purple.withOpacity(0.28)),
                          color: Colors.grey.shade100,
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(9),
                          child: Image.memory(
                            imgBytes,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const Icon(Icons.broken_image_outlined, size: 20),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
            if (slide.elements.isEmpty && slide.allSlideImages.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  '(Blank slide)',
                  style: TextStyle(fontStyle: FontStyle.italic, color: Colors.grey, fontSize: 12),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ==================== DOCX MS-WORD-STYLE VIEWER ====================

  Widget _buildDocxDocumentView(bool isDark) {
    final paperColor = isDark ? const Color(0xFF1E293B) : Colors.white;
    final defaultTextColor = isDark ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 24),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: _docBlocks.map((block) {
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
                          color: isHeader
                              ? _purple.withOpacity(0.10)
                              : null,
                        ),
                        children: entry.value.map((cell) {
                          final bg = cell.shadingColor;
                          return Container(
                            color: bg,
                            constraints: const BoxConstraints(minWidth: 72, maxWidth: 240),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            child: SelectableText(
                              cell.text,
                              style: TextStyle(
                                fontSize: 13 * _zoomScale,
                                fontWeight: (cell.isBold || isHeader) ? FontWeight.bold : FontWeight.normal,
                                color: (bg != null && bg.computeLuminance() < 0.45)
                                    ? Colors.white
                                    : defaultTextColor,
                              ),
                            ),
                          );
                        }).toList(),
                      );
                    }).toList(),
                  ),
                ),
              );
            }

            // Paragraph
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

            return Padding(
              padding: EdgeInsets.only(
                top: topPad,
                bottom: bottomPad,
                left: block.isBullet ? 12 : 0,
              ),
              child: SelectableText.rich(
                TextSpan(
                  children: [
                    if (block.isBullet)
                      TextSpan(
                        text: '•  ',
                        style: TextStyle(
                          fontSize: baseSize * _zoomScale,
                          fontWeight: FontWeight.bold,
                          color: _purple,
                        ),
                      ),
                    ...block.runs.map((r) => TextSpan(
                          text: r.text,
                          style: TextStyle(
                            fontSize: (r.fontSizePt ?? baseSize) * _zoomScale,
                            fontWeight: (r.bold || block.headingLevel > 0) ? FontWeight.bold : defaultWeight,
                            fontStyle: r.italic ? FontStyle.italic : FontStyle.normal,
                            decoration: r.underline ? TextDecoration.underline : null,
                            color: r.color ?? defaultTextColor,
                            height: 1.5,
                          ),
                        )),
                  ],
                ),
                textAlign: block.align,
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
}
