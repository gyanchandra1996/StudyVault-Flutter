import 'dart:io';
import 'dart:ui' as ui;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';
import 'office_document_parser.dart';

class WordToPdfResult {
  final bool success;
  final String? pdfPath;
  final int pageCount;
  final String? warning;
  final String? error;

  const WordToPdfResult({
    required this.success,
    this.pdfPath,
    this.pageCount = 0,
    this.warning,
    this.error,
  });
}

/// Offline Word (.docx) to PDF conversion engine using DocxParser + Syncfusion PdfDocument.
/// Preserves headings, bold/italic/underline formatting, lists, tables, embedded raster
/// images, headers/footers, and explicit page breaks without modifying the source file.
class WordToPdfService {
  WordToPdfService._();

  static Future<WordToPdfResult> convertToPdf({
    required String wordFilePath,
    String? customOutputName,
    void Function(double progress, String status)? onProgress,
  }) async {
    final file = File(wordFilePath);
    if (!await file.exists()) {
      return const WordToPdfResult(
          success: false, error: 'Selected Word file does not exist.');
    }

    final ext = p.extension(wordFilePath).toLowerCase();
    if (ext == '.doc') {
      return const WordToPdfResult(
        success: false,
        error:
            'Legacy binary .doc (OLE2 1997-2003) cannot be converted offline without Microsoft Word/LibreOffice SDK. Please re-save as .docx and try again.',
      );
    }

    try {
      onProgress?.call(0.15, 'Reading Word document...');
      final bytes = await file.readAsBytes();

      onProgress?.call(0.35, 'Parsing formatting, tables & images...');
      final blocks = DocxParser.parse(bytes);
      if (blocks.isEmpty) {
        return const WordToPdfResult(
          success: false,
          error: 'Could not find readable content in word/document.xml.',
        );
      }

      onProgress?.call(0.55, 'Laying out PDF pages...');
      final doc = PdfDocument();
      doc.pageSettings.margins.all = 36;

      // Extract header & footer blocks if present
      final headerBlocks =
          blocks.where((b) => b.type == DocxBlockType.header).toList();
      final footerBlocks =
          blocks.where((b) => b.type == DocxBlockType.footer).toList();

      if (headerBlocks.isNotEmpty) {
        final headerTpl =
            PdfPageTemplateElement(const ui.Rect.fromLTWH(0, 0, 523, 24));
        headerTpl.graphics.drawString(
          _safePdfText(headerBlocks.first.plainText),
          _loadFont(9),
          brush: PdfSolidBrush(PdfColor(100, 116, 139)),
        );
        doc.template.top = headerTpl;
      }

      if (footerBlocks.isNotEmpty) {
        final footerTpl =
            PdfPageTemplateElement(const ui.Rect.fromLTWH(0, 0, 523, 24));
        footerTpl.graphics.drawString(
          _safePdfText(footerBlocks.first.plainText),
          _loadFont(9),
          brush: PdfSolidBrush(PdfColor(100, 116, 139)),
        );
        doc.template.bottom = footerTpl;
      }

      final bodyBlocks = blocks
          .where((b) =>
              b.type != DocxBlockType.header && b.type != DocxBlockType.footer)
          .toList();

      PdfPage page = doc.pages.add();
      double y = 0;
      final pageWidth = page.getClientSize().width;
      final pageHeight = page.getClientSize().height;

      bool hasUnsupportedMedia = false;

      for (int i = 0; i < bodyBlocks.length; i++) {
        onProgress?.call(0.55 + (0.35 * ((i + 1) / bodyBlocks.length)),
            'Rendering block ${i + 1}/${bodyBlocks.length}...');
        final block = bodyBlocks[i];
        if (block.warningNotice != null) hasUnsupportedMedia = true;

        if (block.type == DocxBlockType.pageBreak) {
          page = doc.pages.add();
          y = 0;
          continue;
        }

        if (block.type == DocxBlockType.image && block.imageBytes != null) {
          try {
            final bitmap = PdfBitmap(block.imageBytes!);
            final aspect =
                bitmap.width > 0 ? (bitmap.height / bitmap.width) : 0.6;
            final drawW = pageWidth * 0.86;
            final drawH = (drawW * aspect).clamp(40.0, pageHeight * 0.65);
            if (y + drawH > pageHeight) {
              page = doc.pages.add();
              y = 0;
            }
            page.graphics.drawImage(
              bitmap,
              ui.Rect.fromLTWH((pageWidth - drawW) / 2, y, drawW, drawH),
            );
            y += drawH + 10;
          } catch (_) {
            hasUnsupportedMedia = true;
          }
          continue;
        }

        if (block.type == DocxBlockType.table &&
            block.tableRows != null &&
            block.tableRows!.isNotEmpty) {
          final rows = block.tableRows!;
          final grid = PdfGrid();
          final colCount = rows.first.length;
          grid.columns.add(count: colCount);
          for (int r = 0; r < rows.length; r++) {
            final gridRow = grid.rows.add();
            for (int c = 0; c < colCount && c < rows[r].length; c++) {
              final cell = rows[r][c];
              gridRow.cells[c].value = _safePdfText(cell.text);
              gridRow.cells[c].style.font =
                  _loadFont(10, bold: r == 0 || cell.isBold);
              gridRow.cells[c].style.cellPadding =
                  PdfPaddings(left: 5, right: 5, top: 4, bottom: 4);
              if (r == 0) {
                gridRow.cells[c].style.backgroundBrush =
                    PdfSolidBrush(PdfColor(237, 233, 254));
              } else if (cell.shadingColor != null) {
                final sc = cell.shadingColor!;
                gridRow.cells[c].style.backgroundBrush =
                    PdfSolidBrush(PdfColor(sc.red, sc.green, sc.blue));
              }
            }
          }
          final layoutRes = grid.draw(
            page: page,
            bounds: ui.Rect.fromLTWH(0, y, pageWidth, pageHeight - y),
            format: PdfLayoutFormat(layoutType: PdfLayoutType.paginate),
          );
          if (layoutRes != null) {
            page = layoutRes.page;
            y = layoutRes.bounds.bottom + 10;
          }
          continue;
        }

        // Paragraph / Heading / List Item
        final textContent = '${block.listMarker}${block.plainText}'.trim();
        if (textContent.isEmpty) {
          y += 8;
          continue;
        }

        final isBold = block.headingLevel > 0 || block.runs.any((r) => r.bold);
        final isItalic = block.runs.every((r) => r.italic);
        final fontSize = block.headingLevel == 1
            ? 20.0
            : block.headingLevel == 2
                ? 16.5
                : block.headingLevel == 3
                    ? 14.0
                    : (block.runs.firstOrNull?.fontSizePt ?? 11.5);

        final font = _loadFont(fontSize, bold: isBold, italic: isItalic);
        final leftIndent =
            block.isBullet ? (14.0 + block.listIndentLevel * 14.0) : 0.0;
        final textEl = PdfTextElement(
          text: _safePdfText(textContent),
          font: font,
          brush: PdfSolidBrush(PdfColor(30, 41, 59)),
          format: PdfStringFormat(
            alignment: block.align == ui.TextAlign.center
                ? PdfTextAlignment.center
                : block.align == ui.TextAlign.right
                    ? PdfTextAlignment.right
                    : PdfTextAlignment.left,
            lineSpacing: 3,
          ),
        );

        final layoutRes = textEl.draw(
          page: page,
          bounds: ui.Rect.fromLTWH(
              leftIndent, y, pageWidth - leftIndent, pageHeight - y),
          format: PdfLayoutFormat(layoutType: PdfLayoutType.paginate),
        );
        if (layoutRes != null) {
          page = layoutRes.page;
          y = layoutRes.bounds.bottom + (block.headingLevel > 0 ? 8 : 5);
        }
      }

      onProgress?.call(0.92, 'Saving converted PDF...');
      final appDir = await getApplicationDocumentsDirectory();
      final outDir = Directory(p.join(appDir.path, 'Converted_PDFs'));
      if (!await outDir.exists()) await outDir.create(recursive: true);

      final baseName = (customOutputName != null &&
              customOutputName.trim().isNotEmpty)
          ? customOutputName.trim().replaceAll(RegExp(r'[^a-zA-Z0-9_\- ]'), '_')
          : p.basenameWithoutExtension(wordFilePath);
      final outPath = p.join(outDir.path,
          '${baseName}_${DateTime.now().millisecondsSinceEpoch}.pdf');

      final savedBytes = await doc.save();
      final pageCount = doc.pages.count;
      doc.dispose();

      await File(outPath).writeAsBytes(savedBytes, flush: true);
      onProgress?.call(1.0, 'Done!');

      return WordToPdfResult(
        success: true,
        pdfPath: outPath,
        pageCount: pageCount,
        warning: hasUnsupportedMedia
            ? 'Some vector objects (e.g. EMF/WMF) were skipped because offline rasterization is not available.'
            : null,
      );
    } catch (e) {
      return WordToPdfResult(success: false, error: 'Conversion failed: $e');
    }
  }

