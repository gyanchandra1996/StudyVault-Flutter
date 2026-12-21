import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:xml/xml.dart';

// ==================== SHARED ZIP, XML & THEME UTILITIES ====================

class OfficeZipReader {
  OfficeZipReader._();

  static Map<String, Uint8List> readEntries(Uint8List data) {
    final result = <String, Uint8List>{};
    try {
      final archive = ZipDecoder().decodeBytes(data);
      for (final file in archive) {
        if (!file.isFile) continue;
        final name = file.name.replaceAll('\\', '/');
        final content = file.content;
        if (content is List<int>) {
          result[name] =
              content is Uint8List ? content : Uint8List.fromList(content);
        }
      }
      if (result.isNotEmpty) return result;
    } catch (_) {}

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
          .decode(data.sublist(pos + 46, pos + 46 + nameLen),
              allowMalformed: true)
          .replaceAll('\\', '/');
      pos += 46 + nameLen + extraLen + commentLen;

      if (localHeaderOffset + 30 > data.length) continue;
      if (bd.getUint32(localHeaderOffset, Endian.little) != 0x04034b50) {
        continue;
      }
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
          final inflated = Inflate(compressed).getBytes();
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
      final mode =
          RegExp(r'\bTargetMode="([^"]+)"').firstMatch(attrs)?.group(1);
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
    return xml.replaceAll(
        RegExp(r'<mc:Fallback\b[^>]*>.*?</mc:Fallback>', dotAll: true), '');
  }

  static Color? parseHexColor(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    final hex = raw.replaceAll('#', '').trim().toUpperCase();
    if (hex.length == 6) {
      final val = int.tryParse('FF$hex', radix: 16);
      return val != null ? Color(val) : null;
    }
    if (hex.length == 8) {
      final val = int.tryParse(hex, radix: 16);
      return val != null ? Color(val) : null;
    }
    return null;
  }

  static Map<String, Color> parseThemeColors(
      Map<String, Uint8List> entries, String themePath) {
    final map = <String, Color>{
      'dk1': const Color(0xFF000000),
      'lt1': const Color(0xFFFFFFFF),
      'dk2': const Color(0xFF1F2937),
      'lt2': const Color(0xFFF3F4F6),
      'accent1': const Color(0xFF4F46E5),
      'accent2': const Color(0xFFEA580C),
      'accent3': const Color(0xFF059669),
      'accent4': const Color(0xFFF59E0B),
      'accent5': const Color(0xFF0EA5E9),
      'accent6': const Color(0xFF7C3AED),
    };
    final bytes = entries[themePath];
    if (bytes == null) return map;
    final xml = utf8.decode(bytes, allowMalformed: true);
    final clrScheme =
        RegExp(r'<a:clrScheme\b[^>]*>(.*?)</a:clrScheme>', dotAll: true)
            .firstMatch(xml)
            ?.group(1);
    if (clrScheme == null) return map;

    for (final slot in [
      'dk1',
      'lt1',
      'dk2',
      'lt2',
      'accent1',
      'accent2',
      'accent3',
      'accent4',
      'accent5',
      'accent6',
      'hlink',
      'folHlink',
    ]) {
      final slotXml = RegExp('<a:$slot\\b[^>]*>(.*?)</a:$slot>', dotAll: true)
          .firstMatch(clrScheme)
          ?.group(1);
      if (slotXml == null) continue;
      final srgb = RegExp(r'<a:srgbClr\b[^>]*\bval="([0-9A-Fa-f]{6,8})"')
          .firstMatch(slotXml)
          ?.group(1);
      final sys = RegExp(r'<a:sysClr\b[^>]*\blastClr="([0-9A-Fa-f]{6,8})"')
          .firstMatch(slotXml)
          ?.group(1);
      final parsed = parseHexColor(srgb ?? sys);
      if (parsed != null) map[slot] = parsed;
    }
    map['bg1'] = map['lt1']!;
    map['tx1'] = map['dk1']!;
    map['bg2'] = map['lt2']!;
    map['tx2'] = map['dk2']!;
    return map;
  }

  static Color? resolveOoxmlColor(
    String xmlSnippet, {
    required Map<String, Color> themeColors,
    Map<String, String> clrMap = const {},
  }) {
    // 1. Direct srgbClr
    final srgbMatch = RegExp(
      r'<a:srgbClr\b[^>]*\bval="([0-9A-Fa-f]{6,8})"(?:>(.*?)</a:srgbClr>|/?>)',
      dotAll: true,
    ).firstMatch(xmlSnippet);
    if (srgbMatch != null) {
      final base = parseHexColor(srgbMatch.group(1));
      if (base != null) {
        return _applyColorTransforms(base, srgbMatch.group(2) ?? '');
      }
    }

    // 2. Theme schemeClr
    final schemeMatch = RegExp(
      r'<a:schemeClr\b[^>]*\bval="([^"]+)"(?:>(.*?)</a:schemeClr>|/?>)',
      dotAll: true,
    ).firstMatch(xmlSnippet);
    if (schemeMatch != null) {
      final rawName = schemeMatch.group(1) ?? '';
      final mappedName = clrMap[rawName] ?? rawName;
      final base = themeColors[mappedName] ?? themeColors[rawName];
      if (base != null) {
        return _applyColorTransforms(base, schemeMatch.group(2) ?? '');
      }
    }

    // 3. Preset or sysClr
    final sysMatch = RegExp(r'<a:sysClr\b[^>]*\blastClr="([0-9A-Fa-f]{6,8})"')
        .firstMatch(xmlSnippet);
    if (sysMatch != null) return parseHexColor(sysMatch.group(1));

    final prstMatch =
        RegExp(r'<a:prstClr\b[^>]*\bval="([^"]+)"').firstMatch(xmlSnippet);
    if (prstMatch != null) {
      switch (prstMatch.group(1)?.toLowerCase()) {
        case 'white':
          return Colors.white;
        case 'black':
          return Colors.black;
        case 'red':
          return Colors.red;
        case 'blue':
          return Colors.blue;
        case 'green':
          return Colors.green;
        case 'yellow':
          return Colors.yellow;
        case 'gray':
        case 'grey':
          return Colors.grey;
      }
    }
    return null;
  }

  static Color _applyColorTransforms(Color base, String modifiersXml) {
    if (modifiersXml.isEmpty) return base;
    int r = base.red;
    int g = base.green;
    int b = base.blue;
    double alpha = base.opacity;

    final lumMod = double.tryParse(RegExp(r'<a:lumMod\b[^>]*\bval="(\d+)"')
            .firstMatch(modifiersXml)
            ?.group(1) ??
        '');
    final lumOff = double.tryParse(RegExp(r'<a:lumOff\b[^>]*\bval="(-?\d+)"')
            .firstMatch(modifiersXml)
            ?.group(1) ??
        '');
    if (lumMod != null || lumOff != null) {
      final hsl = HSLColor.fromColor(Color.fromARGB(255, r, g, b));
      double l = hsl.lightness;
      if (lumMod != null) l *= (lumMod / 100000.0);
      if (lumOff != null) l += (lumOff / 100000.0);
      final next = hsl.withLightness(l.clamp(0.0, 1.0)).toColor();
      r = next.red;
      g = next.green;
      b = next.blue;
    }

    final tint = double.tryParse(RegExp(r'<a:tint\b[^>]*\bval="(\d+)"')
            .firstMatch(modifiersXml)
            ?.group(1) ??
        '');
    if (tint != null) {
      final t = (tint / 100000.0).clamp(0.0, 1.0);
      r = (r * t + 255 * (1 - t)).round().clamp(0, 255);
      g = (g * t + 255 * (1 - t)).round().clamp(0, 255);
      b = (b * t + 255 * (1 - t)).round().clamp(0, 255);
    }

    final shade = double.tryParse(RegExp(r'<a:shade\b[^>]*\bval="(\d+)"')
            .firstMatch(modifiersXml)
            ?.group(1) ??
        '');
    if (shade != null) {
      final s = (shade / 100000.0).clamp(0.0, 1.0);
      r = (r * s).round().clamp(0, 255);
      g = (g * s).round().clamp(0, 255);
      b = (b * s).round().clamp(0, 255);
    }

    final alphaVal = double.tryParse(RegExp(r'<a:alpha\b[^>]*\bval="(\d+)"')
            .firstMatch(modifiersXml)
            ?.group(1) ??
        '');
    if (alphaVal != null) {
      alpha = (alphaVal / 100000.0).clamp(0.0, 1.0);
    }

    return Color.fromRGBO(r, g, b, alpha);
  }

