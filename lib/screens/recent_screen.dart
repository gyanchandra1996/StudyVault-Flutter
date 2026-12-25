import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../database/pdf_repo.dart';
import '../models/pdf_document.dart';
import '../theme/app_design.dart';
import 'pdf_reader_screen.dart';

class RecentScreen extends StatefulWidget {
  const RecentScreen({super.key});

  @override
  State<RecentScreen> createState() => _RecentScreenState();
}

class _RecentScreenState extends State<RecentScreen> {
  final PdfRepo _pdfRepo = PdfRepo();
  List<PdfDocument> _recentPdfs = [];
  bool _isLoading = true;
  bool _hasLoadedOnce = false;

  @override
  void initState() {
    super.initState();
    _loadRecent(showLoading: true);
  }

  Future<void> _loadRecent({bool showLoading = false}) async {
    if (showLoading || !_hasLoadedOnce) {
      setState(() => _isLoading = true);
    }
    final list = await _pdfRepo.getRecentPdfs();
    if (!mounted) return;
    setState(() {
      _recentPdfs = list;
      _isLoading = false;
      _hasLoadedOnce = true;
    });
  }

  String _formatDate(int ms) {
    final dt = DateTime.fromMillisecondsSinceEpoch(ms);
    return DateFormat('dd MMM yyyy, hh:mm a').format(dt);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isHi = Localizations.localeOf(context).languageCode == 'hi';
    return Scaffold(
      backgroundColor:
          isDark ? AppDesign.scaffoldDark : AppDesign.scaffoldLight,
      appBar: AppBar(
        backgroundColor: isDark ? AppDesign.cardDark : Colors.white,
        foregroundColor: isDark ? Colors.white : AppDesign.textPrimaryLight,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        title: Text(isHi ? 'पठन इतिहास' : 'Reading History'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _recentPdfs.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 28),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.history,
                          size: 64,
                          color: AppDesign.subtitleColor(isDark),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          isHi
                              ? 'कोई हालिया पठन इतिहास नहीं'
                              : 'No Recent Reading History',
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
                              ? 'आपकी हाल में खोली गई PDF फ़ाइलें यहाँ दिखेंगी।'
                              : 'Your recently opened PDF documents will appear here.',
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
                  itemCount: _recentPdfs.length,
                  itemBuilder: (ctx, index) {
                    final pdf = _recentPdfs[index];
                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: AppDesign.cardDecoration(isDark, radius: 14),
                      child: ListTile(
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                        leading: CircleAvatar(
                          backgroundColor: isDark
                              ? AppDesign.greenVivid.withOpacity(0.22)
                              : const Color(0xFFF0FDF4),
                          child: Icon(
                            Icons.history,
                            color: AppDesign.brightenForDark(
                                AppDesign.greenVivid, isDark, 0.25),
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
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 2),
                            Text(
                              isHi
                                  ? 'अंतिम बार खोला गया: ${_formatDate(pdf.lastOpenedAt)}'
                                  : 'Last opened: ${_formatDate(pdf.lastOpenedAt)}',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppDesign.subtitleColor(isDark),
                              ),
                            ),
                            Text(
                              isHi
                                  ? 'प्रगति: पृष्ठ ${pdf.lastPage} / ${pdf.totalPages}'
                                  : 'Progress: Page ${pdf.lastPage} of ${pdf.totalPages}',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppDesign.subtitleColor(isDark),
                              ),
                            ),
                          ],
                        ),
                        trailing: Icon(
                          Icons.chevron_right,
                          color: AppDesign.subtitleColor(isDark),
                        ),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => PdfReaderScreen(pdf: pdf)),
                          ).then((_) => _loadRecent());
                        },
                      ),
                    );
                  },
                ),
    );
  }
}
