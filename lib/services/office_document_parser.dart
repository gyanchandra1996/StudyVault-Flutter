import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

// ==================== SHARED ZIP & XML UTILITIES ====================

class OfficeZipReader {
  OfficeZipReader._();

  static Map<String, Uint8List> readEntries(Uint8List data) {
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

      if (pos + 46 + nameLen > data.length) break;
      final name = utf8
          .decode(data.sublist(pos + 46, pos + 46 + nameLen), allowMalformed: true)
          .replaceAll('\\', '/');
      pos += 46 + nameLen + extraLen + commentLen;

      if (localHeaderOffset + 30 > data.length) continue;
      if (bd.getUint32(localHeaderOffset, Endian.little) != 0x04034b50) continue;
      final lhNameLen = bd.getUint16(localHeaderOffset + 26, Endian.little);
      final lhExtraLen = bd.getUint16(localHeaderOffset + 28, Endian.little);
      final dataStart = localHeaderOffset + 30 + lhNameLen + lhExtraLen;
      final dataEnd = dataStart + compSize;
      if (dataEnd > data.length || dataStart < 0) continue;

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

  static String normalizeZipPath(String baseDir, String target) {
    final cleanTarget = target.replaceAll('\\', '/').trim();
    if (cleanTarget.startsWith('/')) {
      return cleanTarget.substring(1);
    }
    final parts = <String>[];
    if (baseDir.isNotEmpty) {
      parts.addAll(baseDir.split('/').where((s) => s.isNotEmpty));
    }
    for (final seg in cleanTarget.split('/')) {
      if (seg.isEmpty || seg == '.') continue;
      if (seg == '..') {
        if (parts.isNotEmpty) parts.removeLast();
      } else {
        parts.add(seg);
      }
    }
    return parts.join('/');
  }

  static Map<String, String> parseRels(
    Map<String, Uint8List> entries,
    String relsPath,
    String baseDir,
  ) {
    final map = <String, String>{};
    final bytes = entries[relsPath];
    if (bytes == null) return map;
    final xml = utf8.decode(bytes, allowMalformed: true);
    final relRegex = RegExp(r'<Relationship\b([^>]*)/?>', dotAll: true);
    for (final m in relRegex.allMatches(xml)) {
      final attrs = m.group(1) ?? '';
      final id = RegExp(r'\bId="([^"]+)"').firstMatch(attrs)?.group(1);
      final target = RegExp(r'\bTarget="([^"]+)"').firstMatch(attrs)?.group(1);
      final mode = RegExp(r'\bTargetMode="([^"]+)"').firstMatch(attrs)?.group(1);
      if (id != null && target != null && mode != 'External') {
        map[id] = normalizeZipPath(baseDir, target);
      }
    }
    return map;
  }

  static String decodeXmlEntities(String s) {
    return s
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&apos;', "'")
        .replaceAll('&#10;', '\n')
        .replaceAll('&#13;', '')
        .replaceAll('&#9;', '\t');
  }

  static String stripAlternateFallbacks(String xml) {
    return xml.replaceAll(RegExp(r'<mc:Fallback\b[^>]*>.*?</mc:Fallback>', dotAll: true), '');
  }

  static Color? parseHexColor(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    final hex = raw.replaceAll('#', '').trim().toUpperCase();
    if (hex.length == 6) {
      final val = int.tryParse('FF$hex', radix: 16);
      return val != null ? Color(val) : null;
    }
    if (hex.length == 8) {
      // OOXML ARGB
      final val = int.tryParse(hex, radix: 16);
      return val != null ? Color(val) : null;
    }
    return null;
  }

  static bool isDisplayableRasterImage(Uint8List bytes, String path) {
    final lower = path.toLowerCase();
    if (lower.endsWith('.emf') || lower.endsWith('.wmf') || lower.endsWith('.svg')) {
      return false;
    }
    if (bytes.length < 8) return false;
    // PNG, JPEG, GIF, WEBP, BMP
    final isPng = bytes[0] == 0x89 && bytes[1] == 0x50 && bytes[2] == 0x4E && bytes[3] == 0x47;
    final isJpg = bytes[0] == 0xFF && bytes[1] == 0xD8;
    final isGif = bytes[0] == 0x47 && bytes[1] == 0x49 && bytes[2] == 0x46;
    final isBmp = bytes[0] == 0x42 && bytes[1] == 0x4D;
    final isWebp = bytes.length > 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46;
    return isPng || isJpg || isGif || isBmp || isWebp;
  }
}

// ==================== PPTX MODELS & PARSER ====================

class PptxTextSpanData {
  final String text;
  final double fontSizePt;
  final bool bold;
  final bool italic;
  final Color? color;

  const PptxTextSpanData({
    required this.text,
    this.fontSizePt = 14,
    this.bold = false,
    this.italic = false,
    this.color,
  });
}

class PptxParagraphData {
  final List<PptxTextSpanData> spans;
  final TextAlign align;
  final bool isBullet;

  const PptxParagraphData({
    required this.spans,
    this.align = TextAlign.left,
    this.isBullet = false,
  });

  String get plainText => spans.map((s) => s.text).join();
}

enum PptxElementType { textBox, image, table }

class PptxSlideElement {
  final PptxElementType type;
  final double x; // EMU
  final double y; // EMU
  final double w; // EMU
  final double h; // EMU
  final Color? fillColor;
  final Color? borderColor;
  final List<PptxParagraphData> paragraphs;
  final Uint8List? imageBytes;
  final List<List<String>>? tableRows;

