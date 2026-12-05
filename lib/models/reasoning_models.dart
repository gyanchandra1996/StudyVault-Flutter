import 'package:flutter/material.dart';

enum ReasoningDifficulty { easy, medium, hard, expert }

extension ReasoningDifficultyExt on ReasoningDifficulty {
  String get label {
    switch (this) {
      case ReasoningDifficulty.easy:
        return 'Easy';
      case ReasoningDifficulty.medium:
        return 'Medium';
      case ReasoningDifficulty.hard:
        return 'Hard';
      case ReasoningDifficulty.expert:
        return 'Expert';
    }
  }

  int get defaultSeconds {
    switch (this) {
      case ReasoningDifficulty.easy:
        return 45;
      case ReasoningDifficulty.medium:
        return 40;
      case ReasoningDifficulty.hard:
        return 35;
      case ReasoningDifficulty.expert:
        return 30;
    }
  }

  int get xpMultiplier {
    switch (this) {
      case ReasoningDifficulty.easy:
        return 10;
      case ReasoningDifficulty.medium:
        return 15;
      case ReasoningDifficulty.hard:
        return 22;
      case ReasoningDifficulty.expert:
        return 30;
    }
  }

  Color get color {
    switch (this) {
      case ReasoningDifficulty.easy:
        return const Color(0xFF059669);
      case ReasoningDifficulty.medium:
        return const Color(0xFF2563EB);
      case ReasoningDifficulty.hard:
        return const Color(0xFFEA580C);
      case ReasoningDifficulty.expert:
        return const Color(0xFF7C3AED);
    }
  }
}

enum ReasoningExamType {
  all,
  ssc,
  railway,
  banking,
  upsc,
  statePolice,
  ctet,
  stateTet,
  other,
}

extension ReasoningExamTypeExt on ReasoningExamType {
  String get label {
    switch (this) {
      case ReasoningExamType.all:
        return 'All Exams';
      case ReasoningExamType.ssc:
        return 'SSC';
      case ReasoningExamType.railway:
        return 'Railway';
      case ReasoningExamType.banking:
        return 'Banking';
      case ReasoningExamType.upsc:
        return 'UPSC';
      case ReasoningExamType.statePolice:
        return 'State Police';
      case ReasoningExamType.ctet:
        return 'CTET';
      case ReasoningExamType.stateTet:
        return 'State TET';
      case ReasoningExamType.other:
        return 'Other';
    }
  }

  static ReasoningExamType fromString(String raw) {
    final s = raw.trim().toLowerCase();
    if (s.contains('ssc')) return ReasoningExamType.ssc;
    if (s.contains('rail') || s.contains('rrb') || s.contains('ntpc')) return ReasoningExamType.railway;
    if (s.contains('bank') || s.contains('ibps') || s.contains('sbi')) return ReasoningExamType.banking;
    if (s.contains('upsc') || s.contains('csat') || s.contains('ias')) return ReasoningExamType.upsc;
    if (s.contains('police') || s.contains('si') || s.contains('constable')) return ReasoningExamType.statePolice;
    if (s.contains('ctet')) return ReasoningExamType.ctet;
    if (s.contains('tet')) return ReasoningExamType.stateTet;
    if (s.isEmpty || s == 'all') return ReasoningExamType.all;
    return ReasoningExamType.other;
  }
}

enum ReasoningCategory {
  syllogism,
  vennDiagram,
  numberSeries,
  alphabetSeries,
  codingDecoding,
  bloodRelations,
  directionSense,
  seatingArrangement,
  rankingOrder,
  analogy,
  classification,
  clockCalendar,
  diceCube,
  mirrorImage,
  waterImage,
  paperFolding,
  figureCounting,
  mathOperations,
  missingNumber,
  logicalPuzzles,
}

class ReasoningCategoryMeta {
  final ReasoningCategory category;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final Color bgColor;
  final bool isInteractiveSpecial;

