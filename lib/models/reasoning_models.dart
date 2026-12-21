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

  String get labelHi {
    switch (this) {
      case ReasoningDifficulty.easy:
        return 'आसान';
      case ReasoningDifficulty.medium:
        return 'मध्यम';
      case ReasoningDifficulty.hard:
        return 'कठिन';
      case ReasoningDifficulty.expert:
        return 'विशेषज्ञ';
    }
  }

  String localizedLabel(bool isHindi) => isHindi ? labelHi : label;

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
    if (s.contains('rail') || s.contains('rrb') || s.contains('ntpc')) {
      return ReasoningExamType.railway;
    }
    if (s.contains('bank') || s.contains('ibps') || s.contains('sbi')) {
      return ReasoningExamType.banking;
    }
    if (s.contains('upsc') || s.contains('csat') || s.contains('ias')) {
      return ReasoningExamType.upsc;
    }
    if (s.contains('police') || s.contains('si') || s.contains('constable')) {
      return ReasoningExamType.statePolice;
    }
    if (s.contains('ctet')) return ReasoningExamType.ctet;
    if (s.contains('tet')) return ReasoningExamType.stateTet;
    if (s.isEmpty || s == 'all') return ReasoningExamType.all;
    return ReasoningExamType.other;
  }

  String get labelHi {
    switch (this) {
      case ReasoningExamType.all:
        return 'सभी परीक्षाएँ';
      case ReasoningExamType.ssc:
        return 'SSC';
      case ReasoningExamType.railway:
        return 'रेलवे (RRB)';
      case ReasoningExamType.banking:
        return 'बैंकिंग';
      case ReasoningExamType.upsc:
        return 'UPSC / सिविल';
      case ReasoningExamType.statePolice:
        return 'राज्य पुलिस';
      case ReasoningExamType.ctet:
        return 'CTET';
      case ReasoningExamType.stateTet:
        return 'राज्य TET';
      case ReasoningExamType.other:
        return 'अन्य';
    }
  }

  String localizedLabel(bool isHindi) => isHindi ? labelHi : label;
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

  String get titleHi {
    switch (category) {
      case ReasoningCategory.syllogism:
        return 'न्याय निगमन (Syllogism)';
      case ReasoningCategory.vennDiagram:
        return 'वेन आरेख (Venn)';
      case ReasoningCategory.numberSeries:
        return 'संख्या श्रृंखला';
      case ReasoningCategory.alphabetSeries:
        return 'अक्षर श्रृंखला';
      case ReasoningCategory.codingDecoding:
        return 'कोडिंग-डिकोडिंग';
      case ReasoningCategory.bloodRelations:
        return 'रक्त संबंध';
      case ReasoningCategory.directionSense:
        return 'दिशा परीक्षण';
      case ReasoningCategory.seatingArrangement:
        return 'बैठने की व्यवस्था';
      case ReasoningCategory.rankingOrder:
        return 'क्रम व रैंकिंग';
      case ReasoningCategory.analogy:
        return 'सादृश्यता (Analogy)';
      case ReasoningCategory.classification:
        return 'वर्गीकरण (विषम चुनें)';
      case ReasoningCategory.clockCalendar:
        return 'घड़ी व कैलेंडर';
      case ReasoningCategory.diceCube:
        return 'पासा व घन';
      case ReasoningCategory.mirrorImage:
        return 'दर्पण प्रतिबिंब (Non-Verbal)';
      case ReasoningCategory.waterImage:
        return 'जल प्रतिबिंब (Non-Verbal)';
      case ReasoningCategory.paperFolding:
        return 'कागज मोड़ना व काटना';
      case ReasoningCategory.figureCounting:
        return 'आकृति गिनती';
      case ReasoningCategory.mathOperations:
        return 'गणितीय संक्रियाएँ';
      case ReasoningCategory.missingNumber:
        return 'लुप्त संख्या (पहेली)';
      case ReasoningCategory.logicalPuzzles:
        return 'तार्किक पहेलियाँ';
    }
  }

  String get subtitleHi {
    switch (category) {
      case ReasoningCategory.syllogism:
        return 'कथन, निष्कर्ष व संभावनाएँ';
      case ReasoningCategory.vennDiagram:
        return 'समुच्चय संबंध व आरेख';
      case ReasoningCategory.numberSeries:
        return 'लुप्त पद व संख्या पैटर्न';
      case ReasoningCategory.alphabetSeries:
        return 'वर्णमाला क्रम व स्थान अंतर';
      case ReasoningCategory.codingDecoding:
        return 'कूट भाषा व प्रतिस्थापन नियम';
      case ReasoningCategory.bloodRelations:
        return 'पारिवारिक वृक्ष व सांकेतिक संबंध';
      case ReasoningCategory.directionSense:
        return 'कोण, परछाई व न्यूनतम दूरी';
      case ReasoningCategory.seatingArrangement:
        return 'रेखीय, वृत्ताकार व चौकोर बैठक';
      case ReasoningCategory.rankingOrder:
        return 'पंक्ति में स्थान, ऊँचाई व तुलना';
      case ReasoningCategory.analogy:
        return 'शब्द, संख्या व अक्षर युग्म';
      case ReasoningCategory.classification:
        return 'चार में से भिन्न विकल्प चुनें';
      case ReasoningCategory.clockCalendar:
        return 'सुइयों का कोण व विषम दिन';
      case ReasoningCategory.diceCube:
        return 'विपरीत सतह व रंगे हुए घन';
      case ReasoningCategory.mirrorImage:
        return 'पार्श्व प्रतिबिंब (गैर-भाषिक)';
      case ReasoningCategory.waterImage:
        return 'ऊर्ध्वाधर प्रतिबिंब (गैर-भाषिक)';
      case ReasoningCategory.paperFolding:
        return 'मोड़ने, छेद करने व खोलने के पैटर्न';
      case ReasoningCategory.figureCounting:
        return 'त्रिभुज व वर्ग गिनती पहेलियाँ';
      case ReasoningCategory.mathOperations:
        return 'BODMAS व चिह्न प्रतिस्थापन';
      case ReasoningCategory.missingNumber:
        return 'मैट्रिक्स व ग्रिड संख्या पहेली';
      case ReasoningCategory.logicalPuzzles:
        return 'तार्किक विश्लेषण व पहेलियाँ';
    }
  }

  String localizedTitle(bool isHindi) => isHindi ? titleHi : title;
  String localizedSubtitle(bool isHindi) => isHindi ? subtitleHi : subtitle;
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
  if (s.contains('syllog') || s.contains('न्याय')) {
    return ReasoningCategory.syllogism;
  }
  if (s.contains('venn') || s.contains('वेन')) {
    return ReasoningCategory.vennDiagram;
  }
  if (s.contains('number series') ||
      s == 'number_series' ||
      s.contains('संख्या श्रृंखला')) {
    return ReasoningCategory.numberSeries;
  }
  if (s.contains('alphabet') || s.contains('अक्षर')) {
    return ReasoningCategory.alphabetSeries;
  }
  if (s.contains('coding') || s.contains('decoding') || s.contains('कोडिंग')) {
    return ReasoningCategory.codingDecoding;
  }
  if (s.contains('blood') || s.contains('रक्त')) {
    return ReasoningCategory.bloodRelations;
  }
  if (s.contains('direction') || s.contains('दिशा')) {
    return ReasoningCategory.directionSense;
  }
  if (s.contains('seating') || s.contains('बैठक') || s.contains('बैठने')) {
    return ReasoningCategory.seatingArrangement;
  }
  if (s.contains('ranking') || s.contains('order') || s.contains('क्रम')) {
    return ReasoningCategory.rankingOrder;
  }
  if (s.contains('analogy') || s.contains('सादृश्य')) {
    return ReasoningCategory.analogy;
  }
  if (s.contains('classif') || s.contains('odd') || s.contains('वर्गीकरण')) {
    return ReasoningCategory.classification;
  }
  if (s.contains('clock') ||
      s.contains('calendar') ||
      s.contains('घड़ी') ||
      s.contains('कैलेंडर')) {
    return ReasoningCategory.clockCalendar;
  }
  if (s.contains('dice') ||
      s.contains('cube') ||
      s.contains('पासा') ||
      s.contains('घन')) {
    return ReasoningCategory.diceCube;
  }
  if (s.contains('mirror') || s.contains('दर्पण')) {
    return ReasoningCategory.mirrorImage;
  }
  if (s.contains('water') || s.contains('जल')) {
    return ReasoningCategory.waterImage;
  }
  if (s.contains('paper') || s.contains('fold') || s.contains('कागज')) {
    return ReasoningCategory.paperFolding;
  }
  if (s.contains('figure') ||
      s.contains('counting') ||
      s.contains('non-verbal') ||
      s.contains('गैर-भाषिक') ||
      s.contains('आकृति')) {
    return ReasoningCategory.figureCounting;
  }
  if (s.contains('math') || s.contains('operation') || s.contains('गणितीय')) {
    return ReasoningCategory.mathOperations;
  }
  if (s.contains('missing') || s.contains('लुप्त')) {
    return ReasoningCategory.missingNumber;
  }
  if (s.contains('puzzle') ||
      s.contains('logical') ||
      s.contains('तर्क') ||
      s.contains('पहेली')) {
    return ReasoningCategory.logicalPuzzles;
  }
  return null;
}

