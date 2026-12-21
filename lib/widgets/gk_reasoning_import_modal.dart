import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/gk_models.dart';
import '../models/reasoning_models.dart';
import '../services/gk_progress_service.dart';
import '../services/gk_question_bank.dart';
import '../services/question_bank_import_service.dart';
import '../services/reasoning_progress_service.dart';
import '../services/reasoning_question_bank.dart';
import '../services/share_service.dart';
import '../theme/app_design.dart';

Future<void> showQuestionImportSheet(
  BuildContext context, {
  required bool isGk,
  required bool isHindi,
  required VoidCallback onImported,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _QuestionBankImportSheet(
      isGk: isGk,
      isHindi: isHindi,
      onImported: onImported,
    ),
  );
}

class _QuestionBankImportSheet extends StatefulWidget {
  final bool isGk;
  final bool isHindi;
  final VoidCallback onImported;

  const _QuestionBankImportSheet({
    required this.isGk,
    required this.isHindi,
    required this.onImported,
  });

  @override
  State<_QuestionBankImportSheet> createState() =>
      _QuestionBankImportSheetState();
}

class _QuestionBankImportSheetState extends State<_QuestionBankImportSheet> {
  bool _loading = false;
  String? _pickedName;
  bool _skipDuplicates = true;
  QuestionImportPreview<GkQuestion>? _gkPreview;
  QuestionImportPreview<ReasoningQuestion>? _reasoningPreview;