  const ReasoningCategoryMeta({
    required this.category,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.bgColor,
    this.isInteractiveSpecial = false,
  });
}

const List<ReasoningCategoryMeta> kReasoningCategories = [
  ReasoningCategoryMeta(
    category: ReasoningCategory.syllogism,
    title: 'Syllogism',
    subtitle: 'Statements, Venn logic & possibilities',
    icon: Icons.hub_rounded,
    color: Color(0xFF5B3DF5),
    bgColor: Color(0xFFF3EFFF),
    isInteractiveSpecial: true,
  ),
  ReasoningCategoryMeta(
    category: ReasoningCategory.vennDiagram,
    title: 'Venn Diagram',
    subtitle: '2, 3 & 4-circle interactive sets',
    icon: Icons.workspaces_rounded,
    color: Color(0xFF059669),
    bgColor: Color(0xFFE8FBF0),
    isInteractiveSpecial: true,
  ),
  ReasoningCategoryMeta(
    category: ReasoningCategory.numberSeries,
    title: 'Number Series',
    subtitle: 'Missing terms & math patterns',
    icon: Icons.pin_rounded,
    color: Color(0xFF2563EB),
    bgColor: Color(0xFFEAF2FF),
    isInteractiveSpecial: true,
  ),
  ReasoningCategoryMeta(
    category: ReasoningCategory.alphabetSeries,
    title: 'Alphabet Series',
    subtitle: 'Letter shifts & position codes',
    icon: Icons.sort_by_alpha_rounded,
    color: Color(0xFF7C3AED),
    bgColor: Color(0xFFF5F3FF),
  ),
  ReasoningCategoryMeta(
    category: ReasoningCategory.codingDecoding,
    title: 'Coding-Decoding',
    subtitle: 'Cipher rules & symbol substitution',
    icon: Icons.qr_code_2_rounded,
    color: Color(0xFFEA580C),
    bgColor: Color(0xFFFFF2E6),
    isInteractiveSpecial: true,
  ),
  ReasoningCategoryMeta(
    category: ReasoningCategory.bloodRelations,
    title: 'Blood Relations',
    subtitle: 'Family tree & coded relations',
    icon: Icons.family_restroom_rounded,
    color: Color(0xFFDB2777),
    bgColor: Color(0xFFFDF2F8),
  ),
  ReasoningCategoryMeta(
    category: ReasoningCategory.directionSense,
    title: 'Direction Sense',
    subtitle: 'Turns, shadows & shortest path',
    icon: Icons.explore_rounded,
    color: Color(0xFF0D9488),
    bgColor: Color(0xFFCCFBF1),
  ),
  ReasoningCategoryMeta(
    category: ReasoningCategory.seatingArrangement,
    title: 'Seating Arrangement',
    subtitle: 'Linear, circular & square tables',
    icon: Icons.event_seat_rounded,
    color: Color(0xFF4F46E5),
    bgColor: Color(0xFFEEF2FF),
    isInteractiveSpecial: true,
  ),
  ReasoningCategoryMeta(
    category: ReasoningCategory.rankingOrder,
    title: 'Ranking & Order',
    subtitle: 'Positions, heights & comparisons',
    icon: Icons.format_list_numbered_rounded,
    color: Color(0xFFD97706),
    bgColor: Color(0xFFFEF3C7),
  ),
  ReasoningCategoryMeta(
    category: ReasoningCategory.analogy,
    title: 'Analogy',
    subtitle: 'Word, number & letter pairs',
    icon: Icons.compare_arrows_rounded,
    color: Color(0xFF0284C7),
    bgColor: Color(0xFFE0F2FE),
  ),
  ReasoningCategoryMeta(
    category: ReasoningCategory.classification,
    title: 'Odd One Out',
    subtitle: 'Spot the odd classification',
    icon: Icons.filter_center_focus_rounded,
    color: Color(0xFF16A34A),
    bgColor: Color(0xFFDCFCE7),
  ),
  ReasoningCategoryMeta(
    category: ReasoningCategory.clockCalendar,
    title: 'Clock & Calendar',
    subtitle: 'Angles, odd days & leap years',
    icon: Icons.schedule_rounded,
    color: Color(0xFF9333EA),
    bgColor: Color(0xFFFAF5FF),
  ),
  ReasoningCategoryMeta(
    category: ReasoningCategory.diceCube,
    title: 'Dice & Cube',
    subtitle: 'Opposite faces & painted cubes',
    icon: Icons.casino_rounded,
    color: Color(0xFFDC2626),
    bgColor: Color(0xFFFEE2E2),
    isInteractiveSpecial: true,
  ),
  ReasoningCategoryMeta(
    category: ReasoningCategory.mirrorImage,
    title: 'Mirror Image',
    subtitle: 'Lateral inversion visual puzzles',
    icon: Icons.flip_rounded,
    color: Color(0xFF2563EB),
    bgColor: Color(0xFFEAF2FF),
    isInteractiveSpecial: true,
  ),
  ReasoningCategoryMeta(
    category: ReasoningCategory.waterImage,
    title: 'Water Image',
    subtitle: 'Vertical reflection visual puzzles',
    icon: Icons.waves_rounded,
    color: Color(0xFF0891B2),
    bgColor: Color(0xFFCFFAFE),
    isInteractiveSpecial: true,
  ),
  ReasoningCategoryMeta(
    category: ReasoningCategory.paperFolding,
    title: 'Paper Folding',
    subtitle: 'Fold, punch & unfold patterns',
    icon: Icons.content_cut_rounded,
    color: Color(0xFFE11D48),
    bgColor: Color(0xFFFFE4E6),
    isInteractiveSpecial: true,
  ),
  ReasoningCategoryMeta(
    category: ReasoningCategory.figureCounting,
    title: 'Figure Counting',
    subtitle: 'Count triangles, squares & lines',
    icon: Icons.change_history_rounded,
    color: Color(0xFFCA8A04),
    bgColor: Color(0xFFFEF9C3),
    isInteractiveSpecial: true,
  ),
  ReasoningCategoryMeta(
    category: ReasoningCategory.mathOperations,
    title: 'Math Operations',
    subtitle: 'BODMAS & symbol interchange',
    icon: Icons.calculate_rounded,
    color: Color(0xFF059669),
    bgColor: Color(0xFFE8FBF0),
  ),
  ReasoningCategoryMeta(
    category: ReasoningCategory.missingNumber,
    title: 'Missing Number',
    subtitle: 'Matrix & grid number puzzles',
    icon: Icons.grid_view_rounded,
    color: Color(0xFF7C3AED),
    bgColor: Color(0xFFF3EFFF),
  ),
  ReasoningCategoryMeta(
    category: ReasoningCategory.logicalPuzzles,
    title: 'Logical Puzzles',
    subtitle: 'Multi-condition deduction cases',
    icon: Icons.extension_rounded,
    color: Color(0xFFEA580C),
    bgColor: Color(0xFFFFF2E6),
  ),
];

