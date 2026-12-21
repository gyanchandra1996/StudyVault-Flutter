import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/settings_provider.dart';
import '../services/daily_briefing_service.dart';
import '../services/task_reminder_service.dart';
import '../services/voice_service.dart';

Future<void> showDailyBriefingDialog(BuildContext context) async {
  await DailyBriefingService.instance.initialize();
  await DailyBriefingService.instance.markShownToday();
  if (!context.mounted) return;
  await showDialog(
    context: context,
    barrierDismissible: true,
    builder: (_) => const _DailyBriefingDialog(),
  );
}

/// Full management sheet to view, search, add, bulk-import, edit, and delete custom startup quotes & GK.
Future<void> showManageQuotesSheet(BuildContext context) async {
  await DailyBriefingService.instance.initialize();
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => const _ManageQuotesSheet(),
  );
}

class _ManageQuotesSheet extends StatefulWidget {
  const _ManageQuotesSheet();

  @override
  State<_ManageQuotesSheet> createState() => _ManageQuotesSheetState();
}

class _ManageQuotesSheetState extends State<_ManageQuotesSheet> {
  static const Color _purple = Color(0xFF5B3DF5);
  final DailyBriefingService _service = DailyBriefingService.instance;
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _openAddEditDialog({DailyBriefingEntry? existing}) {
    final isHi = Localizations.localeOf(context).languageCode == 'hi';
    final textCtrl = TextEditingController(text: existing?.text ?? '');
    final authorCtrl = TextEditingController(
      text: existing != null && existing.subtitle != 'My Saved Highlight'
          ? existing.subtitle
          : '',
    );
    String type = existing?.type ?? 'quote';
    String topic = existing?.topic ?? 'Motivation';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text(
            existing != null
                ? (isHi ? 'कोट / GK संपादित करें' : 'Edit Quote / GK')
                : (isHi ? 'नया कोट / GK जोड़ें' : 'Add Quote / GK'),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    ChoiceChip(
                      label: Text(isHi ? 'कोट' : 'Quote'),
                      selected: type == 'quote',
                      onSelected: (_) => setDlgState(() => type = 'quote'),
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: Text(isHi ? 'GK / तथ्य' : 'GK / Fact'),
                      selected: type == 'gk',
                      onSelected: (_) => setDlgState(() => type = 'gk'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: DailyBriefingService.allTopics.contains(topic)
                      ? topic
                      : 'Motivation',
                  decoration: InputDecoration(
                    labelText: isHi ? 'विषय' : 'Topic',
                    isDense: true,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  items: DailyBriefingService.allTopics
                      .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDlgState(() => topic = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: textCtrl,
                  maxLines: 3,
                  decoration: InputDecoration(
                    hintText: isHi
                        ? 'कोट या GK लिखें...'
                        : 'Enter quote or GK fact...',
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: authorCtrl,
                  decoration: InputDecoration(
                    labelText: isHi
                        ? 'लेखक / स्रोत (वैकल्पिक)'
                        : 'Author / Source (Optional)',
                    isDense: true,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(isHi ? 'रद्द करें' : 'Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: _purple, foregroundColor: Colors.white),
              onPressed: () async {
                if (textCtrl.text.trim().isEmpty) return;
                if (existing != null) {
                  await _service.updateCustomEntry(
                    id: existing.id,
                    type: type,
                    topic: topic,
                    text: textCtrl.text,
                    subtitle: authorCtrl.text,
                  );
                } else {
                  await _service.addCustomEntry(
                    type: type,
                    topic: topic,
                    text: textCtrl.text,
                    subtitle: authorCtrl.text.trim().isNotEmpty
                        ? authorCtrl.text.trim()
                        : 'My Saved Highlight',
                  );
                }
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: Text(isHi ? 'सेव करें' : 'Save'),
            ),
          ],
        ),
      ),
    );
  }

  void _openBulkImportDialog() {
    final isHi = Localizations.localeOf(context).languageCode == 'hi';
    final bulkCtrl = TextEditingController();
    String type = 'quote';
    String topic = 'Motivation';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text(
            isHi ? 'एक साथ कई कोट जोड़ें' : 'Bulk Import Quotes / GK',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isHi
                      ? 'हर लाइन में एक कोट लिखें (लेखक के लिए | लगाएं):\nउदाहरण: मेहनत सफलता की कुंजी है | APJ Abdul Kalam'
                      : 'One quote per line (optional author after |):\nExample: Focus beats talent | Daily Study',
                  style: const TextStyle(fontSize: 11.5, color: Colors.grey),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    ChoiceChip(
                      label: Text(isHi ? 'कोट' : 'Quote'),
                      selected: type == 'quote',
                      onSelected: (_) => setDlgState(() => type = 'quote'),
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: Text(isHi ? 'GK / तथ्य' : 'GK / Fact'),
                      selected: type == 'gk',
                      onSelected: (_) => setDlgState(() => type = 'gk'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: topic,
                  decoration: InputDecoration(
                    labelText: isHi ? 'विषय' : 'Topic',
                    isDense: true,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  items: DailyBriefingService.allTopics
                      .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDlgState(() => topic = v);
                  },
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: bulkCtrl,
                  maxLines: 6,
                  decoration: InputDecoration(
                    hintText: isHi
                        ? 'यहाँ कोट्स पेस्ट करें...'
                        : 'Paste multiple quotes here...',
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(isHi ? 'रद्द करें' : 'Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: _purple, foregroundColor: Colors.white),
              onPressed: () async {
                final count = await _service.addBulkCustomEntries(
                  rawText: bulkCtrl.text,
                  type: type,
                  topic: topic,
                );
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        isHi
                            ? '$count नए कोट / GK जोड़े गए!'
                            : 'Added $count new quotes / GK entries!',
                      ),
                    ),
                  );
                }
              },
              child: Text(isHi ? 'आयात करें' : 'Import'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isHi = Localizations.localeOf(context).languageCode == 'hi';
    return AnimatedBuilder(
      animation: _service,
      builder: (context, _) {
        final items = _service.customItems.where((e) {
          if (_query.isEmpty) return true;
          return e.text.toLowerCase().contains(_query) ||
              e.subtitle.toLowerCase().contains(_query) ||
              e.topic.toLowerCase().contains(_query);
        }).toList();

        return Padding(
          padding:
              EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
          child: SizedBox(
            height: MediaQuery.of(context).size.height * 0.78,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 12, 8),
                  child: Row(
                    children: [
                      const Icon(Icons.format_quote_rounded, color: _purple),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isHi
                              ? 'स्टार्टअप कोट्स मैनेजर (${_service.customItems.length})'
                              : 'Manage Startup Quotes (${_service.customItems.length})',
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w800),
                        ),
                      ),
                      TextButton.icon(
                        icon: const Icon(Icons.playlist_add_rounded, size: 18),
                        label: Text(isHi ? 'बल्क' : 'Bulk'),
                        onPressed: _openBulkImportDialog,
                      ),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _purple,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                        ),
                        icon: const Icon(Icons.add, size: 16),
                        label: Text(isHi ? 'नया' : 'Add'),
                        onPressed: () => _openAddEditDialog(),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: TextField(
                    controller: _searchCtrl,
                    decoration: InputDecoration(
                      hintText: isHi
                          ? 'अपने कोट्स खोजें...'
                          : 'Search your custom quotes...',
                      prefixIcon: const Icon(Icons.search, size: 19),
                      isDense: true,
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    onChanged: (v) =>
                        setState(() => _query = v.trim().toLowerCase()),
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: items.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              isHi
                                  ? 'अभी कोई कस्टम कोट नहीं है। "नया" या "बल्क" बटन से जोड़ें।'
                                  : 'No custom quotes yet. Tap "Add" or "Bulk" to create your own startup quotes.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.grey),
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.all(14),
                          itemCount: items.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 8),
                          itemBuilder: (_, idx) {
                            final item = items[idx];
                            return Card(
                              margin: EdgeInsets.zero,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14)),
                              child: ListTile(
                                title: Text(item.text,
                                    style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600)),
                                subtitle: Text(
                                    '${item.type.toUpperCase()} • ${item.topic} • ${item.subtitle}',
                                    style: const TextStyle(fontSize: 10.5)),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      icon: const Icon(Icons.edit_outlined,
                                          size: 18, color: _purple),
                                      onPressed: () =>
                                          _openAddEditDialog(existing: item),
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.delete_outline,
                                          size: 18, color: Colors.red),
                                      onPressed: () =>
                                          _service.deleteCustomEntry(item.id),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _DailyBriefingDialog extends StatefulWidget {
  const _DailyBriefingDialog();

  @override
  State<_DailyBriefingDialog> createState() => _DailyBriefingDialogState();
}

class _DailyBriefingDialogState extends State<_DailyBriefingDialog> {
  static const Color _purple = Color(0xFF5B3DF5);
  final DailyBriefingService _service = DailyBriefingService.instance;
  final TextEditingController _goalCtrl = TextEditingController();
  int _feedIndex = 0;
  bool _isSpeaking = false;
  bool _showCustomize = false;

  @override
  void initState() {
    super.initState();
    final feed = _service.getFilteredFeed();
    if (feed.isNotEmpty) {
      _feedIndex = Random(DateTime.now().millisecond).nextInt(feed.length);
    }
  }

  @override
  void dispose() {
    VoiceService.instance.stop();
    _goalCtrl.dispose();
    super.dispose();
  }

  void _showAddCustomQuoteOrGkDialog({DailyBriefingEntry? existing}) {
    final isHi = Localizations.localeOf(context).languageCode == 'hi';
    final textCtrl = TextEditingController(text: existing?.text ?? '');
    final authorCtrl = TextEditingController(
      text: existing != null && existing.subtitle != 'My Saved Highlight'
          ? existing.subtitle
          : '',
    );
    String type = existing?.type ?? 'quote';
    String topic = existing?.topic ??
        (_service.selectedTopics.isNotEmpty
            ? _service.selectedTopics.first
            : 'Motivation');
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text(
            existing != null
                ? (isHi ? 'कोट / GK संपादित करें' : 'Edit Quote / GK')
                : (isHi ? 'अपना कोट / GK जोड़ें' : 'Add Your Quote / GK'),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    ChoiceChip(
                      label: Text(isHi ? 'कोट' : 'Quote'),
                      selected: type == 'quote',
                      onSelected: (_) => setDlgState(() => type = 'quote'),
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: Text(isHi ? 'GK / तथ्य' : 'GK / Fact'),
                      selected: type == 'gk',
                      onSelected: (_) => setDlgState(() => type = 'gk'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: DailyBriefingService.allTopics.contains(topic)
                      ? topic
                      : 'Motivation',
                  decoration: InputDecoration(
                    labelText: isHi ? 'विषय' : 'Topic',
                    isDense: true,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  items: DailyBriefingService.allTopics
                      .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDlgState(() => topic = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: textCtrl,
                  maxLines: 3,
                  decoration: InputDecoration(
                    hintText: isHi
                        ? 'रोज़ाना दिखने वाला कोट या GK बिंदु लिखें...'
                        : 'Write quote or GK point to revise daily...',
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: authorCtrl,
                  decoration: InputDecoration(
                    labelText: isHi
                        ? 'लेखक / स्रोत (वैकल्पिक)'
                        : 'Author / Source (Optional)',
                    isDense: true,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(isHi ? 'रद्द करें' : 'Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: _purple, foregroundColor: Colors.white),
              onPressed: () async {
                if (textCtrl.text.trim().isEmpty) return;
                if (existing != null) {
                  await _service.updateCustomEntry(
                    id: existing.id,
                    type: type,
                    topic: topic,
                    text: textCtrl.text,
                    subtitle: authorCtrl.text,
                  );
                } else {
                  await _service.addCustomEntry(
                    type: type,
                    topic: topic,
                    text: textCtrl.text,
                    subtitle: authorCtrl.text.trim().isNotEmpty
                        ? authorCtrl.text.trim()
                        : 'My Saved Highlight',
                  );
                }
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) setState(() => _feedIndex = 0);
              },
              child: Text(isHi ? 'सेव करें' : 'Save'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final settings = Provider.of<SettingsProvider>(context, listen: false);
    final cardBg = isDark ? const Color(0xFF161B26) : Colors.white;

    return AnimatedBuilder(
      animation: Listenable.merge([_service, TaskReminderService.instance]),
      builder: (context, _) {
        final feed = _service.getFilteredFeed();
        final entry = feed[_feedIndex % feed.length];
        final isBookmarked = _service.bookmarkedIds.contains(entry.id);
        final goals = _service.goals;
        final doneCount = goals.where((g) => g.isCompleted).length;
        final totalGoals = goals.length;
        final progress = totalGoals == 0 ? 0.0 : doneCount / totalGoals;
        final upcomingReminders = TaskReminderService.instance.reminders
            .where((r) => !r.isCompleted)
            .take(2)
            .toList();

        return Dialog(
          backgroundColor: cardBg,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          insetPadding:
              const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
          child: ConstrainedBox(
            constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.84),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Top Gradient Header
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0xFF4F46E5), Color(0xFF7C3AED)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius:
                        BorderRadius.vertical(top: Radius.circular(24)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.18),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.wb_sunny_rounded,
                            color: Colors.amberAccent, size: 22),
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Today’s Focus & GK',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800),
                            ),
                            Text(
                              'Selected Quotes, GK & Daily Targets',
                              style: TextStyle(
                                  color: Colors.white70, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Customize Topics & Reminder',
                        icon: Icon(
                          _showCustomize
                              ? Icons.check_circle_outline_rounded
                              : Icons.tune_rounded,
                          color: Colors.white,
                        ),
                        onPressed: () =>
                            setState(() => _showCustomize = !_showCustomize),
                      ),
                    ],
                  ),
                ),

                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (_showCustomize) ...[
                          _buildCustomizePanel(isDark),
                          const SizedBox(height: 14),
                        ],

                        // Selected Quote / GK Card
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF1E2638)
                                : const Color(0xFFF6F5FF),
                            borderRadius: BorderRadius.circular(18),
                            border:
                                Border.all(color: _purple.withOpacity(0.22)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 9, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: entry.type == 'quote'
                                          ? const Color(0xFFF59E0B)
                                              .withOpacity(0.18)
                                          : _purple.withOpacity(0.14),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      '${entry.type == 'quote' ? 'QUOTE' : 'GK'} • ${entry.topic}',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        color: entry.type == 'quote'
                                            ? const Color(0xFFD97706)
                                            : _purple,
                                      ),
                                    ),
                                  ),
                                  const Spacer(),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    tooltip: 'Add Custom Quote/GK',
                                    icon: const Icon(
                                        Icons.add_circle_outline_rounded,
                                        size: 19,
                                        color: _purple),
                                    onPressed: _showAddCustomQuoteOrGkDialog,
                                  ),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    tooltip: 'Manage Quotes',
                                    icon: const Icon(Icons.edit_note_rounded,
                                        size: 20, color: _purple),
                                    onPressed: () =>
                                        showManageQuotesSheet(context),
                                  ),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    tooltip: 'Listen',
                                    icon: Icon(
                                      _isSpeaking
                                          ? Icons.stop_circle_rounded
                                          : Icons.volume_up_rounded,
                                      size: 19,
                                      color: _isSpeaking
                                          ? Colors.red
                                          : Colors.teal,
                                    ),
                                    onPressed: () {
                                      if (_isSpeaking) {
                                        VoiceService.instance.stop();
                                        setState(() => _isSpeaking = false);
                                      } else {
                                        setState(() => _isSpeaking = true);
                                        VoiceService.instance.speak(
                                          entry.text,
                                          speechRate: settings.ttsSpeechRate,
                                          preferredLocale:
                                              settings.ttsPreferredLocale,
                                          preferredVoiceName:
                                              settings.ttsPreferredVoiceName,
                                          onStatusChange: (s) {
                                            if (mounted && !s) {
                                              setState(
                                                  () => _isSpeaking = false);
                                            }
                                          },
                                        );
                                      }
                                    },
                                  ),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    tooltip: 'Bookmark',
                                    icon: Icon(
                                      isBookmarked
                                          ? Icons.bookmark_rounded
                                          : Icons.bookmark_border_rounded,
                                      size: 19,
                                      color: isBookmarked
                                          ? Colors.amber.shade700
                                          : Colors.grey,
                                    ),
                                    onPressed: () =>
                                        _service.toggleBookmark(entry.id),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                entry.text,
                                style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    height: 1.45),
                              ),
                              if (entry.subtitle.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(
                                  '— ${entry.subtitle}',
                                  style: const TextStyle(
                                      fontSize: 11,
                                      color: Colors.grey,
                                      fontStyle: FontStyle.italic),
                                ),
                              ],
                              const SizedBox(height: 8),
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton.icon(
                                  style: TextButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 4),
                                  ),
                                  onPressed: () => setState(() => _feedIndex =
                                      (_feedIndex + 1) % feed.length),
                                  icon: const Icon(Icons.refresh_rounded,
                                      size: 16),
                                  label: const Text('Next Quote / GK',
                                      style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700)),
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 14),

                        // Daily Goals / Tasks To Complete Today
                        Row(
                          children: [
                            const Icon(Icons.task_alt_rounded,
                                size: 18, color: Color(0xFF10B981)),
                            const SizedBox(width: 6),
                            const Expanded(
                              child: Text(
                                'Complete Today (Daily Reminder)',
                                style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color:
                                    const Color(0xFF10B981).withOpacity(0.14),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                '$doneCount/$totalGoals Done',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF059669),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: progress,
                            minHeight: 6,
                            backgroundColor:
                                isDark ? Colors.white12 : Colors.grey.shade200,
                            color: const Color(0xFF10B981),
                          ),
                        ),
                        const SizedBox(height: 8),

                        ...goals.map((g) => CheckboxListTile(
                              value: g.isCompleted,
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              controlAffinity: ListTileControlAffinity.leading,
                              activeColor: const Color(0xFF10B981),
                              title: Text(
                                g.title,
                                style: TextStyle(
                                  fontSize: 12.8,
                                  fontWeight: FontWeight.w600,
                                  decoration: g.isCompleted
                                      ? TextDecoration.lineThrough
                                      : null,
                                  color: g.isCompleted ? Colors.grey : null,
                                ),
                              ),
                              secondary: IconButton(
                                icon: const Icon(Icons.close_rounded,
                                    size: 16, color: Colors.grey),
                                onPressed: () => _service.deleteGoal(g.id),
                              ),
                              onChanged: (_) => _service.toggleGoal(g.id),
                            )),

                        if (upcomingReminders.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          ...upcomingReminders.map((r) => Container(
                                margin: const EdgeInsets.only(bottom: 4),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 6),
                                decoration: BoxDecoration(
                                  color:
                                      const Color(0xFFF97316).withOpacity(0.10),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.alarm_rounded,
                                        size: 15, color: Color(0xFFEA580C)),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        r.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w600),
                                      ),
                                    ),
                                  ],
                                ),
                              )),
                        ],

                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _goalCtrl,
                                decoration: InputDecoration(
                                  hintText:
                                      'Add today’s target (e.g. 2 Mock Tests)...',
                                  hintStyle: const TextStyle(fontSize: 12),
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 10),
                                  border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12)),
                                ),
                                onSubmitted: (val) async {
                                  await _service.addGoal(val);
                                  _goalCtrl.clear();
                                },
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton.filled(
                              style: IconButton.styleFrom(
                                  backgroundColor: _purple),
                              icon: const Icon(Icons.add_rounded,
                                  color: Colors.white),
                              onPressed: () async {
                                await _service.addGoal(_goalCtrl.text);
                                _goalCtrl.clear();
                              },
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                  child: SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _purple,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Let’s Start Studying →',
                          style: TextStyle(fontWeight: FontWeight.w800)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCustomizePanel(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withOpacity(0.05) : Colors.grey.shade100,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: const Text('Show automatically on app open',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
            value: _service.enabled,
            onChanged: (v) => _service.setEnabled(v),
          ),
          Row(
            children: [
              const Text('Show:',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('Every Open', style: TextStyle(fontSize: 11)),
                selected: _service.frequency == 'every_open',
                onSelected: (_) => _service.setFrequency('every_open'),
              ),
              const SizedBox(width: 6),
              ChoiceChip(
                label: const Text('Once a Day', style: TextStyle(fontSize: 11)),
                selected: _service.frequency == 'once_per_day',
                onSelected: (_) => _service.setFrequency('once_per_day'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text('Select Quotes & GK Topics:',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: DailyBriefingService.allTopics.map((topic) {
              final sel = _service.selectedTopics.contains(topic);
              return FilterChip(
                label: Text(topic, style: const TextStyle(fontSize: 11)),
                selected: sel,
                onSelected: (_) => _service.toggleTopic(topic),
              );
            }).toList(),
          ),
          const Divider(height: 20),
          SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: const Text(
              'Show Quote / GK in App Notifications',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              _service.notifyQuotesEnabled
                  ? 'Delivers motivational quotes & GK in notification bar'
                  : 'System quote notifications turned off',
              style: const TextStyle(fontSize: 10.5),
            ),
            value: _service.notifyQuotesEnabled,
            onChanged: (v) => _service.setNotifyQuotesEnabled(v),
          ),
          if (_service.notifyQuotesEnabled) ...[
            const SizedBox(height: 4),
            const Text('Notification Content:',
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              children: [
                ChoiceChip(
                  label:
                      const Text('Quotes Only', style: TextStyle(fontSize: 11)),
                  selected: _service.notifyContentMode == 'quote',
                  onSelected: (_) => _service.setNotifyContentMode('quote'),
                ),
                ChoiceChip(
                  label: const Text('GK Only', style: TextStyle(fontSize: 11)),
                  selected: _service.notifyContentMode == 'gk',
                  onSelected: (_) => _service.setNotifyContentMode('gk'),
                ),
                ChoiceChip(
                  label: const Text('Both', style: TextStyle(fontSize: 11)),
                  selected: _service.notifyContentMode == 'both',
                  onSelected: (_) => _service.setNotifyContentMode('both'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text('When to Notify:',
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              children: [
                ChoiceChip(
                  label:
                      const Text('App Start', style: TextStyle(fontSize: 11)),
                  selected: _service.notifyScheduleMode == 'on_open',
                  onSelected: (_) => _service.setNotifyScheduleMode('on_open'),
                ),
                ChoiceChip(
                  label:
                      const Text('Daily Time', style: TextStyle(fontSize: 11)),
                  selected: _service.notifyScheduleMode == 'daily',
                  onSelected: (_) => _service.setNotifyScheduleMode('daily'),
                ),
                ChoiceChip(
                  label: const Text('Both', style: TextStyle(fontSize: 11)),
                  selected: _service.notifyScheduleMode == 'both',
                  onSelected: (_) => _service.setNotifyScheduleMode('both'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                if (_service.notifyScheduleMode == 'daily' ||
                    _service.notifyScheduleMode == 'both')
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                    ),
                    icon: const Icon(Icons.schedule_rounded, size: 15),
                    label: Text(
                      'Time: ${TimeOfDay(hour: _service.notifyHour, minute: _service.notifyMinute).format(context)}',
                      style: const TextStyle(
                          fontSize: 11, fontWeight: FontWeight.w600),
                    ),
                    onPressed: () async {
                      final picked = await showTimePicker(
                        context: context,
                        initialTime: TimeOfDay(
                            hour: _service.notifyHour,
                            minute: _service.notifyMinute),
                      );
                      if (picked != null) {
                        await _service.setNotifyTime(
                            picked.hour, picked.minute);
                      }
                    },
                  ),
                const Spacer(),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    foregroundColor: _purple,
                  ),
                  icon:
                      const Icon(Icons.notifications_active_outlined, size: 16),
                  label: const Text('Send Now',
                      style: TextStyle(
                          fontSize: 11.5, fontWeight: FontWeight.w700)),
                  onPressed: () async {
                    await _service.sendQuoteNotificationNow();
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                            content: Text(
                                'Quote notification sent! Check your notification bar.')),
                      );
                    }
                  },
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