  Future<void> _pickFile() async {
    setState(() => _loading = true);
    try {
      final res = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv', 'tsv', 'xlsx', 'json'],
        withData: true,
      );
      if (res == null || res.files.isEmpty) {
        if (mounted) setState(() => _loading = false);
        return;
      }
      final file = res.files.first;
      _pickedName = file.name;
      if (widget.isGk) {
        final preview = await QuestionBankImportService.previewGkFromFile(
          filename: file.name,
          bytes: file.bytes,
          filePath: file.path,
        );
        if (mounted) {
          setState(() {
            _gkPreview = preview;
            _reasoningPreview = null;
          });
        }
      } else {
        final preview =
            await QuestionBankImportService.previewReasoningFromFile(
          filename: file.name,
          bytes: file.bytes,
          filePath: file.path,
        );
        if (mounted) {
          setState(() {
            _reasoningPreview = preview;
            _gkPreview = null;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Import failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _downloadTemplate(String format) async {
    try {
      final file = await QuestionBankImportService.saveTemplateToTemp(
        isGk: widget.isGk,
        format: format,
      );
      await ShareService.shareFile(
        file.path,
        title:
            'SmartDesk ${widget.isGk ? "GK" : "Reasoning"} Sample Template ($format)',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Template export error: $e')),
        );
      }
    }
  }

  Future<void> _copyTemplate(String format) async {
    final text = format == 'json'
        ? (widget.isGk
            ? QuestionBankImportService.gkSampleJson()
            : QuestionBankImportService.reasoningSampleJson())
        : (widget.isGk
            ? QuestionBankImportService.gkSampleCsv()
            : QuestionBankImportService.reasoningSampleCsv());
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(widget.isHindi
              ? '$format टेम्पलेट क्लिपबोर्ड पर कॉपी हो गया'
              : '$format sample template copied to clipboard'),
        ),
      );
    }
  }

  Future<void> _confirmImport() async {
    setState(() => _loading = true);
    int inserted = 0;
    try {
      if (widget.isGk && _gkPreview != null) {
        final toInsert = _skipDuplicates
            ? _gkPreview!.newItems
            : [..._gkPreview!.newItems, ..._gkPreview!.duplicateItems];
        inserted = await GkProgressService.instance.insertImportedQuestions(
          toInsert,
          skipDuplicates: _skipDuplicates,
          builtInBank: GkQuestionBank.allBuiltIn,
        );
      } else if (!widget.isGk && _reasoningPreview != null) {
        final toInsert = _skipDuplicates
            ? _reasoningPreview!.newItems
            : [
                ..._reasoningPreview!.newItems,
                ..._reasoningPreview!.duplicateItems
              ];
        inserted =
            await ReasoningProgressService.instance.insertImportedQuestions(
          toInsert,
          skipDuplicates: _skipDuplicates,
          builtInBank: ReasoningQuestionBank.curatedBuiltIn,
        );
      }
      widget.onImported();
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(widget.isHindi
                ? '$inserted नए प्रश्न सफलतापूर्वक सुरक्षित हो गए!'
                : 'Imported $inserted question(s) locally without overwriting existing items.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hi = widget.isHindi;

    final hasPreview = _gkPreview != null || _reasoningPreview != null;
    final newCount =
        _gkPreview?.newItems.length ?? _reasoningPreview?.newItems.length ?? 0;
    final dupCount = _gkPreview?.duplicateItems.length ??
        _reasoningPreview?.duplicateItems.length ??
        0;
    final errs = _gkPreview?.errors ??
        _reasoningPreview?.errors ??
        const <ImportRowIssue>[];
    final readyCount = _skipDuplicates ? newCount : (newCount + dupCount);

    return Container(
      constraints:
          BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.9),
      decoration: BoxDecoration(
        color: isDark ? AppDesign.cardDark : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 10),
          Container(
            width: 44,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.withOpacity(0.35),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 12, 8),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: AppDesign.purpleBg,
                  child: const Icon(Icons.upload_file_rounded,
                      color: AppDesign.primary),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.isGk
                            ? (hi
                                ? 'सामान्य ज्ञान प्रश्न आयात (CSV / XLSX / JSON)'
                                : 'Import GK Questions (CSV / XLSX / JSON)')
                            : (hi
                                ? 'रीजनिंग प्रश्न आयात (CSV / XLSX / JSON)'
                                : 'Import Reasoning Questions (CSV / XLSX / JSON)'),
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w800),
                      ),
                      Text(
                        hi
                            ? 'हिंदी व अंग्रेजी समर्थन • डुप्लिकेट जाँच व प्रीव्यू'
                            : 'Supports Hindi & English • Validates fields & detects duplicates',
                        style:
                            const TextStyle(fontSize: 11, color: Colors.grey),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Sample Templates Section
                  Text(
                    hi
                        ? 'सैंपल टेम्पलेट डाउनलोड / कॉपी करें:'
                        : 'Sample Import Templates:',
                    style: const TextStyle(
                        fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ActionChip(
                        avatar: const Icon(Icons.table_chart_outlined,
                            size: 16, color: AppDesign.greenAccent),
                        label: const Text('CSV Template'),
                        onPressed: () => _downloadTemplate('csv'),
                      ),
                      ActionChip(
                        avatar: const Icon(Icons.grid_on_rounded,
                            size: 16, color: AppDesign.blueAccent),
                        label: const Text('XLSX Template'),
                        onPressed: () => _downloadTemplate('xlsx'),
                      ),
                      ActionChip(
                        avatar: const Icon(Icons.data_object_rounded,
                            size: 16, color: AppDesign.orangeAccent),
                        label: const Text('JSON Template'),
                        onPressed: () => _downloadTemplate('json'),
                      ),
                      ActionChip(
                        avatar: const Icon(Icons.copy_rounded,
                            size: 15, color: AppDesign.primary),
                        label: const Text('Copy CSV Sample'),
                        onPressed: () => _copyTemplate('csv'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppDesign.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                      icon: const Icon(Icons.folder_open_rounded),
                      label: Text(
                        _pickedName != null
                            ? '${hi ? "चयनित:" : "Selected:"} $_pickedName'
                            : (hi
                                ? 'CSV / XLSX / JSON फ़ाइल चुनें'
                                : 'Select CSV, XLSX, or JSON File'),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      onPressed: _loading ? null : _pickFile,
                    ),
                  ),
                  if (_loading)
                    const Padding(
                      padding: EdgeInsets.all(20),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  if (hasPreview && !_loading) ...[
                    const SizedBox(height: 16),
                    Text(
                      hi
                          ? 'आयात प्रीव्यू व सत्यापन रिपोर्ट'
                          : 'Import Preview & Validation Summary',
                      style: const TextStyle(
                          fontSize: 13.5, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _statChip(
                          hi ? 'नए सही प्रश्न' : 'Valid New',
                          '$newCount',
                          AppDesign.greenBg,
                          AppDesign.greenAccent,
                        ),
                        const SizedBox(width: 8),
                        _statChip(
                          hi ? 'डुप्लिकेट' : 'Duplicates',
                          '$dupCount',
                          AppDesign.orangeBg,
                          AppDesign.orangeAccent,
                        ),
                        const SizedBox(width: 8),
                        _statChip(
                          hi ? 'त्रुटियाँ' : 'Errors',
                          '${errs.length}',
                          AppDesign.roseBg,
                          AppDesign.roseAccent,
                        ),
                      ],
                    ),
                    if (dupCount > 0) ...[
                      const SizedBox(height: 8),
                      CheckboxListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        value: _skipDuplicates,
                        onChanged: (v) =>
                            setState(() => _skipDuplicates = v ?? true),
                        title: Text(
                          hi
                              ? 'डुप्लिकेट प्रश्न छोड़ें (मौजूदा प्रश्न सुरक्षित रहेंगे)'
                              : 'Skip duplicates (recommended — never overwrite existing questions)',
                          style: const TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                    if (errs.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(
                        hi
                            ? 'त्रुटि वाली पंक्तियाँ (आयात नहीं होंगी):'
                            : 'Validation Errors (Skipped):',
                        style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: AppDesign.roseAccent),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        constraints: const BoxConstraints(maxHeight: 130),
                        decoration: BoxDecoration(
                          color: AppDesign.roseBg
                              .withOpacity(isDark ? 0.14 : 0.65),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: ListView.separated(
                          shrinkWrap: true,
                          padding: const EdgeInsets.all(10),
                          itemCount: errs.length,
                          separatorBuilder: (_, __) => const Divider(height: 8),
                          itemBuilder: (_, idx) {
                            final e = errs[idx];
                            return Text(
                              'Row ${e.rowNumber}: ${e.reason}${e.preview.isNotEmpty ? " (${e.preview})" : ""}',
                              style: const TextStyle(
                                  fontSize: 11, color: Colors.redAccent),
                            );
                          },
                        ),
                      ),
                    ],
                    if (newCount > 0) ...[
                      const SizedBox(height: 12),
                      Text(
                        hi
                            ? 'नए प्रश्नों की झलक:'
                            : 'Preview of New Valid Questions:',
                        style: const TextStyle(
                            fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 6),
                      ...List.generate(newCount.clamp(0, 5), (i) {
                        if (widget.isGk && _gkPreview != null) {
                          final q = _gkPreview!.newItems[i];
                          return _previewTile(
                            q.localizedQuestion(hi),
                            '${getGkCategoryMeta(q.category).title(hi)} • ${q.difficulty.localizedLabel(hi)} • ${q.language.toUpperCase()}',
                            isDark,
                          );
                        } else {
                          final q = _reasoningPreview!.newItems[i];
                          return _previewTile(
                            q.localizedQuestion(hi),
                            '${getReasoningMeta(q.category).localizedTitle(hi)} • ${q.difficulty.localizedLabel(hi)} • ${q.language.toUpperCase()}',
                            isDark,
                          );
                        }
                      }),
                      if (newCount > 5)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            '+ ${newCount - 5} more questions ready...',
                            style: const TextStyle(
                                fontSize: 11, color: Colors.grey),
                          ),
                        ),
                    ],
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppDesign.greenAccent,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                        ),
                        icon: const Icon(Icons.check_circle_rounded),
                        label: Text(
                          hi
                              ? 'पुष्टि करें और $readyCount प्रश्न आयात करें'
                              : 'Confirm & Import $readyCount Question(s)',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        onPressed: readyCount > 0 ? _confirmImport : null,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statChip(String label, String val, Color bg, Color fg) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        decoration:
            BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
        child: Column(
          children: [
            Text(val,
                style: TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w800, color: fg)),
            Text(label,
                style: TextStyle(
                    fontSize: 10.5, fontWeight: FontWeight.w600, color: fg)),
          ],
        ),
      ),
    );
  }

  Widget _previewTile(String title, String sub, bool isDark) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.all(10),
      decoration: AppDesign.cardDecoration(isDark, radius: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style:
                  const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
          const SizedBox(height: 3),
          Text(sub,
              style: const TextStyle(
                  fontSize: 10.5,
                  color: AppDesign.primary,
                  fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
