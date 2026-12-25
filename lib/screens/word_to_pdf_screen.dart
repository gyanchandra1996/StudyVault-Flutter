import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:open_file/open_file.dart';
import 'package:path/path.dart' as p;
import '../models/pdf_document.dart';
import '../services/share_service.dart';
import '../services/word_to_pdf_service.dart';
import '../theme/app_design.dart';
import 'pdf_reader_screen.dart';

class WordToPdfScreen extends StatefulWidget {
  final String? initialWordPath;

  const WordToPdfScreen({super.key, this.initialWordPath});

  @override
  State<WordToPdfScreen> createState() => _WordToPdfScreenState();
}

class _WordToPdfScreenState extends State<WordToPdfScreen> {
  String? _selectedPath;
  final TextEditingController _nameCtrl = TextEditingController();
  bool _converting = false;
  double _progress = 0.0;
  String _statusText = '';
  WordToPdfResult? _result;

  @override
  void initState() {
    super.initState();
    if (widget.initialWordPath != null && widget.initialWordPath!.isNotEmpty) {
      _selectedPath = widget.initialWordPath;
      _nameCtrl.text = p.basenameWithoutExtension(widget.initialWordPath!);
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickWordFile() async {
    final res = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['docx', 'doc'],
    );
    if (res != null && res.files.single.path != null) {
      final path = res.files.single.path!;
      setState(() {
        _selectedPath = path;
        _nameCtrl.text = p.basenameWithoutExtension(path);
        _result = null;
      });
    }
  }

  Future<void> _convert() async {
    if (_selectedPath == null) return;
    setState(() {
      _converting = true;
      _progress = 0.05;
      _statusText = 'Starting conversion...';
      _result = null;
    });

    final res = await WordToPdfService.convertToPdf(
      wordFilePath: _selectedPath!,
      customOutputName: _nameCtrl.text.trim(),
      onProgress: (prog, msg) {
        if (!mounted) return;
        setState(() {
          _progress = prog;
          _statusText = msg;
        });
      },
    );

    if (!mounted) return;
    setState(() {
      _converting = false;
      _result = res;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isHi = Localizations.localeOf(context).languageCode == 'hi';
    return Scaffold(
      backgroundColor:
          isDark ? AppDesign.scaffoldDark : AppDesign.scaffoldLight,
      appBar: AppBar(
        title: Text(
            isHi ? 'Word से PDF कन्वर्टर' : 'Word to PDF Converter',
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
        backgroundColor: AppDesign.primary,
        foregroundColor: Colors.white,
      ),
      body: SmartDeskBackdrop(
        forceDark: isDark,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: AppDesign.heroGradient),
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Row(
                children: [
                  Icon(Icons.picture_as_pdf_rounded,
                      color: Colors.white, size: 32),
                  SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'DOCX → PDF Offline Engine',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800),
                        ),
                        SizedBox(height: 3),
                        Text(
                          'Preserves formatting, tables, lists, images & headers without altering your original Word file.',
                          style:
                              TextStyle(color: Colors.white70, fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: AppDesign.cardDecoration(isDark),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('1. Select Word Document (.docx / .doc)',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.description_rounded),
                      label: Text(
                        _selectedPath != null
                            ? p.basename(_selectedPath!)
                            : 'Choose DOC or DOCX File',
                      ),
                      onPressed: _converting ? null : _pickWordFile,
                    ),
                  ),
                  if (_selectedPath != null) ...[
                    const SizedBox(height: 14),
                    TextField(
                      controller: _nameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Output PDF File Name',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppDesign.primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                        ),
                        icon: const Icon(Icons.transform_rounded),
                        label: const Text('Convert to PDF',
                            style: TextStyle(fontWeight: FontWeight.w800)),
                        onPressed: _converting ? null : _convert,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (_converting) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: AppDesign.cardDecoration(isDark),
                child: Column(
                  children: [
                    LinearProgressIndicator(
                        value: _progress,
                        minHeight: 7,
                        color: AppDesign.primary),
                    const SizedBox(height: 8),
                    Text('$_statusText (${(_progress * 100).round()}%)',
                        style: const TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ],
            if (_result != null) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: _result!.success
                      ? AppDesign.greenBg.withOpacity(isDark ? 0.2 : 0.85)
                      : AppDesign.roseBg.withOpacity(isDark ? 0.2 : 0.85),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: _result!.success
                        ? AppDesign.greenAccent
                        : AppDesign.roseAccent,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          _result!.success
                              ? Icons.check_circle_rounded
                              : Icons.error_rounded,
                          color: _result!.success
                              ? AppDesign.greenAccent
                              : AppDesign.roseAccent,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _result!.success
                                ? 'Converted to PDF (${_result!.pageCount} pages)'
                                : (_result!.error ?? 'Conversion error'),
                            style: const TextStyle(
                                fontWeight: FontWeight.w800, fontSize: 14),
                          ),
                        ),
                      ],
                    ),
                    if (_result!.warning != null) ...[
                      const SizedBox(height: 6),
                      Text(_result!.warning!,
                          style: const TextStyle(
                              fontSize: 11.5, color: Colors.orange)),
                    ],
                    if (_result!.success && _result!.pdfPath != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Saved: ${_result!.pdfPath}',
                        style:
                            const TextStyle(fontSize: 11, color: Colors.grey),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                  backgroundColor: AppDesign.primary,
                                  foregroundColor: Colors.white),
                              icon: const Icon(Icons.visibility_rounded,
                                  size: 17),
                              label: const Text('Open PDF'),
                              onPressed: () {
                                final f = File(_result!.pdfPath!);
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => PdfReaderScreen(
                                      pdf: PdfDocument(
                                        title: p.basename(f.path),
                                        localPath: f.path,
                                        fileSize:
                                            f.existsSync() ? f.lengthSync() : 0,
                                        totalPages: _result!.pageCount,
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              icon: const Icon(Icons.share_rounded, size: 17),
                              label: const Text('Share'),
                              onPressed: () => ShareService.shareFile(
                                _result!.pdfPath!,
                                title: p.basename(_result!.pdfPath!),
                                mimeType: 'application/pdf',
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          IconButton(
                            tooltip: 'Open externally',
                            icon: const Icon(Icons.open_in_new_rounded),
                            onPressed: () => OpenFile.open(_result!.pdfPath!),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
