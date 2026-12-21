import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../models/reasoning_models.dart';
import '../../providers/settings_provider.dart';
import '../../services/reasoning_progress_service.dart';
import '../../theme/app_design.dart';
import '../../widgets/gk_reasoning_import_modal.dart';
import 'reasoning_game_play_screen.dart';

class ReasoningZoneScreen extends StatefulWidget {
  const ReasoningZoneScreen({super.key});

  @override
  State<ReasoningZoneScreen> createState() => _ReasoningZoneScreenState();
}

class _ReasoningZoneScreenState extends State<ReasoningZoneScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  ReasoningExamType _selectedExam = ReasoningExamType.all;
  int _importedCount = 0;
  late bool _useHindi;
  List<ReasoningScoreRecord> _history = [];
  List<ReasoningQuestion> _importedList = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    final localeCode =
        Provider.of<SettingsProvider>(context, listen: false).appLocaleCode;
    _useHindi = localeCode == 'hi';
    ReasoningProgressService.instance.initialize();
    _loadImportedCount();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadImportedCount() async {
    final c =
        await ReasoningProgressService.instance.getImportedQuestionCount();
    final hist = await ReasoningProgressService.instance.getRecentScores();
    final imp = await ReasoningProgressService.instance.getImportedQuestions();
    if (mounted) {
      setState(() {
        _importedCount = c;
        _history = hist;
        _importedList = imp;
      });
    }
  }

  Future<void> _importReasoningFile() async {
    await showQuestionImportSheet(
      context,
      isGk: false,
      isHindi: _useHindi,
      onImported: _loadImportedCount,
    );
  }

  Future<void> _editImportedDialog(ReasoningQuestion q) async {
    final qEnCtrl = TextEditingController(text: q.question);
    final qHiCtrl = TextEditingController(text: q.questionHi);
    final optA = TextEditingController(text: q.options[0]);
    final optB = TextEditingController(text: q.options[1]);
    final optC = TextEditingController(text: q.options[2]);
    final optD = TextEditingController(text: q.options[3]);
    final expCtrl = TextEditingController(
      text: _useHindi && q.explanationHi.isNotEmpty
          ? q.explanationHi
          : q.explanation,
    );
    int correctIdx = q.correctIndex;
    ReasoningCategory cat = q.category;
    ReasoningDifficulty diff = q.difficulty;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(_useHindi
              ? 'आयातित प्रश्न संपादित करें'
              : 'Edit Imported Reasoning Question'),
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
                      child: DropdownButtonFormField<ReasoningDifficulty>(
                        value: diff,
                        decoration: const InputDecoration(
                            labelText: 'Level',
                            isDense: true,
                            border: OutlineInputBorder()),
                        items: ReasoningDifficulty.values
                            .map((d) => DropdownMenuItem(
                                value: d,
                                child: Text(d.localizedLabel(_useHindi))))
                            .toList(),
                        onChanged: (v) =>
                            setDlg(() => diff = v ?? ReasoningDifficulty.easy),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<ReasoningCategory>(
                  value: cat,
                  decoration: const InputDecoration(
                      labelText: 'Category',
                      isDense: true,
                      border: OutlineInputBorder()),
                  items: kReasoningCategories
                      .map((m) => DropdownMenuItem(
                          value: m.category,
                          child: Text(m.localizedTitle(_useHindi))))
                      .toList(),
                  onChanged: (v) => setDlg(() => cat = v ?? q.category),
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
              onPressed: () => Navigator.pop(ctx, true),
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
        optD.text.trim()
      ];
      if (opts.any((o) => o.isEmpty)) return;
      final updated = ReasoningQuestion(
        id: q.id,
        question: qEnCtrl.text.trim().isNotEmpty
            ? qEnCtrl.text.trim()
            : qHiCtrl.text.trim(),
        questionHi: qHiCtrl.text.trim(),
        options: opts,
        optionsHi: q.optionsHi,
        correctIndex: correctIdx,
        explanation: expCtrl.text.trim(),
        explanationHi: _useHindi ? expCtrl.text.trim() : q.explanationHi,
        hint: q.hint,
        hintHi: q.hintHi,
        trick: q.trick,
        trickHi: q.trickHi,
        category: cat,
        difficulty: diff,
        examType: q.examType,
        timeLimitSeconds: diff.defaultSeconds,
        language: qHiCtrl.text.trim().isNotEmpty ? 'both' : 'en',
        isImported: true,
        createdAt: q.createdAt,
      );
      await ReasoningProgressService.instance.updateImportedQuestion(updated);
      await _loadImportedCount();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final userName = context.select<SettingsProvider, String>(
      (s) => s.userProfile.name.isNotEmpty ? s.userProfile.name : 'Scholar',
    );
    final hi = _useHindi;

    return Scaffold(
      backgroundColor:
          isDark ? AppDesign.scaffoldDark : AppDesign.scaffoldLight,
      appBar: AppBar(
        title: Text(hi ? 'रीजनिंग गेम ज़ोन' : 'Reasoning Game Zone',
            style: AppDesign.appTitle(isDark)),
        actions: [
          TextButton.icon(
            onPressed: () => setState(() => _useHindi = !_useHindi),
            icon: const Icon(Icons.translate_rounded,
                size: 17, color: AppDesign.primary),
            label: Text(
              hi ? 'हिंदी' : 'EN',
              style: const TextStyle(
                  fontWeight: FontWeight.w800, color: AppDesign.primary),
            ),
          ),
          IconButton(
            icon:
                const Icon(Icons.upload_file_rounded, color: AppDesign.primary),
            tooltip: hi
                ? 'CSV / XLSX / JSON आयात करें'
                : 'Import CSV / XLSX / JSON Questions',
            onPressed: _importReasoningFile,
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppDesign.primary,
          labelColor: AppDesign.primary,
          unselectedLabelColor: AppDesign.textSecondary,
          labelStyle:
              const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          tabs: [
            Tab(text: hi ? '20 रीजनिंग गेम्स' : '20 Reasoning Games'),
            Tab(text: hi ? 'इतिहास व पुरस्कार' : 'Rewards & History'),
            Tab(text: '${hi ? "आयातित" : "Imported"} ($_importedCount)'),
          ],
        ),
      ),
      body: AnimatedBuilder(
        animation: ReasoningProgressService.instance,
        builder: (context, _) {
          final stats = ReasoningProgressService.instance.stats;
          return TabBarView(
            controller: _tabController,
            children: [
              _buildGamesTab(stats, isDark, hi),
              _buildRewardsTab(stats, userName, isDark, hi),
              _buildImportedTab(isDark, hi),
            ],
          );
        },
      ),
    );
  }

  Widget _buildGamesTab(ReasoningStats stats, bool isDark, bool hi) {
    final dailyCat =
        kReasoningCategories[DateTime.now().day % kReasoningCategories.length];

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Gaming Stats Overview Card
          Container(
            padding: const EdgeInsets.all(14),
            decoration: AppDesign.cardDecoration(isDark),
            child: Column(
              children: [
                Row(
                  children: [
                    _miniStat(Icons.bolt_rounded, 'XP', '${stats.xp}',
                        AppDesign.purpleBg, AppDesign.primary, isDark),
                    const SizedBox(width: 8),
                    _miniStat(
                        Icons.monetization_on_rounded,
                        'Coins',
                        '${stats.coins}',
                        AppDesign.orangeBg,
                        AppDesign.orangeAccent,
                        isDark),
                    const SizedBox(width: 8),
                    _miniStat(
                        Icons.local_fire_department_rounded,
                        'Streak',
                        '${stats.streak}d',
                        AppDesign.greenBg,
                        AppDesign.greenAccent,
                        isDark),
                    const SizedBox(width: 8),
                    _miniStat(
                        Icons.military_tech_rounded,
                        'Lvl',
                        '${stats.level}',
                        AppDesign.blueBg,
                        AppDesign.blueAccent,
                        isDark),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Completed: ${stats.completedCategoriesCount}/20 Games',
                      style: AppDesign.cardSubtitle
                          .copyWith(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      'Accuracy: ${stats.accuracyPercent.toStringAsFixed(0)}% • Avg ${stats.avgSolveSeconds.toStringAsFixed(1)}s',
                      style: AppDesign.cardSubtitle
                          .copyWith(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 11),

          // 2. Daily Challenge Banner
          InkWell(
            borderRadius: BorderRadius.circular(AppDesign.cardRadius),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ReasoningGamePlayScreen(
                    category: dailyCat.category,
                    initialDifficulty: ReasoningDifficulty.medium,
                    examType: _selectedExam,
                    isDailyChallenge: true,
                    useHindi: hi,
                  ),
                ),
              );
            },
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppDesign.primary, AppDesign.primaryLight],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(AppDesign.cardRadius),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.18),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(dailyCat.icon, color: Colors.white, size: 22),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          stats.isDailyChallengeDoneToday
                              ? (hi
                                  ? 'दैनिक चुनौती पूर्ण!'
                                  : 'Daily Challenge Completed!')
                              : (hi
                                  ? 'दैनिक चुनौती: ${dailyCat.localizedTitle(hi)}'
                                  : 'Daily Challenge: ${dailyCat.title}'),
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          stats.isDailyChallengeDoneToday
                              ? 'Bonus +50 XP & +25 Coins claimed today'
                              : 'Play now for +50 XP & +25 Bonus Coins',
                          style: TextStyle(
                              color: Colors.white.withOpacity(0.9),
                              fontSize: 10.5),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      stats.isDailyChallengeDoneToday ? 'Replay' : 'Play',
                      style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: AppDesign.primary),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // 3. Target Exam Filter Chips
          Row(
            children: [
              Text('Target Exam:',
                  style: AppDesign.sectionTitle(isDark).copyWith(fontSize: 13)),
              const Spacer(),
              if (_importedCount > 0)
                Text('$_importedCount CSV Qs',
                    style: AppDesign.seeAllStyle.copyWith(fontSize: 11)),
            ],
          ),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: ReasoningExamType.values.map((exam) {
                final sel = exam == _selectedExam;
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(
                      exam.localizedLabel(hi),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: sel
                            ? Colors.white
                            : (isDark
                                ? Colors.white70
                                : AppDesign.textPrimaryLight),
                      ),
                    ),
                    selected: sel,
                    selectedColor: AppDesign.primary,
                    backgroundColor: isDark ? AppDesign.cardDark : Colors.white,
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) => setState(() => _selectedExam = exam),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 12),

          // 4. All 20 Reasoning Game Cards (2-Column Grid)
          Text(hi ? 'सभी 20 रीजनिंग श्रेणियाँ' : 'All 20 Reasoning Games',
              style: AppDesign.sectionTitle(isDark)),
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 1.25,
            ),
            itemCount: kReasoningCategories.length,
            itemBuilder: (ctx, idx) {
              final meta = kReasoningCategories[idx];
              final maxLvl = stats.unlockedDifficultyIndex(meta.category) + 1;
              final plays =
                  stats.categoryCompletedCount[meta.category.name] ?? 0;

              return InkWell(
                borderRadius: BorderRadius.circular(AppDesign.tileRadius),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ReasoningGamePlayScreen(
                        category: meta.category,
                        examType: _selectedExam,
                        useHindi: hi,
                      ),
                    ),
                  ).then((_) => _loadImportedCount());
                },
                child: Container(
                  padding: const EdgeInsets.all(11),
                  decoration: AppDesign.cardDecoration(isDark,
                      radius: AppDesign.tileRadius),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? meta.color.withOpacity(0.18)
                                  : meta.bgColor,
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: Icon(meta.icon, color: meta.color, size: 18),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color:
                                  isDark ? Colors.white10 : AppDesign.purpleBg,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              'Lvl $maxLvl/4',
                              style: const TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppDesign.primary),
                            ),
                          ),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            meta.localizedTitle(hi),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppDesign.cardTitle(isDark)
                                .copyWith(fontSize: 12.5),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            plays > 0
                                ? '$plays ${hi ? "खेला गया" : "played"} • ${meta.localizedSubtitle(hi)}'
                                : meta.localizedSubtitle(hi),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style:
                                AppDesign.cardSubtitle.copyWith(fontSize: 9.5),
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

  Widget _buildRewardsTab(
      ReasoningStats stats, String userName, bool isDark, bool hi) {
    final leaderboard = [
      (name: userName, xp: stats.xp, isMe: true),
      (name: 'Aarav (SSC Topper)', xp: 420, isMe: false),
      (name: 'Priya (Banking Pro)', xp: 310, isMe: false),
      (name: 'Rohan (Railway Ace)', xp: 210, isMe: false),
      (name: 'Ananya (UPSC CSAT)', xp: 140, isMe: false),
    ]..sort((a, b) => b.xp.compareTo(a.xp));

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Achievement Badges', style: AppDesign.sectionTitle(isDark)),
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 1.55,
            ),
            itemCount: kReasoningBadges.length,
            itemBuilder: (ctx, i) {
              final b = kReasoningBadges[i];
              final unlocked = stats.unlockedBadges.contains(b.id);
              return Container(
                padding: const EdgeInsets.all(10),
                decoration: AppDesign.cardDecoration(isDark,
                        radius: AppDesign.tileRadius)
                    .copyWith(
                  color: unlocked
                      ? (isDark ? AppDesign.cardDark : Colors.white)
                      : (isDark
                          ? AppDesign.scaffoldDark
                          : const Color(0xFFF3F4F6)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Row(
                      children: [
                        Icon(
                          unlocked ? b.icon : Icons.lock_outline_rounded,
                          color: unlocked ? b.color : AppDesign.textSecondary,
                          size: 18,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            b.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppDesign.cardTitle(isDark).copyWith(
                              fontSize: 11.5,
                              color: unlocked ? null : AppDesign.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      b.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppDesign.cardSubtitle.copyWith(fontSize: 9.5),
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 16),
          Text(
              hi
                  ? 'आपका हाल का अभ्यास इतिहास'
                  : 'Your Recent Performance History',
              style: AppDesign.sectionTitle(isDark)),
          const SizedBox(height: 8),
          if (_history.isEmpty)
            Text(
              hi
                  ? 'स्कोर इतिहास देखने के लिए कोई रीजनिंग गेम खेलें।'
                  : 'Play any reasoning category to record your personal session history.',
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            )
          else
            ..._history.take(10).map((s) {
              final meta = getReasoningMeta(s.category);
              final dt = DateTime.fromMillisecondsSinceEpoch(s.createdAt);
              return Container(
                margin: const EdgeInsets.only(bottom: 7),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                decoration: AppDesign.cardDecoration(isDark, radius: 12),
                child: Row(
                  children: [
                    Icon(meta.icon, size: 18, color: meta.color),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(meta.localizedTitle(hi),
                              style: const TextStyle(
                                  fontSize: 12.5, fontWeight: FontWeight.w700)),
                          Text(
                            '${s.difficulty.localizedLabel(hi)} • ${DateFormat('dd MMM hh:mm a', 'en_US').format(dt)}',
                            style: const TextStyle(
                                fontSize: 10.5, color: Colors.grey),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '${s.score}/${s.totalQuestions} (${s.accuracyPercent.round()}%)',
                      style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: AppDesign.primary,
                          fontSize: 12),
                    ),
                  ],
                ),
              );
            }),
          const SizedBox(height: 14),
          Text(hi ? 'लीडरबोर्ड रैंकिंग' : 'Reasoning Leaderboard',
              style: AppDesign.sectionTitle(isDark)),
          const SizedBox(height: 8),
          ...List.generate(leaderboard.length, (idx) {
            final row = leaderboard[idx];
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: AppDesign.cardDecoration(isDark,
                      radius: AppDesign.innerRadius)
                  .copyWith(
                color: row.isMe
                    ? (isDark ? const Color(0xFF312E81) : AppDesign.purpleBg)
                    : null,
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 14,
                    backgroundColor:
                        idx == 0 ? Colors.amber : AppDesign.primarySoft,
                    child: Text(
                      '${idx + 1}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: idx == 0 ? Colors.white : AppDesign.primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      row.isMe ? '${row.name} (You)' : row.name,
                      style:
                          AppDesign.cardTitle(isDark).copyWith(fontSize: 12.5),
                    ),
                  ),
                  Text(
                    '${row.xp} XP',
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: AppDesign.primary),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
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
                      ? 'CSV / XLSX / JSON प्रश्न आयात करें'
                      : 'Import CSV / XLSX / JSON'),
                  onPressed: _importReasoningFile,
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
                        ? 'कोई आयातित रीजनिंग प्रश्न नहीं है।\nऊपर बटन से CSV / XLSX / JSON फ़ाइल चुनें।'
                        : 'No imported Reasoning questions yet.\nUse Import above to load CSV, XLSX, or JSON.',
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
                          '${getReasoningMeta(q.category).localizedTitle(hi)} • ${q.difficulty.localizedLabel(hi)} • ${opts[q.correctIndex]}',
                          style: const TextStyle(
                              fontSize: 11, color: AppDesign.greenAccent),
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
                                await ReasoningProgressService.instance
                                    .deleteImportedQuestion(q.id);
                                await _loadImportedCount();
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

  Widget _miniStat(IconData icon, String label, String val, Color bg, Color col,
      bool isDark) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 6),
        decoration: BoxDecoration(
          color: isDark ? col.withOpacity(0.15) : bg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Icon(icon, size: 16, color: col),
            const SizedBox(height: 3),
            Text(val,
                style: TextStyle(
                    fontSize: 12.5,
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