  const PptxSlideElement({
    required this.type,
    required this.x,
    required this.y,
    required this.w,
    required this.h,
    this.fillColor,
    this.borderColor,
    this.paragraphs = const [],
    this.imageBytes,
    this.tableRows,
  });
}

class PptxSlideData {
  final int slideNumber;
  final double widthEmu;
  final double heightEmu;
  final Color? backgroundColor;
  final Uint8List? backgroundImage;
  final List<PptxSlideElement> elements;
  final List<Uint8List> allSlideImages;

  const PptxSlideData({
    required this.slideNumber,
    required this.widthEmu,
    required this.heightEmu,
    this.backgroundColor,
    this.backgroundImage,
    required this.elements,
    required this.allSlideImages,
  });

  List<String> get fallbackLines {
    final out = <String>[];
    for (final el in elements) {
      for (final p in el.paragraphs) {
        final t = p.plainText.trim();
        if (t.isNotEmpty) out.add(t);
      }
      if (el.tableRows != null) {
        for (final r in el.tableRows!) {
          final rowStr = r.where((c) => c.trim().isNotEmpty).join(' | ');
          if (rowStr.isNotEmpty) out.add(rowStr);
        }
      }
    }
    return out;
  }
}

class PptxParser {
  PptxParser._();

  static List<PptxSlideData> parse(Uint8List bytes) {
    final entries = OfficeZipReader.readEntries(bytes);
    if (entries.isEmpty) return [];

    // 1. Slide dimensions from ppt/presentation.xml (default 16:9)
    double slideWidth = 12192000;
    double slideHeight = 6858000;
    final presBytes = entries['ppt/presentation.xml'];
    if (presBytes != null) {
      final presXml = utf8.decode(presBytes, allowMalformed: true);
      final szMatch = RegExp(r'<p:sldSz\b([^>]*)/?>').firstMatch(presXml);
      if (szMatch != null) {
        final attrs = szMatch.group(1) ?? '';
        final cx = double.tryParse(RegExp(r'\bcx="(\d+)"').firstMatch(attrs)?.group(1) ?? '');
        final cy = double.tryParse(RegExp(r'\bcy="(\d+)"').firstMatch(attrs)?.group(1) ?? '');
        if (cx != null && cx > 0) slideWidth = cx;
        if (cy != null && cy > 0) slideHeight = cy;
      }
    }

    // 2. Collect slide XMLs ordered by presentation or slide number
    final slideKeys = entries.keys
        .where((k) => RegExp(r'^ppt/slides/slide\d+\.xml$').hasMatch(k))
        .toList();
    slideKeys.sort((a, b) {
      final na = int.tryParse(RegExp(r'(\d+)').firstMatch(a)?.group(1) ?? '0') ?? 0;
      final nb = int.tryParse(RegExp(r'(\d+)').firstMatch(b)?.group(1) ?? '0') ?? 0;
      return na.compareTo(nb);
    });

    final slides = <PptxSlideData>[];

    for (int idx = 0; idx < slideKeys.length; idx++) {
      final slideKey = slideKeys[idx];
      final slideFileName = slideKey.split('/').last;
      final relsPath = 'ppt/slides/_rels/$slideFileName.rels';
      final rels = OfficeZipReader.parseRels(entries, relsPath, 'ppt/slides');

      // Also check layout rels in case images/background come from slideLayout
      final mergedRels = <String, String>{...rels};
      for (final target in rels.values) {
        if (target.startsWith('ppt/slideLayouts/')) {
          final layoutName = target.split('/').last;
          final layoutRels = OfficeZipReader.parseRels(
            entries,
            'ppt/slideLayouts/_rels/$layoutName.rels',
            'ppt/slideLayouts',
          );
          layoutRels.forEach((k, v) => mergedRels.putIfAbsent(k, () => v));
        }
      }

      final rawXml = utf8.decode(entries[slideKey]!, allowMalformed: true);
      final xml = OfficeZipReader.stripAlternateFallbacks(rawXml);

      // Background
      Color? bgColor;
      Uint8List? bgImage;
      final bgMatch = RegExp(r'<p:bg\b[^>]*>(.*?)</p:bg>', dotAll: true).firstMatch(xml);
      if (bgMatch != null) {
        final bgXml = bgMatch.group(1) ?? '';
        final clrHex = RegExp(r'<a:srgbClr\b[^>]*\bval="([0-9A-Fa-f]{6,8})"').firstMatch(bgXml)?.group(1);
        bgColor = OfficeZipReader.parseHexColor(clrHex);
        final blipId = RegExp(r'<a:blip\b[^>]*\br:embed="([^"]+)"').firstMatch(bgXml)?.group(1);
        if (blipId != null) {
          bgImage = _resolveImageBytes(entries, mergedRels[blipId]);
        }
      }

      final elements = <PptxSlideElement>[];
      final collectedImages = <Uint8List>[];
      final seenImagePaths = <String>{};

      // Parse top-level & grouped elements in document order using a unified tag matcher
      final spTreeMatch = RegExp(r'<p:spTree\b[^>]*>(.*)</p:spTree>', dotAll: true).firstMatch(xml);
      final treeXml = spTreeMatch?.group(1) ?? xml;

      // Match <p:pic>...</p:pic>, <p:sp>...</p:sp>, <p:graphicFrame>...</p:graphicFrame>
      final elemRegex = RegExp(
        r'(<p:pic\b[^>]*>.*?</p:pic>|<p:sp\b[^>]*>.*?</p:sp>|<p:graphicFrame\b[^>]*>.*?</p:graphicFrame>)',
        dotAll: true,
      );

      for (final em in elemRegex.allMatches(treeXml)) {
        final block = em.group(1) ?? '';
        if (block.startsWith('<p:pic')) {
          final pic = _parsePicture(block, entries, mergedRels, slideWidth, slideHeight);
          if (pic != null) {
            elements.add(pic);
            if (pic.imageBytes != null) collectedImages.add(pic.imageBytes!);
            final rId = RegExp(r'<a:blip\b[^>]*\br:embed="([^"]+)"').firstMatch(block)?.group(1);
            if (rId != null && mergedRels[rId] != null) seenImagePaths.add(mergedRels[rId]!);
          }
        } else if (block.startsWith('<p:sp')) {
          final sp = _parseShape(block, slideWidth, slideHeight);
          if (sp != null) elements.add(sp);
        } else if (block.startsWith('<p:graphicFrame')) {
          final tbl = _parseTableGraphic(block, slideWidth, slideHeight);
          if (tbl != null) elements.add(tbl);
        }
      }

      // Any remaining raster images in slide rels (e.g. inside SmartArt/diagrams)
      for (final entry in rels.entries) {
        final target = entry.value;
        if (seenImagePaths.contains(target)) continue;
        final img = _resolveImageBytes(entries, target);
        if (img != null) {
          collectedImages.add(img);
        }
      }

      slides.add(
        PptxSlideData(
          slideNumber: idx + 1,
          widthEmu: slideWidth,
          heightEmu: slideHeight,
          backgroundColor: bgColor,
          backgroundImage: bgImage,
          elements: elements,
          allSlideImages: collectedImages,
        ),
      );
    }

    return slides;
  }

