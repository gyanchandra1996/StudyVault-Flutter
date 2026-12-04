import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:open_file/open_file.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/pdf_document.dart';
import 'pdf_reader_screen.dart';

/// All-in-One File Viewer supporting PDF, PPTX, PPT, DOCX, DOC, XLSX, CSV, TXT, Images & Any File.
class AllInOneFileViewerScreen extends StatefulWidget {
  final String? initialFilePath;

  const AllInOneFileViewerScreen({Key? key, this.initialFilePath}) : super(key: key);

  @override
  State<AllInOneFileViewerScreen> createState() => _AllInOneFileViewerScreenState();
}

class _AllInOneFileViewerScreenState extends State<AllInOneFileViewerScreen> {
  static const String _recentPrefsKey = 'all_in_one_recent_files_v1';

  String? _currentPath;
  String? _currentName;
  String _currentExt = '';
  int _fileSizeBytes = 0;
  bool _isLoading = false;
  String? _error;

  // Parsed content states
  List<List<String>> _pptxSlides = [];
  List<String> _docParagraphs = [];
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

  Future<void> _loadRecentPaths() async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList(_recentPrefsKey) ?? [];
    if (mounted) {
      setState(() => _recentPaths = list);
    }
  }

  Future<void> _saveRecentPath(String path) async {
    final prefs = await SharedPreferences.getInstance();
    final updated = [path, ..._recentPaths.where((e) => e != path)].take(12).toList();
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
      _pptxSlides = [];
      _docParagraphs = [];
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
        final slides = _extractPptxSlides(bytes);
        setState(() {
          _pptxSlides = slides;
          _isLoading = false;
          if (slides.isEmpty) _isUnsupportedBinary = true;
        });
        return;
      }

      if (ext == '.docx') {
        final paras = _extractDocxParagraphs(bytes);
        setState(() {
          _docParagraphs = paras;
          _isLoading = false;
          if (paras.isEmpty) _isUnsupportedBinary = true;
        });
        return;
      }

      if (['.txt', '.md', '.csv', '.tsv', '.json', '.xml', '.yaml', '.yml', '.log', '.html', '.htm', '.dart', '.py', '.js']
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

  Future<void> _openExternal() async {
    if (_currentPath == null) return;
    final res = await OpenFile.open(_currentPath!);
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

  // ==================== PURE-DART ZIP & OFFICE PARSERS ====================

  static Map<String, Uint8List> _readZipEntries(Uint8List data) {
    final result = <String, Uint8List>{};
    int eocdOffset = -1;
    final minOffset = data.length - 65557 < 0 ? 0 : data.length - 65557;
    for (int i = data.length - 22; i >= minOffset; i--) {
      if (data[i] == 0x50 &&
          data[i + 1] == 0x4b &&
          data[i + 2] == 0x05 &&
          data[i + 3] == 0x06) {
        eocdOffset = i;
        break;
      }
    }
    if (eocdOffset == -1) return result;

    final bd = ByteData.sublistView(data);
    final totalEntries = bd.getUint16(eocdOffset + 10, Endian.little);
    final cdOffset = bd.getUint32(eocdOffset + 16, Endian.little);

    int pos = cdOffset;
    for (int i = 0; i < totalEntries && pos + 46 <= data.length; i++) {
      if (bd.getUint32(pos, Endian.little) != 0x02014b50) break;
      final method = bd.getUint16(pos + 10, Endian.little);
      final compSize = bd.getUint32(pos + 20, Endian.little);
      final nameLen = bd.getUint16(pos + 28, Endian.little);
      final extraLen = bd.getUint16(pos + 30, Endian.little);
      final commentLen = bd.getUint16(pos + 32, Endian.little);
      final localHeaderOffset = bd.getUint32(pos + 42, Endian.little);

      final name = utf8.decode(
        data.sublist(pos + 46, pos + 46 + nameLen),
        allowMalformed: true,
      );
      pos += 46 + nameLen + extraLen + commentLen;

      if (localHeaderOffset + 30 > data.length) continue;
      if (bd.getUint32(localHeaderOffset, Endian.little) != 0x04034b50) continue;
      final lhNameLen = bd.getUint16(localHeaderOffset + 26, Endian.little);
      final lhExtraLen = bd.getUint16(localHeaderOffset + 28, Endian.little);
      final dataStart = localHeaderOffset + 30 + lhNameLen + lhExtraLen;
      final dataEnd = dataStart + compSize;
      if (dataEnd > data.length) continue;

      final compressed = data.sublist(dataStart, dataEnd);
      if (method == 0) {
        result[name] = compressed;
      } else if (method == 8) {
        try {
          final inflated = ZLibDecoder(raw: true).convert(compressed);
          result[name] = Uint8List.fromList(inflated);
        } catch (_) {}
      }
    }
    return result;
  }

  static String _decodeXmlEntities(String s) {
    return s
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&apos;', "'");
  }

  static List<List<String>> _extractPptxSlides(Uint8List bytes) {
    final entries = _readZipEntries(bytes);
    final slideKeys = entries.keys
        .where((k) => RegExp(r'^ppt/slides/slide\d+\.xml$').hasMatch(k))
        .toList();
    slideKeys.sort((a, b) {
      final na = int.tryParse(RegExp(r'(\d+)').firstMatch(a)?.group(1) ?? '0') ?? 0;
      final nb = int.tryParse(RegExp(r'(\d+)').firstMatch(b)?.group(1) ?? '0') ?? 0;
      return na.compareTo(nb);
    });

    final slides = <List<String>>[];
    final paraRegex = RegExp(r'<a:p\b[^>]*>(.*?)</a:p>', dotAll: true);
    final textRegex = RegExp(r'<a:t\b[^>]*>(.*?)</a:t>', dotAll: true);

    for (final key in slideKeys) {
      final xml = utf8.decode(entries[key]!, allowMalformed: true);
      final lines = <String>[];
      for (final pm in paraRegex.allMatches(xml)) {
        final pXml = pm.group(1) ?? '';
        final buf = StringBuffer();
        for (final tm in textRegex.allMatches(pXml)) {
          buf.write(_decodeXmlEntities(tm.group(1) ?? ''));
        }
        final line = buf.toString().trim();
        if (line.isNotEmpty) lines.add(line);
      }
      slides.add(lines);
    }
    return slides;
  }

  static List<String> _extractDocxParagraphs(Uint8List bytes) {
    final entries = _readZipEntries(bytes);
    final docBytes = entries['word/document.xml'];
    if (docBytes == null) return [];

    final xml = utf8.decode(docBytes, allowMalformed: true);
    final paraRegex = RegExp(r'<w:p\b[^>]*>(.*?)</w:p>', dotAll: true);
    final textRegex = RegExp(r'<w:t\b[^>]*>(.*?)</w:t>', dotAll: true);
    final paras = <String>[];

    for (final pm in paraRegex.allMatches(xml)) {
      final pXml = pm.group(1) ?? '';
      final buf = StringBuffer();
      for (final tm in textRegex.allMatches(pXml)) {
        buf.write(_decodeXmlEntities(tm.group(1) ?? ''));
      }
      final line = buf.toString().trim();
      if (line.isNotEmpty) paras.add(line);
    }
    return paras;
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

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const primaryBlue = Color(0xFF1E3A8A);

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('All-in-One File Viewer', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            Text(
              _currentName ?? 'PPTX, DOC, DOCX, PDF, XLSX, CSV, TXT & All Files',
              style: const TextStyle(fontSize: 11, color: Colors.grey),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        actions: [
          if (_currentPath != null)
            IconButton(
              icon: const Icon(Icons.open_in_new_rounded, color: primaryBlue),
              tooltip: 'Open in External App',
              onPressed: _openExternal,
            ),
          IconButton(
            icon: const Icon(Icons.folder_open_rounded, color: primaryBlue),
            tooltip: 'Pick Any File',
            onPressed: () => _pickFile(),
          ),
        ],
      ),
      body: Column(
        children: [
          // Quick Format Picker Bar
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            color: isDark ? const Color(0xFF1E293B) : Colors.white,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildFormatChip('All Files', Icons.folder_copy_rounded, Colors.indigo, () => _pickFile()),
                  const SizedBox(width: 8),
                  _buildFormatChip('PPT / PPTX', Icons.slideshow_rounded, Colors.deepOrange,
                      () => _pickFile(allowedExtensions: ['pptx', 'ppt'])),
                  const SizedBox(width: 8),
                  _buildFormatChip('DOC / DOCX', Icons.description_rounded, Colors.blue,
                      () => _pickFile(allowedExtensions: ['docx', 'doc'])),
                  const SizedBox(width: 8),
                  _buildFormatChip('PDF', Icons.picture_as_pdf_rounded, Colors.red,
                      () => _pickFile(allowedExtensions: ['pdf'])),
                  const SizedBox(width: 8),
                  _buildFormatChip('Excel / CSV', Icons.table_chart_rounded, Colors.teal,
                      () => _pickFile(allowedExtensions: ['xlsx', 'xls', 'csv', 'tsv'])),
                  const SizedBox(width: 8),
                  _buildFormatChip('Text / Notes', Icons.text_snippet_rounded, Colors.purple,
                      () => _pickFile(allowedExtensions: ['txt', 'md', 'json', 'xml', 'log'])),
                ],
              ),
            ),
          ),

          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(_error!, style: const TextStyle(color: Colors.red)),
                        ),
                      )
                    : _currentPath == null
                        ? _buildLandingView(isDark)
                        : _buildFileContentView(isDark),
          ),
        ],
      ),
    );
  }

  Widget _buildFormatChip(String label, IconData icon, Color color, VoidCallback onTap) {
    return ActionChip(
      avatar: Icon(icon, size: 16, color: color),
      label: Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color)),
      backgroundColor: color.withOpacity(0.08),
      side: BorderSide(color: color.withOpacity(0.25)),
      onPressed: onTap,
    );
  }

  Widget _buildLandingView(bool isDark) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF1E3A8A), Color(0xFF4F46E5)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              children: [
                const Icon(Icons.file_present_rounded, size: 52, color: Colors.white),
                const SizedBox(height: 12),
                const Text(
                  'All-in-One Document Reader',
                  style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Text(
                  'Open PPTX slides, DOCX/DOC documents, PDFs, Excel/CSV, Text, Images & any file on your device.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white.withOpacity(0.85), fontSize: 12.5, height: 1.4),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF1E3A8A),
                    padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: const Icon(Icons.upload_file_rounded),
                  label: const Text('Browse Any File', style: TextStyle(fontWeight: FontWeight.bold)),
                  onPressed: () => _pickFile(),
                ),
              ],
            ),
          ),
          if (_recentPaths.isNotEmpty) ...[
            const SizedBox(height: 20),
            const Text(
              'RECENTLY OPENED FILES',
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Colors.grey, letterSpacing: 1.1),
            ),
            const SizedBox(height: 8),
            ..._recentPaths.map((path) {
              final ext = p.extension(path).toLowerCase();
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: Colors.indigo.withOpacity(0.1),
                    child: Text(
                      ext.replaceFirst('.', '').toUpperCase(),
                      style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.indigo),
                    ),
                  ),
                  title: Text(p.basename(path), maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text(path, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _openFilePath(path),
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  Widget _buildFileContentView(bool isDark) {
    if (_isImage && _currentPath != null) {
      return InteractiveViewer(
        minScale: 0.5,
        maxScale: 5.0,
        child: Center(
          child: Image.file(File(_currentPath!)),
        ),
      );
    }

    if (_pptxSlides.isNotEmpty) {
      return ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _pptxSlides.length,
        itemBuilder: (ctx, idx) {
          final lines = _pptxSlides[idx];
          return Card(
            margin: const EdgeInsets.only(bottom: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            elevation: 2,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.deepOrange.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'Slide ${idx + 1} of ${_pptxSlides.length}',
                          style: const TextStyle(
                            color: Colors.deepOrange,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 18),
                  if (lines.isEmpty)
                    const Text('(No text on this slide — may contain images/diagrams)',
                        style: TextStyle(fontStyle: FontStyle.italic, color: Colors.grey, fontSize: 12))
                  else
                    ...lines.asMap().entries.map((e) => Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: SelectableText(
                            e.key == 0 ? e.value : '• ${e.value}',
                            style: TextStyle(
                              fontSize: e.key == 0 ? 15.5 : 13.5,
                              fontWeight: e.key == 0 ? FontWeight.bold : FontWeight.normal,
                              height: 1.4,
                            ),
                          ),
                        )),
                ],
              ),
            ),
          );
        },
      );
    }

    if (_docParagraphs.isNotEmpty) {
      return ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _docParagraphs.length,
        itemBuilder: (ctx, idx) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SelectableText(
              _docParagraphs[idx],
              style: const TextStyle(fontSize: 14, height: 1.5),
            ),
          );
        },
      );
    }

    if (_plainText != null && !_isUnsupportedBinary) {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: SelectableText(
          _plainText!,
          style: const TextStyle(fontFamily: 'monospace', fontSize: 12.5, height: 1.45),
        ),
      );
    }

    // Legacy binary (.doc, .ppt, etc.) fallback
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
                      const Icon(Icons.insert_drive_file_rounded, size: 32, color: Colors.indigo),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(_currentName ?? '', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                            Text('${_currentExt.toUpperCase()} • ${_formatBytes(_fileSizeBytes)}',
                                style: const TextStyle(fontSize: 12, color: Colors.grey)),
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
                        backgroundColor: const Color(0xFF1E3A8A),
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.open_in_new),
                      label: const Text('Open in System Viewer'),
                      onPressed: _openExternal,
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
}