  static bool isDisplayableRasterImage(Uint8List bytes, String path) {
    final lower = path.toLowerCase();
    if (lower.endsWith('.emf') ||
        lower.endsWith('.wmf') ||
        lower.endsWith('.svg')) {
      return false;
    }
    if (bytes.length < 8) return false;
    final isPng = bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47;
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

  static int findMatchingClose(
      String xml, int start, String tagName, String closeTag) {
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

enum PptxShapeGeometry { rect, roundRect, ellipse }

class PptxSlideElement {
  final PptxElementType type;
  final double x; // EMU
  final double y; // EMU
  final double w; // EMU
  final double h; // EMU
  final PptxShapeGeometry geometry;
  final double? roundRadiusFraction;
  final Color? fillColor;
  final List<Color>? gradientColors;
  final Color? borderColor;
  final double borderWidthPt;
  final Alignment verticalAnchor;
  final EdgeInsets insetsEmu;
  final List<PptxParagraphData> paragraphs;
  final Uint8List? imageBytes;
  final List<List<String>>? tableRows;

  const PptxSlideElement({
    required this.type,
    required this.x,
    required this.y,
    required this.w,
    required this.h,
    this.geometry = PptxShapeGeometry.rect,
    this.roundRadiusFraction,
    this.fillColor,
    this.gradientColors,
    this.borderColor,
    this.borderWidthPt = 1.0,
    this.verticalAnchor = Alignment.topLeft,
    this.insetsEmu = EdgeInsets.zero,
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
  final List<Color>? backgroundGradient;
  final Uint8List? backgroundImage;
  final List<PptxSlideElement> elements;
  final List<Uint8List> unplacedImages;

  const PptxSlideData({
    required this.slideNumber,
    required this.widthEmu,
    required this.heightEmu,
    this.backgroundColor,
    this.backgroundGradient,
    this.backgroundImage,
    required this.elements,
    required this.unplacedImages,
  });

  int get totalImageCount {
    final placed =
        elements.where((e) => e.type == PptxElementType.image).length;
    return placed + unplacedImages.length;
  }
}

class _XformBox {
  final double x;
  final double y;
  final double w;
  final double h;
  const _XformBox(this.x, this.y, this.w, this.h);
}

class PptxParser {
  PptxParser._();

  static List<PptxSlideData> parse(Uint8List bytes) {
    final entries = OfficeZipReader.readEntries(bytes);
    if (entries.isEmpty) return [];

    // Resolve theme path from slideMaster1.xml.rels or fallback to ppt/theme/theme1.xml
    final masterRels = OfficeZipReader.parseRels(
      entries,
      'ppt/slideMasters/_rels/slideMaster1.xml.rels',
      'ppt/slideMasters',
    );
    final themePath = masterRels.values.firstWhere(
      (p) => p.startsWith('ppt/theme/'),
      orElse: () => entries.keys.firstWhere(
        (k) => RegExp(r'^ppt/theme/theme\d+\.xml$').hasMatch(k),
        orElse: () => 'ppt/theme/theme1.xml',
      ),
    );
    final themeColors = OfficeZipReader.parseThemeColors(entries, themePath);

    // Slide Master color map
    final clrMap = <String, String>{};
    final masterBytes = entries['ppt/slideMasters/slideMaster1.xml'];
    String? masterXml;
    if (masterBytes != null) {
      masterXml = OfficeZipReader.stripAlternateFallbacks(
          utf8.decode(masterBytes, allowMalformed: true));
      final clrMapMatch =
          RegExp(r'<p:clrMap\b([^>]*)/?>').firstMatch(masterXml);
      if (clrMapMatch != null) {
        final attrs = clrMapMatch.group(1) ?? '';
        for (final attr in RegExp(r'(\w+)="(\w+)"').allMatches(attrs)) {
          clrMap[attr.group(1)!] = attr.group(2)!;
        }
      }
    }

    // Slide dimensions from ppt/presentation.xml (default 16:9)
    double slideWidth = 12192000;
    double slideHeight = 6858000;
    final presBytes = entries['ppt/presentation.xml'];
    if (presBytes != null) {
      final presXml = utf8.decode(presBytes, allowMalformed: true);
      final szMatch = RegExp(r'<p:sldSz\b([^>]*)/?>').firstMatch(presXml);
      if (szMatch != null) {
        final attrs = szMatch.group(1) ?? '';
        final cx = double.tryParse(
            RegExp(r'\bcx="(\d+)"').firstMatch(attrs)?.group(1) ?? '');
        final cy = double.tryParse(
            RegExp(r'\bcy="(\d+)"').firstMatch(attrs)?.group(1) ?? '');
        if (cx != null && cx > 0) slideWidth = cx;
        if (cy != null && cy > 0) slideHeight = cy;
      }
    }

    final slideKeys = entries.keys
        .where((k) => RegExp(r'^ppt/slides/slide\d+\.xml$').hasMatch(k))
        .toList();
    slideKeys.sort((a, b) {
      final na =
          int.tryParse(RegExp(r'(\d+)').firstMatch(a)?.group(1) ?? '0') ?? 0;
      final nb =
          int.tryParse(RegExp(r'(\d+)').firstMatch(b)?.group(1) ?? '0') ?? 0;
      return na.compareTo(nb);
    });

    final slides = <PptxSlideData>[];

    for (int idx = 0; idx < slideKeys.length; idx++) {
      final slideKey = slideKeys[idx];
      final slideFileName = slideKey.split('/').last;
      final relsPath = 'ppt/slides/_rels/$slideFileName.rels';
      final rels = OfficeZipReader.parseRels(entries, relsPath, 'ppt/slides');

      final mergedRels = <String, String>{...rels};
      String? layoutXml;
      for (final target in rels.values) {
        if (target.startsWith('ppt/slideLayouts/')) {
          final layoutBytes = entries[target];
          if (layoutBytes != null) {
            layoutXml = OfficeZipReader.stripAlternateFallbacks(
              utf8.decode(layoutBytes, allowMalformed: true),
            );
          }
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

      // Background resolution: slide -> layout -> master
      var bg =
          _extractBackground(xml, entries, mergedRels, themeColors, clrMap);
      if (bg.color == null &&
          bg.gradient == null &&
          bg.image == null &&
          layoutXml != null) {
        bg = _extractBackground(
            layoutXml, entries, mergedRels, themeColors, clrMap);
      }
      if (bg.color == null &&
          bg.gradient == null &&
          bg.image == null &&
          masterXml != null) {
        bg = _extractBackground(
            masterXml, entries, mergedRels, themeColors, clrMap);
      }

      final elements = <PptxSlideElement>[];
      final placedImagePaths = <String>{};

      final spTreeMatch =
          RegExp(r'<p:spTree\b[^>]*>(.*)</p:spTree>', dotAll: true)
              .firstMatch(xml);
      final treeXml = spTreeMatch?.group(1) ?? xml;

      _parseTreeElements(
        treeXml: treeXml,
        parentBox: _XformBox(0, 0, slideWidth, slideHeight),
        childOriginX: 0,
        childOriginY: 0,
        childExtW: slideWidth,
        childExtH: slideHeight,
        slideW: slideWidth,
        slideH: slideHeight,
        entries: entries,
        rels: mergedRels,
        themeColors: themeColors,
        clrMap: clrMap,
        outElements: elements,
        placedImagePaths: placedImagePaths,
      );

      // Only collect unplaced images (e.g. SmartArt / nested rels not rendered in elements)
      final unplacedImages = <Uint8List>[];
      for (final entry in rels.entries) {
        final target = entry.value;
        if (placedImagePaths.contains(target)) continue;
        final img = _resolveImageBytes(entries, target);
        if (img != null) unplacedImages.add(img);
      }

      slides.add(
        PptxSlideData(
          slideNumber: idx + 1,
          widthEmu: slideWidth,
          heightEmu: slideHeight,
          backgroundColor: bg.color,
          backgroundGradient: bg.gradient,
          backgroundImage: bg.image,
          elements: elements,
          unplacedImages: unplacedImages,
        ),
      );
    }

    return slides;
  }

  static ({Color? color, List<Color>? gradient, Uint8List? image})
      _extractBackground(
    String xml,
    Map<String, Uint8List> entries,
    Map<String, String> rels,
    Map<String, Color> themeColors,
    Map<String, String> clrMap,
  ) {
    final bgMatch =
        RegExp(r'<p:bg\b[^>]*>(.*?)</p:bg>', dotAll: true).firstMatch(xml);
    if (bgMatch == null) return (color: null, gradient: null, image: null);
    final bgXml = bgMatch.group(1) ?? '';

    Uint8List? bgImg;
    final blipId = RegExp(r'<a:blip\b[^>]*\br:embed="([^"]+)"')
        .firstMatch(bgXml)
        ?.group(1);
    if (blipId != null) {
      bgImg = _resolveImageBytes(entries, rels[blipId]);
    }

    final gradMatch =
        RegExp(r'<a:gradFill\b[^>]*>(.*?)</a:gradFill>', dotAll: true)
            .firstMatch(bgXml);
    if (gradMatch != null) {
      final stops =
          _parseGradientStops(gradMatch.group(1) ?? '', themeColors, clrMap);
      if (stops.length >= 2) {
        return (color: stops.first, gradient: stops, image: bgImg);
      }
    }

    final solidMatch =
        RegExp(r'<a:solidFill\b[^>]*>(.*?)</a:solidFill>', dotAll: true)
            .firstMatch(bgXml);
    if (solidMatch != null) {
      final c = OfficeZipReader.resolveOoxmlColor(
        solidMatch.group(1) ?? '',
        themeColors: themeColors,
        clrMap: clrMap,
      );
      if (c != null) return (color: c, gradient: null, image: bgImg);
    }

    final bgRefMatch = RegExp(r'<p:bgRef\b[^>]*>(.*?)</p:bgRef>', dotAll: true)
        .firstMatch(bgXml);
    if (bgRefMatch != null) {
      final c = OfficeZipReader.resolveOoxmlColor(
        bgRefMatch.group(1) ?? '',
        themeColors: themeColors,
        clrMap: clrMap,
      );
      if (c != null) return (color: c, gradient: null, image: bgImg);
    }

    return (color: null, gradient: null, image: bgImg);
  }

  static List<Color> _parseGradientStops(
    String gradXml,
    Map<String, Color> themeColors,
    Map<String, String> clrMap,
  ) {
    final stops = <Color>[];
    for (final gs in RegExp(r'<a:gs\b[^>]*>(.*?)</a:gs>', dotAll: true)
        .allMatches(gradXml)) {
      final c = OfficeZipReader.resolveOoxmlColor(
        gs.group(1) ?? '',
        themeColors: themeColors,
        clrMap: clrMap,
      );
      if (c != null) stops.add(c);
    }
    return stops;
  }

  static void _parseTreeElements({
    required String treeXml,
    required _XformBox parentBox,
    required double childOriginX,
    required double childOriginY,
    required double childExtW,
    required double childExtH,
    required double slideW,
    required double slideH,
    required Map<String, Uint8List> entries,
    required Map<String, String> rels,
    required Map<String, Color> themeColors,
    required Map<String, String> clrMap,
    required List<PptxSlideElement> outElements,
    required Set<String> placedImagePaths,
  }) {
    final topRegex = RegExp(r'<(p:grpSp|p:pic|p:sp|p:graphicFrame)\b');
    int cursor = 0;

    while (cursor < treeXml.length) {
      final m = topRegex.firstMatch(treeXml.substring(cursor));
      if (m == null) break;
      final tagStart = cursor + m.start;
      final tagName = m.group(1)!;
      final closeTag = '</$tagName>';
      final endIdx = OfficeZipReader.findMatchingClose(
          treeXml, tagStart, tagName, closeTag);
      if (endIdx == -1) break;

      final block = treeXml.substring(tagStart, endIdx + closeTag.length);
      cursor = endIdx + closeTag.length;

      if (tagName == 'p:grpSp') {
        final grpSpPr =
            RegExp(r'<p:grpSpPr\b[^>]*>(.*?)</p:grpSpPr>', dotAll: true)
                    .firstMatch(block)
                    ?.group(1) ??
                '';
        final xfrm = RegExp(r'<a:xfrm\b[^>]*>(.*?)</a:xfrm>', dotAll: true)
                .firstMatch(grpSpPr)
                ?.group(1) ??
            '';
        final offAttrs =
            RegExp(r'<a:off\b([^>]*)/?>').firstMatch(xfrm)?.group(1) ?? '';
        final extAttrs =
            RegExp(r'<a:ext\b([^>]*)/?>').firstMatch(xfrm)?.group(1) ?? '';
        final chOffAttrs =
            RegExp(r'<a:chOff\b([^>]*)/?>').firstMatch(xfrm)?.group(1) ?? '';
        final chExtAttrs =
            RegExp(r'<a:chExt\b([^>]*)/?>').firstMatch(xfrm)?.group(1) ?? '';

        final gx = double.tryParse(
                RegExp(r'\bx="(-?\d+)"').firstMatch(offAttrs)?.group(1) ??
                    '') ??
            childOriginX;
        final gy = double.tryParse(
                RegExp(r'\by="(-?\d+)"').firstMatch(offAttrs)?.group(1) ??
                    '') ??
            childOriginY;
        final gw = double.tryParse(
                RegExp(r'\bcx="(\d+)"').firstMatch(extAttrs)?.group(1) ?? '') ??
            childExtW;
        final gh = double.tryParse(
                RegExp(r'\bcy="(\d+)"').firstMatch(extAttrs)?.group(1) ?? '') ??
            childExtH;
        final cx = double.tryParse(
                RegExp(r'\bx="(-?\d+)"').firstMatch(chOffAttrs)?.group(1) ??
                    '') ??
            0.0;
        final cy = double.tryParse(
                RegExp(r'\by="(-?\d+)"').firstMatch(chOffAttrs)?.group(1) ??
                    '') ??
            0.0;
        final cw = double.tryParse(
                RegExp(r'\bcx="(\d+)"').firstMatch(chExtAttrs)?.group(1) ??
                    '') ??
            gw;
        final ch = double.tryParse(
                RegExp(r'\bcy="(\d+)"').firstMatch(chExtAttrs)?.group(1) ??
                    '') ??
            gh;

        final mappedGrp = _mapBox(
          _XformBox(gx, gy, gw, gh),
          parentBox,
          childOriginX,
          childOriginY,
          childExtW,
          childExtH,
        );

        // Strip grpSpPr so inner parser walks children cleanly
        final innerStart = block.indexOf('</p:grpSpPr>');
        final innerXml = innerStart != -1
            ? block.substring(innerStart + '</p:grpSpPr>'.length,
                block.length - closeTag.length)
            : block;

        _parseTreeElements(
          treeXml: innerXml,
          parentBox: mappedGrp,
          childOriginX: cx,
          childOriginY: cy,
          childExtW: cw > 0 ? cw : 1,
          childExtH: ch > 0 ? ch : 1,
          slideW: slideW,
          slideH: slideH,
          entries: entries,
          rels: rels,
          themeColors: themeColors,
          clrMap: clrMap,
          outElements: outElements,
          placedImagePaths: placedImagePaths,
        );
      } else if (tagName == 'p:pic') {
        final pic = _parsePicture(
          block,
          entries,
          rels,
          parentBox,
          childOriginX,
          childOriginY,
          childExtW,
          childExtH,
          slideW,
          slideH,
          placedImagePaths,
        );
        if (pic != null) outElements.add(pic);
      } else if (tagName == 'p:sp') {
        final sp = _parseShape(
          block,
          parentBox,
          childOriginX,
          childOriginY,
          childExtW,
          childExtH,
          slideW,
          slideH,
          themeColors,
          clrMap,
        );
        if (sp != null) outElements.add(sp);
      } else if (tagName == 'p:graphicFrame') {
        final tbl = _parseTableGraphic(
          block,
          parentBox,
          childOriginX,
          childOriginY,
          childExtW,
          childExtH,
          slideW,
          slideH,
          themeColors,
          clrMap,
        );
        if (tbl != null) outElements.add(tbl);
      }
    }
  }

  static _XformBox _mapBox(
    _XformBox local,
    _XformBox parentBox,
    double chOffX,
    double chOffY,
    double chExtW,
    double chExtH,
  ) {
    final sx = chExtW > 0 ? parentBox.w / chExtW : 1.0;
    final sy = chExtH > 0 ? parentBox.h / chExtH : 1.0;
    return _XformBox(
      parentBox.x + (local.x - chOffX) * sx,
      parentBox.y + (local.y - chOffY) * sy,
      local.w * sx,
      local.h * sy,
    );
  }

  static Uint8List? _resolveImageBytes(
      Map<String, Uint8List> entries, String? targetPath) {
    if (targetPath == null) return null;
    final bytes = entries[targetPath];
    if (bytes == null) return null;
    if (!OfficeZipReader.isDisplayableRasterImage(bytes, targetPath)) {
      return null;
    }
    return bytes;
  }

  static _XformBox _extractRawBounds(
      String xml, double fallbackW, double fallbackH) {
    final xfrmMatch = RegExp(r'<a:xfrm\b[^>]*>(.*?)</a:xfrm>', dotAll: true)
            .firstMatch(xml) ??
        RegExp(r'<p:xfrm\b[^>]*>(.*?)</p:xfrm>', dotAll: true).firstMatch(xml);
    final inner = xfrmMatch?.group(1) ?? xml;
    final offAttrs =
        RegExp(r'<a:off\b([^>]*)/?>').firstMatch(inner)?.group(1) ?? '';
    final extAttrs =
        RegExp(r'<a:ext\b([^>]*)/?>').firstMatch(inner)?.group(1) ?? '';

    final x = double.tryParse(
            RegExp(r'\bx="(-?\d+)"').firstMatch(offAttrs)?.group(1) ?? '') ??
        0.0;
    final y = double.tryParse(
            RegExp(r'\by="(-?\d+)"').firstMatch(offAttrs)?.group(1) ?? '') ??
        0.0;
    final w = double.tryParse(
            RegExp(r'\bcx="(\d+)"').firstMatch(extAttrs)?.group(1) ?? '') ??
        fallbackW * 0.5;
    final h = double.tryParse(
            RegExp(r'\bcy="(\d+)"').firstMatch(extAttrs)?.group(1) ?? '') ??
        fallbackH * 0.2;
    return _XformBox(x, y, w, h);
  }

  static PptxSlideElement? _parsePicture(
    String picXml,
    Map<String, Uint8List> entries,
    Map<String, String> rels,
    _XformBox parentBox,
    double chOffX,
    double chOffY,
    double chExtW,
    double chExtH,
    double slideW,
    double slideH,
    Set<String> placedImagePaths,
  ) {
    final rId = RegExp(r'<a:blip\b[^>]*\br:embed="([^"]+)"')
            .firstMatch(picXml)
            ?.group(1) ??
        RegExp(r'<a:blip\b[^>]*\br:link="([^"]+)"')
            .firstMatch(picXml)
            ?.group(1);
    if (rId == null) return null;
    final targetPath = rels[rId];
    final imgBytes = _resolveImageBytes(entries, targetPath);
    if (imgBytes == null) return null;
    if (targetPath != null) placedImagePaths.add(targetPath);

    final spPr = RegExp(r'<p:spPr\b[^>]*>(.*?)</p:spPr>', dotAll: true)
            .firstMatch(picXml)
            ?.group(1) ??
        picXml;
    final raw = _extractRawBounds(spPr, chExtW, chExtH);
    final mapped = _mapBox(raw, parentBox, chOffX, chOffY, chExtW, chExtH);

    return PptxSlideElement(
      type: PptxElementType.image,
      x: mapped.x.clamp(0.0, slideW),
      y: mapped.y.clamp(0.0, slideH),
      w: mapped.w.clamp(1.0, slideW),
      h: mapped.h.clamp(1.0, slideH),
      imageBytes: imgBytes,
    );
  }

  static PptxSlideElement? _parseShape(
    String spXml,
    _XformBox parentBox,
    double chOffX,
    double chOffY,
    double chExtW,
    double chExtH,
    double slideW,
    double slideH,
    Map<String, Color> themeColors,
    Map<String, String> clrMap,
  ) {
    final spPr = RegExp(r'<p:spPr\b[^>]*>(.*?)</p:spPr>', dotAll: true)
            .firstMatch(spXml)
            ?.group(1) ??
        '';
    final raw = _extractRawBounds(spPr, chExtW, chExtH);
    final mapped = _mapBox(raw, parentBox, chOffX, chOffY, chExtW, chExtH);

    // Preset geometry
    PptxShapeGeometry geom = PptxShapeGeometry.rect;
    double? roundRadiusFraction;
    final prst = RegExp(r'<a:prstGeom\b[^>]*\bprst="([^"]+)"')
        .firstMatch(spPr)
        ?.group(1);
    if (prst == 'ellipse') {
      geom = PptxShapeGeometry.ellipse;
    } else if (prst == 'roundRect' ||
        prst == 'round1Rect' ||
        prst == 'round2SameRect') {
      geom = PptxShapeGeometry.roundRect;
      final adj = double.tryParse(
        RegExp(r'<a:gd\b[^>]*\bname="adj"[^>]*\bfmla="val (\d+)"')
                .firstMatch(spPr)
                ?.group(1) ??
            '',
      );
      roundRadiusFraction =
          adj != null ? (adj / 100000.0).clamp(0.05, 0.5) : 0.25;
    }

    // Fill: solidFill, gradFill, or p:style/a:fillRef
    final spPrNoLn =
        spPr.replaceAll(RegExp(r'<a:ln\b[^>]*>.*?</a:ln>', dotAll: true), '');
    final hasExplicitNoFill = spPrNoLn.contains('<a:noFill');
    Color? fillColor;
    List<Color>? gradientColors;

    if (!hasExplicitNoFill) {
      final gradMatch =
          RegExp(r'<a:gradFill\b[^>]*>(.*?)</a:gradFill>', dotAll: true)
              .firstMatch(spPrNoLn);
      if (gradMatch != null) {
        final stops =
            _parseGradientStops(gradMatch.group(1) ?? '', themeColors, clrMap);
        if (stops.length >= 2) {
          gradientColors = stops;
          fillColor = stops.first;
        }
      }
      if (fillColor == null) {
        final fillMatch =
            RegExp(r'<a:solidFill\b[^>]*>(.*?)</a:solidFill>', dotAll: true)
                .firstMatch(spPrNoLn);
        if (fillMatch != null) {
          fillColor = OfficeZipReader.resolveOoxmlColor(
            fillMatch.group(1) ?? '',
            themeColors: themeColors,
            clrMap: clrMap,
          );
        }
      }
      // Fallback to <p:style><a:fillRef idx=">0">
      if (fillColor == null) {
        final fillRef =
            RegExp(r'<a:fillRef\b([^>]*)>(.*?)</a:fillRef>', dotAll: true)
                .firstMatch(spXml);
        if (fillRef != null) {
          final idxVal = int.tryParse(RegExp(r'\bidx="(\d+)"')
                      .firstMatch(fillRef.group(1) ?? '')
                      ?.group(1) ??
                  '0') ??
              0;
          if (idxVal > 0) {
            fillColor = OfficeZipReader.resolveOoxmlColor(
              fillRef.group(2) ?? '',
              themeColors: themeColors,
              clrMap: clrMap,
            );
          }
        }
      }
    }

    // Border line
    Color? borderColor;
    double borderWidthPt = 1.0;
    final lnMatch =
        RegExp(r'<a:ln\b([^>]*)>(.*?)</a:ln>', dotAll: true).firstMatch(spPr);
    if (lnMatch != null) {
      final lnAttrs = lnMatch.group(1) ?? '';
      final lnXml = lnMatch.group(2) ?? '';
      if (!lnXml.contains('<a:noFill')) {
        borderColor = OfficeZipReader.resolveOoxmlColor(
          lnXml,
          themeColors: themeColors,
          clrMap: clrMap,
        );
        final wEmu = double.tryParse(
            RegExp(r'\bw="(\d+)"').firstMatch(lnAttrs)?.group(1) ?? '');
        if (wEmu != null) borderWidthPt = (wEmu / 12700.0).clamp(0.5, 6.0);
      }
    }

    // Style fontRef default text color
    Color? styleFontColor;
    final fontRefMatch =
        RegExp(r'<a:fontRef\b[^>]*>(.*?)</a:fontRef>', dotAll: true)
            .firstMatch(spXml);
    if (fontRefMatch != null) {
      styleFontColor = OfficeZipReader.resolveOoxmlColor(
        fontRefMatch.group(1) ?? '',
        themeColors: themeColors,
        clrMap: clrMap,
      );
    }

    final txBody = RegExp(r'<p:txBody\b[^>]*>(.*?)</p:txBody>', dotAll: true)
            .firstMatch(spXml)
            ?.group(1) ??
        '';
    final bodyPrAttrs =
        RegExp(r'<a:bodyPr\b([^>]*)/?>').firstMatch(txBody)?.group(1) ?? '';
    final anchor =
        RegExp(r'\banchor="([^"]+)"').firstMatch(bodyPrAttrs)?.group(1);
    Alignment vAnchor = Alignment.topLeft;
    if (anchor == 'ctr') vAnchor = Alignment.centerLeft;
    if (anchor == 'b') vAnchor = Alignment.bottomLeft;

    final lIns = double.tryParse(
            RegExp(r'\blIns="(\d+)"').firstMatch(bodyPrAttrs)?.group(1) ??
                '') ??
        91440.0;
    final rIns = double.tryParse(
            RegExp(r'\brIns="(\d+)"').firstMatch(bodyPrAttrs)?.group(1) ??
                '') ??
        91440.0;
    final tIns = double.tryParse(
            RegExp(r'\btIns="(\d+)"').firstMatch(bodyPrAttrs)?.group(1) ??
                '') ??
        45720.0;
    final bIns = double.tryParse(
            RegExp(r'\bbIns="(\d+)"').firstMatch(bodyPrAttrs)?.group(1) ??
                '') ??
        45720.0;

    final paragraphs = _parseParagraphs(
      txBody,
      themeColors: themeColors,
      clrMap: clrMap,
      fallbackColor: styleFontColor,
    );
    final hasText = paragraphs.any((p) => p.plainText.trim().isNotEmpty);

    if (!hasText &&
        fillColor == null &&
        gradientColors == null &&
        borderColor == null) {
      return null;
    }

    return PptxSlideElement(
      type: PptxElementType.textBox,
      x: mapped.x.clamp(0.0, slideW),
      y: mapped.y.clamp(0.0, slideH),
      w: mapped.w.clamp(1.0, slideW),
      h: mapped.h.clamp(1.0, slideH),
      geometry: geom,
      roundRadiusFraction: roundRadiusFraction,
      fillColor: fillColor,
      gradientColors: gradientColors,
      borderColor: borderColor,
      borderWidthPt: borderWidthPt,
      verticalAnchor: vAnchor,
      insetsEmu: EdgeInsets.fromLTRB(lIns, tIns, rIns, bIns),
      paragraphs: paragraphs,
    );
  }

  static PptxSlideElement? _parseTableGraphic(
    String gfXml,
    _XformBox parentBox,
    double chOffX,
    double chOffY,
    double chExtW,
    double chExtH,
    double slideW,
    double slideH,
    Map<String, Color> themeColors,
    Map<String, String> clrMap,
  ) {
    final tblXml = RegExp(r'<a:tbl\b[^>]*>(.*?)</a:tbl>', dotAll: true)
        .firstMatch(gfXml)
        ?.group(1);
    if (tblXml == null) return null;
    final raw = _extractRawBounds(gfXml, chExtW, chExtH);
    final mapped = _mapBox(raw, parentBox, chOffX, chOffY, chExtW, chExtH);

    final rows = <List<String>>[];
    for (final tr in RegExp(r'<a:tr\b[^>]*>(.*?)</a:tr>', dotAll: true)
        .allMatches(tblXml)) {
      final cells = <String>[];
      for (final tc in RegExp(r'<a:tc\b[^>]*>(.*?)</a:tc>', dotAll: true)
          .allMatches(tr.group(1) ?? '')) {
        final paras = _parseParagraphs(tc.group(1) ?? '',
            themeColors: themeColors, clrMap: clrMap);
        cells.add(paras
            .map((p) => p.plainText.trim())
            .where((s) => s.isNotEmpty)
            .join('\n'));
      }
      if (cells.isNotEmpty) rows.add(cells);
    }
    if (rows.isEmpty) return null;

    return PptxSlideElement(
      type: PptxElementType.table,
      x: mapped.x.clamp(0.0, slideW),
      y: mapped.y.clamp(0.0, slideH),
      w: mapped.w.clamp(1.0, slideW),
      h: mapped.h.clamp(1.0, slideH),
      tableRows: rows,
    );
  }

  static List<PptxParagraphData> _parseParagraphs(
    String bodyXml, {
    required Map<String, Color> themeColors,
    required Map<String, String> clrMap,
    Color? fallbackColor,
  }) {
    final paragraphs = <PptxParagraphData>[];

    // Optional lstStyle lvl1pPr defRPr
    final lstDef = RegExp(
            r'<a:lvl1pPr\b[^>]*>.*?<a:defRPr\b([^>]*)(?:>(.*?)</a:defRPr>|/?>)',
            dotAll: true)
        .firstMatch(bodyXml);
    final lstSz = double.tryParse(
        RegExp(r'\bsz="(\d+)"').firstMatch(lstDef?.group(1) ?? '')?.group(1) ??
            '');
    final lstColor = lstDef != null
        ? OfficeZipReader.resolveOoxmlColor(lstDef.group(2) ?? '',
            themeColors: themeColors, clrMap: clrMap)
        : null;

    final pRegex = RegExp(r'<a:p\b[^>]*>(.*?)</a:p>', dotAll: true);
    final rRegex = RegExp(
        r'(<a:r\b[^>]*>.*?</a:r>|<a:fld\b[^>]*>.*?</a:fld>|<a:br\b[^>]*/?>)',
        dotAll: true);

    for (final pm in pRegex.allMatches(bodyXml)) {
      final pXml = pm.group(1) ?? '';
      final pPr = RegExp(r'<a:pPr\b([^>]*)>(.*?)</a:pPr>', dotAll: true)
          .firstMatch(pXml);
      final pPrAttrs = pPr?.group(1) ??
          RegExp(r'<a:pPr\b([^>]*)/>').firstMatch(pXml)?.group(1) ??
          '';
      final pPrInner = pPr?.group(2) ?? '';

      TextAlign align = TextAlign.left;
      final algn = RegExp(r'\balgn="([^"]+)"').firstMatch(pPrAttrs)?.group(1);
      if (algn == 'ctr') align = TextAlign.center;
      if (algn == 'r') align = TextAlign.right;
      if (algn == 'just') align = TextAlign.justify;

      final bool isBullet = (pPrInner.contains('<a:buChar') ||
              pPrInner.contains('<a:buAutoNum')) &&
          !pPrInner.contains('<a:buNone');

      final pDefMatch =
          RegExp(r'<a:defRPr\b([^>]*)(?:>(.*?)</a:defRPr>|/?>)', dotAll: true)
              .firstMatch(pPrInner);
      final pDefSz = double.tryParse(RegExp(r'\bsz="(\d+)"')
              .firstMatch(pDefMatch?.group(1) ?? '')
              ?.group(1) ??
          '');
      final pDefBold = RegExp(r'\bb="1"').hasMatch(pDefMatch?.group(1) ?? '');
      final pDefItalic = RegExp(r'\bi="1"').hasMatch(pDefMatch?.group(1) ?? '');
      final pDefColor = pDefMatch != null
          ? OfficeZipReader.resolveOoxmlColor(pDefMatch.group(2) ?? '',
              themeColors: themeColors, clrMap: clrMap)
          : null;

      final spans = <PptxTextSpanData>[];
      for (final rm in rRegex.allMatches(pXml)) {
        final token = rm.group(1) ?? '';
        if (token.startsWith('<a:br')) {
          spans.add(const PptxTextSpanData(text: '\n'));
          continue;
        }
        final rPrMatch =
            RegExp(r'<a:rPr\b([^>]*)(?:>(.*?)</a:rPr>|/?>)', dotAll: true)
                .firstMatch(token);
        final rPrAttrs = rPrMatch?.group(1) ?? '';
        final rPrInner = rPrMatch?.group(2) ?? '';

        final szRaw = double.tryParse(
                RegExp(r'\bsz="(\d+)"').firstMatch(rPrAttrs)?.group(1) ?? '') ??
            pDefSz ??
            lstSz;
        final fontSize =
            szRaw != null ? (szRaw / 100.0).clamp(7.0, 96.0) : 16.0;
        final bold = RegExp(r'\bb="1"').hasMatch(rPrAttrs) ||
            (!rPrAttrs.contains('b="0"') && pDefBold);
        final italic = RegExp(r'\bi="1"').hasMatch(rPrAttrs) ||
            (!rPrAttrs.contains('i="0"') && pDefItalic);

        final color = OfficeZipReader.resolveOoxmlColor(
              rPrInner,
              themeColors: themeColors,
              clrMap: clrMap,
            ) ??
            pDefColor ??
            lstColor ??
            fallbackColor;

        final tMatch =
            RegExp(r'<a:t\b[^>]*>(.*?)</a:t>', dotAll: true).firstMatch(token);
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
        paragraphs.add(
            PptxParagraphData(spans: spans, align: align, isBullet: isBullet));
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
  final bool strike;
  final String? fontFamily;
  final double? fontSizePt;
  final Color? color;
  final Color? highlightColor;

  const DocxRunData({
    required this.text,
    this.bold = false,
    this.italic = false,
    this.underline = false,
    this.strike = false,
    this.fontFamily,
    this.fontSizePt,
    this.color,
    this.highlightColor,
  });
}

enum DocxBlockType { paragraph, image, table, pageBreak, header, footer }

class DocxBlock {
  final DocxBlockType type;
  final List<DocxRunData> runs;
  final int headingLevel; // 0 = normal, 1..6 = H1..H6
  final bool isBullet;
  final String listMarker; // e.g. "• ", "1. ", "a) "
  final int listIndentLevel;
  final TextAlign align;
  final Color? shadingColor;
  final Color? leftBorderColor;
  final Uint8List? imageBytes;
  final List<List<DocxTableCell>>? tableRows;
  final String? warningNotice;

  const DocxBlock({
    required this.type,
    this.runs = const [],
    this.headingLevel = 0,
    this.isBullet = false,
    this.listMarker = '',
    this.listIndentLevel = 0,
    this.align = TextAlign.left,
    this.shadingColor,
    this.leftBorderColor,
    this.imageBytes,
    this.tableRows,
    this.warningNotice,
  });

  String get plainText => runs.map((r) => r.text).join();
}

class DocxTableCell {
  final String text;
  final List<DocxRunData> runs;
  final bool isBold;
  final Color? shadingColor;
  final List<Uint8List> images;

  const DocxTableCell({
    required this.text,
    this.runs = const [],
    this.isBold = false,
    this.shadingColor,
    this.images = const [],
  });
}

class _DocxStyleDef {
  final String? basedOn;
  final int headingLevel;
  final bool? bold;
  final bool? italic;
  final bool? underline;
  final double? fontSizePt;
  final Color? color;
  final String? fontFamily;
  final TextAlign? align;

  const _DocxStyleDef({
    this.basedOn,
    this.headingLevel = 0,
    this.bold,
    this.italic,
    this.underline,
    this.fontSizePt,
    this.color,
    this.fontFamily,
    this.align,
  });
}

class _NumberingLevelDef {
  final String numFmt; // decimal, lowerLetter, upperRoman, bullet, etc.
  final String lvlText;
  const _NumberingLevelDef({required this.numFmt, required this.lvlText});
}

class DocxParser {
  DocxParser._();

  static List<DocxBlock> parse(Uint8List bytes) {
    final entries = OfficeZipReader.readEntries(bytes);
    final docBytes = entries['word/document.xml'];
    if (docBytes == null) return [];

    final themeColors =
        OfficeZipReader.parseThemeColors(entries, 'word/theme/theme1.xml');
    final rels = OfficeZipReader.parseRels(
        entries, 'word/_rels/document.xml.rels', 'word');
    final styles = _parseStyles(entries['word/styles.xml'], themeColors);
    final numbering = _parseNumbering(entries['word/numbering.xml']);
    final listCounters = <String, int>{};

    final blocks = <DocxBlock>[];

    // 1. Parse optional header XMLs
    final headerPaths = entries.keys
        .where((k) => k.startsWith('word/header') && k.endsWith('.xml'))
        .toList()
      ..sort();
    for (final hPath in headerPaths) {
      final hBlocks = _parseHeaderFooter(
          entries[hPath]!, entries, rels, themeColors, styles,
          isHeader: true);
      if (hBlocks.isNotEmpty) {
        blocks.addAll(hBlocks);
        break; // Show primary header cleanly at top
      }
    }

    // 2. Parse document.xml body using package:xml DOM
    final docXmlStr = utf8.decode(docBytes, allowMalformed: true);
    final XmlDocument docXml;
    try {
      docXml = XmlDocument.parse(docXmlStr);
    } catch (_) {
      return blocks;
    }

    final body =
        docXml.findAllElements('w:body').firstOrNull ?? docXml.rootElement;
    for (final child in body.children.whereType<XmlElement>()) {
      final name = child.name.qualified;
      if (name == 'w:p') {
        blocks.addAll(_parseParagraphEl(
          child,
          entries: entries,
          rels: rels,
          themeColors: themeColors,
          styles: styles,
          numbering: numbering,
          listCounters: listCounters,
        ));
      } else if (name == 'w:tbl') {
        final tbl = _parseTableEl(child,
            entries: entries, rels: rels, themeColors: themeColors);
        if (tbl != null) blocks.add(tbl);
      } else if (name == 'w:sdt') {
        // Structured document tags (cover pages, TOCs, callouts)
        for (final nested in child.findAllElements('w:p')) {
          blocks.addAll(_parseParagraphEl(
            nested,
            entries: entries,
            rels: rels,
            themeColors: themeColors,
            styles: styles,
            numbering: numbering,
            listCounters: listCounters,
          ));
        }
      }
    }

    // 3. Parse optional footer XMLs
    final footerPaths = entries.keys
        .where((k) => k.startsWith('word/footer') && k.endsWith('.xml'))
        .toList()
      ..sort();
    for (final fPath in footerPaths) {
      final fBlocks = _parseHeaderFooter(
          entries[fPath]!, entries, rels, themeColors, styles,
          isHeader: false);
      if (fBlocks.isNotEmpty) {
        blocks.addAll(fBlocks);
        break;
      }
    }

    return blocks;
  }

  static List<DocxBlock> _parseHeaderFooter(
    Uint8List xmlBytes,
    Map<String, Uint8List> entries,
    Map<String, String> rels,
    Map<String, Color> themeColors,
    Map<String, _DocxStyleDef> styles, {
    required bool isHeader,
  }) {
    try {
      final doc =
          XmlDocument.parse(utf8.decode(xmlBytes, allowMalformed: true));
      final runs = <DocxRunData>[];
      for (final pEl in doc.findAllElements('w:p')) {
        final parsed = _parseParagraphEl(
          pEl,
          entries: entries,
          rels: rels,
          themeColors: themeColors,
          styles: styles,
          numbering: const {},
          listCounters: {},
        );
        for (final b in parsed) {
          if (b.runs.isNotEmpty) {
            if (runs.isNotEmpty) runs.add(const DocxRunData(text: '  •  '));
            runs.addAll(b.runs);
          }
        }
      }
      if (runs.isEmpty) return const [];
      return [
        DocxBlock(
          type: isHeader ? DocxBlockType.header : DocxBlockType.footer,
          runs: runs,
          align: TextAlign.center,
        ),
      ];
    } catch (_) {
      return const [];
    }
  }

  static Map<String, _DocxStyleDef> _parseStyles(
    Uint8List? styleBytes,
    Map<String, Color> themeColors,
  ) {
    final map = <String, _DocxStyleDef>{};
    if (styleBytes == null) return map;
    try {
      final doc =
          XmlDocument.parse(utf8.decode(styleBytes, allowMalformed: true));
      for (final st in doc.findAllElements('w:style')) {
        final id =
            st.getAttribute('w:styleId') ?? st.getAttribute('styleId') ?? '';
        if (id.isEmpty) continue;
        final nameVal =
            st.getElement('w:name')?.getAttribute('w:val')?.toLowerCase() ?? '';
        final basedOn = st.getElement('w:basedOn')?.getAttribute('w:val');
        int hLvl = 0;
        if (nameVal == 'title' ||
            nameVal == 'heading 1' ||
            id.toLowerCase() == 'heading1') {
          hLvl = 1;
        } else if (nameVal == 'subtitle' ||
            nameVal == 'heading 2' ||
            id.toLowerCase() == 'heading2') {
          hLvl = 2;
        } else if (nameVal == 'heading 3' || id.toLowerCase() == 'heading3') {
          hLvl = 3;
        } else if (nameVal == 'heading 4' || id.toLowerCase() == 'heading4') {
          hLvl = 4;
        }

        final rPr = st.getElement('w:rPr');
        final pPr = st.getElement('w:pPr');
        final jc = pPr?.getElement('w:jc')?.getAttribute('w:val');
        map[id] = _DocxStyleDef(
          basedOn: basedOn,
          headingLevel: hLvl,
          bold: rPr != null ? _xmlBoolProp(rPr, 'w:b') : null,
          italic: rPr != null ? _xmlBoolProp(rPr, 'w:i') : null,
          underline: rPr?.getElement('w:u') != null
              ? (rPr!.getElement('w:u')!.getAttribute('w:val') ?? 'single') !=
                  'none'
              : null,
          fontSizePt: _extractFontSize(rPr),
          color: _extractRunColor(rPr, themeColors),
          fontFamily: rPr?.getElement('w:rFonts')?.getAttribute('w:ascii') ??
              rPr?.getElement('w:rFonts')?.getAttribute('w:hAnsi'),
          align: _parseAlign(jc),
        );
      }
    } catch (_) {}
    return map;
  }

  static Map<String, Map<int, _NumberingLevelDef>> _parseNumbering(
      Uint8List? numBytes) {
    final result = <String, Map<int, _NumberingLevelDef>>{};
    if (numBytes == null) return result;
    try {
      final doc =
          XmlDocument.parse(utf8.decode(numBytes, allowMalformed: true));
      final abstractDefs = <String, Map<int, _NumberingLevelDef>>{};
      for (final abs in doc.findAllElements('w:abstractNum')) {
        final absId = abs.getAttribute('w:abstractNumId') ?? '';
        if (absId.isEmpty) continue;
        final lvlMap = <int, _NumberingLevelDef>{};
        for (final lvl in abs.findElements('w:lvl')) {
          final ilvl = int.tryParse(lvl.getAttribute('w:ilvl') ?? '0') ?? 0;
          final fmt =
              lvl.getElement('w:numFmt')?.getAttribute('w:val') ?? 'bullet';
          final txt = lvl.getElement('w:lvlText')?.getAttribute('w:val') ?? '•';
          lvlMap[ilvl] = _NumberingLevelDef(numFmt: fmt, lvlText: txt);
        }
        abstractDefs[absId] = lvlMap;
      }
      for (final numEl in doc.findAllElements('w:num')) {
        final numId = numEl.getAttribute('w:numId') ?? '';
        final absRef =
            numEl.getElement('w:abstractNumId')?.getAttribute('w:val') ?? '';
        if (numId.isNotEmpty && abstractDefs.containsKey(absRef)) {
          result[numId] = abstractDefs[absRef]!;
        }
      }
    } catch (_) {}
    return result;
  }

  static bool? _xmlBoolProp(XmlElement parent, String tag) {
    final el = parent.getElement(tag);
    if (el == null) return null;
    final val = el.getAttribute('w:val')?.toLowerCase();
    if (val == '0' || val == 'false') return false;
    return true;
  }

  static double? _extractFontSize(XmlElement? rPr) {
    if (rPr == null) return null;
    final val =
        int.tryParse(rPr.getElement('w:sz')?.getAttribute('w:val') ?? '');
    if (val == null || val <= 0) return null;
    return (val / 2.0).clamp(8.5, 42.0);
  }

  static Color? _extractRunColor(
      XmlElement? rPr, Map<String, Color> themeColors) {
    if (rPr == null) return null;
    final clrEl = rPr.getElement('w:color');
    if (clrEl == null) return null;
    final hex = clrEl.getAttribute('w:val');
    final theme = clrEl.getAttribute('w:themeColor');
    return _resolveWordColor(hex ?? theme, themeColors);
  }

  static TextAlign? _parseAlign(String? jc) {
    switch (jc) {
      case 'center':
        return TextAlign.center;
      case 'right':
      case 'end':
        return TextAlign.right;
      case 'both':
      case 'distribute':
        return TextAlign.justify;
      case 'left':
      case 'start':
        return TextAlign.left;
      default:
        return null;
    }
  }

  static Color? _resolveWordColor(String? val, Map<String, Color> themeColors) {
    if (val == null || val.isEmpty || val.toLowerCase() == 'auto') return null;
    return OfficeZipReader.parseHexColor(val) ?? themeColors[val];
  }

  static Color? _highlightColorFromName(String? name) {
    switch (name?.toLowerCase()) {
      case 'yellow':
        return const Color(0xFFFEF08A);
      case 'green':
        return const Color(0xFFBBF7D0);
      case 'cyan':
        return const Color(0xFFA5F3FC);
      case 'magenta':
        return const Color(0xFFF5D0FE);
      case 'red':
        return const Color(0xFFFECACA);
      case 'lightGray':
      case 'lightgray':
        return const Color(0xFFE2E8F0);
      default:
        return null;
    }
  }

  static List<DocxBlock> _parseParagraphEl(
    XmlElement pEl, {
    required Map<String, Uint8List> entries,
    required Map<String, String> rels,
    required Map<String, Color> themeColors,
    required Map<String, _DocxStyleDef> styles,
    required Map<String, Map<int, _NumberingLevelDef>> numbering,
    required Map<String, int> listCounters,
  }) {
    final result = <DocxBlock>[];

    // Check explicit page break inside paragraph properties or runs
    final pPr = pEl.getElement('w:pPr');
    if (pPr?.getElement('w:pageBreakBefore') != null) {
      result.add(const DocxBlock(type: DocxBlockType.pageBreak));
    }

    // Collect embedded raster images (skip duplicate mc:Fallback branches)
    final seenImgRelIds = <String>{};
    for (final el in pEl.descendants.whereType<XmlElement>()) {
      if (el.ancestors
          .any((a) => a is XmlElement && a.name.qualified == 'mc:Fallback')) {
        continue;
      }
      String? rId;
      if (el.name.qualified == 'a:blip') {
        rId = el.getAttribute('r:embed') ?? el.getAttribute('r:link');
      } else if (el.name.qualified == 'v:imagedata') {
        rId = el.getAttribute('r:id');
      }
      if (rId != null && seenImgRelIds.add(rId)) {
        final target = rels[rId];
        if (target != null) {
          final imgBytes = entries[target];
          if (imgBytes != null &&
              OfficeZipReader.isDisplayableRasterImage(imgBytes, target)) {
            result.add(
                DocxBlock(type: DocxBlockType.image, imageBytes: imgBytes));
          } else if (target.toLowerCase().endsWith('.emf') ||
              target.toLowerCase().endsWith('.wmf')) {
            result.add(const DocxBlock(
              type: DocxBlockType.paragraph,
              warningNotice:
                  'Embedded EMF/WMF vector metafile is not supported for inline rendering.',
              runs: [
                DocxRunData(
                    text: '[Embedded Vector Graphic - Unsupported Format]',
                    italic: true)
              ],
            ));
          }
        }
      }
    }

    // Resolve paragraph style chain
    final pStyleId = pPr?.getElement('w:pStyle')?.getAttribute('w:val') ?? '';
    final styleDef = styles[pStyleId];
    int heading = styleDef?.headingLevel ?? 0;
    if (heading == 0) {
      final lower = pStyleId.toLowerCase();
      if (lower == 'title' || lower == 'heading1' || lower == '1') {
        heading = 1;
      } else if (lower == 'subtitle' || lower == 'heading2' || lower == '2') {
        heading = 2;
      } else if (lower == 'heading3' || lower == '3') {
        heading = 3;
      } else if (lower == 'heading4' || lower == '4') {
        heading = 4;
      }
    }

    final shdFill = pPr?.getElement('w:shd')?.getAttribute('w:fill');
    final shadingColor = (shdFill != null && shdFill.toUpperCase() != 'AUTO')
        ? OfficeZipReader.parseHexColor(shdFill)
        : null;
    final leftBdrHex = pPr
        ?.getElement('w:pBdr')
        ?.getElement('w:left')
        ?.getAttribute('w:color');
    final leftBorderColor = OfficeZipReader.parseHexColor(leftBdrHex);

    final align = _parseAlign(pPr?.getElement('w:jc')?.getAttribute('w:val')) ??
        styleDef?.align ??
        TextAlign.left;

    // List marker resolution (bullet vs numbered list)
    bool isBullet = false;
    String listMarker = '';
    int indentLvl = 0;
    final numPr = pPr?.getElement('w:numPr');
    if (numPr != null) {
      isBullet = true;
      indentLvl = int.tryParse(
              numPr.getElement('w:ilvl')?.getAttribute('w:val') ?? '0') ??
          0;
      final numId = numPr.getElement('w:numId')?.getAttribute('w:val') ?? '';
      final lvlDef = numbering[numId]?[indentLvl];
      if (lvlDef != null && lvlDef.numFmt != 'bullet') {
        final counterKey = '${numId}_$indentLvl';
        final nextNum = (listCounters[counterKey] ?? 0) + 1;
        listCounters[counterKey] = nextNum;
        if (lvlDef.numFmt == 'lowerLetter') {
          listMarker =
              '${String.fromCharCode(96 + ((nextNum - 1) % 26) + 1)}) ';
        } else if (lvlDef.numFmt == 'upperLetter') {
          listMarker =
              '${String.fromCharCode(64 + ((nextNum - 1) % 26) + 1)}. ';
        } else if (lvlDef.numFmt == 'lowerRoman') {
          listMarker = '${_toRoman(nextNum).toLowerCase()}. ';
        } else {
          listMarker = '$nextNum. ';
        }
      } else {
        listMarker = indentLvl == 0 ? '• ' : '◦ ';
      }
    }

    // Collect text runs (walking w:r and w:hyperlink children)
    final runs = <DocxRunData>[];
    bool hasTrailingPageBreak = false;

    void processRun(XmlElement rEl, {bool isHyperlink = false}) {
      if (rEl.ancestors
          .any((a) => a is XmlElement && a.name.qualified == 'mc:Fallback')) {
        return;
      }
      final rPr = rEl.getElement('w:rPr');
      final bold = _xmlBoolProp(rPr ?? rEl, 'w:b') ?? styleDef?.bold ?? false;
      final italic =
          _xmlBoolProp(rPr ?? rEl, 'w:i') ?? styleDef?.italic ?? false;
      final underline = (rPr?.getElement('w:u') != null
              ? (rPr!.getElement('w:u')!.getAttribute('w:val') ?? 'single') !=
                  'none'
              : (styleDef?.underline ?? false)) ||
          isHyperlink;
      final strike = rPr != null && (_xmlBoolProp(rPr, 'w:strike') ?? false);
      final fontSize = _extractFontSize(rPr) ?? styleDef?.fontSizePt;
      final color = _extractRunColor(rPr, themeColors) ??
          (isHyperlink ? const Color(0xFF2563EB) : styleDef?.color);
      final fontFamily = rPr?.getElement('w:rFonts')?.getAttribute('w:ascii') ??
          rPr?.getElement('w:rFonts')?.getAttribute('w:hAnsi') ??
          styleDef?.fontFamily;
      final hl = _highlightColorFromName(
          rPr?.getElement('w:highlight')?.getAttribute('w:val'));

      final buf = StringBuffer();
      for (final node in rEl.children.whereType<XmlElement>()) {
        final qName = node.name.qualified;
        if (qName == 'w:t' || qName == 'w:delText') {
          buf.write(node.innerText);
        } else if (qName == 'w:tab') {
          buf.write('    ');
        } else if (qName == 'w:br') {
          final brType = node.getAttribute('w:type');
          if (brType == 'page') {
            hasTrailingPageBreak = true;
          } else {
            buf.write('\n');
          }
        }
      }
      final txt = buf.toString();
      if (txt.isNotEmpty) {
        runs.add(DocxRunData(
          text: txt,
          bold: bold,
          italic: italic,
          underline: underline,
          strike: strike,
          fontFamily: fontFamily,
          fontSizePt: fontSize,
          color: color,
          highlightColor: hl,
        ));
      }
    }

    for (final child in pEl.children.whereType<XmlElement>()) {
      if (child.name.qualified == 'w:r') {
        processRun(child);
      } else if (child.name.qualified == 'w:hyperlink') {
        for (final hr in child.findElements('w:r')) {
          processRun(hr, isHyperlink: true);
        }
      }
    }

    if (runs.isNotEmpty) {
      result.add(DocxBlock(
        type: DocxBlockType.paragraph,
        runs: runs,
        headingLevel: heading,
        isBullet: isBullet,
        listMarker: listMarker,
        listIndentLevel: indentLvl,
        align: align,
        shadingColor: shadingColor,
        leftBorderColor: leftBorderColor,
      ));
    }

    if (hasTrailingPageBreak) {
      result.add(const DocxBlock(type: DocxBlockType.pageBreak));
    }

    return result;
  }

  static String _toRoman(int num) {
    const vals = [1000, 900, 500, 400, 100, 90, 50, 40, 10, 9, 5, 4, 1];
    const syms = [
      'M',
      'CM',
      'D',
      'CD',
      'C',
      'XC',
      'L',
      'XL',
      'X',
      'IX',
      'V',
      'IV',
      'I'
    ];
    var n = num.clamp(1, 3999);
    final sb = StringBuffer();
    for (int i = 0; i < vals.length; i++) {
      while (n >= vals[i]) {
        n -= vals[i];
        sb.write(syms[i]);
      }
    }
    return sb.toString();
  }

  static DocxBlock? _parseTableEl(
    XmlElement tblEl, {
    required Map<String, Uint8List> entries,
    required Map<String, String> rels,
    required Map<String, Color> themeColors,
  }) {
    final rows = <List<DocxTableCell>>[];
    int maxCols = 0;
    for (final tr in tblEl.findElements('w:tr')) {
      final cells = <DocxTableCell>[];
      for (final tc in tr.findElements('w:tc')) {
        final tcPr = tc.getElement('w:tcPr');
        final shdFill = tcPr?.getElement('w:shd')?.getAttribute('w:fill');
        final shading = (shdFill != null && shdFill.toUpperCase() != 'AUTO')
            ? OfficeZipReader.parseHexColor(shdFill)
            : null;
        final gridSpan = int.tryParse(
                tcPr?.getElement('w:gridSpan')?.getAttribute('w:val') ?? '1') ??
            1;

        final cellImages = <Uint8List>[];
        for (final el in tc.descendants.whereType<XmlElement>()) {
          if (el.ancestors.any(
              (a) => a is XmlElement && a.name.qualified == 'mc:Fallback')) {
            continue;
          }
          if (el.name.qualified == 'a:blip') {
            final rId = el.getAttribute('r:embed');
            if (rId != null && rels[rId] != null) {
              final b = entries[rels[rId]!];
              if (b != null &&
                  OfficeZipReader.isDisplayableRasterImage(b, rels[rId]!)) {
                cellImages.add(b);
              }
            }
          }
        }

        final cellRuns = <DocxRunData>[];
        final paras = <String>[];
        bool anyBold = false;
        for (final pEl in tc.findElements('w:p')) {
          final buf = StringBuffer();
          for (final rEl in pEl.findElements('w:r')) {
            final rPr = rEl.getElement('w:rPr');
            final bold = rPr != null && (_xmlBoolProp(rPr, 'w:b') ?? false);
            if (bold) anyBold = true;
            final color = _extractRunColor(rPr, themeColors);
            final txt = rEl.findElements('w:t').map((t) => t.innerText).join();
            if (txt.isNotEmpty) {
              buf.write(txt);
              cellRuns.add(DocxRunData(text: txt, bold: bold, color: color));
            }
          }
          final line = buf.toString().trim();
          if (line.isNotEmpty) {
            paras.add(line);
            if (cellRuns.isNotEmpty) {
              cellRuns.add(const DocxRunData(text: '\n'));
            }
          }
        }
        cells.add(DocxTableCell(
          text: paras.join('\n'),
          runs: cellRuns,
          isBold: anyBold,
          shadingColor: shading,
          images: cellImages,
        ));
        for (int s = 1; s < gridSpan; s++) {
          cells.add(const DocxTableCell(text: ''));
        }
      }
      if (cells.isNotEmpty) {
        if (cells.length > maxCols) maxCols = cells.length;
        rows.add(cells);
      }
    }
    if (rows.isEmpty || maxCols == 0) return null;

    final normalized = rows
        .map((r) => r.length < maxCols
            ? [
                ...r,
                ...List.generate(
                    maxCols - r.length, (_) => const DocxTableCell(text: ''))
              ]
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
    14,
    15,
    16,
    17,
    18,
    19,
    20,
    21,
    22,
    45,
    46,
    47,
  };

  static int _colRefToIndex(String ref) {
    final letters =
        RegExp(r'^[A-Za-z]+').firstMatch(ref)?.group(0)?.toUpperCase() ?? 'A';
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
    final dt = DateTime(1899, 12, 30).add(Duration(days: days));
    return DateFormat('dd MMM yyyy').format(dt);
  }

  static Color? _parseExcelColorTag(
      String xmlSnippet, Map<String, Color> themeColors) {
    final rgb =
        RegExp(r'\brgb="([0-9A-Fa-f]{6,8})"').firstMatch(xmlSnippet)?.group(1);
    if (rgb != null) return OfficeZipReader.parseHexColor(rgb);

    final themeIdx = int.tryParse(
        RegExp(r'\btheme="(\d+)"').firstMatch(xmlSnippet)?.group(1) ?? '');
    if (themeIdx != null) {
      const slots = [
        'lt1',
        'dk1',
        'lt2',
        'dk2',
        'accent1',
        'accent2',
        'accent3',
        'accent4',
        'accent5',
        'accent6'
      ];
      if (themeIdx >= 0 && themeIdx < slots.length) {
        final base = themeColors[slots[themeIdx]];
        if (base != null) {
          final tint = double.tryParse(RegExp(r'\btint="(-?[0-9.]+)"')
                  .firstMatch(xmlSnippet)
                  ?.group(1) ??
              '');
          if (tint != null) {
            if (tint > 0) {
              return Color.lerp(base, Colors.white, tint.clamp(0.0, 1.0));
            } else {
              return Color.lerp(base, Colors.black, (-tint).clamp(0.0, 1.0));
            }
          }
          return base;
        }
      }
    }
    return null;
  }

  static List<XlsxCellStyle> _parseCellStyles(
    Map<String, Uint8List> entries,
    Map<String, Color> themeColors,
  ) {
    final stylesBytes = entries['xl/styles.xml'];
    if (stylesBytes == null) return [];
    final xml = utf8.decode(stylesBytes, allowMalformed: true);

    final customDateFmtIds = <int>{};
    for (final m in RegExp(r'<numFmt\b([^>]*)/?>').allMatches(xml)) {
      final attrs = m.group(1) ?? '';
      final id = int.tryParse(
          RegExp(r'numFmtId="(\d+)"').firstMatch(attrs)?.group(1) ?? '');
      final code =
          (RegExp(r'formatCode="([^"]+)"').firstMatch(attrs)?.group(1) ?? '')
              .toLowerCase();
      if (id != null &&
          (code.contains('yy') ||
              code.contains('dd') ||
              code.contains('mmm'))) {
        customDateFmtIds.add(id);
      }
    }

    final fonts = <({bool bold, Color? color})>[];
    final fontsBlock = RegExp(r'<fonts\b[^>]*>(.*?)</fonts>', dotAll: true)
            .firstMatch(xml)
            ?.group(1) ??
        '';
    for (final fm in RegExp(r'<font\b[^>]*>(.*?)</font>', dotAll: true)
        .allMatches(fontsBlock)) {
      final fXml = fm.group(1) ?? '';
      final bold = fXml.contains('<b/>') || fXml.contains('<b ');
      final clrTag =
          RegExp(r'<color\b([^>]*)/?>').firstMatch(fXml)?.group(1) ?? '';
      fonts.add((bold: bold, color: _parseExcelColorTag(clrTag, themeColors)));
    }

    final fills = <Color?>[];
    final fillsBlock = RegExp(r'<fills\b[^>]*>(.*?)</fills>', dotAll: true)
            .firstMatch(xml)
            ?.group(1) ??
        '';
    for (final fm in RegExp(r'<fill\b[^>]*>(.*?)</fill>', dotAll: true)
        .allMatches(fillsBlock)) {
      final fXml = fm.group(1) ?? '';
      if (fXml.contains('patternType="none"') ||
          fXml.contains('patternType="gray125"')) {
        fills.add(null);
      } else {
        final fgTag =
            RegExp(r'<fgColor\b([^>]*)/?>').firstMatch(fXml)?.group(1) ?? '';
        fills.add(_parseExcelColorTag(fgTag, themeColors));
      }
    }

    final result = <XlsxCellStyle>[];
    final xfsBlock = RegExp(r'<cellXfs\b[^>]*>(.*?)</cellXfs>', dotAll: true)
            .firstMatch(xml)
            ?.group(1) ??
        '';
    for (final xm in RegExp(r'<xf\b([^>]*)(?:>.*?</xf>|/?>)', dotAll: true)
        .allMatches(xfsBlock)) {
      final attrs = xm.group(1) ?? '';
      final numFmtId = int.tryParse(
              RegExp(r'numFmtId="(\d+)"').firstMatch(attrs)?.group(1) ?? '') ??
          0;
      final fontId = int.tryParse(
              RegExp(r'fontId="(\d+)"').firstMatch(attrs)?.group(1) ?? '') ??
          0;
      final fillId = int.tryParse(
              RegExp(r'fillId="(\d+)"').firstMatch(attrs)?.group(1) ?? '') ??
          0;

      final f =
          fontId < fonts.length ? fonts[fontId] : (bold: false, color: null);
      final fill = fillId < fills.length ? fills[fillId] : null;
      final isDate = _builtInDateFormatIds.contains(numFmtId) ||
          customDateFmtIds.contains(numFmtId);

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

    final themeColors =
        OfficeZipReader.parseThemeColors(entries, 'xl/theme/theme1.xml');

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

    final styles = _parseCellStyles(entries, themeColors);

    final wbRels =
        OfficeZipReader.parseRels(entries, 'xl/_rels/workbook.xml.rels', 'xl');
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
        final na =
            int.tryParse(RegExp(r'(\d+)').firstMatch(a)?.group(1) ?? '0') ?? 0;
        final nb =
            int.tryParse(RegExp(r'(\d+)').firstMatch(b)?.group(1) ?? '0') ?? 0;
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
          final rAttr =
              RegExp(r'\br="([A-Za-z]+\d+)"').firstMatch(attrs)?.group(1);
          final tAttr =
              RegExp(r'\bt="([^"]+)"').firstMatch(attrs)?.group(1) ?? '';
          final sAttr = int.tryParse(
              RegExp(r'\bs="(\d+)"').firstMatch(attrs)?.group(1) ?? '');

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
              ? [
                  ...r,
                  ...List.generate(
                      maxCols - r.length, (_) => const XlsxCellData(value: ''))
                ]
              : r)
          .toList();

      if (normalized.isNotEmpty) {
        sheets[sInfo.name] = XlsxSheetData(name: sInfo.name, rows: normalized);
      }
    }

    return sheets;
  }
}