  static Uint8List? _resolveImageBytes(Map<String, Uint8List> entries, String? targetPath) {
    if (targetPath == null) return null;
    final bytes = entries[targetPath];
    if (bytes == null) return null;
    if (!OfficeZipReader.isDisplayableRasterImage(bytes, targetPath)) return null;
    return bytes;
  }

  static ({double x, double y, double w, double h}) _extractBounds(
    String xml,
    double slideW,
    double slideH,
  ) {
    final xfrmMatch = RegExp(r'<a:xfrm\b[^>]*>(.*?)</a:xfrm>', dotAll: true).firstMatch(xml) ??
        RegExp(r'<p:xfrm\b[^>]*>(.*?)</p:xfrm>', dotAll: true).firstMatch(xml);
    final inner = xfrmMatch?.group(1) ?? xml;
    final offAttrs = RegExp(r'<a:off\b([^>]*)/?>').firstMatch(inner)?.group(1) ?? '';
    final extAttrs = RegExp(r'<a:ext\b([^>]*)/?>').firstMatch(inner)?.group(1) ?? '';

    final x = double.tryParse(RegExp(r'\bx="(-?\d+)"').firstMatch(offAttrs)?.group(1) ?? '') ?? 0;
    final y = double.tryParse(RegExp(r'\by="(-?\d+)"').firstMatch(offAttrs)?.group(1) ?? '') ?? 0;
    final w = double.tryParse(RegExp(r'\bcx="(\d+)"').firstMatch(extAttrs)?.group(1) ?? '') ?? slideW * 0.6;
    final h = double.tryParse(RegExp(r'\bcy="(\d+)"').firstMatch(extAttrs)?.group(1) ?? '') ?? slideH * 0.25;
    return (
      x: x.clamp(0.0, slideW),
      y: y.clamp(0.0, slideH),
      w: w.clamp(1.0, slideW),
      h: h.clamp(1.0, slideH),
    );
  }

  static PptxSlideElement? _parsePicture(
    String picXml,
    Map<String, Uint8List> entries,
    Map<String, String> rels,
    double slideW,
    double slideH,
  ) {
    final rId = RegExp(r'<a:blip\b[^>]*\br:embed="([^"]+)"').firstMatch(picXml)?.group(1) ??
        RegExp(r'<a:blip\b[^>]*\br:link="([^"]+)"').firstMatch(picXml)?.group(1);
    if (rId == null) return null;
    final imgBytes = _resolveImageBytes(entries, rels[rId]);
    if (imgBytes == null) return null;

    final spPr = RegExp(r'<p:spPr\b[^>]*>(.*?)</p:spPr>', dotAll: true).firstMatch(picXml)?.group(1) ?? picXml;
    final b = _extractBounds(spPr, slideW, slideH);

    return PptxSlideElement(
      type: PptxElementType.image,
      x: b.x,
      y: b.y,
      w: b.w,
      h: b.h,
      imageBytes: imgBytes,
    );
  }

  static PptxSlideElement? _parseShape(String spXml, double slideW, double slideH) {
    final spPr = RegExp(r'<p:spPr\b[^>]*>(.*?)</p:spPr>', dotAll: true).firstMatch(spXml)?.group(1) ?? '';
    final b = _extractBounds(spPr, slideW, slideH);

    // Fill color (ignore gradient/none unless direct solidFill in spPr)
    Color? fillColor;
    final spPrNoLn = spPr.replaceAll(RegExp(r'<a:ln\b[^>]*>.*?</a:ln>', dotAll: true), '');
    final fillMatch = RegExp(r'<a:solidFill\b[^>]*>(.*?)</a:solidFill>', dotAll: true).firstMatch(spPrNoLn);
    if (fillMatch != null) {
      final hex = RegExp(r'<a:srgbClr\b[^>]*\bval="([0-9A-Fa-f]{6,8})"')
          .firstMatch(fillMatch.group(1) ?? '')
          ?.group(1);
      fillColor = OfficeZipReader.parseHexColor(hex);
    }

    // Border color
    Color? borderColor;
    final lnMatch = RegExp(r'<a:ln\b[^>]*>(.*?)</a:ln>', dotAll: true).firstMatch(spPr);
    if (lnMatch != null) {
      final hex = RegExp(r'<a:srgbClr\b[^>]*\bval="([0-9A-Fa-f]{6,8})"')
          .firstMatch(lnMatch.group(1) ?? '')
          ?.group(1);
      borderColor = OfficeZipReader.parseHexColor(hex);
    }

    final txBody = RegExp(r'<p:txBody\b[^>]*>(.*?)</p:txBody>', dotAll: true).firstMatch(spXml)?.group(1) ?? '';
    final paragraphs = _parseParagraphs(txBody);
    final hasText = paragraphs.any((p) => p.plainText.trim().isNotEmpty);

    if (!hasText && fillColor == null && borderColor == null) return null;

    return PptxSlideElement(
      type: PptxElementType.textBox,
      x: b.x,
      y: b.y,
      w: b.w,
      h: b.h,
      fillColor: fillColor,
      borderColor: borderColor,
      paragraphs: paragraphs,
    );
  }

