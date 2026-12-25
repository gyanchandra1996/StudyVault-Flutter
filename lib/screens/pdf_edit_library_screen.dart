import 'dart:io';
import 'dart:ui' as ui;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';
import '../database/pdf_repo.dart';
import '../models/pdf_document.dart' as model;
import '../services/pdf_tools_service.dart';
import '../services/share_service.dart';
import '../theme/app_design.dart';
import 'pdf_reader_screen.dart';

enum _PdfEditOpType {
  highlight,
  underline,
  comment,
  textBox,
  draw,
  signature,
  watermark
}

class _PdfOverlayOp {
  final int pageIndex; // 0-based
  final _PdfEditOpType type;
  final Rect normRect; // 0..1 normalized coordinates
  final String text;
  final Color color;
  final List<Offset> normStroke; // 0..1 normalized freehand points

  const _PdfOverlayOp({
    required this.pageIndex,
    required this.type,
    this.normRect = const Rect.fromLTWH(0.15, 0.25, 0.45, 0.06),
    this.text = '',
    this.color = AppDesign.primary,
    this.normStroke = const [],
  });
}

class _PageOrganizeSpec {
  final int originalIndex; // 0-based
  int quarterTurns = 0; // 0..3 (90 deg steps)
  _PageOrganizeSpec({required this.originalIndex});
}

/// Dedicated PDF Edit Library supporting annotations (highlight, underline, comment),
/// freehand drawing, saved signatures, text-box overlays, watermarks, page rotation,
/// reordering, deletion, extraction, merging, splitting, saving edited copy & sharing.
///
/// Honest technical disclosure: Syncfusion Flutter PDF does not support reflowing/editing
/// arbitrary pre-baked text glyphs inside existing PDF content streams offline; text boxes
/// and annotations are added cleanly as new PDF elements/overlays.
class PdfEditLibraryScreen extends StatefulWidget {
  final String? initialPdfPath;

  const PdfEditLibraryScreen({super.key, this.initialPdfPath});

  @override
  State<PdfEditLibraryScreen> createState() => _PdfEditLibraryScreenState();
}

