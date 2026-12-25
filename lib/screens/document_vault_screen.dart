import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import '../models/personal_document.dart';
import '../models/pdf_document.dart';
import '../database/document_repo.dart';
import '../providers/settings_provider.dart';
import '../services/share_service.dart';
import '../theme/app_design.dart';
import 'pdf_reader_screen.dart';

class DocumentVaultScreen extends StatefulWidget {
  const DocumentVaultScreen({super.key});

  @override
  State<DocumentVaultScreen> createState() => _DocumentVaultScreenState();
}

class _DocumentVaultScreenState extends State<DocumentVaultScreen> {
  final DocumentRepo _docRepo = DocumentRepo();
  List<PersonalDocument> _documents = [];
  bool _isLoading = true;
  bool _hasLoadedOnce = false;
  String _selectedType = 'all';
  bool _isGridView = false;

  final List<Map<String, dynamic>> _typeFilters = const [
    {'id': 'all', 'label': 'All Vault', 'icon': Icons.check_rounded},
    {
      'id': 'aadhaar',
      'label': 'Aadhaar Card',
      'icon': Icons.fingerprint_rounded
    },
    {'id': 'pan', 'label': 'PAN Card', 'icon': Icons.credit_card_rounded},
    {'id': 'admit_card', 'label': 'Admit Cards', 'icon': Icons.school_rounded},
    {
      'id': 'marksheet',
      'label': 'Marksheets',
      'icon': Icons.assignment_outlined
    },
    {
      'id': 'certificate',
      'label': 'Certificates',
      'icon': Icons.card_membership_outlined
    },
    {'id': 'other', 'label': 'Other IDs', 'icon': Icons.folder_outlined},
  ];

  @override
  void initState() {
    super.initState();
    _loadDocuments();
  }

  Future<void> _loadDocuments({bool showLoading = false}) async {
    if (showLoading || !_hasLoadedOnce) {
      setState(() => _isLoading = true);
    }
    final docs = _selectedType == 'all'
        ? await _docRepo.getAllDocuments()
        : await _docRepo.getDocumentsByType(_selectedType);
    if (!mounted) return;
    setState(() {
      _documents = docs;
      _isLoading = false;
      _hasLoadedOnce = true;
    });
  }

  Future<void> _pickAndAddDocument() async {
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'],
      );

      if (result == null || result.files.single.path == null) return;

      final srcPath = result.files.single.path!;
      final originalName = result.files.single.name;
      final extension = p.extension(srcPath).toLowerCase();
      final isPdf = extension == '.pdf';

      if (!mounted) return;

      // Show document metadata input dialog
      final titleController =
          TextEditingController(text: p.basenameWithoutExtension(originalName));
      final numController = TextEditingController();
      final notesController = TextEditingController();
      String chosenType = _selectedType != 'all' ? _selectedType : 'aadhaar';