  static PptxSlideElement? _parseTableGraphic(String gfXml, double slideW, double slideH) {
    final tblXml = RegExp(r'<a:tbl\b[^>]*>(.*?)</a:tbl>', dotAll: true).firstMatch(gfXml)?.group(1);
    if (tblXml == null) return null;
    final b = _extractBounds(gfXml, slideW, slideH);

    final rows = <List<String>>[];
    for (final tr in RegExp(r'<a:tr\b[^>]*>(.*?)</a:tr>', dotAll: true).allMatches(tblXml)) {
      final cells = <String>[];
      for (final tc in RegExp(r'<a:tc\b[^>]*>(.*?)</a:tc>', dotAll: true).allMatches(tr.group(1) ?? '')) {
        final paras = _parseParagraphs(tc.group(1) ?? '');
        cells.add(paras.map((p) => p.plainText.trim()).where((s) => s.isNotEmpty).join('\n'));
      }
      if (cells.isNotEmpty) rows.add(cells);
    }
    if (rows.isEmpty) return null;

    return PptxSlideElement(
      type: PptxElementType.table,
      x: b.x,
      y: b.y,
      w: b.w,
      h: b.h,
      tableRows: rows,
    );
  }

  static List<PptxParagraphData> _parseParagraphs(String bodyXml) {
    final paragraphs = <PptxParagraphData>[];
    final pRegex = RegExp(r'<a:p\b[^>]*>(.*?)</a:p>', dotAll: true);
    final rRegex = RegExp(r'(<a:r\b[^>]*>.*?</a:r>|<a:br\b[^>]*/?>)', dotAll: true);

    for (final pm in pRegex.allMatches(bodyXml)) {
      final pXml = pm.group(1) ?? '';
      final pPr = RegExp(r'<a:pPr\b([^>]*)>(.*?)</a:pPr>', dotAll: true).firstMatch(pXml);
      final pPrAttrs = pPr?.group(1) ??
          RegExp(r'<a:pPr\b([^>]*)/>').firstMatch(pXml)?.group(1) ??
          '';
      final pPrInner = pPr?.group(2) ?? '';

      TextAlign align = TextAlign.left;
      final algn = RegExp(r'\balgn="([^"]+)"').firstMatch(pPrAttrs)?.group(1);
      if (algn == 'ctr') align = TextAlign.center;
      if (algn == 'r') align = TextAlign.right;
      if (algn == 'just') align = TextAlign.justify;

      final bool isBullet = pPrInner.contains('<a:buChar') || pPrInner.contains('<a:buAutoNum');

      final spans = <PptxTextSpanData>[];
      for (final rm in rRegex.allMatches(pXml)) {
        final token = rm.group(1) ?? '';
        if (token.startsWith('<a:br')) {
          spans.add(const PptxTextSpanData(text: '\n'));
          continue;
        }
        final rPrMatch = RegExp(r'<a:rPr\b([^>]*)(?:>(.*?)</a:rPr>|/?>)', dotAll: true).firstMatch(token);
        final rPrAttrs = rPrMatch?.group(1) ?? '';
        final rPrInner = rPrMatch?.group(2) ?? '';

        final szRaw = int.tryParse(RegExp(r'\bsz="(\d+)"').firstMatch(rPrAttrs)?.group(1) ?? '');
        final fontSize = szRaw != null ? (szRaw / 100.0).clamp(8.0, 64.0) : 14.0;
        final bold = RegExp(r'\bb="1"').hasMatch(rPrAttrs);
        final italic = RegExp(r'\bi="1"').hasMatch(rPrAttrs);

        Color? color;
        final clrHex = RegExp(r'<a:srgbClr\b[^>]*\bval="([0-9A-Fa-f]{6,8})"')
            .firstMatch(rPrInner)
            ?.group(1);
        color = OfficeZipReader.parseHexColor(clrHex);

        final tMatch = RegExp(r'<a:t\b[^>]*>(.*?)</a:t>', dotAll: true).firstMatch(token);
        final text = OfficeZipReader.decodeXmlEntities(tMatch?.group(1) ?? '');
        if (text.isNotEmpty) {
          spans.add(PptxTextSpanData(
            text: text,
            fontSizePt: fontSize,
            bold: bold,
            italic: italic,
            color: color,
          ));
        }
      }

      if (spans.isNotEmpty) {
        paragraphs.add(PptxParagraphData(spans: spans, align: align, isBullet: isBullet));
      }
    }

    return paragraphs;
  }
}

// ==================== DOCX MODELS & PARSER ====================

class DocxRunData {
  final String text;
  final bool bold;
  final bool italic;
  final bool underline;
  final double? fontSizePt;
  final Color? color;

