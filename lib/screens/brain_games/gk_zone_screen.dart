import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../models/gk_models.dart';
import '../../providers/settings_provider.dart';
import '../../services/gk_progress_service.dart';
import '../../theme/app_design.dart';
import '../../widgets/gk_reasoning_import_modal.dart';
import 'gk_game_play_screen.dart';

class GkZoneScreen extends StatefulWidget {
  const GkZoneScreen({super.key});

  @override
  State<GkZoneScreen> createState() => _GkZoneScreenState();
}

class _GkZoneScreenState extends State<GkZoneScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;
  late bool _useHindi;
  GkDifficulty _selectedDiff = GkDifficulty.medium;
  List<GkScoreRecord> _history = [];
  List<GkQuestion> _importedList = [];

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 3, vsync: this);
    final localeCode =
        Provider.of<SettingsProvider>(context, listen: false).appLocaleCode;
    _useHindi = localeCode == 'hi';
    GkProgressService.instance.initialize();
    _refreshExtras();
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  Future<void> _refreshExtras() async {
    final scores = await GkProgressService.instance.getRecentScores();
    final imported = await GkProgressService.instance.getImportedQuestions();
    if (!mounted) return;
    setState(() {
      _history = scores;
      _importedList = imported;
    });
  }

  Future<void> _editImportedDialog(GkQuestion q) async {
    final qEnCtrl = TextEditingController(text: q.questionEn);
    final qHiCtrl = TextEditingController(text: q.questionHi);
    final optA = TextEditingController(text: q.optionsEn[0]);
    final optB = TextEditingController(text: q.optionsEn[1]);
    final optC = TextEditingController(text: q.optionsEn[2]);
    final optD = TextEditingController(text: q.optionsEn[3]);
    final expCtrl = TextEditingController(
      text: _useHindi && q.explanationHi.isNotEmpty
          ? q.explanationHi
          : q.explanationEn,
    );
    int correctIdx = q.correctIndex;
    GkCategory category = q.category;
    GkDifficulty diff = q.difficulty;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(_useHindi
              ? 'आयातित प्रश्न संपादित करें'
              : 'Edit Imported GK Question'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: qEnCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                      labelText: 'Question (EN)',
                      isDense: true,
                      border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: qHiCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                      labelText: 'प्रश्न (हिंदी)',
                      isDense: true,
                      border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                for (final pair in [
                  ('A', optA),
                  ('B', optB),
                  ('C', optC),
                  ('D', optD)
                ])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: TextField(
                      controller: pair.$2,
                      decoration: InputDecoration(
                        labelText: 'Option ${pair.$1}',
                        isDense: true,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        value: correctIdx,
                        decoration: const InputDecoration(
                            labelText: 'Correct',
                            isDense: true,
                            border: OutlineInputBorder()),
                        items: const [
                          DropdownMenuItem(value: 0, child: Text('Option A')),
                          DropdownMenuItem(value: 1, child: Text('Option B')),
                          DropdownMenuItem(value: 2, child: Text('Option C')),
                          DropdownMenuItem(value: 3, child: Text('Option D')),
                        ],
                        onChanged: (v) => setDlg(() => correctIdx = v ?? 0),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<GkDifficulty>(
                        value: diff,
                        decoration: const InputDecoration(
                            labelText: 'Level',
                            isDense: true,
                            border: OutlineInputBorder()),
                        items: GkDifficulty.values
                            .map((d) => DropdownMenuItem(
                                value: d,
                                child: Text(d.localizedLabel(_useHindi))))
                            .toList(),
                        onChanged: (v) =>
                            setDlg(() => diff = v ?? GkDifficulty.medium),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<GkCategory>(
                  value: category,
                  decoration: const InputDecoration(
                      labelText: 'Category',
                      isDense: true,
                      border: OutlineInputBorder()),
                  items: kGkCategories
                      .map((m) => DropdownMenuItem(
                          value: m.category, child: Text(m.title(_useHindi))))
                      .toList(),
                  onChanged: (v) => setDlg(() => category = v ?? q.category),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: expCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                      labelText: 'Explanation',
                      isDense: true,
                      border: OutlineInputBorder()),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(_useHindi ? 'रद्द करें' : 'Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: AppDesign.primary,
                  foregroundColor: Colors.white),
              onPressed: () {
                if (qEnCtrl.text.trim().isEmpty &&
                    qHiCtrl.text.trim().isEmpty) {
                  return;
                }
                Navigator.pop(ctx, true);
              },
              child: Text(_useHindi ? 'सहेजें' : 'Save'),
            ),
          ],
        ),
      ),
    );

    if (saved == true) {
      final opts = [
        optA.text.trim(),
        optB.text.trim(),
        optC.text.trim(),
        optD.text.trim(),
      ];
      if (opts.any((e) => e.isEmpty)) return;
      final updated = GkQuestion(
        id: q.id,
        questionEn: qEnCtrl.text.trim().isNotEmpty
            ? qEnCtrl.text.trim()
            : qHiCtrl.text.trim(),
        questionHi: qHiCtrl.text.trim(),
        optionsEn: opts,
        optionsHi: q.optionsHi,
        correctIndex: correctIdx,
        explanationEn: expCtrl.text.trim(),
        explanationHi: _useHindi ? expCtrl.text.trim() : q.explanationHi,
        category: category,
        difficulty: diff,
        language: qHiCtrl.text.trim().isNotEmpty ? 'both' : 'en',
        isImported: true,
        createdAt: q.createdAt,
      );
      await GkProgressService.instance.updateImportedQuestion(updated);
      await _refreshExtras();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hi = _useHindi;

    return Scaffold(
      backgroundColor:
          isDark ? AppDesign.scaffoldDark : AppDesign.scaffoldLight,
      appBar: AppBar(
        title: Text(
          hi ? 'सामान्य ज्ञान गेम्स (GK)' : 'GK Games & Quizzes',
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
        ),
        backgroundColor: AppDesign.primary,
        foregroundColor: Colors.white,
        actions: [
          TextButton.icon(
            onPressed: () => setState(() => _useHindi = !_useHindi),
            icon: const Icon(Icons.translate_rounded,
                color: Colors.white, size: 17),
            label: Text(
              hi ? 'हिंदी' : 'EN',
              style: const TextStyle(
                  color: Colors.white, fontWeight: FontWeight.w800),
            ),
          ),
          IconButton(
            tooltip:
                hi ? 'प्रश्न आयात करें (CSV/XLSX/JSON)' : 'Import Questions',
            icon: const Icon(Icons.upload_file_rounded),
            onPressed: () => showQuestionImportSheet(
              context,
              isGk: true,
              isHindi: hi,
              onImported: _refreshExtras,
            ),
          ),
        ],
        bottom: TabBar(
          controller: _tabCtrl,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          labelStyle:
              const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          tabs: [
            Tab(text: hi ? '8 श्रेणियाँ' : '8 Categories'),
            Tab(text: hi ? 'प्रदर्शन इतिहास' : 'History & Ranks'),
            Tab(
                text:
                    '${hi ? "आयातित" : "Imported"} (${_importedList.length})'),
          ],
        ),
      ),
      body: AnimatedBuilder(
        animation: GkProgressService.instance,
        builder: (context, _) {
          final stats = GkProgressService.instance.stats;
          return TabBarView(
            controller: _tabCtrl,
            children: [
              _buildPlayTab(stats, isDark, hi),
              _buildHistoryTab(stats, isDark, hi),
              _buildImportedTab(isDark, hi),
            ],
          );
        },
      ),
    );
  }

  Widget _buildPlayTab(GkStats stats, bool isDark, bool hi) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: AppDesign.cardDecoration(isDark),
            child: Row(
              children: [
                _statBox(Icons.bolt_rounded, 'XP', '${stats.xp}',
                    AppDesign.purpleBg, AppDesign.primary, isDark),
                const SizedBox(width: 8),
                _statBox(
                    Icons.local_fire_department_rounded,
                    hi ? 'स्ट्रिक' : 'Streak',
                    '${stats.streak}d',
                    AppDesign.orangeBg,
                    AppDesign.orangeAccent,
                    isDark),
                const SizedBox(width: 8),
                _statBox(
                    Icons.percent_rounded,
                    hi ? 'सटीकता' : 'Accuracy',
                    '${stats.accuracyPercent.round()}%',
                    AppDesign.greenBg,
                    AppDesign.greenAccent,
                    isDark),
                const SizedBox(width: 8),
                _statBox(
                    Icons.workspace_premium_rounded,
                    hi ? 'बेस्ट' : 'Best',
                    '${stats.highScorePercent}%',
                    AppDesign.blueBg,
                    AppDesign.blueAccent,
                    isDark),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Language & Difficulty Controls
          Row(
            children: [
              Text(
                hi ? 'कठिनाई स्तर:' : 'Difficulty:',
                style: AppDesign.sectionTitle(isDark).copyWith(fontSize: 13),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Wrap(
                  spacing: 6,
                  children: GkDifficulty.values.map((d) {
                    final sel = d == _selectedDiff;
                    return ChoiceChip(
                      label: Text(
                        d.localizedLabel(hi),
                        style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: sel ? Colors.white : null),
                      ),
                      selected: sel,
                      selectedColor: d.color,
                      onSelected: (_) => setState(() => _selectedDiff = d),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Mixed Rapid GK Challenge Card
          InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => GkGamePlayScreen(
                    category: null,
                    difficulty: _selectedDiff,
                    useHindi: hi,
                  ),
                ),
              ).then((_) => _refreshExtras());
            },
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: AppDesign.heroGradient),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(12)),
                    child: const Icon(Icons.bolt_rounded,
                        color: Colors.white, size: 24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          hi
                              ? 'मिश्रित मेगा GK क्विज़'
                              : 'Mixed GK Rapid Challenge',
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w800),
                        ),
                        Text(
                          hi
                              ? 'सभी 8 विषयों के मिश्रित प्रश्न • ऑफ़लाइन अभ्यास'
                              : '15 mixed bilingual questions across all 8 topics',
                          style: const TextStyle(
                              color: Colors.white70, fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.play_arrow_rounded,
                      color: Colors.white, size: 28),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            hi ? 'विषयवार GK खेल चुनें' : 'Choose a GK Category',
            style: AppDesign.sectionTitle(isDark),
          ),
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: kGkCategories.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 1.25,
            ),
            itemBuilder: (_, idx) {
              final meta = kGkCategories[idx];
              final plays =
                  stats.categoryCompletedCount[meta.category.name] ?? 0;
              return InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => GkGamePlayScreen(
                        category: meta.category,
                        difficulty: _selectedDiff,
                        useHindi: hi,
                      ),
                    ),
                  ).then((_) => _refreshExtras());
                },
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: AppDesign.cardDecoration(isDark, radius: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? meta.color.withOpacity(0.18)
                                  : meta.bgColor,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(meta.icon, color: meta.color, size: 20),
                          ),
                          const Spacer(),
                          if (plays > 0)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                  color: AppDesign.purpleBg,
                                  borderRadius: BorderRadius.circular(8)),
                              child: Text(
                                '${plays}x',
                                style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: AppDesign.primary),
                              ),
                            ),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            meta.title(hi),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppDesign.cardTitle(isDark)
                                .copyWith(fontSize: 13),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            meta.subtitle(hi),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style:
                                AppDesign.cardSubtitle.copyWith(fontSize: 10),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryTab(GkStats stats, bool isDark, bool hi) {
    final best = [..._history]
      ..sort((a, b) => b.accuracyPercent.compareTo(a.accuracyPercent));
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: AppDesign.cardDecoration(isDark),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                hi
                    ? 'व्यक्तिगत प्रदर्शन सारांश'
                    : 'Personal Performance Summary',
                style: AppDesign.sectionTitle(isDark),
              ),
              const SizedBox(height: 8),
              Text(
                'Level ${stats.level} • ${stats.totalCorrect}/${stats.totalAttempted} ${hi ? "सही उत्तर" : "correct"} • Avg ${stats.avgSolveSeconds.toStringAsFixed(1)}s/Q',
                style: const TextStyle(
                    fontSize: 12.5,
                    color: Colors.grey,
                    fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text(
          hi
              ? 'सत्र इतिहास (हाल के खेल)'
              : 'Recent GK Sessions & Personal Best',
          style: AppDesign.sectionTitle(isDark),
        ),
        const SizedBox(height: 8),
        if (_history.isEmpty)
          Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Text(
                hi
                    ? 'अभी तक कोई GK क्विज़ नहीं खेला गया।'
                    : 'Play a GK quiz to see your score history here.',
                style: const TextStyle(color: Colors.grey),
              ),
            ),
          )
        else
          ..._history.map((s) {
            final meta = getGkCategoryMeta(s.category);
            final dt = DateTime.fromMillisecondsSinceEpoch(s.createdAt);
            final isTop =
                best.isNotEmpty && best.first.sessionId == s.sessionId;
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: meta.bgColor,
                  child: Icon(meta.icon, color: meta.color, size: 20),
                ),
                title: Row(
                  children: [
                    Expanded(
                      child: Text(
                        meta.title(hi),
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 13.5),
                      ),
                    ),
                    if (isTop)
                      const Icon(Icons.emoji_events_rounded,
                          color: Colors.amber, size: 18),
                  ],
                ),
                subtitle: Text(
                  '${s.difficulty.localizedLabel(hi)} • ${s.language.toUpperCase()} • ${DateFormat('dd MMM hh:mm a', 'en_US').format(dt)}',
                  style: const TextStyle(fontSize: 11),
                ),
                trailing: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${s.score}/${s.totalQuestions} (${s.accuracyPercent.round()}%)',
                      style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: AppDesign.primary,
                          fontSize: 12.5),
                    ),
                    Text(
                      '+${s.xpEarned} XP',
                      style: const TextStyle(
                          fontSize: 10.5,
                          color: AppDesign.greenAccent,
                          fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _buildImportedTab(bool isDark, bool hi) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppDesign.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: const Icon(Icons.upload_file_rounded, size: 18),
                  label: Text(hi
                      ? 'CSV / XLSX / JSON आयात करें'
                      : 'Import CSV / XLSX / JSON'),
                  onPressed: () => showQuestionImportSheet(
                    context,
                    isGk: true,
                    isHindi: hi,
                    onImported: _refreshExtras,
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: _importedList.isEmpty
              ? Center(
                  child: Text(
                    hi
                        ? 'कोई आयातित GK प्रश्न नहीं है। ऊपर बटन से फ़ाइल चुनें।'
                        : 'No imported GK questions yet.\nUse Import above to load CSV, XLSX, or JSON.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.grey),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: _importedList.length,
                  itemBuilder: (_, idx) {
                    final q = _importedList[idx];
                    final opts = q.localizedOptions(hi);
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                      child: ListTile(
                        title: Text(
                          q.localizedQuestion(hi),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          '${getGkCategoryMeta(q.category).title(hi)} • ${hi ? "उत्तर:" : "Ans:"} ${opts[q.correctIndex]}',
                          style: const TextStyle(
                              fontSize: 11.5, color: AppDesign.greenAccent),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit_outlined,
                                  size: 19, color: AppDesign.blueAccent),
                              onPressed: () => _editImportedDialog(q),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline,
                                  size: 19, color: Colors.red),
                              onPressed: () async {
                                await GkProgressService.instance
                                    .deleteImportedQuestion(q.id);
                                await _refreshExtras();
                              },
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _statBox(IconData icon, String label, String val, Color bg, Color fg,
      bool isDark) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        decoration: BoxDecoration(
          color: isDark ? fg.withOpacity(0.15) : bg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Icon(icon, size: 16, color: fg),
            const SizedBox(height: 3),
            Text(val,
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.white : AppDesign.textPrimaryLight)),
            Text(label,
                style: const TextStyle(
                    fontSize: 9.5, color: AppDesign.textSecondary)),
          ],
        ),
      ),
    );
  }
}
