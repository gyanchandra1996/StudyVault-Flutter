import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/handbook_data.dart';
import '../data/handbook_hi_data.dart';
import '../database/flashcard_repo.dart';
import '../providers/settings_provider.dart';
import '../services/voice_service.dart';
import '../theme/app_design.dart';
import 'formatted_note_content.dart';

class QuickRevisionHandbookModal extends StatefulWidget {
  final int initialTabIndex;

  const QuickRevisionHandbookModal({
    super.key,
    this.initialTabIndex = 0,
  });

  @override
  State<QuickRevisionHandbookModal> createState() =>
      _QuickRevisionHandbookModalState();
}

class _QuickRevisionHandbookModalState extends State<QuickRevisionHandbookModal>
    with TickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  final FlashcardRepo _flashcardRepo = FlashcardRepo();

  String _searchQuery = '';
  bool _isLoading = true;
  String _filterMode = 'all'; // 'all', 'to_revise', 'revised', 'bookmarked'
  bool _isRecallMode = false;
  int _recallIndex = 0;
  bool _isAnswerRevealed = false;
  String? _speakingKey;
  double _noteFontSize = 13.5;

  final Set<String> _revisedKeys = {};
  final Set<String> _bookmarkedKeys = {};
  final Set<String> _expandedCardKeys = {};

  // 6 Built-in Core Tabs from HandbookData
  static const List<Map<String, dynamic>> _coreTabs = [
    {
      'id': 'math',
      'label': 'Math Formulas',
      'icon': Icons.calculate_outlined,
      'data': HandbookData.mathFormulas,
      'subtitle': 'Full Arithmetic & Algebraic Formulas',
    },
    {
      'id': 'hindi',
      'label': 'हिन्दी व्याकरण',
      'icon': Icons.translate_outlined,
      'data': HandbookData.hindiGrammar,
      'subtitle': 'Full Syllabus: संधि, समास, कारक, रस, अलंकार',
    },
    {
      'id': 'english',
      'label': 'English Grammar',
      'icon': Icons.spellcheck_outlined,
      'data': HandbookData.englishGrammar,
      'subtitle': 'Full Syllabus: Tenses, Rules, Voice, Speech',
    },
    {
      'id': 'science',
      'label': 'General Science',
      'icon': Icons.science_outlined,
      'data': HandbookData.generalScience,
      'subtitle': 'Full Physics, Chemistry & Biology',
    },
    {
      'id': 'polity',
      'label': 'Polity Articles',
      'icon': Icons.account_balance_outlined,
      'data': HandbookData.polityArticles,
      'subtitle': 'Key Constitutional Articles & Writs',
    },
    {
      'id': 'history',
      'label': 'History Timeline',
      'icon': Icons.history_edu_outlined,
      'data': HandbookData.historyTimeline,
      'subtitle': 'Modern Indian Freedom Struggle (1857-1947)',
    },
  ];

  // Dynamic user-added / Excel-imported tabs: Tab Title -> List of items {title, desc}
  final Map<String, List<Map<String, String>>> _customTabs = {};

  @override
  void initState() {
    super.initState();
    _loadHandbookState();
  }

  Future<void> _loadHandbookState() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonStr = prefs.getString('revision_handbook_custom_tabs_v2');
    if (jsonStr != null) {
      try {
        final Map<String, dynamic> decoded = jsonDecode(jsonStr);
        _customTabs.clear();
        decoded.forEach((tabName, items) {
          final list = (items as List<dynamic>).map((it) {
            final m = it as Map<String, dynamic>;
            return {
              'title': m['title']?.toString() ?? '',
              'desc': m['desc']?.toString() ?? '',
            };
          }).toList();
          _customTabs[tabName] = list;
        });
      } catch (_) {}
    }

    final revisedList = prefs.getStringList('handbook_revised_items_v1') ?? [];
    final bookmarkedList =
        prefs.getStringList('handbook_bookmarked_items_v1') ?? [];
    _revisedKeys
      ..clear()
      ..addAll(revisedList);
    _bookmarkedKeys
      ..clear()
      ..addAll(bookmarkedList);

    final extraCustomEntries = _extraCustomTabEntries();
    final totalTabs = _coreTabs.length + extraCustomEntries.length;
    final maxIdx = math.max(0, totalTabs - 1);
    final initialIdx = widget.initialTabIndex.clamp(0, maxIdx).toInt();
    _tabController =
        TabController(length: totalTabs, vsync: this, initialIndex: initialIdx);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging && mounted) {
        setState(() {
          _recallIndex = 0;
          _isAnswerRevealed = false;
        });
      }
    });

    if (mounted) {
      setState(() {
        _isLoading = false;
      });
    }
  }

  List<MapEntry<String, List<Map<String, String>>>> _extraCustomTabEntries() {
    final coreLabels = _coreTabs
        .map((t) => (t['label'] as String).trim().toLowerCase())
        .toSet();
    return _customTabs.entries
        .where((e) => !coreLabels.contains(e.key.trim().toLowerCase()))
        .toList();
  }

  Future<void> _saveCustomTabs() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        'revision_handbook_custom_tabs_v2', jsonEncode(_customTabs));
  }

  Future<void> _toggleRevised(String itemKey) async {
    setState(() {
      if (_revisedKeys.contains(itemKey)) {
        _revisedKeys.remove(itemKey);
      } else {
        _revisedKeys.add(itemKey);
      }
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
        'handbook_revised_items_v1', _revisedKeys.toList());
  }

  Future<void> _toggleBookmark(String itemKey) async {
    setState(() {
      if (_bookmarkedKeys.contains(itemKey)) {
        _bookmarkedKeys.remove(itemKey);
      } else {
        _bookmarkedKeys.add(itemKey);
      }
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
        'handbook_bookmarked_items_v1', _bookmarkedKeys.toList());
  }

  Future<void> _saveItemToFlashcards(
      String subject, String title, String desc) async {
    final isHi =
        Provider.of<SettingsProvider>(context, listen: false).appLocaleCode ==
            'hi';
    await _flashcardRepo.addFlashcard(
      question: '$subject: $title',
      answer: desc,
      category: subject,
    );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isHi
                ? '"$title" को फ्लैशकार्ड में सेव किया गया!'
                : 'Saved "$title" to Spaced Memory Flashcards!',
          ),
          backgroundColor: AppDesign.primaryLight,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  String _itemKey(String tabLabel, String title) =>
      '${tabLabel.trim().toLowerCase()}::${title.trim().toLowerCase()}';

  int _totalTopicCount() {
    int total = 0;
    for (final t in _coreTabs) {
      final label = t['label'] as String;
      total += (t['data'] as List<Map<String, String>>).length;
      total += _matchingCustomForCore(label).length;
    }
    for (final e in _extraCustomTabEntries()) {
      total += e.value.length;
    }
    return total;
  }

  List<Map<String, String>> _matchingCustomForCore(String coreLabel) {
    final lower = coreLabel.trim().toLowerCase();
    final matched = <Map<String, String>>[];
    _customTabs.forEach((k, v) {
      if (k.trim().toLowerCase() == lower) {
        matched.addAll(v);
      }
    });
    return matched;
  }

  @override
  void dispose() {
    VoiceService.instance.stop();
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _showAddNewTabDialog() {
    final isHi =
        Provider.of<SettingsProvider>(context, listen: false).appLocaleCode ==
            'hi';
    final tabNameController = TextEditingController();
    final firstCardTitleController = TextEditingController();
    final firstCardDescController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.tab_outlined, color: Colors.deepOrange),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                isHi ? 'नया हैंडबुक टैब जोड़ें' : 'Add New Handbook Tab',
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isHi
                    ? 'अपनी रिविज़न हैंडबुक में नया विषय टैब बनाएं:'
                    : 'Create a custom subject tab in your revision handbook:',
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: tabNameController,
                autofocus: true,
                decoration: InputDecoration(
                  labelText:
                      isHi ? 'टैब / विषय का नाम *' : 'Tab / Subject Name *',
                  hintText: isHi
                      ? 'जैसे: अर्थशास्त्र, भूगोल, कंप्यूटर'
                      : 'e.g. Economics, Geography, Computer Awareness',
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                isHi
                    ? 'पहला रिविज़न नोट (वैकल्पिक):'
                    : 'First Revision Note (Optional):',
                style:
                    const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: firstCardTitleController,
                decoration: InputDecoration(
                  labelText: isHi ? 'नोट शीर्षक / शब्द' : 'Note Title / Term',
                  hintText: isHi
                      ? 'जैसे: रेपो रेट बनाम रिवर्स रेपो'
                      : 'e.g. Repo Rate vs Reverse Repo',
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: firstCardDescController,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: isHi
                      ? 'मुख्य सारांश / व्याख्या'
                      : 'Key Summary / Explanation',
                  hintText: isHi
                      ? 'मुख्य सूत्र या बिंदु लिखें...'
                      : 'e.g. Repo Rate is the rate at which RBI lends...',
                  border: const OutlineInputBorder(),
                  isDense: true,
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
              backgroundColor: Colors.amber.shade900,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              final tabName = tabNameController.text.trim();
              if (tabName.isNotEmpty) {
                final coreNames = _coreTabs
                    .map((t) => t['label'].toString().toLowerCase())
                    .toList();
                if (_customTabs.keys
                        .any((k) => k.toLowerCase() == tabName.toLowerCase()) ||
                    coreNames.contains(tabName.toLowerCase())) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        isHi
                            ? 'इस नाम का टैब पहले से मौजूद है!'
                            : 'A tab with this name already exists!',
                      ),
                    ),
                  );
                  return;
                }

                final items = <Map<String, String>>[];
                final cardTitle = firstCardTitleController.text.trim();
                final cardDesc = firstCardDescController.text.trim();
                if (cardTitle.isNotEmpty) {
                  items.add({
                    'title': cardTitle,
                    'desc': cardDesc.isNotEmpty
                        ? cardDesc
                        : 'High-yield revision concept.',
                  });
                }

                _tabController.dispose();

                setState(() {
                  _customTabs[tabName] = items;
                  final totalTabs =
                      _coreTabs.length + _extraCustomTabEntries().length;
                  _tabController = TabController(
                    length: totalTabs,
                    vsync: this,
                    initialIndex: totalTabs - 1,
                  );
                });

                _saveCustomTabs();
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      isHi
                          ? '🎉 "$tabName" टैब हैंडबुक में जुड़ गया!'
                          : '🎉 Tab "$tabName" added to Quick Revision Handbook!',
                    ),
                    backgroundColor: Colors.amber.shade900,
                  ),
                );
              }
            },
            child: Text(isHi ? 'टैब बनाएं' : 'Create Tab'),
          ),
        ],
      ),
    );
  }

  void _showAddNoteDialog(String activeTabName) {
    final isHi =
        Provider.of<SettingsProvider>(context, listen: false).appLocaleCode ==
            'hi';
    final titleController = TextEditingController();
    final descController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          isHi
              ? '$activeTabName में सूत्र / नोट जोड़ें'
              : 'Add Formula / Note to $activeTabName',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleController,
              autofocus: true,
              decoration: InputDecoration(
                labelText: isHi ? 'विषय / मुख्य शब्द *' : 'Topic / Key Term *',
                hintText: isHi
                    ? 'जैसे: बर्नौली सिद्धांत, GDP'
                    : 'e.g. Bernoulli Principle, GDP Deflator',
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: descController,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: isHi
                    ? 'रिविज़न सूत्र / तथ्य / नोट्स *'
                    : 'Revision Formula / Fact / Notes *',
                hintText: isHi
                    ? 'मुख्य सूत्र, परिभाषा या परीक्षा बिंदु...'
                    : 'Key formula, definition or exam points...',
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(isHi ? 'रद्द करें' : 'Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.amber.shade900,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              final t = titleController.text.trim();
              final d = descController.text.trim();
              if (t.isNotEmpty && d.isNotEmpty) {
                setState(() {
                  _customTabs.putIfAbsent(activeTabName, () => []).add({
                    'title': t,
                    'desc': d,
                  });
                });
                _saveCustomTabs();
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      isHi
                          ? '"$activeTabName" में बिंदु जुड़ गया!'
                          : 'Point added to "$activeTabName"!',
                    ),
                    backgroundColor: Colors.amber.shade900,
                    duration: const Duration(seconds: 2),
                  ),
                );
              }
            },
            child: Text(isHi ? 'नोट जोड़ें' : 'Add Note'),
          ),
        ],
      ),
    );
  }

  void _deleteCustomTab(String tabName) {
    final isHi =
        Provider.of<SettingsProvider>(context, listen: false).appLocaleCode ==
            'hi';
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isHi ? '"$tabName" टैब हटाएं?' : 'Delete "$tabName" Tab?'),
        content: Text(
          isHi
              ? 'इस टैब के सभी रिविज़न नोट्स हट जाएंगे।'
              : 'This will delete all revision notes saved under this tab.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(isHi ? 'रद्द करें' : 'Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () {
              Navigator.pop(ctx);
              _tabController.dispose();
              setState(() {
                _customTabs.remove(tabName);
                final totalTabs =
                    _coreTabs.length + _extraCustomTabEntries().length;
                _tabController = TabController(
                    length: totalTabs, vsync: this, initialIndex: 0);
              });
              _saveCustomTabs();
            },
            child: Text(isHi ? 'टैब हटाएं' : 'Delete Tab'),
          ),
        ],
      ),
    );
  }

  void _deleteCustomNote(String tabName, int index) {
    setState(() {
      _customTabs[tabName]?.removeAt(index);
    });
    _saveCustomTabs();
  }

  String _getActiveTabName() {
    final idx = _tabController.index;
    if (idx < _coreTabs.length) {
      return _coreTabs[idx]['label'] as String;
    }
    final customEntries = _extraCustomTabEntries();
    final customIndex = idx - _coreTabs.length;
    if (customIndex >= 0 && customIndex < customEntries.length) {
      return customEntries[customIndex].key;
    }
    return 'Handbook';
  }

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<SettingsProvider>(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final isHi = settings.appLocaleCode == 'hi';
    final extraCustomEntries = _extraCustomTabEntries();
    final totalCount = _totalTopicCount();
    final revisedCount = _revisedKeys.length.clamp(0, totalCount);
    final progressRatio =
        totalCount > 0 ? (revisedCount / totalCount).clamp(0.0, 1.0) : 0.0;
    final topPad = MediaQuery.of(context).padding.top;

    return Scaffold(
      backgroundColor:
          isDark ? AppDesign.scaffoldDark : AppDesign.scaffoldLight,
      body: Column(
        children: [
          // Purple-Lavender Header matching Reference Image
          Container(
            padding: EdgeInsets.fromLTRB(12, topPad + 10, 12, 12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: isDark
                    ? [const Color(0xFF1E1B4B), const Color(0xFF312E81)]
                    : [const Color(0xFFEDE9FE), const Color(0xFFF6F5FF)],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    InkWell(
                      onTap: () => Navigator.pop(context),
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: isDark ? AppDesign.cardDark : Colors.white,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                                color: Colors.black.withOpacity(0.05),
                                blurRadius: 6),
                          ],
                        ),
                        child: Icon(Icons.arrow_back_rounded,
                            size: 18,
                            color: isDark
                                ? Colors.white
                                : AppDesign.textPrimaryLight),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppDesign.primary,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.auto_stories_rounded,
                          color: Colors.white, size: 19),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isHi
                                ? 'परीक्षा रिविज़न एवं हैंडबुक'
                                : 'Exam Revision & Handbook',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppDesign.appTitle(isDark)
                                .copyWith(fontSize: 15.0),
                          ),
                          Text(
                            isHi
                                ? 'सूत्र, नियम, सक्रिय स्मरण एवं प्रगति'
                                : 'Interactive Formulas, Rules, Active Recall & Progress',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                color: AppDesign.textSecondary, fontSize: 10),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 4),
                    // Quick EN / हिं toggle
                    InkWell(
                      onTap: () => settings.setAppLocale(isHi ? 'en' : 'hi'),
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 6),
                        decoration: BoxDecoration(
                          color: isDark ? AppDesign.cardDark : Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                              color: AppDesign.primary.withOpacity(0.28)),
                        ),
                        child: Text(
                          isHi ? 'हिं' : 'EN',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: isDark ? Colors.white : AppDesign.primary,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 5),
                    InkWell(
                      onTap: () {
                        setState(() {
                          _isRecallMode = !_isRecallMode;
                          _recallIndex = 0;
                          _isAnswerRevealed = false;
                        });
                      },
                      borderRadius: BorderRadius.circular(18),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 7),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(colors: [
                            AppDesign.primary,
                            AppDesign.primaryLight
                          ]),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _isRecallMode
                                  ? Icons.list_alt_rounded
                                  : Icons.bolt_rounded,
                              size: 14,
                              color: Colors.amberAccent,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              _isRecallMode
                                  ? (isHi ? 'सूची' : 'List')
                                  : (isHi ? 'रिकॉल' : 'Flash Recall'),
                              style: const TextStyle(
                                  fontSize: 10.8,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                // Purple Gradient Revision Progress Strip
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                        colors: [AppDesign.primary, AppDesign.primaryLight]),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: progressRatio,
                            minHeight: 7,
                            backgroundColor: Colors.white.withOpacity(0.25),
                            valueColor: const AlwaysStoppedAnimation<Color>(
                                Colors.white),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        isHi
                            ? '$revisedCount/$totalCount संशोधित (${(progressRatio * 100).round()}%)'
                            : '$revisedCount/$totalCount Revised (${(progressRatio * 100).round()}%)',
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Tab Bar with Purple Theme + "+" Button
          Container(
            color: isDark ? AppDesign.cardDark : Colors.white,
            child: Row(
              children: [
                Expanded(
                  child: TabBar(
                    controller: _tabController,
                    isScrollable: true,
                    tabAlignment: TabAlignment.start,
                    labelColor: AppDesign.primary,
                    unselectedLabelColor: AppDesign.textSecondary,
                    indicatorColor: AppDesign.primary,
                    tabs: [
                      ..._coreTabs.map((t) {
                        final id = t['id'] as String;
                        final displayLabel = isHi
                            ? (HandbookHiData.tabLabels[id] ??
                                t['label'] as String)
                            : t['label'] as String;
                        return Tab(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(t['icon'] as IconData, size: 15),
                              const SizedBox(width: 5),
                              Text(displayLabel,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12)),
                            ],
                          ),
                        );
                      }),
                      ...extraCustomEntries.map((e) => Tab(
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.folder_special_outlined,
                                    size: 15),
                                const SizedBox(width: 5),
                                Text(e.key,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12)),
                              ],
                            ),
                          )),
                    ],
                  ),
                ),
                if (settings.canManageFolders)
                  IconButton(
                    icon:
                        const Icon(Icons.add_circle, color: AppDesign.primary),
                    tooltip:
                        isHi ? 'नया विषय टैब जोड़ें' : 'Add Custom Subject Tab',
                    onPressed: _showAddNewTabDialog,
                  ),
              ],
            ),
          ),

          // Search Bar + Filter Pills + Quick Add Button
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        decoration: InputDecoration(
                          hintText: isHi
                              ? 'सूत्र, नियम, व्याकरण या तथ्य खोजें...'
                              : 'Search formula, rule, grammar or fact...',
                          prefixIcon: const Icon(Icons.search, size: 20),
                          suffixIcon: _searchQuery.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear, size: 16),
                                  onPressed: () => setState(() {
                                    _searchController.clear();
                                    _searchQuery = '';
                                  }),
                                )
                              : null,
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10)),
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 8),
                        ),
                        onChanged: (val) => setState(
                            () => _searchQuery = val.trim().toLowerCase()),
                      ),
                    ),
                    if (settings.canEdit) ...[
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.add, size: 15),
                        label: Text(isHi ? 'नोट जोड़ें' : 'Add Note',
                            style: const TextStyle(fontSize: 12)),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.deepOrange.shade800,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 8),
                        ),
                        onPressed: () =>
                            _showAddNoteDialog(_getActiveTabName()),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _buildFilterChip('all', isHi ? 'सभी विषय' : 'All Topics',
                          Icons.apps, isDark),
                      const SizedBox(width: 6),
                      _buildFilterChip('to_revise', isHi ? 'बाकी' : 'To Revise',
                          Icons.pending_actions, isDark),
                      const SizedBox(width: 6),
                      _buildFilterChip(
                          'revised',
                          isHi ? 'संशोधित ✓' : 'Revised ✓',
                          Icons.check_circle_outline,
                          isDark),
                      const SizedBox(width: 6),
                      _buildFilterChip(
                          'bookmarked',
                          isHi ? 'बुकमार्क ★' : 'Bookmarked ★',
                          Icons.star_outline,
                          isDark),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Tab Views
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                ..._coreTabs.map((t) {
                  final id = t['id'] as String;
                  final label = t['label'] as String;
                  final displayLabel =
                      isHi ? (HandbookHiData.tabLabels[id] ?? label) : label;
                  final displaySubtitle = isHi
                      ? (HandbookHiData.tabSubtitles[id] ??
                          t['subtitle'] as String)
                      : t['subtitle'] as String;
                  final combined = [
                    ...(t['data'] as List<Map<String, String>>),
                    ..._matchingCustomForCore(label),
                  ];
                  return _buildTabContent(
                    tabId: id,
                    tabLabel: label,
                    displayTabLabel: displayLabel,
                    items: combined,
                    subtitle: displaySubtitle,
                    settings: settings,
                    isCustomTab: false,
                    isHi: isHi,
                  );
                }),
                ...extraCustomEntries.map((e) => _buildTabContent(
                      tabId: 'custom',
                      tabLabel: e.key,
                      displayTabLabel: e.key,
                      items: e.value,
                      subtitle: isHi
                          ? 'कस्टम विषय (${e.value.length} बिंदु)'
                          : 'Custom Subject (${e.value.length} items)',
                      settings: settings,
                      isCustomTab: true,
                      isHi: isHi,
                    )),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String id, String label, IconData icon, bool isDark) {
    final selected = _filterMode == id;
    return ChoiceChip(
      avatar: Icon(
        icon,
        size: 14,
        color: selected ? Colors.white : Colors.deepOrange.shade700,
      ),
      label: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: selected
              ? Colors.white
              : (isDark ? Colors.white70 : Colors.black87),
        ),
      ),
      selected: selected,
      selectedColor: Colors.deepOrange.shade700,
      onSelected: (_) => setState(() {
        _filterMode = id;
        _recallIndex = 0;
        _isAnswerRevealed = false;
      }),
    );
  }

  Widget _buildTabContent({
    required String tabId,
    required String tabLabel,
    required String displayTabLabel,
    required List<Map<String, String>> items,
    required String subtitle,
    required SettingsProvider settings,
    required bool isCustomTab,
    required bool isHi,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final filtered = items.asMap().entries.where((entry) {
      final it = entry.value;
      final title = it['title'] ?? '';
      final desc = it['desc'] ?? '';
      final hiTitle = HandbookHiData.translateTitle(tabId, title, true);
      final hiDesc = HandbookHiData.translateDesc(tabId, title, desc, true);
      final key = _itemKey(tabLabel, title);

      if (_searchQuery.isNotEmpty) {
        if (!title.toLowerCase().contains(_searchQuery) &&
            !desc.toLowerCase().contains(_searchQuery) &&
            !hiTitle.toLowerCase().contains(_searchQuery) &&
            !hiDesc.toLowerCase().contains(_searchQuery)) {
          return false;
        }
      }
      if (_filterMode == 'revised' && !_revisedKeys.contains(key)) return false;
      if (_filterMode == 'to_revise' && _revisedKeys.contains(key)) {
        return false;
      }
      if (_filterMode == 'bookmarked' && !_bookmarkedKeys.contains(key)) {
        return false;
      }
      return true;
    }).toList();

    return Column(
      children: [
        // Tab Subheader
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          color: isDark
              ? Colors.deepOrange.withOpacity(0.12)
              : Colors.amber.shade50.withOpacity(0.65),
          child: Row(
            children: [
              Icon(Icons.auto_awesome,
                  size: 14, color: Colors.deepOrange.shade700),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: Colors.deepOrange.shade800),
                ),
              ),
              Text(
                isHi ? '${filtered.length} विषय' : '${filtered.length} topics',
                style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: isDark ? Colors.white60 : Colors.grey.shade700),
              ),
              const SizedBox(width: 6),
              InkWell(
                onTap: () => setState(() =>
                    _noteFontSize = (_noteFontSize - 1).clamp(11.5, 18.0)),
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  child: Text('A-',
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: Colors.deepOrange.shade800)),
                ),
              ),
              InkWell(
                onTap: () => setState(() =>
                    _noteFontSize = (_noteFontSize + 1).clamp(11.5, 18.0)),
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  child: Text('A+',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Colors.deepOrange.shade800)),
                ),
              ),
              if (isCustomTab && settings.canDelete) ...[
                const SizedBox(width: 6),
                InkWell(
                  onTap: () => _deleteCustomTab(tabLabel),
                  child: const Icon(Icons.delete_outline,
                      size: 16, color: Colors.red),
                ),
              ],
            ],
          ),
        ),

        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.menu_book_outlined,
                            size: 42, color: Colors.grey.shade400),
                        const SizedBox(height: 8),
                        Text(
                          isHi
                              ? 'इस फ़िल्टर में कोई विषय नहीं मिला।'
                              : 'No matching topics in this filter.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                )
              : (_isRecallMode
                  ? _buildFlashRecallView(
                      tabId, tabLabel, displayTabLabel, filtered, isDark, isHi)
                  : _buildInteractiveListView(tabId, tabLabel, filtered,
                      settings, isCustomTab, isDark, isHi)),
        ),
      ],
    );
  }

  Widget _buildFlashRecallView(
    String tabId,
    String tabLabel,
    String displayTabLabel,
    List<MapEntry<int, Map<String, String>>> filtered,
    bool isDark,
    bool isHi,
  ) {
    final safeIdx = _recallIndex.clamp(0, filtered.length - 1);
    final item = filtered[safeIdx].value;
    final canonicalTitle = item['title'] ?? '';
    final canonicalDesc = item['desc'] ?? '';
    final title = HandbookHiData.translateTitle(tabId, canonicalTitle, isHi);
    final desc = HandbookHiData.translateDesc(
        tabId, canonicalTitle, canonicalDesc, isHi);
    final key = _itemKey(tabLabel, canonicalTitle);
    final isRevised = _revisedKeys.contains(key);
    final isBookmarked = _bookmarkedKeys.contains(key);

    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                isHi
                    ? 'रिकॉल कार्ड ${safeIdx + 1} / ${filtered.length}'
                    : 'Active Recall Card ${safeIdx + 1} of ${filtered.length}',
                style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey),
              ),
              TextButton.icon(
                icon: const Icon(Icons.shuffle, size: 15),
                label: Text(isHi ? 'रैंडम' : 'Random',
                    style: const TextStyle(fontSize: 12)),
                onPressed: () {
                  if (filtered.length <= 1) return;
                  setState(() {
                    _recallIndex = math.Random().nextInt(filtered.length);
                    _isAnswerRevealed = false;
                  });
                },
              ),
            ],
          ),
          Expanded(
            child: InkWell(
              onTap: () =>
                  setState(() => _isAnswerRevealed = !_isAnswerRevealed),
              borderRadius: BorderRadius.circular(18),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E293B) : Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: _isAnswerRevealed
                        ? Colors.deepOrange.withOpacity(0.45)
                        : AppDesign.primary.withOpacity(0.3),
                    width: 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 4)),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.deepOrange.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            displayTabLabel,
                            style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.bold,
                                color: Colors.deepOrange.shade800),
                          ),
                        ),
                        const Spacer(),
                        IconButton(
                          icon: Icon(
                            isBookmarked ? Icons.star : Icons.star_border,
                            color: isBookmarked ? Colors.amber : Colors.grey,
                            size: 20,
                          ),
                          onPressed: () => _toggleBookmark(key),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.bold,
                        color: isDark ? Colors.white : const Color(0xFF1E293B),
                      ),
                    ),
                    const Divider(height: 18),
                    Expanded(
                      child: _isAnswerRevealed
                          ? SingleChildScrollView(
                              child: FormattedNoteContent(
                                data: desc,
                                accentColor: Colors.deepOrange.shade700,
                                fontSize: _noteFontSize,
                              ),
                            )
                          : Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.touch_app_rounded,
                                      size: 38,
                                      color:
                                          Colors.deepOrange.withOpacity(0.65)),
                                  const SizedBox(height: 8),
                                  Text(
                                    isHi
                                        ? 'पहले सूत्र / मुख्य बिंदु याद करने का प्रयास करें!'
                                        : 'Try recalling the formula / key points first!',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    isHi
                                        ? 'उत्तर देखने के लिए कार्ड पर टैप करें'
                                        : 'Tap anywhere on this card to reveal',
                                    style: const TextStyle(
                                        fontSize: 11.5, color: Colors.grey),
                                  ),
                                ],
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              IconButton.outlined(
                icon: const Icon(Icons.arrow_back),
                onPressed: safeIdx > 0
                    ? () => setState(() {
                          _recallIndex = safeIdx - 1;
                          _isAnswerRevealed = false;
                        })
                    : null,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor:
                        isRevised ? Colors.green : Colors.deepOrange.shade700,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 11),
                  ),
                  icon: Icon(isRevised ? Icons.check_circle : Icons.task_alt,
                      size: 18),
                  label: Text(
                    isRevised
                        ? (isHi ? 'संशोधित ✓' : 'Revised ✓')
                        : (isHi ? 'संशोधित करें' : 'Mark Revised'),
                  ),
                  onPressed: () async {
                    await _toggleRevised(key);
                    if (safeIdx < filtered.length - 1 && mounted) {
                      setState(() {
                        _recallIndex = safeIdx + 1;
                        _isAnswerRevealed = false;
                      });
                    }
                  },
                ),
              ),
              const SizedBox(width: 6),
              OutlinedButton.icon(
                icon: const Icon(Icons.style, size: 16),
                label: Text(isHi ? '+ कार्ड' : '+ Card'),
                onPressed: () =>
                    _saveItemToFlashcards(displayTabLabel, title, desc),
              ),
              const SizedBox(width: 6),
              IconButton.outlined(
                icon: const Icon(Icons.arrow_forward),
                onPressed: safeIdx < filtered.length - 1
                    ? () => setState(() {
                          _recallIndex = safeIdx + 1;
                          _isAnswerRevealed = false;
                        })
                    : null,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildInteractiveListView(
    String tabId,
    String tabLabel,
    List<MapEntry<int, Map<String, String>>> filtered,
    SettingsProvider settings,
    bool isCustomTab,
    bool isDark,
    bool isHi,
  ) {
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: filtered.length,
      itemBuilder: (ctx, idx) {
        final originalIndex = filtered[idx].key;
        final it = filtered[idx].value;
        final canonicalTitle = it['title'] ?? '';
        final canonicalDesc = it['desc'] ?? '';
        final title =
            HandbookHiData.translateTitle(tabId, canonicalTitle, isHi);
        final desc = HandbookHiData.translateDesc(
            tabId, canonicalTitle, canonicalDesc, isHi);
        final key = _itemKey(tabLabel, canonicalTitle);
        final isRevised = _revisedKeys.contains(key);
        final isBookmarked = _bookmarkedKeys.contains(key);
        final isExpanded = _searchQuery.isNotEmpty ||
            _expandedCardKeys.contains(key) ||
            idx == 0;
        final isSpeaking = _speakingKey == key;

        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          decoration: AppDesign.cardDecoration(isDark).copyWith(
            border: Border.all(
              color: isRevised
                  ? Colors.green.withOpacity(0.45)
                  : (isBookmarked
                      ? Colors.amber.withOpacity(0.5)
                      : (isDark
                          ? Colors.white.withOpacity(0.08)
                          : AppDesign.borderLight)),
              width: 0.9,
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppDesign.cardRadius),
            onTap: () {
              setState(() {
                if (_expandedCardKeys.contains(key)) {
                  _expandedCardKeys.remove(key);
                } else {
                  _expandedCardKeys.add(key);
                }
              });
            },
            child: Padding(
              padding: const EdgeInsets.all(13),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        isRevised
                            ? Icons.check_circle
                            : Icons.menu_book_rounded,
                        size: 18,
                        color: isRevised
                            ? AppDesign.greenAccent
                            : AppDesign.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          title,
                          style: AppDesign.cardTitle(isDark)
                              .copyWith(fontSize: 13.5),
                        ),
                      ),
                      InkWell(
                        onTap: () => _toggleBookmark(key),
                        child: Icon(
                          isBookmarked ? Icons.star : Icons.star_border,
                          size: 18,
                          color: isBookmarked ? Colors.amber : Colors.grey,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(
                        isExpanded ? Icons.expand_less : Icons.expand_more,
                        size: 18,
                        color: Colors.grey,
                      ),
                    ],
                  ),
                  if (isExpanded) ...[
                    const Divider(height: 14),
                    FormattedNoteContent(
                      data: desc,
                      accentColor: Colors.deepOrange.shade700,
                      fontSize: _noteFontSize,
                      selectable: false,
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        InkWell(
                          onTap: () => _toggleRevised(key),
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: isRevised
                                  ? Colors.green.withOpacity(0.14)
                                  : Colors.grey.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  isRevised
                                      ? Icons.check_circle
                                      : Icons.check_circle_outline,
                                  size: 14,
                                  color: isRevised
                                      ? Colors.green
                                      : Colors.grey.shade700,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  isRevised
                                      ? (isHi ? 'संशोधित' : 'Revised')
                                      : (isHi
                                          ? 'संशोधित करें'
                                          : 'Mark Revised'),
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: isRevised
                                        ? Colors.green.shade800
                                        : Colors.grey.shade700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        InkWell(
                          onTap: () {
                            if (isSpeaking) {
                              VoiceService.instance.stop();
                              setState(() => _speakingKey = null);
                            } else {
                              setState(() => _speakingKey = key);
                              VoiceService.instance.speak(
                                '$title. $desc',
                                speechRate: settings.ttsSpeechRate,
                                preferredLocale:
                                    settings.ttsPreferredLocale.isNotEmpty
                                        ? settings.ttsPreferredLocale
                                        : (isHi ? 'hi-IN' : 'en-IN'),
                                preferredVoiceName:
                                    settings.ttsPreferredVoiceName,
                                onStatusChange: (speaking) {
                                  if (mounted &&
                                      !speaking &&
                                      _speakingKey == key) {
                                    setState(() => _speakingKey = null);
                                  }
                                },
                              );
                            }
                          },
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: (isSpeaking ? Colors.red : Colors.teal)
                                  .withOpacity(0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  isSpeaking
                                      ? Icons.stop
                                      : Icons.volume_up_outlined,
                                  size: 14,
                                  color: isSpeaking ? Colors.red : Colors.teal,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  isSpeaking
                                      ? (isHi ? 'रोकें' : 'Stop')
                                      : (isHi ? 'सुनें' : 'Listen'),
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color:
                                        isSpeaking ? Colors.red : Colors.teal,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        InkWell(
                          onTap: () =>
                              _saveItemToFlashcards(tabLabel, title, desc),
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppDesign.primaryLight.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.style_outlined,
                                    size: 14, color: AppDesign.primaryLight),
                                const SizedBox(width: 4),
                                Text(
                                  isHi ? '+ फ्लैशकार्ड' : '+ Flashcard',
                                  style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: AppDesign.primaryLight),
                                ),
                              ],
                            ),
                          ),
                        ),
                        InkWell(
                          onTap: () {
                            Clipboard.setData(
                                ClipboardData(text: '$title\n\n$desc'));
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(isHi
                                    ? 'क्लिपबोर्ड पर कॉपी हो गया!'
                                    : 'Copied to clipboard!'),
                                duration: const Duration(seconds: 1),
                              ),
                            );
                          },
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppDesign.textSecondary.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.copy_rounded,
                                    size: 14, color: AppDesign.textSecondary),
                                const SizedBox(width: 4),
                                Text(isHi ? 'कॉपी' : 'Copy',
                                    style: const TextStyle(
                                        fontSize: 11,
                                        color: AppDesign.textSecondary)),
                              ],
                            ),
                          ),
                        ),
                        if (isCustomTab && settings.canDelete)
                          InkWell(
                            onTap: () =>
                                _deleteCustomNote(tabLabel, originalIndex),
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.red.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.delete_outline,
                                      size: 14, color: Colors.red),
                                  const SizedBox(width: 4),
                                  Text(isHi ? 'हटाएं' : 'Delete',
                                      style: const TextStyle(
                                          fontSize: 11, color: Colors.red)),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
