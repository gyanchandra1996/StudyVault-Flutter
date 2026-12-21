import 'dart:io';
import 'package:flutter/material.dart';
import '../database/ebook_repo.dart';
import '../database/pdf_repo.dart';
import '../database/recent_files_repo.dart';
import '../l10n/l10n_ext.dart';
import '../models/ebook_item.dart';
import '../models/pdf_document.dart';
import '../models/recent_file_item.dart';
import '../services/continue_reading_service.dart';
import '../theme/app_design.dart';
import 'all_in_one_file_viewer_screen.dart';
import 'ebook_library_screen.dart';
import 'pdf_reader_screen.dart';

/// Opens a Continue Reading item from its last saved reading position.
Future<void> openContinueReadingItem(
    BuildContext context, RecentFileItem item) async {
  if (item.sourceType == 'ebook_repo' && item.sourceId != null) {
    final all = await EbookRepo().getAllEbooks();
    final match = all.where((e) => e.id == item.sourceId).toList();
    if (match.isNotEmpty && context.mounted) {
      final EbookItem ebook = match.first;
      if (ebook.isPdf) {
        if (!File(ebook.filePath).existsSync()) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content: Text('E-Book PDF file not found on device.')),
          );
          return;
        }
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => PdfReaderScreen(
              pdf: PdfDocument(
                title: ebook.title,
                localPath: ebook.filePath,
                fileSize: File(ebook.filePath).lengthSync(),
                totalPages: ebook.totalPages,
                lastPage: ebook.lastPage,
              ),
              onProgressChanged: (page, total) {
                if (ebook.id != null) {
                  EbookRepo().updateProgress(ebook.id!, page, total);
                }
              },
            ),
          ),
        );
      } else {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => EbookImageReaderScreen(
              ebook: ebook,
              onUpdated: () => ContinueReadingService.instance.refresh(),
            ),
          ),
        );
      }
      await ContinueReadingService.instance.refresh();
      return;
    }
  }

  if (item.sourceType == 'pdf_repo' && item.sourceId != null) {
    final pdf = await PdfRepo().getPdfById(item.sourceId!);
    if (pdf != null && context.mounted) {
      if (!File(pdf.localPath).existsSync()) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('PDF file not found on device.')),
        );
        return;
      }
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => PdfReaderScreen(pdf: pdf)),
      );
      await ContinueReadingService.instance.refresh();
      return;
    }
  }

  if (context.mounted) {
    if (!File(item.path).existsSync()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Document file no longer exists on device.')),
      );
      await RecentFilesRepo.instance.removeAfterFileDeleted(item.path);
      await ContinueReadingService.instance.refresh();
      return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AllInOneFileViewerScreen(
          initialFilePath: item.path,
          initialPage: item.lastPage,
          initialScrollOffset: item.scrollOffset,
        ),
      ),
    );
    await ContinueReadingService.instance.refresh();
  }
}

class ContinueReadingScreen extends StatefulWidget {
  const ContinueReadingScreen({super.key});

  @override
  State<ContinueReadingScreen> createState() => _ContinueReadingScreenState();
}

class _ContinueReadingScreenState extends State<ContinueReadingScreen> {
  final ContinueReadingService _service = ContinueReadingService.instance;
  final TextEditingController _searchCtrl = TextEditingController();
  String _filterType = 'all';

  @override
  void initState() {
    super.initState();
    _service.refresh();
    _service.addListener(_onChanged);
  }