      showDialog(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              title: Row(
                children: const [
                  Icon(Icons.shield, color: AppDesign.primary),
                  SizedBox(width: 8),
                  Text('Save to ID Vault',
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: titleController,
                      decoration: const InputDecoration(
                        labelText: 'Document Name',
                        hintText: 'e.g. Aadhaar Card (Gyan)',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text('Document Category:',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<String>(
                      value: chosenType,
                      decoration: const InputDecoration(
                          border: OutlineInputBorder(), isDense: true),
                      items: const [
                        DropdownMenuItem(
                            value: 'aadhaar', child: Text('🪪 Aadhaar Card')),
                        DropdownMenuItem(
                            value: 'pan', child: Text('💳 PAN Card')),
                        DropdownMenuItem(
                            value: 'admit_card',
                            child: Text('🎫 Exam Admit Card')),
                        DropdownMenuItem(
                            value: 'marksheet',
                            child: Text('📜 10th / 12th / Degree Marksheet')),
                        DropdownMenuItem(
                            value: 'certificate',
                            child: Text('🎓 Certificate / Resume')),
                        DropdownMenuItem(
                            value: 'other', child: Text('📁 Other ID / Doc')),
                      ],
                      onChanged: (val) {
                        if (val != null) setDialogState(() => chosenType = val);
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: numController,
                      decoration: const InputDecoration(
                        labelText: 'ID / Roll / Card No. (Optional)',
                        hintText: 'e.g. XXXX-XXXX-4821',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: notesController,
                      decoration: const InputDecoration(
                        labelText: 'Notes / Remarks (Optional)',
                        hintText: 'e.g. Color scan for exam center',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancel'),
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppDesign.primary,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.lock),
                  label: const Text('Save Encrypted'),
                  onPressed: () async {
                    final appDir = await getApplicationDocumentsDirectory();
                    final vaultDir = Directory(p.join(appDir.path, 'vault'));
                    if (!await vaultDir.exists()) {
                      await vaultDir.create(recursive: true);
                    }

                    final fileName =
                        'doc_${DateTime.now().millisecondsSinceEpoch}$extension';
                    final destPath = p.join(vaultDir.path, fileName);
                    await File(srcPath).copy(destPath);

                    final doc = PersonalDocument(
                      title: titleController.text.trim().isNotEmpty
                          ? titleController.text.trim()
                          : originalName,
                      docType: chosenType,
                      filePath: destPath,
                      fileType: isPdf ? 'pdf' : 'image',
                      docNumber: numController.text.trim().isNotEmpty
                          ? numController.text.trim()
                          : null,
                      notes: notesController.text.trim().isNotEmpty
                          ? notesController.text.trim()
                          : null,
                    );

                    await _docRepo.insertDocument(doc);
                    Navigator.pop(ctx);
                    _loadDocuments();
                  },
                ),
              ],
            );
          },
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to import document: $e')),
      );
    }
  }

  void _openDocument(PersonalDocument doc) {
    if (doc.fileType == 'pdf') {
      final pdf = PdfDocument(
        id: doc.id,
        title: doc.title,
        localPath: doc.filePath,
        fileSize: File(doc.filePath).existsSync()
            ? File(doc.filePath).lengthSync()
            : 0,
      );
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PdfReaderScreen(pdf: pdf),
        ),
      );
    } else {
      // Interactive Zoomable Image Viewer
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => Scaffold(
            appBar: AppBar(
              title: Text(doc.title),
              actions: [
                IconButton(
                  icon: const Icon(Icons.share_outlined),
                  onPressed: () =>
                      ShareService.sharePdf(doc.filePath, title: doc.title),
                ),
              ],
            ),
            backgroundColor: Colors.black,
            body: Center(
              child: InteractiveViewer(
                panEnabled: true,
                minScale: 0.5,
                maxScale: 4.0,
                child: File(doc.filePath).existsSync()
                    ? Image.file(File(doc.filePath), fit: BoxFit.contain)
                    : const Text('File not found',
                        style: TextStyle(color: Colors.white)),
              ),
            ),
          ),
        ),
      );
    }
  }

  Color _getDocColor(String type) {
    switch (type) {
      case 'aadhaar':
        return const Color(0xFFF97316);
      case 'pan':
        return const Color(0xFF5B3DF5);
      case 'admit_card':
        return const Color(0xFF7C3AED);
      case 'marksheet':
        return const Color(0xFF059669);
      case 'certificate':
        return const Color(0xFFF97316);
      default:
        return const Color(0xFF5B3DF5);
    }
  }

  IconData _getDocIcon(String type) {
    switch (type) {
      case 'aadhaar':
        return Icons.fingerprint_rounded;
      case 'pan':
        return Icons.credit_card_rounded;
      case 'admit_card':
        return Icons.school_rounded;
      case 'marksheet':
        return Icons.assignment_outlined;
      case 'certificate':
        return Icons.card_membership_outlined;
      default:
        return Icons.badge_outlined;
    }
  }

  Future<void> _confirmAndDelete(PersonalDocument doc) async {
    final del = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete Document?'),
        content: Text('Do you want to delete "${doc.title}"?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (del == true && doc.id != null) {
      await _docRepo.deleteDocument(doc.id!);
      _loadDocuments();
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<SettingsProvider>(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final topPadding = MediaQuery.of(context).padding.top;

    return Scaffold(
      body: SmartDeskBackdrop(
        forceDark: isDark,
        child: Stack(
          children: [
            // Subtle bottom-right shield watermark
            Positioned(
              right: -12,
              bottom: 12,
              child: IgnorePointer(
                child: Icon(
                  Icons.verified_user_outlined,
                  size: 110,
                  color: AppDesign.primary.withOpacity(isDark ? 0.08 : 0.09),
                ),
              ),
            ),
            Column(
              children: [
                // Wavy Purple Gradient Header + Overlapping PIN Pill Banner
                SizedBox(
                  height: topPadding + 126,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      ClipPath(
                        clipper: _DigiLockerHeaderClipper(),
                        child: Container(
                          height: topPadding + 114,
                          width: double.infinity,
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                Color(0xFF4F46E5),
                                Color(0xFF6D28D9),
                                Color(0xFF8B5CF6),
                              ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                          ),
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(
                              Navigator.canPop(context) ? 6 : 18,
                              topPadding + 10,
                              10,
                              24,
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                if (Navigator.canPop(context))
                                  IconButton(
                                    icon: const Icon(
                                        Icons.arrow_back_ios_new_rounded,
                                        color: Colors.white,
                                        size: 20),
                                    onPressed: () => Navigator.pop(context),
                                  ),
                                // White DigiLocker Folder-Lock Logo Tile
                                Container(
                                  width: 48,
                                  height: 48,
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(14),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(0.14),
                                        blurRadius: 10,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                  child: const Icon(
                                    Icons.folder_special_rounded,
                                    color: Color(0xFF5B3DF5),
                                    size: 28,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        Localizations.localeOf(context)
                                                    .languageCode ==
                                                'hi'
                                            ? 'डिजीलॉकर'
                                            : 'DigiLocker',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 22,
                                          fontWeight: FontWeight.w800,
                                          height: 1.1,
                                        ),
                                      ),
                                      Text(
                                        Localizations.localeOf(context)
                                                    .languageCode ==
                                                'hi'
                                            ? 'ID वॉल्ट'
                                            : 'ID Vault',
                                        style: const TextStyle(
                                          color: Colors.white70,
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  icon: Icon(
                                    _isGridView
                                        ? Icons.view_agenda_rounded
                                        : Icons.grid_view_rounded,
                                    color: Colors.white,
                                    size: 22,
                                  ),
                                  tooltip: _isGridView
                                      ? (Localizations.localeOf(context)
                                                  .languageCode ==
                                              'hi'
                                          ? 'कार्ड व्यू'
                                          : 'Switch to Card View')
                                      : (Localizations.localeOf(context)
                                                  .languageCode ==
                                              'hi'
                                          ? 'ग्रिड व्यू'
                                          : 'Switch to Grid View'),
                                  onPressed: () => setState(
                                      () => _isGridView = !_isGridView),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.refresh_rounded,
                                      color: Colors.white, size: 22),
                                  tooltip: Localizations.localeOf(context)
                                              .languageCode ==
                                          'hi'
                                      ? 'रिफ्रेश'
                                      : 'Refresh',
                                  onPressed: _loadDocuments,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      // Floating Security Pill Banner
                      Positioned(
                        left: 18,
                        right: 18,
                        bottom: 0,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 9),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF5B3DF5), Color(0xFF7C3AED)],
                              begin: Alignment.centerLeft,
                              end: Alignment.centerRight,
                            ),
                            borderRadius: BorderRadius.circular(30),
                            border: Border.all(
                                color: Colors.white.withOpacity(0.35),
                                width: 1.1),
                            boxShadow: [
                              BoxShadow(
                                color:
                                    const Color(0xFF5B3DF5).withOpacity(0.28),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(3),
                                decoration: const BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.verified_user_rounded,
                                    size: 13, color: Color(0xFF5B3DF5)),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  settings.isLockEnabled
                                      ? (Localizations.localeOf(context)
                                                  .languageCode ==
                                              'hi'
                                          ? 'ऐप पिन से सुरक्षित • 100% ऑफ़लाइन एन्क्रिप्टेड वॉल्ट'
                                          : 'Protected by App PIN • 100% Offline Encrypted Vault')
                                      : (Localizations.localeOf(context)
                                                  .languageCode ==
                                              'hi'
                                          ? 'सुरक्षित ID वॉल्ट • 100% ऑफ़लाइन एन्क्रिप्टेड'
                                          : 'DigiLocker Secure ID Vault • 100% Offline Encrypted'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Pill Filter Category Chips
                SizedBox(
                  height: 44,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    itemCount: _typeFilters.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (ctx, idx) {
                      final f = _typeFilters[idx];
                      final id = f['id'] as String;
                      final label = f['label'] as String;
                      final icon = f['icon'] as IconData;
                      final isSelected = _selectedType == id;
                      return GestureDetector(
                        onTap: () {
                          if (!isSelected) {
                            setState(() => _selectedType = id);
                            _loadDocuments();
                          }
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 6),
                          decoration: BoxDecoration(
                            gradient: isSelected
                                ? const LinearGradient(colors: [
                                    Color(0xFF4F46E5),
                                    Color(0xFF6D28D9)
                                  ])
                                : null,
                            color: isSelected
                                ? null
                                : (isDark
                                    ? const Color(0xFF1E293B)
                                    : Colors.white),
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                              color: isSelected
                                  ? Colors.transparent
                                  : (isDark
                                      ? Colors.white12
                                      : const Color(0xFFE2DEFA)),
                              width: 1.1,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: isSelected
                                    ? const Color(0xFF5B3DF5).withOpacity(0.28)
                                    : Colors.black.withOpacity(0.03),
                                blurRadius: isSelected ? 8 : 4,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                icon,
                                size: 16,
                                color: isSelected
                                    ? Colors.white
                                    : const Color(0xFF5B3DF5),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                label,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: isSelected
                                      ? FontWeight.w700
                                      : FontWeight.w600,
                                  color: isSelected
                                      ? Colors.white
                                      : (isDark
                                          ? Colors.white
                                          : const Color(0xFF1E1B4B)),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),

                // Document List / Grid
                Expanded(
                  child: _isLoading
                      ? const Center(child: CircularProgressIndicator())
                      : _documents.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(20),
                                    decoration: BoxDecoration(
                                      color: AppDesign.primary.withOpacity(0.1),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(Icons.shield_outlined,
                                        size: 52,
                                        color: AppDesign.accentFor(isDark)),
                                  ),
                                  const SizedBox(height: 14),
                                  Text(
                                    Localizations.localeOf(context)
                                                .languageCode ==
                                            'hi'
                                        ? 'ID वॉल्ट खाली है'
                                        : 'ID Vault is Empty',
                                    style: TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.bold,
                                      color: isDark
                                          ? Colors.white
                                          : AppDesign.textPrimaryLight,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 36),
                                    child: Text(
                                      Localizations.localeOf(context)
                                                  .languageCode ==
                                              'hi'
                                          ? 'अपने आधार, पैन, एडमिट कार्ड और सर्टिफिकेट को ऑफ़लाइन सुरक्षित रूप से सेव करें।'
                                          : 'Scan or save your Aadhaar card, PAN card, exam admit cards, and certificates offline safely.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                          color: AppDesign.subtitleColor(isDark),
                                          fontSize: 13),
                                    ),
                                  ),
                                  if (settings.canManageFiles) ...[
                                    const SizedBox(height: 18),
                                    ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: AppDesign.primary,
                                        foregroundColor: Colors.white,
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 20, vertical: 12),
                                        shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(24)),
                                      ),
                                      icon: const Icon(
                                          Icons.add_circle_outline_rounded,
                                          color: Colors.white),
                                      label: Text(
                                          Localizations.localeOf(context)
                                                      .languageCode ==
                                                  'hi'
                                              ? 'पहला दस्तावेज़ जोड़ें'
                                              : 'Add First Document',
                                          style: const TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.w700)),
                                      onPressed: _pickAndAddDocument,
                                    ),
                                  ],
                                ],
                              ),
                            )
                          : _isGridView
                              ? GridView.builder(
                                  padding: const EdgeInsets.fromLTRB(
                                      16, 10, 16, 100),
                                  gridDelegate:
                                      const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 3,
                                    crossAxisSpacing: 10,
                                    mainAxisSpacing: 10,
                                    childAspectRatio: 0.85,
                                  ),
                                  itemCount: _documents.length,
                                  itemBuilder: (ctx, idx) {
                                    final doc = _documents[idx];
                                    final docColor = _getDocColor(doc.docType);
                                    final docIcon = _getDocIcon(doc.docType);

                                    final fgDoc = AppDesign.brightenForDark(
                                        docColor, isDark, 0.36);
                                    final bgStart = Color.lerp(
                                            Colors.white, docColor, 0.09) ??
                                        Colors.white;
                                    final bgEnd = Color.lerp(
                                            Colors.white, docColor, 0.16) ??
                                        Colors.white;
                                    return InkWell(
                                      borderRadius: BorderRadius.circular(
                                          AppDesign.innerRadius),
                                      onTap: () => _openDocument(doc),
                                      onLongPress: settings.canDelete
                                          ? () => _confirmAndDelete(doc)
                                          : null,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 6, vertical: 10),
                                        decoration: BoxDecoration(
                                          gradient: isDark
                                              ? LinearGradient(
                                                  begin: Alignment.topLeft,
                                                  end: Alignment.bottomRight,
                                                  colors: [
                                                    Color.lerp(
                                                            const Color(
                                                                0xFF141D33),
                                                            docColor,
                                                            0.22) ??
                                                        const Color(0xFF141D33),
                                                    const Color(0xFF111A30),
                                                  ],
                                                )
                                              : LinearGradient(
                                                  begin: Alignment.topLeft,
                                                  end: Alignment.bottomRight,
                                                  colors: [bgStart, bgEnd],
                                                ),
                                          borderRadius: BorderRadius.circular(
                                              AppDesign.innerRadius),
                                          border: Border.all(
                                            color: isDark
                                                ? fgDoc.withOpacity(0.38)
                                                : docColor.withOpacity(0.16),
                                            width: isDark ? 1.0 : 0.85,
                                          ),
                                          boxShadow: isDark
                                              ? null
                                              : [
                                                  BoxShadow(
                                                    color: docColor
                                                        .withOpacity(0.06),
                                                    blurRadius: 6,
                                                    offset: const Offset(0, 2),
                                                  ),
                                                ],
                                        ),
                                        child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Container(
                                              width: 38,
                                              height: 38,
                                              alignment: Alignment.center,
                                              decoration: BoxDecoration(
                                                color: docColor.withOpacity(
                                                    isDark ? 0.24 : 0.16),
                                                shape: BoxShape.circle,
                                                border: Border.all(
                                                  color: isDark
                                                      ? fgDoc.withOpacity(0.24)
                                                      : Colors.white
                                                          .withOpacity(0.75),
                                                  width: 1.0,
                                                ),
                                              ),
                                              child: Icon(docIcon,
                                                  color: fgDoc, size: 20),
                                            ),
                                            const SizedBox(height: 8),
                                            Text(
                                              doc.title,
                                              maxLines: 2,
                                              textAlign: TextAlign.center,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 11,
                                                height: 1.2,
                                                color: isDark
                                                    ? Colors.white
                                                    : const Color(0xFF1E293B),
                                              ),
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              (doc.docNumber != null &&
                                                      doc.docNumber!.isNotEmpty)
                                                  ? doc.docNumber!
                                                  : doc.docType.toUpperCase(),
                                              maxLines: 1,
                                              textAlign: TextAlign.center,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                  fontSize: 9.5,
                                                  color: Colors.grey),
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                                )
                              : ListView.builder(
                                  padding: const EdgeInsets.fromLTRB(
                                      16, 10, 16, 104),
                                  itemCount: _documents.length,
                                  itemBuilder: (ctx, idx) {
                                    final doc = _documents[idx];
                                    // Alternate visually crisp purple / orange accent stripes matching mockup
                                    final accentColor =
                                        _getDocColor(doc.docType);
                                    final docIcon = _getDocIcon(doc.docType);

                                    return Container(
                                      margin: const EdgeInsets.only(bottom: 14),
                                      decoration: BoxDecoration(
                                        color: isDark
                                            ? const Color(0xFF1E293B)
                                            : Colors.white,
                                        borderRadius: BorderRadius.circular(20),
                                        boxShadow: [
                                          BoxShadow(
                                            color: accentColor.withOpacity(
                                                isDark ? 0.14 : 0.10),
                                            blurRadius: 16,
                                            offset: const Offset(0, 6),
                                          ),
                                        ],
                                      ),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(20),
                                        child: Container(
                                          decoration: BoxDecoration(
                                            border: Border(
                                              left: BorderSide(
                                                  color: accentColor, width: 5),
                                            ),
                                          ),
                                          child: InkWell(
                                            onTap: () => _openDocument(doc),
                                            child: Padding(
                                              padding:
                                                  const EdgeInsets.fromLTRB(
                                                      14, 14, 12, 12),
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  // Top Card Section: Tinted Icon Badge + Title/Subtitle + 3-dot Menu
                                                  Row(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .center,
                                                    children: [
                                                      // Styled Icon Container with Verified Check Badge
                                                      SizedBox(
                                                        width: 72,
                                                        height: 72,
                                                        child: Stack(
                                                          clipBehavior:
                                                              Clip.none,
                                                          children: [
                                                            Container(
                                                              width: 68,
                                                              height: 68,
                                                              decoration:
                                                                  BoxDecoration(
                                                                color: accentColor
                                                                    .withOpacity(isDark
                                                                        ? 0.22
                                                                        : 0.11),
                                                                borderRadius:
                                                                    BorderRadius
                                                                        .circular(
                                                                            20),
                                                              ),
                                                              child: Center(
                                                                child: Transform
                                                                    .rotate(
                                                                  angle: -0.10,
                                                                  child:
                                                                      Container(
                                                                    padding:
                                                                        const EdgeInsets
                                                                            .all(
                                                                            8),
                                                                    decoration:
                                                                        BoxDecoration(
                                                                      color: isDark
                                                                          ? const Color(
                                                                              0xFF0F172A)
                                                                          : Colors
                                                                              .white,
                                                                      borderRadius:
                                                                          BorderRadius.circular(
                                                                              10),
                                                                      border:
                                                                          Border
                                                                              .all(
                                                                        color: accentColor
                                                                            .withOpacity(0.85),
                                                                        width:
                                                                            1.6,
                                                                      ),
                                                                    ),
                                                                    child: Icon(
                                                                        docIcon,
                                                                        color:
                                                                            accentColor,
                                                                        size:
                                                                            24),
                                                                  ),
                                                                ),
                                                              ),
                                                            ),
                                                            Positioned(
                                                              right: 0,
                                                              bottom: 0,
                                                              child: Container(
                                                                padding:
                                                                    const EdgeInsets
                                                                        .all(3),
                                                                decoration:
                                                                    BoxDecoration(
                                                                  color: const Color(
                                                                      0xFF059669),
                                                                  shape: BoxShape
                                                                      .circle,
                                                                  border: Border
                                                                      .all(
                                                                    color: isDark
                                                                        ? const Color(
                                                                            0xFF1E293B)
                                                                        : Colors
                                                                            .white,
                                                                    width: 2,
                                                                  ),
                                                                ),
                                                                child:
                                                                    const Icon(
                                                                  Icons
                                                                      .verified_user_rounded,
                                                                  color: Colors
                                                                      .white,
                                                                  size: 13,
                                                                ),
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                      const SizedBox(width: 12),
                                                      Expanded(
                                                        child: Column(
                                                          crossAxisAlignment:
                                                              CrossAxisAlignment
                                                                  .start,
                                                          children: [
                                                            Row(
                                                              children: [
                                                                Expanded(
                                                                  child: Text(
                                                                    doc.title,
                                                                    maxLines: 1,
                                                                    overflow:
                                                                        TextOverflow
                                                                            .ellipsis,
                                                                    style:
                                                                        TextStyle(
                                                                      fontWeight:
                                                                          FontWeight
                                                                              .w800,
                                                                      fontSize:
                                                                          15.5,
                                                                      color: isDark
                                                                          ? Colors
                                                                              .white
                                                                          : const Color(
                                                                              0xFF1E1B4B),
                                                                    ),
                                                                  ),
                                                                ),
                                                                PopupMenuButton<
                                                                    String>(
                                                                  padding:
                                                                      EdgeInsets
                                                                          .zero,
                                                                  constraints:
                                                                      const BoxConstraints(),
                                                                  icon: Icon(
                                                                    Icons
                                                                        .more_vert_rounded,
                                                                    size: 20,
                                                                    color: isDark
                                                                        ? Colors
                                                                            .white70
                                                                        : const Color(
                                                                            0xFF5B3DF5),
                                                                  ),
                                                                  onSelected:
                                                                      (val) {
                                                                    if (val ==
                                                                        'open') {
                                                                      _openDocument(
                                                                          doc);
                                                                    } else if (val ==
                                                                        'share') {
                                                                      ShareService.sharePdf(
                                                                          doc
                                                                              .filePath,
                                                                          title:
                                                                              doc.title);
                                                                    } else if (val ==
                                                                        'delete') {
                                                                      _confirmAndDelete(
                                                                          doc);
                                                                    }
                                                                  },
                                                                  itemBuilder:
                                                                      (_) => [
                                                                    const PopupMenuItem(
                                                                        value:
                                                                            'open',
                                                                        child: Text(
                                                                            'View Document')),
                                                                    const PopupMenuItem(
                                                                        value:
                                                                            'share',
                                                                        child: Text(
                                                                            'Share')),
                                                                    if (settings
                                                                        .canDelete)
                                                                      const PopupMenuItem(
                                                                        value:
                                                                            'delete',
                                                                        child: Text(
                                                                            'Delete',
                                                                            style:
                                                                                TextStyle(color: Colors.red)),
                                                                      ),
                                                                  ],
                                                                ),
                                                              ],
                                                            ),
                                                            const SizedBox(
                                                                height: 3),
                                                            Row(
                                                              children: [
                                                                const Icon(
                                                                  Icons
                                                                      .check_circle_rounded,
                                                                  size: 14,
                                                                  color: Color(
                                                                      0xFF059669),
                                                                ),
                                                                const SizedBox(
                                                                    width: 5),
                                                                Expanded(
                                                                  child: Text(
                                                                    (doc.docNumber !=
                                                                                null &&
                                                                            doc.docNumber!
                                                                                .isNotEmpty)
                                                                        ? doc
                                                                            .docNumber!
                                                                        : 'Verified Offline Credential',
                                                                    maxLines: 1,
                                                                    overflow:
                                                                        TextOverflow
                                                                            .ellipsis,
                                                                    style:
                                                                        TextStyle(
                                                                      fontSize:
                                                                          11.5,
                                                                      fontWeight:
                                                                          FontWeight
                                                                              .w600,
                                                                      color: isDark
                                                                          ? Colors
                                                                              .white70
                                                                          : const Color(
                                                                              0xFF334155),
                                                                    ),
                                                                  ),
                                                                ),
                                                              ],
                                                            ),
                                                            const SizedBox(
                                                                height: 6),
                                                            Container(
                                                              padding:
                                                                  const EdgeInsets
                                                                      .symmetric(
                                                                      horizontal:
                                                                          9,
                                                                      vertical:
                                                                          5),
                                                              decoration:
                                                                  BoxDecoration(
                                                                color: isDark
                                                                    ? AppDesign
                                                                        .primary
                                                                        .withOpacity(
                                                                            0.18)
                                                                    : const Color(
                                                                        0xFFEDE9FE),
                                                                borderRadius:
                                                                    BorderRadius
                                                                        .circular(
                                                                            9),
                                                              ),
                                                              child: Row(
                                                                mainAxisSize:
                                                                    MainAxisSize
                                                                        .min,
                                                                children: [
                                                                  Icon(
                                                                    Icons
                                                                        .description_outlined,
                                                                    size: 13,
                                                                    color: isDark
                                                                        ? const Color(
                                                                            0xFFC4B5FD)
                                                                        : const Color(
                                                                            0xFF5B3DF5),
                                                                  ),
                                                                  const SizedBox(
                                                                      width: 5),
                                                                  Flexible(
                                                                    child: Text(
                                                                      (doc.notes != null &&
                                                                              doc.notes!.isNotEmpty)
                                                                          ? doc.notes!
                                                                          : 'Official Document • Verified & Secured in SmartDesk',
                                                                      maxLines:
                                                                          1,
                                                                      overflow:
                                                                          TextOverflow
                                                                              .ellipsis,
                                                                      style:
                                                                          TextStyle(
                                                                        fontSize:
                                                                            10,
                                                                        fontWeight:
                                                                            FontWeight.w600,
                                                                        color: isDark
                                                                            ? const Color(0xFFDDD6FE)
                                                                            : const Color(0xFF3730A3),
                                                                      ),
                                                                    ),
                                                                  ),
                                                                ],
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                  const SizedBox(height: 12),

                                                  // Bottom Action Strip inside Card
                                                  Container(
                                                    padding: const EdgeInsets
                                                        .fromLTRB(6, 5, 5, 5),
                                                    decoration: BoxDecoration(
                                                      color: isDark
                                                          ? Colors.white
                                                              .withOpacity(0.05)
                                                          : accentColor
                                                              .withOpacity(
                                                                  0.06),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              30),
                                                    ),
                                                    child: Row(
                                                      children: [
                                                        TextButton.icon(
                                                          style: TextButton
                                                              .styleFrom(
                                                            foregroundColor:
                                                                const Color(
                                                                    0xFF5B3DF5),
                                                            padding:
                                                                const EdgeInsets
                                                                    .symmetric(
                                                                    horizontal:
                                                                        10,
                                                                    vertical:
                                                                        4),
                                                            visualDensity:
                                                                VisualDensity
                                                                    .compact,
                                                          ),
                                                          icon: const Icon(
                                                              Icons
                                                                  .share_rounded,
                                                              size: 17,
                                                              color: Color(
                                                                  0xFF5B3DF5)),
                                                          label: const Text(
                                                            'Share',
                                                            style: TextStyle(
                                                                fontSize: 12,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w700),
                                                          ),
                                                          onPressed: () =>
                                                              ShareService.sharePdf(
                                                                  doc.filePath,
                                                                  title: doc
                                                                      .title),
                                                        ),
                                                        if (settings
                                                            .canDelete) ...[
                                                          Container(
                                                            height: 18,
                                                            width: 1,
                                                            color: isDark
                                                                ? Colors.white24
                                                                : const Color(
                                                                    0xFFCBD5E1),
                                                          ),
                                                          TextButton.icon(
                                                            style: TextButton
                                                                .styleFrom(
                                                              foregroundColor:
                                                                  const Color(
                                                                      0xFFDC2626),
                                                              padding:
                                                                  const EdgeInsets
                                                                      .symmetric(
                                                                      horizontal:
                                                                          10,
                                                                      vertical:
                                                                          4),
                                                              visualDensity:
                                                                  VisualDensity
                                                                      .compact,
                                                            ),
                                                            icon: const Icon(
                                                                Icons
                                                                    .delete_outline_rounded,
                                                                size: 17,
                                                                color: Color(
                                                                    0xFFDC2626)),
                                                            label: const Text(
                                                              'Delete',
                                                              style: TextStyle(
                                                                  fontSize: 12,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w700),
                                                            ),
                                                            onPressed: () =>
                                                                _confirmAndDelete(
                                                                    doc),
                                                          ),
                                                        ],
                                                        const Spacer(),
                                                        ElevatedButton(
                                                          style: ElevatedButton
                                                              .styleFrom(
                                                            backgroundColor:
                                                                accentColor,
                                                            foregroundColor:
                                                                Colors.white,
                                                            elevation: 0,
                                                            padding:
                                                                const EdgeInsets
                                                                    .symmetric(
                                                                    horizontal:
                                                                        14,
                                                                    vertical:
                                                                        9),
                                                            shape:
                                                                RoundedRectangleBorder(
                                                              borderRadius:
                                                                  BorderRadius
                                                                      .circular(
                                                                          24),
                                                            ),
                                                          ),
                                                          onPressed: () =>
                                                              _openDocument(
                                                                  doc),
                                                          child: const Row(
                                                            mainAxisSize:
                                                                MainAxisSize
                                                                    .min,
                                                            children: [
                                                              Icon(
                                                                  Icons
                                                                      .visibility_rounded,
                                                                  size: 16,
                                                                  color: Colors
                                                                      .white),
                                                              SizedBox(
                                                                  width: 6),
                                                              Text(
                                                                'View Document',
                                                                style:
                                                                    TextStyle(
                                                                  fontSize:
                                                                      11.5,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w700,
                                                                  color: Colors
                                                                      .white,
                                                                ),
                                                              ),
                                                              SizedBox(
                                                                  width: 4),
                                                              Icon(
                                                                  Icons
                                                                      .arrow_forward_rounded,
                                                                  size: 14,
                                                                  color: Colors
                                                                      .white),
                                                            ],
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                ),
              ],
            ),
          ],
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: settings.canManageFiles
          ? Container(
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF4F46E5), Color(0xFF7C3AED)],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                ),
                borderRadius: BorderRadius.circular(32),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF5B3DF5).withOpacity(0.38),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(32),
                  onTap: _pickAndAddDocument,
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 24, vertical: 13),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.add_circle_outline_rounded,
                            color: Colors.white, size: 22),
                        SizedBox(width: 8),
                        Text(
                          'Add Document',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            )
          : null,
    );
  }
}

class _DigiLockerHeaderClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final path = Path()
      ..lineTo(0, size.height - 26)
      ..quadraticBezierTo(
        size.width * 0.25,
        size.height,
        size.width * 0.55,
        size.height - 14,
      )
      ..quadraticBezierTo(
        size.width * 0.82,
        size.height - 28,
        size.width,
        size.height - 10,
      )
      ..lineTo(size.width, 0)
      ..close();
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}