  const DocxRunData({
    required this.text,
    this.bold = false,
    this.italic = false,
    this.underline = false,
    this.fontSizePt,
    this.color,
  });
}

enum DocxBlockType { paragraph, image, table }

class DocxBlock {
  final DocxBlockType type;
  final List<DocxRunData> runs;
  final int headingLevel; // 0 = normal, 1..4 = H1..H4
  final bool isBullet;
  final TextAlign align;
  final Uint8List? imageBytes;
  final List<List<DocxTableCell>>? tableRows;

  const DocxBlock({
    required this.type,
    this.runs = const [],
    this.headingLevel = 0,
    this.isBullet = false,
    this.align = TextAlign.left,
    this.imageBytes,
    this.tableRows,
  });
}

class DocxTableCell {
  final String text;
  final bool isBold;
  final Color? shadingColor;

  const DocxTableCell({
    required this.text,
    this.isBold = false,
    this.shadingColor,
  });
}

class DocxParser {
  DocxParser._();

  static List<DocxBlock> parse(Uint8List bytes) {
    final entries = OfficeZipReader.readEntries(bytes);
    final docBytes = entries['word/document.xml'];
    if (docBytes == null) return [];

    final rels = OfficeZipReader.parseRels(entries, 'word/_rels/document.xml.rels', 'word');
    final rawXml = utf8.decode(docBytes, allowMalformed: true);
    final xml = OfficeZipReader.stripAlternateFallbacks(rawXml);

    final bodyXml = RegExp(r'<w:body\b[^>]*>(.*)</w:body>', dotAll: true).firstMatch(xml)?.group(1) ?? xml;

    // Match top-level paragraphs and tables without nesting table paragraphs twice:
    // Walk <w:tbl>...</w:tbl> and <w:p>...</w:p> sequentially using index cursor.
    final blocks = <DocxBlock>[];
    int cursor = 0;
    final topRegex = RegExp(r'<(w:tbl|w:p)\b', dotAll: true);

    while (cursor < bodyXml.length) {
      final m = topRegex.firstMatch(bodyXml.substring(cursor));
      if (m == null) break;
      final tagStart = cursor + m.start;
      final tagName = m.group(1)!;
      final closeTag = '</$tagName>';
      final endIdx = _findMatchingClose(bodyXml, tagStart, tagName, closeTag);
      if (endIdx == -1) break;

      final elementXml = bodyXml.substring(tagStart, endIdx + closeTag.length);
      cursor = endIdx + closeTag.length;

      if (tagName == 'w:tbl') {
        final tbl = _parseTable(elementXml);
        if (tbl != null) blocks.add(tbl);
      } else {
        blocks.addAll(_parseParagraphBlocks(elementXml, entries, rels));
      }
    }

    return blocks;
  }

  static int _findMatchingClose(String xml, int start, String tagName, String closeTag) {
    final openPattern = RegExp('<$tagName(?:\\s|>|/>)');
    int depth = 0;
    int pos = start;
    while (pos < xml.length) {
      final nextOpen = xml.indexOf('<$tagName', pos);
      final nextClose = xml.indexOf(closeTag, pos);
      if (nextClose == -1) return -1;
      if (nextOpen != -1 && nextOpen < nextClose) {
        final openMatch = openPattern.matchAsPrefix(xml, nextOpen);
        if (openMatch != null) {
          // Check self-closing
          final gt = xml.indexOf('>', nextOpen);
          if (gt != -1 && gt > 0 && xml[gt - 1] == '/') {
            pos = gt + 1;
            continue;
          }
          depth++;
          pos = nextOpen + tagName.length + 1;
          continue;
        }
        pos = nextOpen + 1;
      } else {
        depth--;
        if (depth <= 0) return nextClose;
        pos = nextClose + closeTag.length;
      }
    }
    return -1;
  }