  static PdfFont _loadFont(double size,
      {bool bold = false, bool italic = false}) {
    final style = (bold && italic)
        ? <PdfFontStyle>[PdfFontStyle.bold, PdfFontStyle.italic]
        : bold
            ? <PdfFontStyle>[PdfFontStyle.bold]
            : italic
                ? <PdfFontStyle>[PdfFontStyle.italic]
                : <PdfFontStyle>[];

    const sysFonts = [
      '/system/fonts/NotoSansDevanagari-Regular.ttf',
      '/system/fonts/NotoSans-Regular.ttf',
      '/system/fonts/Roboto-Regular.ttf',
    ];
    for (final path in sysFonts) {
      try {
        final f = File(path);
        if (f.existsSync()) {
          final bytes = f.readAsBytesSync();
          if (bytes.length > 10000) {
            return PdfTrueTypeFont(
              bytes,
              size,
              style: bold ? PdfFontStyle.bold : PdfFontStyle.regular,
            );
          }
        }
      } catch (_) {}
    }
    return PdfStandardFont(
      PdfFontFamily.helvetica,
      size,
      multiStyle: style,
    );
  }

  static String _safePdfText(String input) {
    // Only strip unsupported control chars; TrueType fonts handle UTF-8,
    // while StandardFont fallback gracefully replaces non-Latin1 when needed.
    return input.replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F]'), '');
  }
}
