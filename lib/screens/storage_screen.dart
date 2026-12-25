import 'package:flutter/material.dart';
import '../database/pdf_repo.dart';
import '../theme/app_design.dart';
import 'recycle_bin_screen.dart';

class StorageScreen extends StatefulWidget {
  const StorageScreen({super.key});

  @override
  State<StorageScreen> createState() => _StorageScreenState();
}

class _StorageScreenState extends State<StorageScreen> {
  final PdfRepo _pdfRepo = PdfRepo();
  Map<String, dynamic> _stats = {};
  bool _isLoading = true;
  bool _hasLoadedOnce = false;

  @override
  void initState() {
    super.initState();
    _loadStats(showLoading: true);
  }

  Future<void> _loadStats({bool showLoading = false}) async {
    if (showLoading || !_hasLoadedOnce) {
      setState(() => _isLoading = true);
    }
    final stats = await _pdfRepo.getStorageStats();
    if (!mounted) return;
    setState(() {
      _stats = stats;
      _isLoading = false;
      _hasLoadedOnce = true;
    });
  }

  String _formatMB(int bytes) {
    return (bytes / 1024 / 1024).toStringAsFixed(2);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isHi = Localizations.localeOf(context).languageCode == 'hi';
    final activeBytes = (_stats['activeBytes'] as int?) ?? 0;
    final binBytes = (_stats['binBytes'] as int?) ?? 0;
    final totalBytes = (_stats['totalBytes'] as int?) ?? 0;
    final activeCount = (_stats['activeCount'] as int?) ?? 0;
    final binCount = (_stats['binCount'] as int?) ?? 0;

    return Scaffold(
      backgroundColor:
          isDark ? AppDesign.scaffoldDark : AppDesign.scaffoldLight,
      appBar: AppBar(
        backgroundColor: isDark ? AppDesign.cardDark : Colors.white,
        foregroundColor: isDark ? Colors.white : AppDesign.textPrimaryLight,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        title: Text(isHi ? 'डिवाइस स्टोरेज विवरण' : 'Device Storage Breakdown'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // Total Storage Banner
                Container(
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: AppDesign.primaryGradient,
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: [
                      BoxShadow(
                        color: AppDesign.primary.withOpacity(0.24),
                        blurRadius: 14,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isHi ? 'कुल स्टडी स्टोरेज' : 'TOTAL STUDY STORAGE',
                          style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${_formatMB(totalBytes)} MB',
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 32,
                              fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          isHi
                              ? '${activeCount + binCount} दस्तावेज़ इस डिवाइस पर ऑफ़लाइन सहेजे गए'
                              : '${activeCount + binCount} documents saved offline on this device',
                          style: const TextStyle(
                              color: Colors.white70, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Active Documents
                Container(
                  decoration: AppDesign.cardDecoration(isDark, radius: 14),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: isDark
                          ? AppDesign.blueAccent.withOpacity(0.22)
                          : const Color(0xFFEFF6FF),
                      child: Icon(
                        Icons.picture_as_pdf,
                        color: AppDesign.brightenForDark(
                            AppDesign.blueAccent, isDark, 0.34),
                      ),
                    ),
                    title: Text(
                      isHi ? 'सक्रिय स्टडी नोट्स' : 'Active Study Notes',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: isDark
                            ? Colors.white
                            : AppDesign.textPrimaryLight,
                      ),
                    ),
                    subtitle: Text(
                      isHi
                          ? 'श्रेणियों में $activeCount दस्तावेज़'
                          : '$activeCount documents in categories',
                      style: TextStyle(color: AppDesign.subtitleColor(isDark)),
                    ),
                    trailing: Text(
                      '${_formatMB(activeBytes)} MB',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: isDark
                            ? Colors.white
                            : AppDesign.textPrimaryLight,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),

                // Recycle Bin Storage
                Container(
                  decoration: AppDesign.cardDecoration(isDark, radius: 14),
                  child: ListTile(
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                    leading: CircleAvatar(
                      backgroundColor: isDark
                          ? Colors.red.withOpacity(0.22)
                          : const Color(0xFFFEE2E2),
                      child: Icon(
                        Icons.delete_outline,
                        color:
                            AppDesign.brightenForDark(Colors.red, isDark, 0.3),
                      ),
                    ),
                    title: Text(
                      isHi ? 'रीसायकल बिन स्टोरेज' : 'Recycle Bin Waste',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: isDark
                            ? Colors.white
                            : AppDesign.textPrimaryLight,
                      ),
                    ),
                    subtitle: Text(
                      isHi
                          ? '$binCount हटाए गए दस्तावेज़'
                          : '$binCount soft-deleted documents',
                      style: TextStyle(color: AppDesign.subtitleColor(isDark)),
                    ),
                    trailing: Text(
                      '${_formatMB(binBytes)} MB',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color:
                            AppDesign.brightenForDark(Colors.red, isDark, 0.3),
                      ),
                    ),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const RecycleBinScreen()),
                      ).then((_) => _loadStats());
                    },
                  ),
                ),
                const SizedBox(height: 24),

                // Clean Recommendations
                if (binBytes > 0)
                  Container(
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF2B2212)
                          : const Color(0xFFFFFBEB),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isDark
                            ? Colors.amber.withOpacity(0.36)
                            : const Color(0xFFFDE68A),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.cleaning_services,
                                color: isDark
                                    ? const Color(0xFFFBBF24)
                                    : const Color(0xFFD97706),
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                isHi
                                    ? 'त्वरित स्टोरेज क्लीनअप'
                                    : 'Quick Storage Cleanup',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: isDark
                                      ? const Color(0xFFFDE68A)
                                      : const Color(0xFF92400E),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            isHi
                                ? 'रीसायकल बिन खाली करके आप तुरंत ${_formatMB(binBytes)} MB मुक्त कर सकते हैं।'
                                : 'You can instantly free up ${_formatMB(binBytes)} MB by emptying your recycle bin.',
                            style: TextStyle(
                              color: isDark
                                  ? const Color(0xFFFEF3C7)
                                  : const Color(0xFF78350F),
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 12),
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFD97706),
                              foregroundColor: Colors.white,
                            ),
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) => const RecycleBinScreen()),
                              ).then((_) => _loadStats());
                            },
                            icon: const Icon(Icons.delete_forever),
                            label: Text(isHi
                                ? 'रीसायकल बिन प्रबंधित करें'
                                : 'Manage Recycle Bin'),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