  static List<DocxBlock> _parseParagraphBlocks(
    String pXml,
    Map<String, Uint8List> entries,
    Map<String, String> rels,
  ) {
    final result = <DocxBlock>[];

    // Check inline images inside <w:p>
    final imgMatches = RegExp(
      r'(?:<a:blip\b[^>]*\br:embed="([^"]+)"|<v:imagedata\b[^>]*\br:id="([^"]+)")',
      dotAll: true,
    ).allMatches(pXml);
    for (final im in imgMatches) {
      final rId = im.group(1) ?? im.group(2);
      if (rId != null) {
        final target = rels[rId];
        if (target != null) {
          final imgBytes = entries[target];
          if (imgBytes != null && OfficeZipReader.isDisplayableRasterImage(imgBytes, target)) {
            result.add(DocxBlock(type: DocxBlockType.image, imageBytes: imgBytes));
          }
        }
      }
    }

    final pPr = RegExp(r'<w:pPr\b[^>]*>(.*?)</w:pPr>', dotAll: true).firstMatch(pXml)?.group(1) ?? '';
    final pStyle = RegExp(r'<w:pStyle\b[^>]*\bw:val="([^"]+)"').firstMatch(pPr)?.group(1) ?? '';
    int heading = 0;
    final lowerStyle = pStyle.toLowerCase();
    if (lowerStyle == 'title' || lowerStyle == 'heading1' || lowerStyle == '1') {
      heading = 1;
    } else if (lowerStyle == 'subtitle' || lowerStyle == 'heading2' || lowerStyle == '2') {
      heading = 2;
    } else if (lowerStyle == 'heading3' || lowerStyle == '3') {
      heading = 3;
    } else if (lowerStyle == 'heading4' || lowerStyle == '4') {
      heading = 4;
    }

    final bool isBullet = pPr.contains('<w:numPr');
    TextAlign align = TextAlign.left;
    final jc = RegExp(r'<w:jc\b[^>]*\bw:val="([^"]+)"').firstMatch(pPr)?.group(1);
    if (jc == 'center') align = TextAlign.center;
    if (jc == 'right') align = TextAlign.right;
    if (jc == 'both') align = TextAlign.justify;

    final runs = <DocxRunData>[];
    for (final rm in RegExp(r'<w:r\b[^>]*>(.*?)</w:r>', dotAll: true).allMatches(pXml)) {
      final rXml = rm.group(1) ?? '';
      final rPr = RegExp(r'<w:rPr\b[^>]*>(.*?)</w:rPr>', dotAll: true).firstMatch(rXml)?.group(1) ?? '';
      final bold = rPr.contains('<w:b') && !rPr.contains('w:val="0"') && !rPr.contains('w:val="false"');
      final italic = rPr.contains('<w:i') && !rPr.contains('w:val="0"') && !rPr.contains('w:val="false"');
      final underline = rPr.contains('<w:u ') && !rPr.contains('w:val="none"');
      final szVal = int.tryParse(RegExp(r'<w:sz\b[^>]*\bw:val="(\d+)"').firstMatch(rPr)?.group(1) ?? '');
      final fontSize = szVal != null ? (szVal / 2.0).clamp(9.0, 36.0) : null;
      final clrHex = RegExp(r'<w:color\b[^>]*\bw:val="([0-9A-Fa-f]{6})"').firstMatch(rPr)?.group(1);
      final color = OfficeZipReader.parseHexColor(clrHex);

      final buf = StringBuffer();
      for (final token in RegExp(r'(<w:t\b[^>]*>.*?</w:t>|<w:tab\b[^>]*/?>|<w:br\b[^>]*/?>)', dotAll: true)
          .allMatches(rXml)) {
        final part = token.group(1) ?? '';
        if (part.startsWith('<w:tab')) {
          buf.write('    ');
        } else if (part.startsWith('<w:br')) {
          buf.write('\n');
        } else {
          final inner = RegExp(r'<w:t\b[^>]*>(.*?)</w:t>', dotAll: true).firstMatch(part)?.group(1) ?? '';
          buf.write(OfficeZipReader.decodeXmlEntities(inner));
        }
      }
      final txt = buf.toString();
      if (txt.isNotEmpty) {
        runs.add(DocxRunData(
          text: txt,
          bold: bold,
          italic: italic,
          underline: underline,
          fontSizePt: fontSize,
          color: color,
        ));
      }
    }

    if (runs.isNotEmpty) {
      result.add(DocxBlock(
        type: DocxBlockType.paragraph,
        runs: runs,
        headingLevel: heading,
        isBullet: isBullet,
        align: align,
      ));
    }
    return result;
  }

  static DocxBlock? _parseTable(String tblXml) {
    final rows = <List<DocxTableCell>>[];
    int maxCols = 0;
    for (final tr in RegExp(r'<w:tr\b[^>]*>(.*?)</w:tr>', dotAll: true).allMatches(tblXml)) {
      final cells = <DocxTableCell>[];
      for (final tc in RegExp(r'<w:tc\b[^>]*>(.*?)</w:tc>', dotAll: true).allMatches(tr.group(1) ?? '')) {
        final tcXml = tc.group(1) ?? '';
        final shdHex = RegExp(r'<w:shd\b[^>]*\bw:fill="([0-9A-Fa-f]{6})"').firstMatch(tcXml)?.group(1);
        final shading = (shdHex != null && shdHex.toUpperCase() != 'AUTO')
            ? OfficeZipReader.parseHexColor(shdHex)
            : null;
        final isBold = tcXml.contains('<w:b/') || tcXml.contains('<w:b ');

        final paras = <String>[];
        for (final pm in RegExp(r'<w:p\b[^>]*>(.*?)</w:p>', dotAll: true).allMatches(tcXml)) {
          final buf = StringBuffer();
          for (final tm in RegExp(r'<w:t\b[^>]*>(.*?)</w:t>', dotAll: true).allMatches(pm.group(1) ?? '')) {
            buf.write(OfficeZipReader.decodeXmlEntities(tm.group(1) ?? ''));
          }
          final line = buf.toString().trim();
          if (line.isNotEmpty) paras.add(line);
        }
        cells.add(DocxTableCell(
          text: paras.join('\n'),
          isBold: isBold,
          shadingColor: shading,
        ));
      }
      if (cells.isNotEmpty) {
        if (cells.length > maxCols) maxCols = cells.length;
        rows.add(cells);
      }
    }
    if (rows.isEmpty || maxCols == 0) return null;

    final normalized = rows
        .map((r) => r.length < maxCols
            ? [...r, ...List.generate(maxCols - r.length, (_) => const DocxTableCell(text: ''))]
            : r)
        .toList();

    return DocxBlock(type: DocxBlockType.table, tableRows: normalized);
  }
}

// ==================== XLSX MODELS & PARSER ====================

class XlsxCellStyle {
  final bool bold;
  final Color? fillColor;
  final Color? textColor;
  final bool isDateFormat;

  const XlsxCellStyle({
    this.bold = false,
    this.fillColor,
    this.textColor,
    this.isDateFormat = false,
  });
}

class XlsxCellData {
  final String value;
  final XlsxCellStyle style;

  const XlsxCellData({
    required this.value,
    this.style = const XlsxCellStyle(),
  });
}

class XlsxSheetData {
  final String name;
  final List<List<XlsxCellData>> rows;

  const XlsxSheetData({
    required this.name,
    required this.rows,
  });
}

class XlsxParser {
  XlsxParser._();

  static const Set<int> _builtInDateFormatIds = {
    14, 15, 16, 17, 18, 19, 20, 21, 22, 45, 46, 47,
  };

