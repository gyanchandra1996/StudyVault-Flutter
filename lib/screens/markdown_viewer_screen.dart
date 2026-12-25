import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import '../database/recent_files_repo.dart';
import '../services/continue_reading_service.dart';
import '../services/share_service.dart';
import '../theme/app_design.dart';
import '../widgets/markdown_viewer_widget.dart';

class MarkdownViewerScreen extends StatefulWidget {
  final String? initialFilePath;
  final double initialScrollOffset;

  const MarkdownViewerScreen({
    super.key,
    this.initialFilePath,
    this.initialScrollOffset = 0.0,
  });

  @override
  State<MarkdownViewerScreen> createState() => _MarkdownViewerScreenState();
}

class _MarkdownViewerScreenState extends State<MarkdownViewerScreen> {
  final ScrollController _scrollCtrl = ScrollController();
  String? _filePath;
  String _content = '';
  bool _loading = false;
  bool _rawView = false;
  double _zoom = 1.0;
  bool _localDark = false;

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
    if (widget.initialFilePath != null && widget.initialFilePath!.isNotEmpty) {
      _loadFile(widget.initialFilePath!);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _localDark = Theme.of(context).brightness == Brightness.dark;
  }

  @override
  void dispose() {
    _persistProgress();
    _scrollCtrl.removeListener(_onScroll);
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_filePath == null || !_scrollCtrl.hasClients) return;
    _persistProgress();
  }

  Future<void> _persistProgress() async {
    if (_filePath == null || !_scrollCtrl.hasClients) return;
    final maxExtent = _scrollCtrl.position.maxScrollExtent;
    final offset = _scrollCtrl.offset;
    final pct =
        maxExtent > 0 ? ((offset / maxExtent) * 100.0).clamp(0.0, 100.0) : 0.0;
    await RecentFilesRepo.instance.updateProgress(
      path: _filePath!,
      scrollOffset: offset,
      progressPercent: pct,
      lastPositionLabel: '${pct.round()}% read',
    );
  }

  Future<void> _pickFile() async {
    final res = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['md', 'markdown', 'txt'],
    );
    if (res != null && res.files.single.path != null) {
      await _loadFile(res.files.single.path!);
    }
  }

  Future<void> _loadFile(String path) async {
    final f = File(path);
    if (!await f.exists()) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Markdown file does not exist on device.')),
        );
      }
      return;
    }
    setState(() => _loading = true);
    try {
      final text = await f.readAsString();
      await RecentFilesRepo.instance.upsertOpenedFile(
        path: path,
        title: p.basename(path),
        fileType: 'md',
        scrollOffset: widget.initialScrollOffset,
        lastPositionLabel: 'Opened',
        sourceType: 'viewer',
      );
      await ContinueReadingService.instance.refresh(checkFileExists: false);
      if (!mounted) return;
      setState(() {
        _filePath = path;
        _content = text;
        _loading = false;
      });
      if (widget.initialScrollOffset > 0) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_scrollCtrl.hasClients) {
            _scrollCtrl.jumpTo(widget.initialScrollOffset
                .clamp(0.0, _scrollCtrl.position.maxScrollExtent));
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to read Markdown: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isHi = Localizations.localeOf(context).languageCode == 'hi';
    final title = _filePath != null
        ? p.basename(_filePath!)
        : (isHi ? 'मार्कडाउन व्यूअर' : 'Markdown Viewer');
    return Scaffold(
      backgroundColor: _localDark ? AppDesign.scaffoldDark : Colors.white,
      appBar: AppBar(
        title: Text(title,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        backgroundColor: AppDesign.primary,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: isHi ? '.md फ़ाइल खोलें' : 'Open .md File',
            icon: const Icon(Icons.folder_open_rounded),
            onPressed: _pickFile,
          ),
          if (_filePath != null) ...[
            IconButton(
              tooltip: _rawView
                  ? (isHi ? 'रेंडर व्यू' : 'Rendered View')
                  : (isHi ? 'रॉ मार्कडाउन' : 'Raw Markdown'),
              icon: Icon(_rawView ? Icons.preview_rounded : Icons.code_rounded),
              onPressed: () => setState(() => _rawView = !_rawView),
            ),
            IconButton(
              tooltip: isHi
                  ? 'लाइट / डार्क रीडर बदलें'
                  : 'Toggle Light / Dark Reader',
              icon: Icon(_localDark
                  ? Icons.light_mode_rounded
                  : Icons.dark_mode_rounded),
              onPressed: () => setState(() => _localDark = !_localDark),
            ),
            IconButton(
              tooltip: isHi ? 'मूल .md शेयर करें' : 'Share Original .md',
              icon: const Icon(Icons.share_rounded),
              onPressed: () => ShareService.shareFile(_filePath!,
                  title: title, mimeType: 'text/markdown'),
            ),
          ],
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _filePath == null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.article_rounded,
                            size: 64, color: AppDesign.accentFor(_localDark)),
                        const SizedBox(height: 12),
                        Text(
                          isHi
                              ? 'कोई भी .md या .markdown फ़ाइल खोलें'
                              : 'Open any local .md or .markdown file',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: _localDark
                                ? Colors.white
                                : AppDesign.textPrimaryLight,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          isHi
                              ? 'हेडिंग, टेबल, कोड ब्लॉक, लिंक, चेकलिस्ट और इमेज सपोर्टेड हैं।'
                              : 'Renders headings, tables, code blocks, links, checklists & images.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              color: AppDesign.subtitleColor(_localDark)),
                        ),
                        const SizedBox(height: 18),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                              backgroundColor: AppDesign.primary,
                              foregroundColor: Colors.white),
                          icon: const Icon(Icons.folder_open_rounded),
                          label: Text(isHi
                              ? 'मार्कडाउन (.md) फ़ाइल चुनें'
                              : 'Select Markdown (.md) File'),
                          onPressed: _pickFile,
                        ),
                      ],
                    ),
                  ),
                )
              : Column(
                  children: [
                    // Zoom / Font Size bar
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 6),
                      color: _localDark
                          ? AppDesign.cardDark
                          : const Color(0xFFF8FAFC),
                      child: Row(
                        children: [
                          Text(
                            _rawView
                                ? (isHi ? 'रॉ सोर्स' : 'Raw Source')
                                : (isHi
                                    ? 'रेंडर मार्कडाउन'
                                    : 'Rendered Markdown'),
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: _localDark
                                  ? AppDesign.primaryTextDark
                                  : AppDesign.primary,
                            ),
                          ),
                          const Spacer(),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.zoom_out_rounded, size: 19),
                            onPressed: () => setState(
                                () => _zoom = (_zoom - 0.1).clamp(0.75, 1.8)),
                          ),
                          Text('${(_zoom * 100).round()}%',
                              style: const TextStyle(
                                  fontSize: 11.5, fontWeight: FontWeight.bold)),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.zoom_in_rounded, size: 19),
                            onPressed: () => setState(
                                () => _zoom = (_zoom + 0.1).clamp(0.75, 1.8)),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: _rawView
                          ? SingleChildScrollView(
                              controller: _scrollCtrl,
                              padding: const EdgeInsets.all(16),
                              child: SelectableText(
                                _content,
                                style: TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 13.5 * _zoom,
                                  color: _localDark
                                      ? Colors.white70
                                      : const Color(0xFF0F172A),
                                  height: 1.5,
                                ),
                              ),
                            )
                          : MarkdownViewerWidget(
                              markdown: _content,
                              baseDirectory: p.dirname(_filePath!),
                              zoomScale: _zoom,
                              scrollController: _scrollCtrl,
                              forceDark: _localDark,
                            ),
                    ),
                  ],
                ),
    );
  }
}
