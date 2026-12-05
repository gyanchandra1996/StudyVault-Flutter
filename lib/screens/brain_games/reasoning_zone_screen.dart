import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/reasoning_models.dart';
import '../../providers/settings_provider.dart';
import '../../services/csv_question_service.dart';
import '../../services/reasoning_progress_service.dart';
import '../../theme/app_design.dart';
import 'reasoning_game_play_screen.dart';

class ReasoningZoneScreen extends StatefulWidget {
  const ReasoningZoneScreen({Key? key}) : super(key: key);

  @override
  State<ReasoningZoneScreen> createState() => _ReasoningZoneScreenState();
}

class _ReasoningZoneScreenState extends State<ReasoningZoneScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  ReasoningExamType _selectedExam = ReasoningExamType.all;
  int _importedCount = 0;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    ReasoningProgressService.instance.initialize();
    _loadImportedCount();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadImportedCount() async {
    final c = await ReasoningProgressService.instance.getImportedQuestionCount();
    if (mounted) setState(() => _importedCount = c);
  }

  Future<void> _importReasoningCsv() async {
    try {
      final res = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv', 'tsv', 'txt'],
      );
      if (res == null || res.files.isEmpty) return;
      final file = res.files.first;
      String content = '';
      if (kIsWeb && file.bytes != null) {
        content = String.fromCharCodes(file.bytes!);
      } else if (file.path != null) {
        content = await File(file.path!).readAsString();
      }
      if (content.isEmpty) return;

      final parsed = CsvQuestionService.parseReasoningCsvContent(content);
      final inserted = await ReasoningProgressService.instance.insertImportedQuestions(parsed);
      await _loadImportedCount();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Imported $inserted reasoning questions into their categories!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Import error: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final userName = context.select<SettingsProvider, String>(
      (s) => s.userProfile.name.isNotEmpty ? s.userProfile.name : 'Scholar',
    );

    return Scaffold(
      backgroundColor: isDark ? AppDesign.scaffoldDark : AppDesign.scaffoldLight,
      appBar: AppBar(
        title: Text('Reasoning Game Zone', style: AppDesign.appTitle(isDark)),
        actions: [
          IconButton(
            icon: const Icon(Icons.upload_file_rounded, color: AppDesign.primary),
            tooltip: 'Import CSV Questions',
            onPressed: _importReasoningCsv,
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppDesign.primary,
          labelColor: AppDesign.primary,
          unselectedLabelColor: AppDesign.textSecondary,
          labelStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
          tabs: const [
            Tab(text: '20 Reasoning Games'),
            Tab(text: 'Rewards & Leaderboard'),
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
              _buildGamesTab(stats, isDark),
              _buildRewardsTab(stats, userName, isDark),
            ],
          );
        },
      ),
    );
  }

  Widget _buildGamesTab(ReasoningStats stats, bool isDark) {
    final dailyCat = kReasoningCategories[DateTime.now().day % kReasoningCategories.length];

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
                    _miniStat(Icons.bolt_rounded, 'XP', '${stats.xp}', AppDesign.purpleBg, AppDesign.primary, isDark),
                    const SizedBox(width: 8),
                    _miniStat(Icons.monetization_on_rounded, 'Coins', '${stats.coins}', AppDesign.orangeBg, AppDesign.orangeAccent, isDark),
                    const SizedBox(width: 8),
                    _miniStat(Icons.local_fire_department_rounded, 'Streak', '${stats.streak}d', AppDesign.greenBg, AppDesign.greenAccent, isDark),
                    const SizedBox(width: 8),
                    _miniStat(Icons.military_tech_rounded, 'Lvl', '${stats.level}', AppDesign.blueBg, AppDesign.blueAccent, isDark),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Completed: ${stats.completedCategoriesCount}/20 Games',
                      style: AppDesign.cardSubtitle.copyWith(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      'Accuracy: ${stats.accuracyPercent.toStringAsFixed(0)}% • Avg ${stats.avgSolveSeconds.toStringAsFixed(1)}s',
                      style: AppDesign.cardSubtitle.copyWith(fontWeight: FontWeight.w600),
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
                              ? 'Daily Challenge Completed!'
                              : 'Daily Challenge: ${dailyCat.title}',
                          style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          stats.isDailyChallengeDoneToday
                              ? 'Bonus +50 XP & +25 Coins claimed today'
                              : 'Play now for +50 XP & +25 Bonus Coins',
                          style: TextStyle(color: Colors.white.withOpacity(0.9), fontSize: 10.5),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      stats.isDailyChallengeDoneToday ? 'Replay' : 'Play',
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppDesign.primary),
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
              Text('Target Exam:', style: AppDesign.sectionTitle(isDark).copyWith(fontSize: 13)),
              const Spacer(),
              if (_importedCount > 0)
                Text('$_importedCount CSV Qs', style: AppDesign.seeAllStyle.copyWith(fontSize: 11)),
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
                      exam.label,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: sel ? Colors.white : (isDark ? Colors.white70 : AppDesign.textPrimaryLight),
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
          Text('All 20 Reasoning Games', style: AppDesign.sectionTitle(isDark)),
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
              final plays = stats.categoryCompletedCount[meta.category.name] ?? 0;

              return InkWell(
                borderRadius: BorderRadius.circular(AppDesign.tileRadius),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ReasoningGamePlayScreen(
                        category: meta.category,
                        examType: _selectedExam,
                      ),
                    ),
                  );
                },
                child: Container(
                  padding: const EdgeInsets.all(11),
                  decoration: AppDesign.cardDecoration(isDark, radius: AppDesign.tileRadius),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              color: isDark ? meta.color.withOpacity(0.18) : meta.bgColor,
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: Icon(meta.icon, color: meta.color, size: 18),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: isDark ? Colors.white10 : AppDesign.purpleBg,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              'Lvl $maxLvl/4',
                              style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: AppDesign.primary),
                            ),
                          ),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            meta.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppDesign.cardTitle(isDark).copyWith(fontSize: 12.5),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            plays > 0 ? '$plays played • ${meta.subtitle}' : meta.subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppDesign.cardSubtitle.copyWith(fontSize: 9.5),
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

  Widget _buildRewardsTab(ReasoningStats stats, String userName, bool isDark) {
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
                decoration: AppDesign.cardDecoration(isDark, radius: AppDesign.tileRadius).copyWith(
                  color: unlocked
                      ? (isDark ? AppDesign.cardDark : Colors.white)
                      : (isDark ? AppDesign.scaffoldDark : const Color(0xFFF3F4F6)),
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
          Text('Reasoning Leaderboard', style: AppDesign.sectionTitle(isDark)),
          const SizedBox(height: 8),
          ...List.generate(leaderboard.length, (idx) {
            final row = leaderboard[idx];
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: AppDesign.cardDecoration(isDark, radius: AppDesign.innerRadius).copyWith(
                color: row.isMe ? (isDark ? const Color(0xFF312E81) : AppDesign.purpleBg) : null,
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 14,
                    backgroundColor: idx == 0 ? Colors.amber : AppDesign.primarySoft,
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
                      style: AppDesign.cardTitle(isDark).copyWith(fontSize: 12.5),
                    ),
                  ),
                  Text(
                    '${row.xp} XP',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppDesign.primary),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _miniStat(IconData icon, String label, String val, Color bg, Color col, bool isDark) {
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
            Text(val, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: isDark ? Colors.white : AppDesign.textPrimaryLight)),
            Text(label, style: const TextStyle(fontSize: 9.5, color: AppDesign.textSecondary)),
          ],
        ),
      ),
    );
  }
}