  static int _colRefToIndex(String ref) {
    final letters = RegExp(r'^[A-Za-z]+').firstMatch(ref)?.group(0)?.toUpperCase() ?? 'A';
    int idx = 0;
    for (int i = 0; i < letters.length; i++) {
      idx = idx * 26 + (letters.codeUnitAt(i) - 64);
    }
    return (idx - 1).clamp(0, 200);
  }

  static String columnLabel(int index) {
    int n = index + 1;
    final sb = StringBuffer();
    while (n > 0) {
      final rem = (n - 1) % 26;
      sb.writeCharCode(65 + rem);
      n = (n - 1) ~/ 26;
    }
    return sb.toString().split('').reversed.join();
  }

  static String _formatExcelDate(double serial) {
    if (serial < 1 || serial > 2958465) return serial.toString();
    final days = serial.floor();
    // Excel epoch (1899-12-30 accounts for the 1900 leap-year bug)
    final dt = DateTime(1899, 12, 30).add(Duration(days: days));
    return DateFormat('dd MMM yyyy').format(dt);
  }

  static List<XlsxCellStyle> _parseCellStyles(Map<String, Uint8List> entries) {
    final stylesBytes = entries['xl/styles.xml'];
    if (stylesBytes == null) return [];
    final xml = utf8.decode(stylesBytes, allowMalformed: true);

    // Custom numFmts
    final customDateFmtIds = <int>{};
    for (final m in RegExp(r'<numFmt\b([^>]*)/?>').allMatches(xml)) {
      final attrs = m.group(1) ?? '';
      final id = int.tryParse(RegExp(r'numFmtId="(\d+)"').firstMatch(attrs)?.group(1) ?? '');
      final code = (RegExp(r'formatCode="([^"]+)"').firstMatch(attrs)?.group(1) ?? '').toLowerCase();
      if (id != null && (code.contains('yy') || code.contains('dd') || code.contains('mmm'))) {
        customDateFmtIds.add(id);
      }
    }

    // Fonts
    final fonts = <({bool bold, Color? color})>[];
    final fontsBlock = RegExp(r'<fonts\b[^>]*>(.*?)</fonts>', dotAll: true).firstMatch(xml)?.group(1) ?? '';
    for (final fm in RegExp(r'<font\b[^>]*>(.*?)</font>', dotAll: true).allMatches(fontsBlock)) {
      final fXml = fm.group(1) ?? '';
      final bold = fXml.contains('<b/>') || fXml.contains('<b ');
      final rgb = RegExp(r'<color\b[^>]*\brgb="([0-9A-Fa-f]{6,8})"').firstMatch(fXml)?.group(1);
      fonts.add((bold: bold, color: OfficeZipReader.parseHexColor(rgb)));
    }

    // Fills
    final fills = <Color?>[];
    final fillsBlock = RegExp(r'<fills\b[^>]*>(.*?)</fills>', dotAll: true).firstMatch(xml)?.group(1) ?? '';
    for (final fm in RegExp(r'<fill\b[^>]*>(.*?)</fill>', dotAll: true).allMatches(fillsBlock)) {
      final fXml = fm.group(1) ?? '';
      if (fXml.contains('patternType="none"') || fXml.contains('patternType="gray125"')) {
        fills.add(null);
      } else {
        final rgb = RegExp(r'<fgColor\b[^>]*\brgb="([0-9A-Fa-f]{6,8})"').firstMatch(fXml)?.group(1);
        fills.add(OfficeZipReader.parseHexColor(rgb));
      }
    }

    // cellXfs
    final result = <XlsxCellStyle>[];
    final xfsBlock = RegExp(r'<cellXfs\b[^>]*>(.*?)</cellXfs>', dotAll: true).firstMatch(xml)?.group(1) ?? '';
    for (final xm in RegExp(r'<xf\b([^>]*)(?:>.*?</xf>|/?>)', dotAll: true).allMatches(xfsBlock)) {
      final attrs = xm.group(1) ?? '';
      final numFmtId = int.tryParse(RegExp(r'numFmtId="(\d+)"').firstMatch(attrs)?.group(1) ?? '') ?? 0;
      final fontId = int.tryParse(RegExp(r'fontId="(\d+)"').firstMatch(attrs)?.group(1) ?? '') ?? 0;
      final fillId = int.tryParse(RegExp(r'fillId="(\d+)"').firstMatch(attrs)?.group(1) ?? '') ?? 0;

      final f = fontId < fonts.length ? fonts[fontId] : (bold: false, color: null);
      final fill = fillId < fills.length ? fills[fillId] : null;
      final isDate = _builtInDateFormatIds.contains(numFmtId) || customDateFmtIds.contains(numFmtId);

      result.add(XlsxCellStyle(
        bold: f.bold,
        textColor: f.color,
        fillColor: fill,
        isDateFormat: isDate,
      ));
    }

    return result;
  }