ReasoningCategoryMeta getReasoningMeta(ReasoningCategory cat) {
  return kReasoningCategories.firstWhere((m) => m.category == cat);
}

ReasoningCategory? parseReasoningCategory(String raw) {
  final s = raw.trim().toLowerCase();
  if (s.contains('syllog')) return ReasoningCategory.syllogism;
  if (s.contains('venn')) return ReasoningCategory.vennDiagram;
  if (s.contains('number series') || s == 'number_series') return ReasoningCategory.numberSeries;
  if (s.contains('alphabet')) return ReasoningCategory.alphabetSeries;
  if (s.contains('coding') || s.contains('decoding')) return ReasoningCategory.codingDecoding;
  if (s.contains('blood')) return ReasoningCategory.bloodRelations;
  if (s.contains('direction')) return ReasoningCategory.directionSense;
  if (s.contains('seating')) return ReasoningCategory.seatingArrangement;
  if (s.contains('ranking') || s.contains('order')) return ReasoningCategory.rankingOrder;
  if (s.contains('analogy')) return ReasoningCategory.analogy;
  if (s.contains('classif') || s.contains('odd')) return ReasoningCategory.classification;
  if (s.contains('clock') || s.contains('calendar')) return ReasoningCategory.clockCalendar;
  if (s.contains('dice') || s.contains('cube')) return ReasoningCategory.diceCube;
  if (s.contains('mirror')) return ReasoningCategory.mirrorImage;
  if (s.contains('water')) return ReasoningCategory.waterImage;
  if (s.contains('paper') || s.contains('fold')) return ReasoningCategory.paperFolding;
  if (s.contains('figure') || s.contains('counting')) return ReasoningCategory.figureCounting;
  if (s.contains('math') || s.contains('operation')) return ReasoningCategory.mathOperations;
  if (s.contains('missing')) return ReasoningCategory.missingNumber;
  if (s.contains('puzzle') || s.contains('logical')) return ReasoningCategory.logicalPuzzles;
  return null;
}

