import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../database/pdf_repo.dart';
import '../models/pdf_document.dart';
import '../providers/settings_provider.dart';
import '../theme/app_design.dart';

class RecycleBinScreen extends StatefulWidget {
  const RecycleBinScreen({super.key});

  @override
  State<RecycleBinScreen> createState() => _RecycleBinScreenState();
}

class _RecycleBinScreenState extends State<RecycleBinScreen> {
  final PdfRepo _pdfRepo = PdfRepo();
  List<PdfDocument> _binList = [];
  bool _isLoading = true;
  bool _hasLoadedOnce = false;

  @override
  void initState() {
    super.initState();
    _loadBin(showLoading: true);
  }

  Future<void> _loadBin({bool showLoading = false}) async {
    if (showLoading || !_hasLoadedOnce) {
      setState(() => _isLoading = true);
    }
    final list = await _pdfRepo.getRecycleBinPdfs();
    if (!mounted) return;
    setState(() {
      _binList = list;
      _isLoading = false;
      _hasLoadedOnce = true;
    });
  }

  void _restorePdf(PdfDocument pdf) async {
    final isHi = Localizations.localeOf(context).languageCode == 'hi';
    if (pdf.id != null) {
      await _pdfRepo.restoreFromBin(pdf.id!);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(isHi
                ? '"${pdf.title}" पुनर्स्थापित किया गया'
                : 'Restored "${pdf.title}"')),
      );
      _loadBin();
    }
  }

  void _permanentDelete(PdfDocument pdf) {
    final isHi = Localizations.localeOf(context).languageCode == 'hi';
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isHi ? 'स्थायी रूप से हटाएं?' : 'Permanently Delete?'),
        content: Text(isHi
            ? 'क्या आप "${pdf.title}" को स्थायी रूप से हटाना चाहते हैं? इसे वापस नहीं लाया जा सकता।'
            : 'Are you sure you want to permanently delete "${pdf.title}"? This cannot be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(isHi ? 'रद्द करें' : 'Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () async {
              if (pdf.id != null) {
                await _pdfRepo.permanentlyDelete(pdf.id!, pdf.localPath);
                Navigator.pop(ctx);
                _loadBin();
              }
            },
            child: Text(isHi ? 'हमेशा के लिए हटाएं' : 'Delete Forever'),
          ),
        ],
      ),
    );
  }

  void _emptyBin() {
    final isHi = Localizations.localeOf(context).languageCode == 'hi';
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isHi ? 'रीसायकल बिन खाली करें?' : 'Empty Recycle Bin?'),
        content: Text(isHi
            ? 'रीसायकल बिन के सभी दस्तावेज़ डिवाइस स्टोरेज से स्थायी रूप से हट जाएंगे।'
            : 'All recycled documents will be permanently removed from device storage.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(isHi ? 'रद्द करें' : 'Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () async {
              await _pdfRepo.emptyRecycleBin();
              Navigator.pop(ctx);
              _loadBin();
            },
            child: Text(isHi ? 'सभी खाली करें' : 'Empty All'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isHi = Localizations.localeOf(context).languageCode == 'hi';
    final settings = Provider.of<SettingsProvider>(context);
    return Scaffold(
      backgroundColor:
          isDark ? AppDesign.scaffoldDark : AppDesign.scaffoldLight,
      appBar: AppBar(
        backgroundColor: isDark ? AppDesign.cardDark : Colors.white,
        foregroundColor: isDark ? Colors.white : AppDesign.textPrimaryLight,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        title: Text(isHi ? 'रीसायकल बिन' : 'Recycle Bin'),
        actions: [
          if (_binList.isNotEmpty && settings.canDelete)
            TextButton.icon(
              onPressed: _emptyBin,
              icon: Icon(
                Icons.delete_forever,
                color: AppDesign.brightenForDark(Colors.red, isDark, 0.3),
              ),
              label: Text(
                isHi ? 'बिन खाली करें' : 'Empty Bin',
                style: TextStyle(
                  color: AppDesign.brightenForDark(Colors.red, isDark, 0.3),
                ),
              ),
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _binList.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 28),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.delete_outline,
                          size: 64,
                          color: AppDesign.subtitleColor(isDark),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          isHi ? 'रीसायकल बिन खाली है' : 'Recycle Bin is Empty',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: isDark
                                ? Colors.white
                                : AppDesign.textPrimaryLight,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          isHi
                              ? 'हटाए गए स्टडी नोट्स यहाँ सुरक्षित रहते हैं जब तक आप उन्हें पुनर्स्थापित या स्थायी रूप से हटा न दें।'
                              : 'Soft-deleted study notes will stay here safely until you restore or permanently delete them.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              color: AppDesign.subtitleColor(isDark)),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(14),
                  itemCount: _binList.length,
                  itemBuilder: (ctx, index) {
                    final pdf = _binList[index];
                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: AppDesign.cardDecoration(isDark, radius: 14),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: isDark
                              ? Colors.red.withOpacity(0.22)
                              : const Color(0xFFFEE2E2),
                          child: Icon(
                            Icons.delete_outline,
                            color: AppDesign.brightenForDark(
                                Colors.red, isDark, 0.3),
                          ),
                        ),
                        title: Text(
                          pdf.title,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: isDark
                                ? Colors.white
                                : AppDesign.textPrimaryLight,
                          ),
                        ),
                        subtitle: Text(
                          '${(pdf.fileSize / 1024 / 1024).toStringAsFixed(1)} MB • ${pdf.totalPages} pages',
                          style:
                              TextStyle(color: AppDesign.subtitleColor(isDark)),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (settings.canManageFiles || settings.canEdit)
                              IconButton(
                                icon: Icon(
                                  Icons.restore,
                                  color: AppDesign.brightenForDark(
                                      AppDesign.greenVivid, isDark, 0.25),
                                ),
                                tooltip: isHi ? 'पुनर्स्थापित करें' : 'Restore',
                                onPressed: () => _restorePdf(pdf),
                              ),
                            if (settings.canDelete)
                              IconButton(
                                icon: Icon(
                                  Icons.delete_forever,
                                  color: AppDesign.brightenForDark(
                                      Colors.red, isDark, 0.3),
                                ),
                                tooltip: isHi
                                    ? 'हमेशा के लिए हटाएं'
                                    : 'Delete Forever',
                                onPressed: () => _permanentDelete(pdf),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}
