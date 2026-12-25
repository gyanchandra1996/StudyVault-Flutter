import 'package:flutter/material.dart';
import '../database/pdf_repo.dart';
import '../models/pdf_document.dart';
import '../theme/app_design.dart';
import 'pdf_reader_screen.dart';

class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  final PdfRepo _pdfRepo = PdfRepo();
  List<PdfDocument> _favorites = [];
  bool _isLoading = true;
  bool _hasLoadedOnce = false;

  @override
  void initState() {
    super.initState();
    _loadFavorites(showLoading: true);
  }

  Future<void> _loadFavorites({bool showLoading = false}) async {
    if (showLoading || !_hasLoadedOnce) {
      setState(() => _isLoading = true);
    }
    final favs = await _pdfRepo.getFavorites();
    if (!mounted) return;
    setState(() {
      _favorites = favs;
      _isLoading = false;
      _hasLoadedOnce = true;
    });
  }

  void _removeFavorite(PdfDocument pdf) async {
    if (pdf.id != null) {
      await _pdfRepo.toggleFavorite(pdf.id!, false);
      _loadFavorites();
    }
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
        title: Text(isHi ? 'पसंदीदा दस्तावेज़' : 'Favorite Documents'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _favorites.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 28),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.star_outline,
                          size: 64,
                          color: AppDesign.subtitleColor(isDark),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          isHi ? 'अभी कोई पसंदीदा नहीं' : 'No Favorites Yet',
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
                              ? 'किसी भी PDF नोट को यहाँ तेज़ी से खोलने के लिए स्टार करें।'
                              : 'Star any PDF note to access it quickly here.',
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
                  itemCount: _favorites.length,
                  itemBuilder: (ctx, index) {
                    final pdf = _favorites[index];
                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: AppDesign.cardDecoration(isDark, radius: 14),
                      child: ListTile(
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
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
                          pdf.title,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: isDark
                                ? Colors.white
                                : AppDesign.textPrimaryLight,
                          ),
                        ),
                        subtitle: Text(
                          isHi
                              ? 'पृष्ठ ${pdf.lastPage} / ${pdf.totalPages}'
                              : 'Page ${pdf.lastPage} of ${pdf.totalPages}',
                          style:
                              TextStyle(color: AppDesign.subtitleColor(isDark)),
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.star, color: Colors.amber),
                          onPressed: () => _removeFavorite(pdf),
                        ),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => PdfReaderScreen(pdf: pdf)),
                          ).then((_) => _loadFavorites());
                        },
                      ),
                    );
                  },
                ),
    );
  }
}