class _PdfEditLibraryScreenState extends State<PdfEditLibraryScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;
  String? _pdfPath;
  int _pageCount = 0;
  int _selectedPage = 0;
  List<_PageOrganizeSpec> _pageSpecs = [];
  final List<_PdfOverlayOp> _ops = [];
  String _activeTool =
      'highlight'; // highlight, underline, comment, textBox, draw, signature, watermark
  Color _activeColor = const Color(0xFFFACC15);
  List<Offset> _currentStroke = [];
  List<Offset> _savedSignature = [];
  bool _saving = false;
  String? _lastSavedPath;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 3, vsync: this);
    if (widget.initialPdfPath != null && widget.initialPdfPath!.isNotEmpty) {
      _loadPdf(widget.initialPdfPath!);
    }
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPdf() async {
    final res = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );
    if (res != null && res.files.single.path != null) {
      await _loadPdf(res.files.single.path!);
    }
  }

  Future<void> _loadPdf(String path) async {
    final f = File(path);
    if (!await f.exists()) return;
    try {
      final bytes = await f.readAsBytes();
      final doc = PdfDocument(inputBytes: bytes);
      final count = doc.pages.count;
      doc.dispose();
      if (!mounted) return;
      setState(() {
        _pdfPath = path;
        _pageCount = count;
        _selectedPage = 0;
        _ops.clear();
        _lastSavedPath = null;
        _pageSpecs =
            List.generate(count, (i) => _PageOrganizeSpec(originalIndex: i));
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Could not open PDF: $e')));
      }
    }
  }

  Future<void> _openSignaturePad() async {
    final strokes = <Offset>[];
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Draw Signature'),
          content: SizedBox(
            width: 300,
            height: 170,
            child: Container(
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade400),
              ),
              child: GestureDetector(
                onPanUpdate: (d) {
                  setDlg(() {
                    final nx = (d.localPosition.dx / 300).clamp(0.0, 1.0);
                    final ny = (d.localPosition.dy / 170).clamp(0.0, 1.0);
                    strokes.add(Offset(nx, ny));
                  });
                },
                onPanEnd: (_) => strokes.add(const Offset(-1, -1)),
                child: CustomPaint(
                  painter: _NormStrokePainter(
                      strokes: strokes, color: Colors.indigo, strokeWidth: 2.5),
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => setDlg(strokes.clear),
                child: const Text('Clear')),
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel')),
            ElevatedButton(
              onPressed:
                  strokes.isEmpty ? null : () => Navigator.pop(ctx, true),
              child: const Text('Save Signature'),
            ),
          ],
        ),
      ),
    );
    if (ok == true && strokes.isNotEmpty) {
      setState(() {
        _savedSignature = List.of(strokes);
        _activeTool = 'signature';
      });
    }
  }

  Future<void> _promptTextAnnotation(
      _PdfEditOpType type, Offset normPos) async {
    final ctrl = TextEditingController();
    final title = type == _PdfEditOpType.comment
        ? 'Add PDF Comment'
        : type == _PdfEditOpType.watermark
            ? 'Add Watermark Text'
            : 'Add Text Box Overlay';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLines: type == _PdfEditOpType.watermark ? 1 : 3,
          decoration: const InputDecoration(
            hintText: 'Enter text...',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Add')),
        ],
      ),
    );
    if (ok == true && ctrl.text.trim().isNotEmpty) {
      setState(() {
        _ops.add(_PdfOverlayOp(
          pageIndex: _selectedPage,
          type: type,
          normRect: Rect.fromLTWH(normPos.dx.clamp(0.05, 0.7),
              normPos.dy.clamp(0.05, 0.85), 0.35, 0.08),
          text: ctrl.text.trim(),
          color: _activeColor,
        ));
      });
    }
  }

  Future<void> _saveEditedPdf({required bool replaceOriginal}) async {
    if (_pdfPath == null) return;
    setState(() => _saving = true);
    try {
      final origBytes = await File(_pdfPath!).readAsBytes();
      final srcDoc = PdfDocument(inputBytes: origBytes);
      final outDoc = PdfDocument();
      outDoc.pageSettings.margins.all = 0;

      for (final spec in _pageSpecs) {
        if (spec.originalIndex < 0 ||
            spec.originalIndex >= srcDoc.pages.count) {
          continue;
        }
        final srcPage = srcDoc.pages[spec.originalIndex];
        final tpl = srcPage.createTemplate();
        outDoc.pageSettings.size =
            ui.Size(srcPage.size.width, srcPage.size.height);
        final outPage = outDoc.pages.add();
        final g = outPage.graphics;
        final w = outPage.getClientSize().width;
        final h = outPage.getClientSize().height;

        if (spec.quarterTurns % 4 != 0) {
          outPage.rotation = PdfPageRotateAngle.values[spec.quarterTurns % 4];
        }
        g.drawPdfTemplate(tpl, ui.Offset.zero, ui.Size(w, h));

        // Apply edits belonging to this original page
        final pageOps =
            _ops.where((o) => o.pageIndex == spec.originalIndex).toList();
        for (final op in pageOps) {
          final rect = ui.Rect.fromLTWH(
            op.normRect.left * w,
            op.normRect.top * h,
            op.normRect.width * w,
            op.normRect.height * h,
          );
          final pdfColor =
              PdfColor(op.color.red, op.color.green, op.color.blue);
          switch (op.type) {
            case _PdfEditOpType.highlight:
              final annot = PdfTextMarkupAnnotation(
                rect,
                op.text.isEmpty ? 'Highlighted' : op.text,
                pdfColor,
                textMarkupAnnotationType: PdfTextMarkupAnnotationType.highlight,
              );
              outPage.annotations.add(annot);
              break;
            case _PdfEditOpType.underline:
              final annot = PdfTextMarkupAnnotation(
                rect,
                op.text.isEmpty ? 'Underlined' : op.text,
                pdfColor,
                textMarkupAnnotationType: PdfTextMarkupAnnotationType.underline,
              );
              outPage.annotations.add(annot);
              break;
            case _PdfEditOpType.comment:
              final popup = PdfPopupAnnotation(
                ui.Rect.fromLTWH(rect.left, rect.top, 24, 24),
                op.text,
              )
                ..color = pdfColor
                ..icon = PdfPopupIcon.comment;
              outPage.annotations.add(popup);
              break;
            case _PdfEditOpType.textBox:
              g.drawString(
                op.text,
                PdfStandardFont(PdfFontFamily.helvetica, 12,
                    style: PdfFontStyle.bold),
                brush: PdfSolidBrush(pdfColor),
                bounds: rect,
              );
              break;
            case _PdfEditOpType.watermark:
              g.save();
              g.setTransparency(0.28);
              g.translateTransform(w / 2, h / 2);
              g.rotateTransform(-35);
              g.drawString(
                op.text,
                PdfStandardFont(PdfFontFamily.helvetica, 36,
                    style: PdfFontStyle.bold),
                brush: PdfSolidBrush(PdfColor(124, 58, 237)),
                bounds: const ui.Rect.fromLTWH(-180, -30, 360, 60),
                format: PdfStringFormat(alignment: PdfTextAlignment.center),
              );
              g.restore();
              break;
            case _PdfEditOpType.draw:
            case _PdfEditOpType.signature:
              final pen = PdfPen(pdfColor,
                  width: op.type == _PdfEditOpType.signature ? 2.2 : 2.5);
              final pts = op.normStroke;
              for (int i = 0; i < pts.length - 1; i++) {
                final a = pts[i];
                final b = pts[i + 1];
                if (a.dx < 0 || b.dx < 0) continue;
                g.drawLine(
                  pen,
                  ui.Offset(a.dx * w, a.dy * h),
                  ui.Offset(b.dx * w, b.dy * h),
                );
              }
              break;
          }
        }
      }

      srcDoc.dispose();
      final outBytes = await outDoc.save();
      final finalCount = outDoc.pages.count;
      outDoc.dispose();

      String targetPath;
      if (replaceOriginal) {
        targetPath = _pdfPath!;
      } else {
        final dir = await getApplicationDocumentsDirectory();
        final outDir = Directory(p.join(dir.path, 'Edited_PDFs'));
        if (!await outDir.exists()) await outDir.create(recursive: true);
        targetPath = p.join(
          outDir.path,
          '${p.basenameWithoutExtension(_pdfPath!)}_edited_${DateTime.now().millisecondsSinceEpoch}.pdf',
        );
      }

      await File(targetPath).writeAsBytes(outBytes, flush: true);
      if (!replaceOriginal) {
        await PdfRepo().insertPdf(model.PdfDocument(
          title: p.basenameWithoutExtension(targetPath),
          localPath: targetPath,
          fileSize: outBytes.length,
          totalPages: finalCount,
        ));
      }

      if (!mounted) return;
      setState(() {
        _saving = false;
        _lastSavedPath = targetPath;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(
                'Saved edited PDF ($finalCount pages): ${p.basename(targetPath)}')),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Save failed: $e')));
      }
    }
  }

  Future<void> _mergePdfs() async {
    final res = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
      allowMultiple: true,
    );
    if (res == null || res.files.length < 2) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Select at least 2 PDF files to merge.')),
        );
      }
      return;
    }
    final paths = res.files.map((f) => f.path).whereType<String>().toList();
    setState(() => _saving = true);
    try {
      final merged = await PdfToolsService.mergeMultiplePdfs(
        paths,
        'Merged_${DateTime.now().millisecondsSinceEpoch}',
      );
      if (!mounted) return;
      setState(() {
        _saving = false;
        _lastSavedPath = merged.localPath;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(
                'Merged ${paths.length} PDFs (${merged.totalPages} pages)!')),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Merge failed: $e')));
      }
    }
  }

  Future<void> _splitOrExtractPages({required bool splitIntoParts}) async {
    if (_pdfPath == null) return;
    final ctrl = TextEditingController(
        text: '1-${(_pageCount / 2).ceil().clamp(1, _pageCount)}');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(splitIntoParts
            ? 'Split Page Range into New PDF'
            : 'Extract Selected Pages'),
        content: TextField(
          controller: ctrl,
          decoration: InputDecoration(
            labelText: 'Pages (e.g. 1-3, 5)',
            helperText: 'Document has $_pageCount pages',
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Extract')),
        ],
      ),
    );
    if (ok != true) return;
    final keep = _parsePageSelection(ctrl.text, _pageCount);
    if (keep.isEmpty) return;

    setState(() => _saving = true);
    try {
      final res = await PdfToolsService.editPdfDocumentPages(
        _pdfPath!,
        keep,
        '${p.basenameWithoutExtension(_pdfPath!)}_extract',
      );
      if (!mounted) return;
      setState(() {
        _saving = false;
        _lastSavedPath = res.localPath;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(
                'Extracted ${res.totalPages} page(s) to ${p.basename(res.localPath)}')),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Extract failed: $e')));
      }
    }
  }

  List<int> _parsePageSelection(String raw, int maxPage) {
    final out = <int>[];
    for (final part in raw.split(',')) {
      final s = part.trim();
      if (s.contains('-')) {
        final bounds = s.split('-');
        final a = int.tryParse(bounds[0].trim()) ?? 0;
        final b = int.tryParse(bounds[1].trim()) ?? 0;
        for (int p = a; p <= b; p++) {
          if (p >= 1 && p <= maxPage && !out.contains(p)) out.add(p);
        }
      } else {
        final v = int.tryParse(s) ?? 0;
        if (v >= 1 && v <= maxPage && !out.contains(v)) out.add(v);
      }
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor:
          isDark ? AppDesign.scaffoldDark : AppDesign.scaffoldLight,
      appBar: AppBar(
        title: Text(
            Localizations.localeOf(context).languageCode == 'hi'
                ? 'PDF एडिट लाइब्रेरी'
                : 'PDF Edit Library',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16.5)),
        backgroundColor: AppDesign.primary,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Open PDF',
            icon: const Icon(Icons.folder_open_rounded),
            onPressed: _pickPdf,
          ),
          if (_pdfPath != null)
            PopupMenuButton<String>(
              icon: const Icon(Icons.save_rounded),
              onSelected: (v) {
                if (v == 'copy') _saveEditedPdf(replaceOriginal: false);
                if (v == 'replace') _saveEditedPdf(replaceOriginal: true);
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                    value: 'copy',
                    child: Text('Save Edited Copy (Keep Original)')),
                PopupMenuItem(
                    value: 'replace', child: Text('Overwrite Original PDF')),
              ],
            ),
          if (_lastSavedPath != null)
            IconButton(
              tooltip: 'Share Edited PDF',
              icon: const Icon(Icons.share_rounded),
              onPressed: () => ShareService.shareFile(
                _lastSavedPath!,
                title: p.basename(_lastSavedPath!),
                mimeType: 'application/pdf',
              ),
            ),
        ],
        bottom: TabBar(
          controller: _tabCtrl,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          tabs: const [
            Tab(text: 'Annotate & Sign'),
            Tab(text: 'Pages & Rotate'),
            Tab(text: 'Merge & Split'),
          ],
        ),
      ),
      body: _saving
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabCtrl,
              children: [
                _buildAnnotateTab(isDark),
                _buildPageOrganizerTab(isDark),
                _buildMergeSplitTab(isDark),
              ],
            ),
    );
  }

  Widget _buildAnnotateTab(bool isDark) {
    if (_pdfPath == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.edit_document,
                  size: 64, color: AppDesign.primary),
              const SizedBox(height: 12),
              const Text('Select a PDF to Annotate, Sign & Edit',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              const Text(
                'Add highlights, underlines, comments, freehand drawings, signatures, text overlays & watermarks.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                    backgroundColor: AppDesign.primary,
                    foregroundColor: Colors.white),
                icon: const Icon(Icons.folder_open_rounded),
                label: const Text('Choose PDF File'),
                onPressed: _pickPdf,
              ),
            ],
          ),
        ),
      );
    }

    final pageOps = _ops.where((o) => o.pageIndex == _selectedPage).toList();
    return Column(
      children: [
        // Honest technical note + page selector
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          color: AppDesign.purpleBg,
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'Adds real PDF annotations, text overlays, signatures & drawings. (Pre-baked text reflow is not supported offline.)',
                  style: TextStyle(
                      fontSize: 10.5,
                      color: Color(0xFF312E81),
                      fontWeight: FontWeight.w600),
                ),
              ),
              if (_lastSavedPath != null)
                TextButton(
                  onPressed: () {
                    final f = File(_lastSavedPath!);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => PdfReaderScreen(
                          pdf: model.PdfDocument(
                            title: p.basename(f.path),
                            localPath: f.path,
                            fileSize: f.existsSync() ? f.lengthSync() : 0,
                          ),
                        ),
                      ),
                    );
                  },
                  child: const Text('Preview Saved',
                      style:
                          TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                ),
            ],
          ),
        ),
        // Tool Palette
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            children: [
              for (final t in [
                (
                  'highlight',
                  'Highlight',
                  Icons.highlight_rounded,
                  const Color(0xFFFACC15)
                ),
                (
                  'underline',
                  'Underline',
                  Icons.format_underlined_rounded,
                  AppDesign.blueAccent
                ),
                (
                  'comment',
                  'Comment',
                  Icons.comment_rounded,
                  AppDesign.orangeAccent
                ),
                (
                  'textBox',
                  'Text Box',
                  Icons.text_fields_rounded,
                  AppDesign.primary
                ),
                ('draw', 'Draw', Icons.draw_rounded, AppDesign.roseAccent),
                (
                  'signature',
                  'Signature',
                  Icons.gesture_rounded,
                  AppDesign.greenAccent
                ),
                (
                  'watermark',
                  'Watermark',
                  Icons.branding_watermark_rounded,
                  Colors.purple
                ),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    avatar: Icon(t.$3,
                        size: 16,
                        color: _activeTool == t.$1 ? Colors.white : t.$4),
                    label: Text(t.$2,
                        style: TextStyle(
                            fontSize: 11.5,
                            color: _activeTool == t.$1 ? Colors.white : null)),
                    selected: _activeTool == t.$1,
                    selectedColor: AppDesign.primary,
                    onSelected: (_) async {
                      if (t.$1 == 'signature' && _savedSignature.isEmpty) {
                        await _openSignaturePad();
                      } else {
                        setState(() {
                          _activeTool = t.$1;
                          _activeColor = t.$4;
                        });
                      }
                    },
                  ),
                ),
              if (_ops.isNotEmpty)
                IconButton(
                  tooltip: 'Undo last edit',
                  icon: const Icon(Icons.undo_rounded, color: Colors.red),
                  onPressed: () => setState(() => _ops.removeLast()),
                ),
            ],
          ),
        ),
        // Page Canvas (Interactive normalized page surface)
        Expanded(
          child: Center(
            child: AspectRatio(
              aspectRatio: 0.72,
              child: LayoutBuilder(
                builder: (ctx, box) => GestureDetector(
                  onTapUp: (d) {
                    final nx =
                        (d.localPosition.dx / box.maxWidth).clamp(0.05, 0.85);
                    final ny =
                        (d.localPosition.dy / box.maxHeight).clamp(0.05, 0.9);
                    if (_activeTool == 'highlight') {
                      setState(() => _ops.add(_PdfOverlayOp(
                            pageIndex: _selectedPage,
                            type: _PdfEditOpType.highlight,
                            normRect: Rect.fromLTWH(nx, ny, 0.35, 0.045),
                            color: _activeColor,
                          )));
                    } else if (_activeTool == 'underline') {
                      setState(() => _ops.add(_PdfOverlayOp(
                            pageIndex: _selectedPage,
                            type: _PdfEditOpType.underline,
                            normRect: Rect.fromLTWH(nx, ny, 0.35, 0.03),
                            color: _activeColor,
                          )));
                    } else if (_activeTool == 'comment') {
                      _promptTextAnnotation(
                          _PdfEditOpType.comment, Offset(nx, ny));
                    } else if (_activeTool == 'textBox') {
                      _promptTextAnnotation(
                          _PdfEditOpType.textBox, Offset(nx, ny));
                    } else if (_activeTool == 'watermark') {
                      _promptTextAnnotation(
                          _PdfEditOpType.watermark, const Offset(0.2, 0.4));
                    } else if (_activeTool == 'signature' &&
                        _savedSignature.isNotEmpty) {
                      final placed = _savedSignature.map((pt) {
                        if (pt.dx < 0) return pt;
                        return Offset(
                          (nx + pt.dx * 0.28).clamp(0.0, 1.0),
                          (ny + pt.dy * 0.12).clamp(0.0, 1.0),
                        );
                      }).toList();
                      setState(() => _ops.add(_PdfOverlayOp(
                            pageIndex: _selectedPage,
                            type: _PdfEditOpType.signature,
                            color: Colors.indigo,
                            normStroke: placed,
                          )));
                    }
                  },
                  onPanStart: _activeTool == 'draw'
                      ? (d) {
                          _currentStroke = [
                            Offset(
                              (d.localPosition.dx / box.maxWidth)
                                  .clamp(0.0, 1.0),
                              (d.localPosition.dy / box.maxHeight)
                                  .clamp(0.0, 1.0),
                            ),
                          ];
                        }
                      : null,
                  onPanUpdate: _activeTool == 'draw'
                      ? (d) {
                          setState(() {
                            _currentStroke.add(Offset(
                              (d.localPosition.dx / box.maxWidth)
                                  .clamp(0.0, 1.0),
                              (d.localPosition.dy / box.maxHeight)
                                  .clamp(0.0, 1.0),
                            ));
                          });
                        }
                      : null,
                  onPanEnd: _activeTool == 'draw'
                      ? (_) {
                          if (_currentStroke.length > 1) {
                            setState(() {
                              _ops.add(_PdfOverlayOp(
                                pageIndex: _selectedPage,
                                type: _PdfEditOpType.draw,
                                color: _activeColor,
                                normStroke: List.of(_currentStroke),
                              ));
                              _currentStroke = [];
                            });
                          }
                        }
                      : null,
                  child: Container(
                    margin: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: [
                        BoxShadow(
                            color: Colors.black.withOpacity(0.12),
                            blurRadius: 12)
                      ],
                    ),
                    child: Stack(
                      children: [
                        Center(
                          child: Text(
                            'Page ${_selectedPage + 1} / $_pageCount\nTap or Draw to place ${_activeTool.toUpperCase()}',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                                color: Colors.black38,
                                fontSize: 13,
                                fontWeight: FontWeight.w600),
                          ),
                        ),
                        for (final op in pageOps)
                          if (op.type == _PdfEditOpType.draw ||
                              op.type == _PdfEditOpType.signature)
                            Positioned.fill(
                              child: CustomPaint(
                                painter: _NormStrokePainter(
                                    strokes: op.normStroke, color: op.color),
                              ),
                            )
                          else if (op.type == _PdfEditOpType.watermark)
                            Center(
                              child: Transform.rotate(
                                angle: -0.5,
                                child: Text(
                                  op.text,
                                  style: TextStyle(
                                      fontSize: 28,
                                      fontWeight: FontWeight.w800,
                                      color: op.color.withOpacity(0.3)),
                                ),
                              ),
                            )
                          else
                            Positioned(
                              left: op.normRect.left * box.maxWidth,
                              top: op.normRect.top * box.maxHeight,
                              width: op.normRect.width * box.maxWidth,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 4, vertical: 2),
                                decoration: BoxDecoration(
                                  color: op.type == _PdfEditOpType.highlight
                                      ? op.color.withOpacity(0.45)
                                      : op.type == _PdfEditOpType.comment
                                          ? op.color.withOpacity(0.2)
                                          : Colors.transparent,
                                  border: op.type == _PdfEditOpType.underline
                                      ? Border(
                                          bottom: BorderSide(
                                              color: op.color, width: 2.5))
                                      : null,
                                ),
                                child: Text(
                                  op.type == _PdfEditOpType.comment
                                      ? '💬 ${op.text}'
                                      : op.text,
                                  style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: op.color),
                                ),
                              ),
                            ),
                        if (_currentStroke.isNotEmpty)
                          Positioned.fill(
                            child: CustomPaint(
                              painter: _NormStrokePainter(
                                  strokes: _currentStroke, color: _activeColor),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        // Page Switcher Bar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          color: isDark ? AppDesign.cardDark : Colors.white,
          child: Row(
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left_rounded),
                onPressed: _selectedPage > 0
                    ? () => setState(() => _selectedPage--)
                    : null,
              ),
              Text('Page ${_selectedPage + 1} / $_pageCount',
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              IconButton(
                icon: const Icon(Icons.chevron_right_rounded),
                onPressed: _selectedPage + 1 < _pageCount
                    ? () => setState(() => _selectedPage++)
                    : null,
              ),
              const Spacer(),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                    backgroundColor: AppDesign.primary,
                    foregroundColor: Colors.white),
                icon: const Icon(Icons.save_as_rounded, size: 17),
                label: const Text('Save Copy'),
                onPressed: () => _saveEditedPdf(replaceOriginal: false),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPageOrganizerTab(bool isDark) {
    if (_pdfPath == null) {
      return Center(
        child: ElevatedButton.icon(
          icon: const Icon(Icons.folder_open_rounded),
          label: const Text('Choose PDF to Organize Pages'),
          onPressed: _pickPdf,
        ),
      );
    }
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
          child: Row(
            children: [
              Text('${_pageSpecs.length} Pages • Drag or Rotate / Delete',
                  style: const TextStyle(fontSize: 12, color: Colors.grey)),
              const Spacer(),
              TextButton.icon(
                icon: const Icon(Icons.save_rounded, size: 17),
                label: const Text('Save Edited PDF'),
                onPressed: () => _saveEditedPdf(replaceOriginal: false),
              ),
            ],
          ),
        ),
        Expanded(
          child: ReorderableListView.builder(
            padding: const EdgeInsets.all(14),
            itemCount: _pageSpecs.length,
            onReorder: (oldIndex, newIndex) {
              setState(() {
                if (newIndex > oldIndex) newIndex--;
                final item = _pageSpecs.removeAt(oldIndex);
                _pageSpecs.insert(newIndex, item);
              });
            },
            itemBuilder: (_, idx) {
              final spec = _pageSpecs[idx];
              return Card(
                key: ValueKey('p_${spec.originalIndex}_$idx'),
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: AppDesign.purpleBg,
                    child: Text('${spec.originalIndex + 1}',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: AppDesign.primary)),
                  ),
                  title: Text('Original Page ${spec.originalIndex + 1}',
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 13.5)),
                  subtitle: Text('Rotation: ${spec.quarterTurns * 90}°',
                      style: const TextStyle(fontSize: 11.5)),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Rotate +90°',
                        icon: const Icon(Icons.rotate_right_rounded,
                            color: AppDesign.blueAccent),
                        onPressed: () => setState(() =>
                            spec.quarterTurns = (spec.quarterTurns + 1) % 4),
                      ),
                      IconButton(
                        tooltip: 'Delete Page',
                        icon: const Icon(Icons.delete_outline_rounded,
                            color: Colors.red),
                        onPressed: _pageSpecs.length <= 1
                            ? null
                            : () => setState(() => _pageSpecs.removeAt(idx)),
                      ),
                      const Icon(Icons.drag_handle_rounded, color: Colors.grey),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildMergeSplitTab(bool isDark) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: ListTile(
            leading: const CircleAvatar(
              backgroundColor: AppDesign.purpleBg,
              child: Icon(Icons.merge_type_rounded, color: AppDesign.primary),
            ),
            title: Text(
                Localizations.localeOf(context).languageCode == 'hi'
                    ? 'कई PDF मर्ज करें'
                    : 'Merge Multiple PDFs',
                style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(Localizations.localeOf(context).languageCode == 'hi'
                ? '2 या अधिक PDF फ़ाइलों को एक दस्तावेज़ में जोड़ें'
                : 'Combine 2 or more PDF files into one document'),
            trailing: const Icon(Icons.chevron_right),
            onTap: _mergePdfs,
          ),
        ),
        const SizedBox(height: 10),
        Card(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: ListTile(
            leading: const CircleAvatar(
              backgroundColor: AppDesign.greenBg,
              child:
                  Icon(Icons.content_cut_rounded, color: AppDesign.greenAccent),
            ),
            title: Text(
                Localizations.localeOf(context).languageCode == 'hi'
                    ? 'PDF रेंज स्प्लिट करें'
                    : 'Split PDF Range',
                style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(Localizations.localeOf(context).languageCode == 'hi'
                ? 'सक्रिय PDF से पेज रेंज को नए PDF में अलग करें'
                : 'Split a page range from the active PDF into a new PDF'),
            trailing: const Icon(Icons.chevron_right),
            onTap: _pdfPath == null
                ? _pickPdf
                : () => _splitOrExtractPages(splitIntoParts: true),
          ),
        ),
        const SizedBox(height: 10),
        Card(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: ListTile(
            leading: const CircleAvatar(
              backgroundColor: AppDesign.blueBg,
              child:
                  Icon(Icons.filter_none_rounded, color: AppDesign.blueAccent),
            ),
            title: Text(
                Localizations.localeOf(context).languageCode == 'hi'
                    ? 'चुने गए पेज निकालें'
                    : 'Extract Selected Pages',
                style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(Localizations.localeOf(context).languageCode == 'hi'
                ? 'नए PDF के लिए खास पेज चुनें (जैसे 1-3, 5)'
                : 'Pick specific pages (e.g. 1-3, 5) to export as a new PDF'),
            trailing: const Icon(Icons.chevron_right),
            onTap: _pdfPath == null
                ? _pickPdf
                : () => _splitOrExtractPages(splitIntoParts: false),
          ),
        ),
      ],
    );
  }
}

class _NormStrokePainter extends CustomPainter {
  final List<Offset> strokes;
  final Color color;
  final double strokeWidth;

  const _NormStrokePainter({
    required this.strokes,
    required this.color,
    this.strokeWidth = 2.5,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = ui.Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    for (int i = 0; i < strokes.length - 1; i++) {
      final a = strokes[i];
      final b = strokes[i + 1];
      if (a.dx < 0 || b.dx < 0) continue;
      canvas.drawLine(
        Offset(a.dx * size.width, a.dy * size.height),
        Offset(b.dx * size.width, b.dy * size.height),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _NormStrokePainter oldDelegate) => true;
}