class ReasoningQuestion {
  final String id;
  final String question;
  final String questionHi;
  final List<String> options;
  final List<String> optionsHi;
  final int correctIndex;
  final String explanation;
  final String explanationHi;
  final String hint;
  final String hintHi;
  final String trick;
  final String trickHi;
  final ReasoningCategory category;
  final ReasoningDifficulty difficulty;
  final ReasoningExamType examType;
  final int timeLimitSeconds;
  final String language; // 'both', 'en', 'hi'
  final bool isImported;
  final int createdAt;

  /// Optional visual type: 'syllogism', 'venn', 'seating', 'mirror', 'water', 'dice', 'paper', 'figure'
  final String? visualType;
  final Map<String, dynamic>? visualData;

  const ReasoningQuestion({
    required this.id,
    required this.question,
    this.questionHi = '',
    required this.options,
    this.optionsHi = const [],
    required this.correctIndex,
    required this.explanation,
    this.explanationHi = '',
    required this.hint,
    this.hintHi = '',
    String? trick,
    this.trickHi = '',
    required this.category,
    this.difficulty = ReasoningDifficulty.easy,
    this.examType = ReasoningExamType.all,
    int? timeLimitSeconds,
    this.language = 'both',
    this.isImported = false,
    this.createdAt = 0,
    this.visualType,
    this.visualData,
  })  : trick = trick ?? hint,
        timeLimitSeconds = timeLimitSeconds ?? 40;

  String localizedQuestion(bool isHindi) {
    if (isHindi && questionHi.trim().isNotEmpty) return questionHi;
    if (question.trim().isNotEmpty) return question;
    return questionHi;
  }

  List<String> localizedOptions(bool isHindi) {
    if (isHindi &&
        optionsHi.length == 4 &&
        optionsHi.every((o) => o.trim().isNotEmpty)) {
      return optionsHi;
    }
    if (options.length == 4 && options.every((o) => o.trim().isNotEmpty)) {
      return options;
    }
    return optionsHi.length == 4 ? optionsHi : options;
  }

  String localizedExplanation(bool isHindi) {
    if (isHindi && explanationHi.trim().isNotEmpty) return explanationHi;
    if (explanation.trim().isNotEmpty) return explanation;
    return explanationHi;
  }

  String localizedHint(bool isHindi) {
    if (isHindi && hintHi.trim().isNotEmpty) return hintHi;
    if (hint.trim().isNotEmpty) return hint;
    return hintHi;
  }

  String localizedTrick(bool isHindi) {
    if (isHindi && trickHi.trim().isNotEmpty) return trickHi;
    if (trick.trim().isNotEmpty) return trick;
    return localizedHint(isHindi);
  }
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
