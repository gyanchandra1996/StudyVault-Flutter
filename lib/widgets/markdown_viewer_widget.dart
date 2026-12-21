import 'dart:io';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:url_launcher/url_launcher.dart';
import '../theme/app_design.dart';

/// Offline rich Markdown renderer supporting headings, bold/italic/strikethrough,
/// inline code, fenced code blocks with copy, GFM tables, lists, task checkboxes,
/// blockquotes, horizontal rules, clickable links, and local/network images.
class MarkdownViewerWidget extends StatelessWidget {
  final String markdown;
  final String? baseDirectory;
  final double zoomScale;
  final ScrollController? scrollController;
  final bool? forceDark;

  const MarkdownViewerWidget({
    super.key,
    required this.markdown,
    this.baseDirectory,
    this.zoomScale = 1.0,
    this.scrollController,
    this.forceDark,
  });

  @override
  Widget build(BuildContext context) {
    final isDark =
        forceDark ?? (Theme.of(context).brightness == Brightness.dark);
    final blocks = _parseMarkdownBlocks(markdown);
    final baseFontSize = 14.5 * zoomScale;

    return ListView.builder(
      controller: scrollController,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 36),
      itemCount: blocks.length,
      itemBuilder: (ctx, idx) =>
          _buildBlock(ctx, blocks[idx], isDark, baseFontSize),
    );
  }

  Widget _buildBlock(
      BuildContext context, _MdBlock block, bool isDark, double baseSize) {
    final textCol = isDark ? const Color(0xFFE2E8F0) : const Color(0xFF1E293B);
    final mutedCol = isDark ? Colors.white60 : const Color(0xFF64748B);

    switch (block.type) {
      case _MdBlockType.heading:
        final lvl = block.level.clamp(1, 6);
        final scale = [1.68, 1.44, 1.26, 1.14, 1.05, 1.0][lvl - 1];
        return Padding(
          padding: EdgeInsets.only(top: lvl == 1 ? 10 : 14, bottom: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildRichText(
                context,
                block.text,
                TextStyle(
                  fontSize: baseSize * scale,
                  fontWeight: FontWeight.w800,
                  color: lvl <= 2
                      ? (isDark ? Colors.white : const Color(0xFF1E1B4B))
                      : textCol,
                  height: 1.3,
                ),
                isDark,
              ),
              if (lvl <= 2)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Divider(
                      height: 1, color: AppDesign.primary.withOpacity(0.2)),
                ),
            ],
          ),
        );

      case _MdBlockType.hr:
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Divider(thickness: 1.2, color: Colors.grey.withOpacity(0.3)),
        );

      case _MdBlockType.codeBlock:
        return Container(
          margin: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.withOpacity(0.25)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color:
                      isDark ? Colors.white10 : Colors.black.withOpacity(0.04),
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(12)),
                ),
                child: Row(
                  children: [
                    Text(
                      block.lang.isEmpty ? 'code' : block.lang,
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: mutedCol),
                    ),
                    const Spacer(),
                    InkWell(
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: block.text));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                              content: Text('Code copied to clipboard'),
                              duration: Duration(seconds: 1)),
                        );
                      },
                      child: Row(
                        children: [
                          Icon(Icons.copy_rounded, size: 13, color: mutedCol),
                          const SizedBox(width: 4),
                          Text('Copy',
                              style: TextStyle(
                                  fontSize: 11,
                                  color: mutedCol,
                                  fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.all(12),
                child: SelectableText(
                  block.text,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: baseSize * 0.88,
                    color: isDark
                        ? const Color(0xFF93C5FD)
                        : const Color(0xFF0F172A),
                    height: 1.45,
                  ),
                ),
              ),
            ],
          ),
        );

      case _MdBlockType.blockquote:
        return Container(
          margin: const EdgeInsets.symmetric(vertical: 6),
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          decoration: BoxDecoration(
            color: isDark
                ? AppDesign.primary.withOpacity(0.12)
                : AppDesign.purpleBg.withOpacity(0.65),
            border: const Border(
                left: BorderSide(color: AppDesign.primary, width: 3.5)),
            borderRadius:
                const BorderRadius.horizontal(right: Radius.circular(10)),
          ),
          child: _buildRichText(
            context,
            block.text,
            TextStyle(
              fontSize: baseSize,
              fontStyle: FontStyle.italic,
              color: isDark ? Colors.white70 : const Color(0xFF312E81),
              height: 1.45,
            ),
            isDark,
          ),
        );

      case _MdBlockType.listItem:
        return Padding(
          padding: EdgeInsets.only(
              left: 12.0 + (block.indent * 16.0), top: 3, bottom: 3),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (block.taskChecked != null)
                Padding(
                  padding: const EdgeInsets.only(right: 6, top: 2),
                  child: Icon(
                    block.taskChecked!
                        ? Icons.check_box_rounded
                        : Icons.check_box_outline_blank_rounded,
                    size: baseSize * 1.1,
                    color:
                        block.taskChecked! ? AppDesign.greenAccent : mutedCol,
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Text(
                    block.marker.isNotEmpty ? block.marker : '•',
                    style: TextStyle(
                        fontSize: baseSize,
                        fontWeight: FontWeight.w800,
                        color: AppDesign.primary),
                  ),
                ),
              Expanded(
                child: _buildRichText(
                  context,
                  block.text,
                  TextStyle(fontSize: baseSize, color: textCol, height: 1.48),
                  isDark,
                ),
              ),
            ],
          ),
        );

      case _MdBlockType.table:
        if (block.rows.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Table(
              defaultColumnWidth: const IntrinsicColumnWidth(),
              border: TableBorder.all(
                  color: Colors.grey.withOpacity(0.35), width: 0.9),
              children: List.generate(block.rows.length, (rIdx) {
                final isHeader = rIdx == 0;
                return TableRow(
                  decoration: BoxDecoration(
                    color: isHeader
                        ? (isDark
                            ? AppDesign.primary.withOpacity(0.22)
                            : AppDesign.purpleBg)
                        : (rIdx.isOdd
                            ? (isDark
                                ? Colors.white.withOpacity(0.03)
                                : const Color(0xFFF8FAFC))
                            : null),
                  ),
                  children: block.rows[rIdx].map((cell) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 7),
                      child: _buildRichText(
                        context,
                        cell,
                        TextStyle(
                          fontSize: baseSize * 0.92,
                          fontWeight:
                              isHeader ? FontWeight.w800 : FontWeight.w500,
                          color: textCol,
                        ),
                        isDark,
                      ),
                    );
                  }).toList(),
                );
              }),
            ),
          ),
        );

      case _MdBlockType.image:
        return _buildImageBlock(block, baseSize, mutedCol);

      case _MdBlockType.paragraph:
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: _buildRichText(
            context,
            block.text,
            TextStyle(fontSize: baseSize, color: textCol, height: 1.52),
            isDark,
          ),
        );
    }
  }

  Widget _buildImageBlock(_MdBlock block, double baseSize, Color mutedCol) {
    final src = block.imageUrl.trim();
    Widget? imgWidget;
    if (src.startsWith('http://') || src.startsWith('https://')) {
      imgWidget = Image.network(
        src,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) =>
            Text('[Image: $src]', style: TextStyle(color: mutedCol)),
      );
    } else if (src.isNotEmpty) {
      final resolved = p.isAbsolute(src)
          ? src
          : (baseDirectory != null
              ? p.normalize(p.join(baseDirectory!, src))
              : src);
      final f = File(resolved);
      if (f.existsSync()) {
        imgWidget = Image.file(f, fit: BoxFit.contain);
      }
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (imgWidget != null)
            ClipRRect(borderRadius: BorderRadius.circular(10), child: imgWidget)
          else
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey.withOpacity(0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                block.text.isNotEmpty
                    ? '[Image: ${block.text}]'
                    : '[Image: $src]',
                style: TextStyle(fontSize: baseSize * 0.85, color: mutedCol),
              ),
            ),
          if (block.text.isNotEmpty && imgWidget != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(block.text,
                  style: TextStyle(fontSize: baseSize * 0.82, color: mutedCol)),
            ),
        ],
      ),
    );
  }

  Widget _buildRichText(
      BuildContext context, String input, TextStyle baseStyle, bool isDark) {
    final spans = _parseInlineSpans(context, input, baseStyle, isDark);
    return RichText(text: TextSpan(children: spans));
  }

  List<InlineSpan> _parseInlineSpans(
    BuildContext context,
    String text,
    TextStyle baseStyle,
    bool isDark,
  ) {
    final spans = <InlineSpan>[];
    final tokenRegex = RegExp(
      r'(`[^`]+`|\*\*\*[^*]+\*\*\*|\*\*[^*]+\*\*|__[^_]+__|~~[^~]+~~|\*[^*]+\*|_[^_]+_|\[[^\]]+\]\([^)]+\))',
    );
    int last = 0;
    for (final m in tokenRegex.allMatches(text)) {
      if (m.start > last) {
        spans.add(
            TextSpan(text: text.substring(last, m.start), style: baseStyle));
      }
      final tok = m.group(0)!;
      if (tok.startsWith('`') && tok.endsWith('`') && tok.length >= 2) {
        spans.add(TextSpan(
          text: ' ${tok.substring(1, tok.length - 1)} ',
          style: baseStyle.copyWith(
            fontFamily: 'monospace',
            fontSize: (baseStyle.fontSize ?? 14) * 0.9,
            backgroundColor: isDark ? Colors.white12 : const Color(0xFFE2E8F0),
          ),
        ));
      } else if (tok.startsWith('***') &&
          tok.endsWith('***') &&
          tok.length >= 6) {
        spans.add(TextSpan(
          text: tok.substring(3, tok.length - 3),
          style: baseStyle.copyWith(
              fontWeight: FontWeight.w800, fontStyle: FontStyle.italic),
        ));
      } else if ((tok.startsWith('**') && tok.endsWith('**')) ||
          (tok.startsWith('__') && tok.endsWith('__'))) {
        spans.add(TextSpan(
          text: tok.substring(2, tok.length - 2),
          style: baseStyle.copyWith(fontWeight: FontWeight.w800),
        ));
      } else if (tok.startsWith('~~') && tok.endsWith('~~')) {
        spans.add(TextSpan(
          text: tok.substring(2, tok.length - 2),
          style: baseStyle.copyWith(decoration: TextDecoration.lineThrough),
        ));
      } else if ((tok.startsWith('*') && tok.endsWith('*')) ||
          (tok.startsWith('_') && tok.endsWith('_'))) {
        spans.add(TextSpan(
          text: tok.substring(1, tok.length - 1),
          style: baseStyle.copyWith(fontStyle: FontStyle.italic),
        ));
      } else if (tok.startsWith('[')) {
        final lm = RegExp(r'^\[([^\]]+)\]\(([^)]+)\)$').firstMatch(tok);
        if (lm != null) {
          final label = lm.group(1)!;
          final url = lm.group(2)!.trim();
          spans.add(TextSpan(
            text: label,
            style: baseStyle.copyWith(
              color: const Color(0xFF2563EB),
              decoration: TextDecoration.underline,
              fontWeight: FontWeight.w600,
            ),
            recognizer: TapGestureRecognizer()
              ..onTap = () async {
                final uri = Uri.tryParse(url);
                if (uri != null &&
                    (uri.scheme == 'http' ||
                        uri.scheme == 'https' ||
                        uri.scheme == 'mailto')) {
                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                }
              },
          ));
        } else {
          spans.add(TextSpan(text: tok, style: baseStyle));
        }
      }
      last = m.end;
    }
    if (last < text.length) {
      spans.add(TextSpan(text: text.substring(last), style: baseStyle));
    }
    return spans;
  }

  static List<_MdBlock> _parseMarkdownBlocks(String raw) {
    final lines =
        raw.replaceAll('\r\n', '\n').replaceAll('\r', '\n').split('\n');
    final blocks = <_MdBlock>[];
    int i = 0;

    while (i < lines.length) {
      final line = lines[i];
      final trimmed = line.trim();

      if (trimmed.isEmpty) {
        i++;
        continue;
      }

      // Fenced Code Block ```
      if (trimmed.startsWith('```')) {
        final lang = trimmed.substring(3).trim();
        i++;
        final buf = <String>[];
        while (i < lines.length && !lines[i].trim().startsWith('```')) {
          buf.add(lines[i]);
          i++;
        }
        if (i < lines.length) i++;
        blocks.add(_MdBlock(
            type: _MdBlockType.codeBlock, text: buf.join('\n'), lang: lang));
        continue;
      }

      // Headings # .. ######
      final hMatch = RegExp(r'^(#{1,6})\s+(.*)$').firstMatch(trimmed);
      if (hMatch != null) {
        blocks.add(_MdBlock(
          type: _MdBlockType.heading,
          level: hMatch.group(1)!.length,
          text: hMatch.group(2)!.trim(),
        ));
        i++;
        continue;
      }

      // Horizontal Rule --- / *** / ___
      if (RegExp(r'^(-{3,}|\*{3,}|_{3,})$').hasMatch(trimmed)) {
        blocks.add(const _MdBlock(type: _MdBlockType.hr));
        i++;
        continue;
      }

      // Standalone Image ![alt](url)
      final imgMatch =
          RegExp(r'^!\[([^\]]*)\]\(([^)]+)\)$').firstMatch(trimmed);
      if (imgMatch != null) {
        blocks.add(_MdBlock(
          type: _MdBlockType.image,
          text: imgMatch.group(1)!,
          imageUrl: imgMatch.group(2)!,
        ));
        i++;
        continue;
      }

      // Blockquote >
      if (trimmed.startsWith('>')) {
        final quoteLines = <String>[];
        while (i < lines.length && lines[i].trim().startsWith('>')) {
          quoteLines.add(lines[i].trim().replaceFirst(RegExp(r'^>\s?'), ''));
          i++;
        }
        blocks.add(_MdBlock(
            type: _MdBlockType.blockquote, text: quoteLines.join('\n')));
        continue;
      }

      // GFM Table
      if (trimmed.contains('|') &&
          i + 1 < lines.length &&
          RegExp(r'^\|?[\s:\-|]+\|[\s:\-|]*$').hasMatch(lines[i + 1].trim())) {
        final rows = <List<String>>[];
        List<String> splitRow(String r) {
          var s = r.trim();
          if (s.startsWith('|')) s = s.substring(1);
          if (s.endsWith('|')) s = s.substring(0, s.length - 1);
          return s.split('|').map((c) => c.trim()).toList();
        }

        rows.add(splitRow(trimmed));
        i += 2; // Skip separator row
        while (i < lines.length &&
            lines[i].trim().contains('|') &&
            lines[i].trim().isNotEmpty) {
          rows.add(splitRow(lines[i]));
          i++;
        }
        blocks.add(_MdBlock(type: _MdBlockType.table, rows: rows));
        continue;
      }

      // Unordered / Task / Ordered List Items
      final taskMatch =
          RegExp(r'^(\s*)[-*+]\s+\[([ xX])\]\s+(.*)$').firstMatch(line);
      if (taskMatch != null) {
        blocks.add(_MdBlock(
          type: _MdBlockType.listItem,
          indent: (taskMatch.group(1)!.length ~/ 2).clamp(0, 4),
          taskChecked: taskMatch.group(2)!.toLowerCase() == 'x',
          text: taskMatch.group(3)!,
        ));
        i++;
        continue;
      }

      final ulMatch = RegExp(r'^(\s*)[-*+]\s+(.*)$').firstMatch(line);
      if (ulMatch != null) {
        blocks.add(_MdBlock(
          type: _MdBlockType.listItem,
          indent: (ulMatch.group(1)!.length ~/ 2).clamp(0, 4),
          marker: '•',
          text: ulMatch.group(2)!,
        ));
        i++;
        continue;
      }

      final olMatch = RegExp(r'^(\s*)(\d+\.)\s+(.*)$').firstMatch(line);
      if (olMatch != null) {
        blocks.add(_MdBlock(
          type: _MdBlockType.listItem,
          indent: (olMatch.group(1)!.length ~/ 2).clamp(0, 4),
          marker: olMatch.group(2)!,
          text: olMatch.group(3)!,
        ));
        i++;
        continue;
      }

      // Paragraph accumulation
      final pLines = <String>[trimmed];
      i++;
      while (i < lines.length) {
        final next = lines[i].trim();
        if (next.isEmpty ||
            next.startsWith('#') ||
            next.startsWith('```') ||
            next.startsWith('>') ||
            RegExp(r'^[-*+]\s+').hasMatch(next) ||
            RegExp(r'^\d+\.\s+').hasMatch(next)) {
          break;
        }
        pLines.add(next);
        i++;
      }
      blocks
          .add(_MdBlock(type: _MdBlockType.paragraph, text: pLines.join(' ')));
    }
    return blocks;
  }
}

enum _MdBlockType {
  heading,
  paragraph,
  listItem,
  codeBlock,
  table,
  blockquote,
  hr,
  image
}

class _MdBlock {
  final _MdBlockType type;
  final String text;
  final int level;
  final int indent;
  final String marker;
  final bool? taskChecked;
  final String lang;
  final String imageUrl;
  final List<List<String>> rows;

  const _MdBlock({
    required this.type,
    this.text = '',
    this.level = 1,
    this.indent = 0,
    this.marker = '',
    this.taskChecked,
    this.lang = '',
    this.imageUrl = '',
    this.rows = const [],
  });
}