  @override
  void dispose() {
    _service.removeListener(_onChanged);
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isHi = context.isHindi;
    final q = _searchCtrl.text.trim().toLowerCase();

    final filtered = _service.items.where((item) {
      if (_filterType == 'pdf' && !item.fileType.contains('pdf')) return false;
      if (_filterType == 'ebook' && !item.sourceType.contains('ebook')) {
        return false;
      }
      if (_filterType == 'docs' &&
          (item.fileType.contains('pdf') ||
              item.sourceType.contains('ebook'))) {
        return false;
      }
      if (q.isNotEmpty && !item.title.toLowerCase().contains(q)) return false;
      return true;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(
          context.l10n.continueReadingTitle,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16.5),
        ),
        backgroundColor: AppDesign.primary,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: SmartDeskBackdrop(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
              child: TextField(
                controller: _searchCtrl,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: context.l10n.commonSearch,
                  prefixIcon: const Icon(Icons.search),
                  filled: true,
                  fillColor: isDark ? AppDesign.cardDark : Colors.white,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14)),
                  isDense: true,
                ),
              ),
            ),
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  for (final f in [
                    ('all', isHi ? 'सभी' : 'All'),
                    ('pdf', 'PDF'),
                    ('ebook', isHi ? 'ई-बुक' : 'E-Books'),
                    ('docs', isHi ? 'दस्तावेज़' : 'Docs / PPT / XLS / MD'),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(
                          f.$2,
                          style: TextStyle(
                            fontSize: 12,
                            color: _filterType == f.$1 ? Colors.white : null,
                          ),
                        ),
                        selected: _filterType == f.$1,
                        selectedColor: AppDesign.primary,
                        onSelected: (_) => setState(() => _filterType = f.$1),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Expanded(
              child: filtered.isEmpty
                  ? Center(
                      child: Text(
                        context.l10n.noRecentReading,
                        style: const TextStyle(color: Colors.grey),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, idx) => ContinueReadingCardTile(
                        item: filtered[idx],
                        isDark: isDark,
                        onOpen: () =>
                            openContinueReadingItem(context, filtered[idx]),
                        onRemove: () => _service.removeItem(filtered[idx]),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class ContinueReadingCardTile extends StatelessWidget {
  final RecentFileItem item;
  final bool isDark;
  final VoidCallback onOpen;
  final VoidCallback onRemove;

  const ContinueReadingCardTile({
    super.key,
    required this.item,
    required this.isDark,
    required this.onOpen,
    required this.onRemove,
  });

  ({String badge, Color bg, Color fg, IconData icon}) _styleForType(String ft) {
    final lower = ft.toLowerCase();
    if (lower.contains('ebook')) {
      return (
        badge: 'EBOOK',
        bg: AppDesign.greenBg,
        fg: AppDesign.greenAccent,
        icon: Icons.menu_book_rounded
      );
    }
    if (lower.contains('pdf')) {
      return (
        badge: 'PDF',
        bg: AppDesign.roseBg,
        fg: AppDesign.roseAccent,
        icon: Icons.picture_as_pdf_rounded
      );
    }
    if (lower.contains('doc')) {
      return (
        badge: 'DOCX',
        bg: AppDesign.blueBg,
        fg: AppDesign.blueAccent,
        icon: Icons.description_rounded
      );
    }
    if (lower.contains('ppt')) {
      return (
        badge: 'PPTX',
        bg: AppDesign.orangeBg,
        fg: AppDesign.orangeAccent,
        icon: Icons.slideshow_rounded
      );
    }
    if (lower.contains('xls') || lower.contains('csv')) {
      return (
        badge: 'XLSX',
        bg: AppDesign.greenBg,
        fg: AppDesign.greenAccent,
        icon: Icons.table_chart_rounded
      );
    }
    if (lower == 'md' || lower == 'markdown') {
      return (
        badge: 'MD',
        bg: AppDesign.purpleBg,
        fg: AppDesign.primary,
        icon: Icons.article_rounded
      );
    }
    return (
      badge: lower.toUpperCase().isEmpty ? 'FILE' : lower.toUpperCase(),
      bg: AppDesign.purpleBg,
      fg: AppDesign.primary,
      icon: Icons.insert_drive_file_rounded,
    );
  }

  @override
  Widget build(BuildContext context) {
    final st = _styleForType(item.fileType);
    final pct = item.progressPercent.clamp(0.0, 100.0);
    final hasCover =
        item.coverPath.isNotEmpty && File(item.coverPath).existsSync();

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(11),
          decoration: AppDesign.cardDecoration(isDark, radius: 16),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(11),
                child: hasCover
                    ? Image.file(
                        File(item.coverPath),
                        width: 44,
                        height: 52,
                        fit: BoxFit.cover,
                      )
                    : Container(
                        width: 44,
                        height: 52,
                        color: st.bg,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(st.icon, size: 20, color: st.fg),
                            const SizedBox(height: 2),
                            Text(
                              st.badge,
                              style: TextStyle(
                                fontSize: 8.5,
                                fontWeight: FontWeight.w800,
                                color: st.fg,
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppDesign.cardTitle(isDark).copyWith(fontSize: 13),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 1.5),
                          decoration: BoxDecoration(
                              color: st.bg,
                              borderRadius: BorderRadius.circular(6)),
                          child: Text(
                            st.badge,
                            style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                color: st.fg),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            item.lastPositionLabel.isNotEmpty
                                ? item.lastPositionLabel
                                : 'Page ${item.lastPage} / ${item.totalPages}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 11, color: Colors.grey),
                          ),
                        ),
                        Text(
                          '${pct.round()}%',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: st.fg,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: (pct / 100.0).clamp(0.0, 1.0),
                        minHeight: 5,
                        backgroundColor: Colors.grey.withOpacity(0.18),
                        color: st.fg,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: context.l10n.removeFromContinueReading,
                icon: const Icon(Icons.close_rounded,
                    size: 18, color: Colors.grey),
                onPressed: onRemove,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