  static Map<String, XlsxSheetData> parse(Uint8List bytes) {
    final entries = OfficeZipReader.readEntries(bytes);
    if (entries.isEmpty) return {};

    // 1. Shared strings
    final sharedStrings = <String>[];
    final ssBytes = entries['xl/sharedStrings.xml'];
    if (ssBytes != null) {
      final ssXml = utf8.decode(ssBytes, allowMalformed: true);
      final siRegex = RegExp(r'<si\b[^>]*>(.*?)</si>', dotAll: true);
      final tRegex = RegExp(r'<t\b[^>]*>(.*?)</t>', dotAll: true);
      for (final m in siRegex.allMatches(ssXml)) {
        final inner = m.group(1) ?? '';
        final buf = StringBuffer();
        for (final tm in tRegex.allMatches(inner)) {
          buf.write(OfficeZipReader.decodeXmlEntities(tm.group(1) ?? ''));
        }
        sharedStrings.add(buf.toString());
      }
    }

    // 2. Styles
    final styles = _parseCellStyles(entries);

    // 3. Workbook sheet names mapped via xl/_rels/workbook.xml.rels
    final wbRels = OfficeZipReader.parseRels(entries, 'xl/_rels/workbook.xml.rels', 'xl');
    final orderedSheets = <({String name, String path})>[];
    final wbBytes = entries['xl/workbook.xml'];
    if (wbBytes != null) {
      final wbXml = utf8.decode(wbBytes, allowMalformed: true);
      for (final m in RegExp(r'<sheet\b([^>]*)/?>').allMatches(wbXml)) {
        final attrs = m.group(1) ?? '';
        final name = OfficeZipReader.decodeXmlEntities(
          RegExp(r'\bname="([^"]*)"').firstMatch(attrs)?.group(1) ?? 'Sheet',
        );
        final rId = RegExp(r'\br:id="([^"]+)"').firstMatch(attrs)?.group(1);
        final target = rId != null ? wbRels[rId] : null;
        if (target != null && entries.containsKey(target)) {
          orderedSheets.add((name: name, path: target));
        }
      }
    }

    if (orderedSheets.isEmpty) {
      final sheetKeys = entries.keys
          .where((k) => RegExp(r'^xl/worksheets/sheet\d+\.xml$').hasMatch(k))
          .toList();
      sheetKeys.sort((a, b) {
        final na = int.tryParse(RegExp(r'(\d+)').firstMatch(a)?.group(1) ?? '0') ?? 0;
        final nb = int.tryParse(RegExp(r'(\d+)').firstMatch(b)?.group(1) ?? '0') ?? 0;
        return na.compareTo(nb);
      });
      for (int i = 0; i < sheetKeys.length; i++) {
        orderedSheets.add((name: 'Sheet ${i + 1}', path: sheetKeys[i]));
      }
    }

    final sheets = <String, XlsxSheetData>{};
    final rowRegex = RegExp(r'<row\b[^>]*>(.*?)</row>', dotAll: true);
    final cellRegex = RegExp(r'<c\b([^>]*)(?:>(.*?)</c>|/>)', dotAll: true);
    final valRegex = RegExp(r'<v\b[^>]*>(.*?)</v>', dotAll: true);
    final inlineRegex = RegExp(r'<t\b[^>]*>(.*?)</t>', dotAll: true);

    for (final sInfo in orderedSheets) {
      final rawBytes = entries[sInfo.path];
      if (rawBytes == null) continue;
      final xml = utf8.decode(rawBytes, allowMalformed: true);
      final rows = <List<XlsxCellData>>[];
      int maxCols = 0;

      for (final rm in rowRegex.allMatches(xml)) {
        final rowXml = rm.group(1) ?? '';
        final rowMap = <int, XlsxCellData>{};
        int fallbackCol = 0;

        for (final cm in cellRegex.allMatches(rowXml)) {
          final attrs = cm.group(1) ?? '';
          final body = cm.group(2) ?? '';
          final rAttr = RegExp(r'\br="([A-Za-z]+\d+)"').firstMatch(attrs)?.group(1);
          final tAttr = RegExp(r'\bt="([^"]+)"').firstMatch(attrs)?.group(1) ?? '';
          final sAttr = int.tryParse(RegExp(r'\bs="(\d+)"').firstMatch(attrs)?.group(1) ?? '');

          final colIdx = rAttr != null ? _colRefToIndex(rAttr) : fallbackCol;
          fallbackCol = colIdx + 1;

          final style = (sAttr != null && sAttr >= 0 && sAttr < styles.length)
              ? styles[sAttr]
              : const XlsxCellStyle();

          String cellVal = '';
          if (tAttr == 'inlineStr') {
            final buf = StringBuffer();
            for (final im in inlineRegex.allMatches(body)) {
              buf.write(OfficeZipReader.decodeXmlEntities(im.group(1) ?? ''));
            }
            cellVal = buf.toString();
          } else {
            final rawV = valRegex.firstMatch(body)?.group(1) ?? '';
            if (tAttr == 's') {
              final idx = int.tryParse(rawV);
              if (idx != null && idx >= 0 && idx < sharedStrings.length) {
                cellVal = sharedStrings[idx];
              }
            } else if (tAttr == 'b') {
              cellVal = rawV == '1' ? 'TRUE' : 'FALSE';
            } else {
              cellVal = OfficeZipReader.decodeXmlEntities(rawV);
              if (style.isDateFormat && cellVal.isNotEmpty) {
                final numVal = double.tryParse(cellVal);
                if (numVal != null) {
                  cellVal = _formatExcelDate(numVal);
                }
              }
            }
          }

          rowMap[colIdx] = XlsxCellData(value: cellVal, style: style);
          if (colIdx + 1 > maxCols) maxCols = colIdx + 1;
        }

        if (rowMap.isNotEmpty) {
          final rowList = List<XlsxCellData>.generate(
            maxCols,
            (c) => rowMap[c] ?? const XlsxCellData(value: ''),
          );
          rows.add(rowList);
        }
      }

      final normalized = rows
          .map((r) => r.length < maxCols
              ? [...r, ...List.generate(maxCols - r.length, (_) => const XlsxCellData(value: ''))]
              : r)
          .toList();

      if (normalized.isNotEmpty) {
        sheets[sInfo.name] = XlsxSheetData(name: sInfo.name, rows: normalized);
      }
    }

    return sheets;
  }
}