class ReasoningQuestion {
  final String id;
  final String question;
  final List<String> options;
  final int correctIndex;
  final String explanation;
  final String hint;
  final String trick;
  final ReasoningCategory category;
  final ReasoningDifficulty difficulty;
  final ReasoningExamType examType;
  final int timeLimitSeconds;

  /// Optional visual type: 'syllogism', 'venn', 'seating', 'mirror', 'water', 'dice', 'paper', 'figure'
  final String? visualType;
  final Map<String, dynamic>? visualData;

  const ReasoningQuestion({
    required this.id,
    required this.question,
    required this.options,
    required this.correctIndex,
    required this.explanation,
    required this.hint,
    String? trick,
    required this.category,
    this.difficulty = ReasoningDifficulty.easy,
    this.examType = ReasoningExamType.all,
    int? timeLimitSeconds,
    this.visualType,
    this.visualData,
  })  : trick = (trick != null && trick.isNotEmpty) ? trick : hint,
        timeLimitSeconds = timeLimitSeconds ?? 40;
}

class ReasoningBadge {
  final String id;
  final String title;
  final String description;
  final IconData icon;
  final Color color;

  const ReasoningBadge({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
    required this.color,
  });
}

const List<ReasoningBadge> kReasoningBadges = [
  ReasoningBadge(
    id: 'r_first_win',
    title: 'Logic Initiate',
    description: 'Complete your first Reasoning Game session.',
    icon: Icons.emoji_events_rounded,
    color: Color(0xFF5B3DF5),
  ),
  ReasoningBadge(
    id: 'r_syllogism_pro',
    title: 'Syllogism Master',
    description: 'Score 80%+ in Syllogism or Venn Diagram.',
    icon: Icons.hub_rounded,
    color: Color(0xFF059669),
  ),
  ReasoningBadge(
    id: 'r_streak_5',
    title: '5-Day Thinker',
    description: 'Maintain a 5-day reasoning streak.',
    icon: Icons.local_fire_department_rounded,
    color: Color(0xFFEA580C),
  ),
  ReasoningBadge(
    id: 'r_speed_demon',
    title: 'Lightning Solver',
    description: 'Average under 12s per question in a game.',
    icon: Icons.bolt_rounded,
    color: Color(0xFFD97706),
  ),
  ReasoningBadge(
    id: 'r_explorer_5',
    title: 'Zone Explorer',
    description: 'Play at least 5 different reasoning categories.',
    icon: Icons.explore_rounded,
    color: Color(0xFF2563EB),
  ),
  ReasoningBadge(
    id: 'r_expert_clear',
    title: 'Expert Conqueror',
    description: 'Complete an Expert difficulty challenge.',
    icon: Icons.workspace_premium_rounded,
    color: Color(0xFF7C3AED),
  ),
];
