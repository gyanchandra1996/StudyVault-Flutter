import 'dart:math';
import '../models/reasoning_models.dart';
import 'reasoning_progress_service.dart';

/// Provides curated + procedurally generated offline questions for all 20
/// Reasoning Game Zone categories, merged with any CSV/Excel imported questions.
class ReasoningQuestionBank {
  ReasoningQuestionBank._();

  static List<ReasoningQuestion> get curatedBuiltIn => _curatedQuestions;

  static Future<List<ReasoningQuestion>> getQuestions({
    required ReasoningCategory category,
    required ReasoningDifficulty difficulty,
    ReasoningExamType examType = ReasoningExamType.all,
    int count = 50,
  }) async {
    final imported =
        await ReasoningProgressService.instance.getImportedQuestions(
      category: category,
      difficulty: difficulty,
      examType: examType,
    );

    final curated = _curatedQuestions.where((q) {
      if (q.category != category) return false;
      final examMatch = examType == ReasoningExamType.all ||
          q.examType == ReasoningExamType.all ||
          q.examType == examType;
      return examMatch;
    }).toList();

    // Prioritize exact difficulty match first, then fallback to other difficulties in same category
    final exactDiff = curated.where((q) => q.difficulty == difficulty).toList();
    final otherDiff = curated.where((q) => q.difficulty != difficulty).toList();

    final generated =
        _generateProcedural(category, difficulty, examType, count);

    final combined = <ReasoningQuestion>[
      ...imported,
      ...exactDiff,
      ...generated,
      ...otherDiff,
    ];

    // Deduplicate by id
    final seen = <String>{};
    final unique = <ReasoningQuestion>[];
    for (final q in combined) {
      if (seen.add(q.id)) {
        unique.add(q);
      }
    }

    unique.shuffle(Random());
    if (unique.length <= count) return unique;
    return unique.take(count).toList();
  }

  static List<ReasoningQuestion> _generateProcedural(
    ReasoningCategory category,
    ReasoningDifficulty difficulty,
    ReasoningExamType examType,
    int count,
  ) {
    final rng = Random();
    switch (category) {
      case ReasoningCategory.numberSeries:
        return List.generate(
            count, (i) => _genNumberSeries(rng, difficulty, examType, i));
      case ReasoningCategory.alphabetSeries:
        return List.generate(
            count, (i) => _genAlphabetSeries(rng, difficulty, examType, i));
      case ReasoningCategory.codingDecoding:
        return List.generate(
            count, (i) => _genCodingDecoding(rng, difficulty, examType, i));
      case ReasoningCategory.mathOperations:
        return List.generate(
            count, (i) => _genMathOps(rng, difficulty, examType, i));
      case ReasoningCategory.missingNumber:
        return List.generate(
            count, (i) => _genMissingNumber(rng, difficulty, examType, i));
      case ReasoningCategory.syllogism:
        return List.generate(
            count, (i) => _genSyllogism(rng, difficulty, examType, i));
      case ReasoningCategory.vennDiagram:
        return List.generate(
            count, (i) => _genVenn(rng, difficulty, examType, i));
      case ReasoningCategory.bloodRelations:
        return List.generate(
            count, (i) => _genBloodRelation(rng, difficulty, examType, i));
      case ReasoningCategory.directionSense:
        return List.generate(
            count, (i) => _genDirection(rng, difficulty, examType, i));
      case ReasoningCategory.seatingArrangement:
        return List.generate(
            count, (i) => _genSeating(rng, difficulty, examType, i));
      case ReasoningCategory.rankingOrder:
        return List.generate(
            count, (i) => _genRanking(rng, difficulty, examType, i));
      case ReasoningCategory.analogy:
        return List.generate(
            count, (i) => _genAnalogy(rng, difficulty, examType, i));
      case ReasoningCategory.classification:
        return List.generate(
            count, (i) => _genClassification(rng, difficulty, examType, i));
      case ReasoningCategory.clockCalendar:
        return List.generate(
            count, (i) => _genClockCalendar(rng, difficulty, examType, i));
      case ReasoningCategory.diceCube:
        return List.generate(
            count, (i) => _genDiceCube(rng, difficulty, examType, i));
      case ReasoningCategory.mirrorImage:
        return List.generate(
            count,
            (i) =>
                _genMirrorWater(rng, difficulty, examType, i, isWater: false));
      case ReasoningCategory.waterImage:
        return List.generate(
            count,
            (i) =>
                _genMirrorWater(rng, difficulty, examType, i, isWater: true));
      case ReasoningCategory.paperFolding:
        return List.generate(
            count, (i) => _genPaperFolding(rng, difficulty, examType, i));
      case ReasoningCategory.figureCounting:
        return List.generate(
            count, (i) => _genFigureCounting(rng, difficulty, examType, i));
      case ReasoningCategory.logicalPuzzles:
        return List.generate(
            count, (i) => _genLogicalPuzzle(rng, difficulty, examType, i));
    }
  }

  static ReasoningQuestion _genNumberSeries(
    Random rng,
    ReasoningDifficulty diff,
    ReasoningExamType exam,
    int idx,
  ) {
    final start = rng.nextInt(9) + 2;
    final List<int> seq;
    final String ruleDesc;
    final String ruleDescHi;
    final String hint;
    final String hintHi;

    if (diff == ReasoningDifficulty.easy) {
      final step = rng.nextInt(7) + 3;
      seq = List.generate(6, (i) => start + i * step);
      ruleDesc = 'Each term increases by +$step.';
      ruleDescHi = 'प्रत्येक पद में +$step की वृद्धि हो रही है।';
      hint = 'Find the constant difference between consecutive numbers.';
      hintHi = 'क्रमागत संख्याओं के बीच समान अंतर ज्ञात करें।';
    } else if (diff == ReasoningDifficulty.medium) {
      final base = rng.nextInt(4) + 2;
      final diffStep = rng.nextInt(3) + 2;
      seq = [start];
      for (int i = 0; i < 5; i++) {
        seq.add(seq.last + base + i * diffStep);
      }
      ruleDesc =
          'Differences increase by +$diffStep each step (+$base, +${base + diffStep}, ...).';
      ruleDescHi =
          'प्रत्येक चरण में अंतर +$diffStep से बढ़ता है (+$base, +${base + diffStep}, ...)।';
      hint = 'Write down the differences between adjacent terms.';
      hintHi = 'पास वाली संख्याओं के बीच के अंतर लिखें।';
    } else if (diff == ReasoningDifficulty.hard) {
      final mult = rng.nextInt(2) + 2;
      final add = rng.nextInt(3) + 1;
      seq = [start];
      for (int i = 0; i < 5; i++) {
        seq.add(seq.last * mult + add);
      }
      ruleDesc = 'Pattern is (previous × $mult) + $add.';
      ruleDescHi = 'पैटर्न है: (पिछली संख्या × $mult) + $add।';
      hint = 'Check multiplication combined with a small addition.';
      hintHi = 'गुणा के साथ जोड़ का नियम जाँचें।';
    } else {
      // Expert: alternating squares/cubes + offset
      final offset = rng.nextInt(3) + 1;
      seq = List.generate(
          6, (i) => (i + 2) * (i + 2) + offset * (i.isEven ? 1 : -1));
      ruleDesc =
          'Pattern is n² ± $offset alternating for n = 2, 3, 4, 5, 6, 7.';
      ruleDescHi =
          'पैटर्न n = 2, 3, 4, 5, 6, 7 के लिए एकांतर क्रम में n² ± $offset है।';
      hint =
          'Compare each number with nearby perfect squares (4, 9, 16, 25, 36, 49).';
      hintHi =
          'प्रत्येक संख्या की तुलना पास के पूर्ण वर्गों (4, 9, 16, 25, 36, 49) से करें।';
    }

    final ans = seq[5];
    final opts = _buildNumericOptions(ans, rng);
    final optsStr = opts.map((e) => '$e').toList();
    return ReasoningQuestion(
      id: 'gen_ns_${diff.name}_${DateTime.now().microsecondsSinceEpoch}_$idx',
      question:
          'Find the missing number in the series:\n${seq[0]}, ${seq[1]}, ${seq[2]}, ${seq[3]}, ${seq[4]}, ?',
      questionHi:
          'निम्नलिखित श्रृंखला में लुप्त संख्या ज्ञात करें:\n${seq[0]}, ${seq[1]}, ${seq[2]}, ${seq[3]}, ${seq[4]}, ?',
      options: optsStr,
      optionsHi: optsStr,
      correctIndex: opts.indexOf(ans),
      explanation: '$ruleDesc Therefore, the next number is $ans.',
      explanationHi: '$ruleDescHi अतः अगली संख्या $ans होगी।',
      hint: hint,
      hintHi: hintHi,
      trickHi: hintHi,
      category: ReasoningCategory.numberSeries,
      difficulty: diff,
      examType: exam,
      timeLimitSeconds: diff.defaultSeconds,
    );
  }

  static ReasoningQuestion _genAlphabetSeries(
    Random rng,
    ReasoningDifficulty diff,
    ReasoningExamType exam,
    int idx,
  ) {
    final shift = diff == ReasoningDifficulty.easy
        ? (rng.nextInt(3) + 2)
        : diff == ReasoningDifficulty.medium
            ? (rng.nextInt(4) + 3)
            : (rng.nextInt(5) + 4);
    final base = rng.nextInt(6);
    final terms = List.generate(5, (i) {
      final c1 = String.fromCharCode(65 + (base + i * shift) % 26);
      if (diff == ReasoningDifficulty.easy) return c1;
      final c2 = String.fromCharCode(65 + (base + 2 + i * shift) % 26);
      return '$c1$c2';
    });

    final ans = terms[4];
    final wrong1 = _shiftTerm(ans, 1);
    final wrong2 = _shiftTerm(ans, 2);
    final wrong3 = _shiftTerm(ans, -1);
    final opts = [ans, wrong1, wrong2, wrong3]..shuffle(rng);

    return ReasoningQuestion(
      id: 'gen_as_${diff.name}_${DateTime.now().microsecondsSinceEpoch}_$idx',
      question:
          'Complete the alphabet series:\n${terms[0]}, ${terms[1]}, ${terms[2]}, ${terms[3]}, ?',
      questionHi:
          'अक्षर श्रृंखला को पूरा करें:\n${terms[0]}, ${terms[1]}, ${terms[2]}, ${terms[3]}, ?',
      options: opts,
      optionsHi: opts,
      correctIndex: opts.indexOf(ans),
      explanation:
          'Each letter shifts forward by +$shift positions in the alphabet.',
      explanationHi:
          'वर्णमाला में प्रत्येक अक्षर +$shift स्थान आगे बढ़ रहा है।',
      hint: 'Convert letters to A=1, B=2, ..., Z=26 and check the gap.',
      hintHi: 'अक्षरों को क्रमांक (A=1, B=2, ..., Z=26) में बदलकर अंतर देखें।',
      trickHi: 'ट्रिक: अक्षरों के स्थानीय मान (A=1..Z=26) लिखकर अंतर जाँचें।',
      category: ReasoningCategory.alphabetSeries,
      difficulty: diff,
      examType: exam,
      timeLimitSeconds: diff.defaultSeconds,
    );
  }

  static String _shiftTerm(String s, int delta) {
    return s.split('').map((ch) {
      final code = ch.codeUnitAt(0) - 65;
      return String.fromCharCode(65 + ((code + delta) % 26 + 26) % 26);
    }).join();
  }

  static ReasoningQuestion _genCodingDecoding(
    Random rng,
    ReasoningDifficulty diff,
    ReasoningExamType exam,
    int idx,
  ) {
    const words = [
      'BRAIN',
      'LOGIC',
      'SMART',
      'STUDY',
      'FOCUS',
      'EXAM',
      'RANK',
      'PRIZE'
    ];
    final word1 = words[rng.nextInt(words.length)];
    final word2 = words[(words.indexOf(word1) + 3) % words.length];
    final shift = diff == ReasoningDifficulty.easy ? 1 : (rng.nextInt(3) + 2);

    String encode(String w) => _shiftTerm(w, shift);

    final coded1 = encode(word1);
    final ans = encode(word2);
    final opts = [
      ans,
      _shiftTerm(word2, shift + 1),
      _shiftTerm(word2, shift - 1),
      _shiftTerm(word2, shift + 2)
    ]..shuffle(rng);

    return ReasoningQuestion(
      id: 'gen_cd_${diff.name}_${DateTime.now().microsecondsSinceEpoch}_$idx',
      question:
          'In a certain code language, "$word1" is written as "$coded1". How will "$word2" be written in that code?',
      questionHi:
          'एक निश्चित कूट भाषा में "$word1" को "$coded1" लिखा जाता है। उसी भाषा में "$word2" को कैसे लिखा जाएगा?',
      options: opts,
      optionsHi: opts,
      correctIndex: opts.indexOf(ans),
      explanation:
          'Every letter in "$word1" is shifted forward by +$shift to get "$coded1". Applying +$shift to "$word2" gives "$ans".',
      explanationHi:
          '"$word1" के प्रत्येक अक्षर को +$shift आगे बढ़ाने पर "$coded1" मिलता है। इसी तरह "$word2" का कूट "$ans" होगा।',
      hint: 'Compare the first letter of $word1 and $coded1.',
      hintHi: '$word1 और $coded1 के पहले अक्षर के अंतर की तुलना करें।',
      trickHi:
          'ट्रिक: पहले और अंतिम अक्षर का अंतर (+$shift) जाँचकर विकल्प जल्दी चुनें।',
      category: ReasoningCategory.codingDecoding,
      difficulty: diff,
      examType: exam,
      timeLimitSeconds: diff.defaultSeconds,
    );
  }

  static ReasoningQuestion _genMathOps(
    Random rng,
    ReasoningDifficulty diff,
    ReasoningExamType exam,
    int idx,
  ) {
    final a = rng.nextInt(15) + 6;
    final b = rng.nextInt(9) + 2;
    final c = rng.nextInt(12) + 3;
    final ans = a * b + c;
    final opts = _buildNumericOptions(ans, rng);
    final optsStr = opts.map((e) => '$e').toList();

    return ReasoningQuestion(
      id: 'gen_mo_${diff.name}_${DateTime.now().microsecondsSinceEpoch}_$idx',
      question:
          'If "+" means "×", and "−" means "+", what is the value of:\n$a + $b − $c = ?',
      questionHi:
          'यदि "+" का अर्थ "×" और "−" का अर्थ "+" है, तो मान ज्ञात करें:\n$a + $b − $c = ?',
      options: optsStr,
      optionsHi: optsStr,
      correctIndex: opts.indexOf(ans),
      explanation:
          'Replacing symbols: $a × $b + $c = ${a * b} + $c = $ans (using BODMAS).',
      explanationHi:
          'चिह्न बदलने पर: $a × $b + $c = ${a * b} + $c = $ans (BODMAS नियम से)।',
      hint:
          'First replace the symbols, then apply BODMAS (multiplication before addition).',
      hintHi: 'पहले चिह्न बदलें और फिर BODMAS (जोड़ से पहले गुणा) लागू करें।',
      trickHi: 'ट्रिक: पहले × और ÷ हल करें, उसके बाद + और − करें।',
      category: ReasoningCategory.mathOperations,
      difficulty: diff,
      examType: exam,
      timeLimitSeconds: diff.defaultSeconds,
    );
  }

  static ReasoningQuestion _genMissingNumber(
    Random rng,
    ReasoningDifficulty diff,
    ReasoningExamType exam,
    int idx,
  ) {
    final r1a = rng.nextInt(6) + 2;
    final r1b = rng.nextInt(6) + 3;
    final r2a = rng.nextInt(6) + 4;
    final r2b = rng.nextInt(6) + 2;
    final r3a = rng.nextInt(6) + 3;
    final r3b = rng.nextInt(6) + 5;

    final c1 = r1a * r1b + 1;
    final c2 = r2a * r2b + 1;
    final ans = r3a * r3b + 1;
    final opts = _buildNumericOptions(ans, rng);
    final optsStr = opts.map((e) => '$e').toList();

    return ReasoningQuestion(
      id: 'gen_mn_${diff.name}_${DateTime.now().microsecondsSinceEpoch}_$idx',
      question:
          'Find the missing number (?):\nRow 1: [$r1a, $r1b, $c1]\nRow 2: [$r2a, $r2b, $c2]\nRow 3: [$r3a, $r3b, ?]',
      questionHi:
          'लुप्त संख्या (?) ज्ञात करें:\nपंक्ति 1: [$r1a, $r1b, $c1]\nपंक्ति 2: [$r2a, $r2b, $c2]\nपंक्ति 3: [$r3a, $r3b, ?]',
      options: optsStr,
      optionsHi: optsStr,
      correctIndex: opts.indexOf(ans),
      explanation:
          'In each row: (1st × 2nd) + 1 = 3rd. So ($r3a × $r3b) + 1 = $ans.',
      explanationHi:
          'प्रत्येक पंक्ति में नियम है: (पहली × दूसरी) + 1 = तीसरी। अतः ($r3a × $r3b) + 1 = $ans।',
      hint:
          'Multiply the first two numbers in each row and check how close you get to the third.',
      hintHi: 'प्रत्येक पंक्ति की पहली दो संख्याओं को गुणा करके देखें।',
      trickHi:
          'ट्रिक: बड़े मान वाली तीसरी संख्या अक्सर पहली दोनों के गुणनफल या वर्ग से बनती है।',
      category: ReasoningCategory.missingNumber,
      difficulty: diff,
      examType: exam,
      timeLimitSeconds: diff.defaultSeconds,
    );
  }

  static List<int> _buildNumericOptions(int ans, Random rng) {
    final set = <int>{ans};
    while (set.length < 4) {
      final delta = (rng.nextInt(7) + 1) * (rng.nextBool() ? 1 : -1);
      if (ans + delta >= 0) set.add(ans + delta);
    }
    return set.toList()..shuffle(rng);
  }

  static ReasoningQuestion _genSyllogism(
      Random rng, ReasoningDifficulty diff, ReasoningExamType exam, int idx) {
    const sets = [
      ['Cats', 'Dogs', 'Animals'],
      ['Pens', 'Pencils', 'Stationery'],
      ['Roses', 'Flowers', 'Plants'],
      ['Apples', 'Fruits', 'Foods'],
      ['Cars', 'Vehicles', 'Machines'],
      ['Doctors', 'Graduates', 'Citizens'],
      ['Books', 'Novels', 'Papers'],
      ['Rivers', 'Lakes', 'Waters'],
    ];
    const setsHi = [
      ['बिल्लियाँ', 'कुत्ते', 'जानवर'],
      ['कलम', 'पेंसिल', 'स्टेशनरी'],
      ['गुलाब', 'फूल', 'पौधे'],
      ['सेब', 'फल', 'भोजन'],
      ['कारें', 'वाहन', 'मशीनें'],
      ['डॉक्टर', 'स्नातक', 'नागरिक'],
      ['पुस्तकें', 'उपन्यास', 'कागज'],
      ['नदियाँ', 'झीलें', 'जल स्रोत'],
    ];
    final s = sets[idx % sets.length];
    final sh = setsHi[idx % setsHi.length];
    final isMedium =
        diff.index >= ReasoningDifficulty.medium.index && idx.isOdd;
    if (!isMedium) {
      return ReasoningQuestion(
        id: 'gen_syl_${diff.name}_$idx',
        question:
            'Statements:\n1. All ${s[0]} are ${s[1]}.\n2. All ${s[1]} are ${s[2]}.\n\nConclusions:\nI. All ${s[0]} are ${s[2]}.\nII. Some ${s[2]} are ${s[0]}.',
        questionHi:
            'कथन:\n1. सभी ${sh[0]}, ${sh[1]} हैं।\n2. सभी ${sh[1]}, ${sh[2]} हैं।\n\nनिष्कर्ष:\nI. सभी ${sh[0]}, ${sh[2]} हैं।\nII. कुछ ${sh[2]}, ${sh[0]} हैं।',
        options: const [
          'Only I follows',
          'Only II follows',
          'Both I and II follow',
          'Neither I nor II follows'
        ],
        optionsHi: const [
          'केवल निष्कर्ष I निकलता है',
          'केवल निष्कर्ष II निकलता है',
          'निष्कर्ष I और II दोनों निकलते हैं',
          'न तो I और न ही II निकलता है'
        ],
        correctIndex: 2,
        explanation:
            'Because ${s[0]} ⊂ ${s[1]} ⊂ ${s[2]}, both "All ${s[0]} are ${s[2]}" and "Some ${s[2]} are ${s[0]}" are 100% true.',
        explanationHi:
            'चूँकि ${sh[0]} ⊂ ${sh[1]} ⊂ ${sh[2]} है, इसलिए "सभी ${sh[0]}, ${sh[2]} हैं" और "कुछ ${sh[2]}, ${sh[0]} हैं" दोनों सत्य हैं।',
        hint: 'Draw concentric circles from inner to outer.',
        hintHi: 'अंदर से बाहर की ओर संकेंद्रित वृत्त (वेन आरेख) बनाएँ।',
        trick:
            '⚡ Trick: "All A are B" + "All B are C" ALWAYS gives "All A are C" & "Some C are A".',
        trickHi:
            '⚡ ट्रिक: "सभी A, B हैं" + "सभी B, C हैं" से हमेशा "सभी A, C हैं" और "कुछ C, A हैं" निकलता है।',
        category: ReasoningCategory.syllogism,
        difficulty: diff,
        examType: exam,
        visualType: 'syllogism',
        visualData: {'mode': 'nested3', 'labels': s},
      );
    }
    return ReasoningQuestion(
      id: 'gen_syl_${diff.name}_$idx',
      question:
          'Statements:\n1. Some ${s[0]} are ${s[1]}.\n2. No ${s[1]} is ${s[2]}.\n\nConclusions:\nI. Some ${s[0]} are not ${s[2]}.\nII. All ${s[2]} are ${s[0]}.',
      questionHi:
          'कथन:\n1. कुछ ${sh[0]}, ${sh[1]} हैं।\n2. कोई ${sh[1]}, ${sh[2]} नहीं है।\n\nनिष्कर्ष:\nI. कुछ ${sh[0]}, ${sh[2]} नहीं हैं।\nII. सभी ${sh[2]}, ${sh[0]} हैं।',
      options: const [
        'Only I follows',
        'Only II follows',
        'Both I and II follow',
        'Neither I nor II follows'
      ],
      optionsHi: const [
        'केवल निष्कर्ष I निकलता है',
        'केवल निष्कर्ष II निकलता है',
        'निष्कर्ष I और II दोनों निकलते हैं',
        'न तो I और न ही II निकलता है'
      ],
      correctIndex: 0,
      explanation:
          'The ${s[0]} overlapping ${s[1]} can never be ${s[2]}. Thus Some ${s[0]} are not ${s[2]} follows.',
      explanationHi:
          '${sh[0]} का वह भाग जो ${sh[1]} के साथ उभयनिष्ठ है, कभी ${sh[2]} नहीं हो सकता। अतः केवल निष्कर्ष I सत्य है।',
      hint: 'Check the intersection of ${s[0]} and ${s[1]}.',
      hintHi: '${sh[0]} और ${sh[1]} के साझा हिस्से की जाँच करें।',
      trick:
          '⚡ Trick: "Some A are B" + "No B is C" ALWAYS gives "Some A are not C".',
      trickHi:
          '⚡ ट्रिक: "कुछ A, B हैं" + "कोई B, C नहीं" से हमेशा "कुछ A, C नहीं हैं" सत्य होता है।',
      category: ReasoningCategory.syllogism,
      difficulty: diff,
      examType: exam,
      visualType: 'syllogism',
      visualData: {'mode': 'overlap_disjoint', 'labels': s},
    );
  }

  static ReasoningQuestion _genVenn(
      Random rng, ReasoningDifficulty diff, ReasoningExamType exam, int idx) {
    final total = 40 + (idx % 5) * 10;
    final a = 20 + (idx % 4) * 5;
    final b = 18 + (idx % 3) * 4;
    final both = 6 + (idx % 5) * 2;
    final onlyA = a - both;
    final opts = _buildNumericOptions(onlyA, rng);
    final optsStr = opts.map((e) => '$e').toList();
    return ReasoningQuestion(
      id: 'gen_venn_${diff.name}_$idx',
      question:
          'In a group of $total students, $a like Reasoning, $b like Math, and $both like both. How many like ONLY Reasoning?',
      questionHi:
          '$total विद्यार्थियों के समूह में, $a को रीजनिंग पसंद है, $b को गणित पसंद है और $both को दोनों पसंद हैं। केवल रीजनिंग पसंद करने वाले कितने हैं?',
      options: optsStr,
      optionsHi: optsStr,
      correctIndex: opts.indexOf(onlyA),
      explanation:
          'Only Reasoning = Total Reasoning ($a) − Both ($both) = $onlyA.',
      explanationHi:
          'केवल रीजनिंग = कुल रीजनिंग ($a) − दोनों ($both) = $onlyA।',
      hint: 'Subtract the common intersection from the Reasoning circle.',
      hintHi: 'रीजनिंग के कुल मान में से दोनों का साझा भाग घटाएँ।',
      trick:
          '⚡ Trick: Only A = n(A) − n(A ∩ B). Ignore total unless finding "Neither".',
      trickHi: '⚡ ट्रिक: केवल A = n(A) − n(A ∩ B)।',
      category: ReasoningCategory.vennDiagram,
      difficulty: diff,
      examType: exam,
      visualType: 'venn',
      visualData: {
        'circles': 2,
        'labels': ['Reasoning ($a)', 'Math ($b)'],
        'both': '$both'
      },
    );
  }

  static ReasoningQuestion _genBloodRelation(
      Random rng, ReasoningDifficulty diff, ReasoningExamType exam, int idx) {
    const names = [
      'Ravi',
      'Neha',
      'Amit',
      'Priya',
      'Karan',
      'Sonia',
      'Vikas',
      'Meera'
    ];
    const namesHi = [
      'रवि',
      'नेहा',
      'अमित',
      'प्रिया',
      'करण',
      'सोनिया',
      'विकास',
      'मीरा'
    ];
    final n = names[idx % names.length];
    final nh = namesHi[idx % namesHi.length];
    final isDaughter = idx.isOdd;
    return ReasoningQuestion(
      id: 'gen_br_${diff.name}_$idx',
      question:
          'Pointing to a person, $n said, "This person is the ${isDaughter ? "daughter" : "son"} of my father\'s only ${isDaughter ? "wife" : "son"}." How is the person related to $n?',
      questionHi:
          'एक व्यक्ति की ओर इशारा करते हुए $nh ने कहा, "यह व्यक्ति मेरे पिता की इकलौती ${isDaughter ? "पत्नी की पुत्री" : "संतान (बेटे) का पुत्र या भाई"}..." सही संबंध ज्ञात करें: पिता के इकलौते ${isDaughter ? "पत्नी की पुत्री" : "पुत्र का भाई"} $nh से क्या संबंध रखता है?',
      options: const ['Brother', 'Sister', 'Cousin', 'Uncle'],
      optionsHi: const ['भाई', 'बहन', 'चचेरा भाई/बहन', 'चाचा/मामा'],
      correctIndex: isDaughter ? 1 : 0,
      explanation: isDaughter
          ? 'Father\'s only wife = Mother. Mother\'s daughter = Sister.'
          : 'Father\'s only wife\'s son / father\'s son = Brother.',
      explanationHi: isDaughter
          ? 'पिता की इकलौती पत्नी = माँ। माँ की पुत्री = बहन।'
          : 'पिता का पुत्र = भाई (अतः उत्तर भाई है)।',
      hint: 'Decode from "my father\'s..." backwards.',
      hintHi: '"मेरे पिता की..." से पीछे की ओर रिश्ता जोड़ते हुए हल करें।',
      trick:
          '⚡ Trick: Always replace "my father\'s only wife" with "my mother" immediately.',
      trickHi:
          '⚡ ट्रिक: "पिता की इकलौती पत्नी" को तुरंत "मेरी माँ" से बदल दें।',
      category: ReasoningCategory.bloodRelations,
      difficulty: diff,
      examType: exam,
    );
  }

  static ReasoningQuestion _genDirection(
      Random rng, ReasoningDifficulty diff, ReasoningExamType exam, int idx) {
    final north = 5 + (idx % 6) * 3;
    final east = 4 + (idx % 5) * 4;
    final south = north;
    final opts = _buildNumericOptions(east, rng);
    return ReasoningQuestion(
      id: 'gen_ds_${diff.name}_$idx',
      question:
          'A person walks $north m North, turns right and walks $east m, then turns right and walks $south m. How far is the person from the starting point?',
      questionHi:
          'एक व्यक्ति $north मीटर उत्तर चलता है, फिर दाएँ मुड़कर $east मीटर चलता है और फिर दाएँ मुड़कर $south मीटर चलता है। वह प्रारंभिक बिंदु से कितनी दूरी पर है?',
      options: opts.map((e) => '$e m').toList(),
      optionsHi: opts.map((e) => '$e मी.').toList(),
      correctIndex: opts.indexOf(east),
      explanation:
          'North ($north m) and South ($south m) cancel out. Net distance = $east m East.',
      explanationHi:
          'उत्तर ($north मी.) और दक्षिण ($south मी.) आपस में कट जाते हैं। शुद्ध दूरी = $east मी. पूर्व।',
      hint: 'Opposite directions (North & South) cancel each other.',
      hintHi: 'विपरीत दिशाएँ (उत्तर और दक्षिण) आपस में घट जाती हैं।',
      trick: '⚡ Trick: N−S and E−W cancel directly; distance = √(Δx² + Δy²).',
      trickHi:
          '⚡ ट्रिक: उत्तर-दक्षिण और पूर्व-पश्चिम को अलग-अलग घटाएँ; परिणामी दूरी = √(Δx² + Δy²)।',
      category: ReasoningCategory.directionSense,
      difficulty: diff,
      examType: exam,
    );
  }

  static ReasoningQuestion _genSeating(
      Random rng, ReasoningDifficulty diff, ReasoningExamType exam, int idx) {
    const groups = [
      ['A', 'B', 'C', 'D', 'E'],
      ['P', 'Q', 'R', 'S', 'T'],
      ['M', 'N', 'O', 'P', 'Q'],
      ['K', 'L', 'M', 'N', 'O'],
    ];
    final g = groups[idx % groups.length];
    final opts = [g[0], g[1], g[2], g[3]];
    return ReasoningQuestion(
      id: 'gen_sa_${diff.name}_$idx',
      question:
          '5 friends ${g.join(", ")} sit in a row facing North. ${g[2]} is in the middle. ${g[1]} is immediate left of ${g[2]}, and ${g[4]} is at the extreme right. ${g[3]} sits between ${g[2]} and ${g[4]}. Who is at the extreme left?',
      questionHi:
          '5 मित्र ${g.join(", ")} एक पंक्ति में उत्तर की ओर मुख करके बैठे हैं। ${g[2]} बीच में है। ${g[1]}, ${g[2]} के ठीक बाएँ है और ${g[4]} सबसे दाएँ छोर पर है। ${g[3]}, ${g[2]} और ${g[4]} के बीच बैठा है। सबसे बाएँ छोर पर कौन है?',
      options: opts,
      optionsHi: opts,
      correctIndex: 0,
      explanation:
          'Order from left to right: ${g.join(" - ")}. So ${g[0]} is at the extreme left.',
      explanationHi:
          'बाएँ से दाएँ क्रम: ${g.join(" - ")}। अतः ${g[0]} सबसे बाएँ छोर पर बैठा है।',
      hint:
          'Fix the middle person (${g[2]}) at seat 3 and ${g[4]} at seat 5 first.',
      hintHi:
          'पहले बीच वाले व्यक्ति (${g[2]}) को 3रे और ${g[4]} को 5वें स्थान पर रखें।',
      trick:
          '⚡ Trick: For North-facing rows, Left is your left and Right is your right.',
      trickHi:
          '⚡ ट्रिक: उत्तर की ओर मुख होने पर आपका बायाँ ही पंक्ति का बायाँ होता है।',
      category: ReasoningCategory.seatingArrangement,
      difficulty: diff,
      examType: exam,
      visualType: 'seating',
      visualData: {'shape': 'linear', 'seats': g, 'facing': 'North'},
    );
  }

  static ReasoningQuestion _genRanking(
      Random rng, ReasoningDifficulty diff, ReasoningExamType exam, int idx) {
    final total = 30 + (idx % 10) * 3;
    final left = 8 + (idx % 12);
    final right = total - left + 1;
    final opts = _buildNumericOptions(right, rng);
    return ReasoningQuestion(
      id: 'gen_ro_${diff.name}_$idx',
      question:
          'In a class of $total students, Ankit ranks ${left}th from the top. What is his rank from the bottom?',
      questionHi:
          '$total छात्रों की एक कक्षा में अंकित का ऊपर से स्थान $leftवां है। नीचे से उसका स्थान क्या होगा?',
      options: opts.map((e) => '${e}th').toList(),
      optionsHi: opts.map((e) => '$e वां').toList(),
      correctIndex: opts.indexOf(right),
      explanation:
          'Rank from bottom = Total ($total) − Top ($left) + 1 = $right.',
      explanationHi:
          'नीचे से स्थान = कुल ($total) − ऊपर से स्थान ($left) + 1 = $right वां।',
      hint: 'Don\'t forget to add +1 after subtracting.',
      hintHi: 'घटाने के बाद +1 जोड़ना न भूलें।',
      trick:
          '⚡ Trick: Bottom = Total − Top + 1 (and Total = Left + Right − 1).',
      trickHi: '⚡ ट्रिक: नीचे से स्थान = कुल − ऊपर से + 1।',
      category: ReasoningCategory.rankingOrder,
      difficulty: diff,
      examType: exam,
    );
  }

  static ReasoningQuestion _genAnalogy(
      Random rng, ReasoningDifficulty diff, ReasoningExamType exam, int idx) {
    final n = 3 + (idx % 12);
    final sq = n * n;
    final m = n + 2;
    final ans = m * m;
    final opts = _buildNumericOptions(ans, rng);
    final optsStr = opts.map((e) => '$e').toList();
    return ReasoningQuestion(
      id: 'gen_an_${diff.name}_$idx',
      question: '$n : $sq :: $m : ?',
      questionHi: '$n : $sq :: $m : ? (समान संबंध वाली संख्या चुनें)',
      options: optsStr,
      optionsHi: optsStr,
      correctIndex: opts.indexOf(ans),
      explanation:
          'The second number is the square of the first ($n² = $sq). So $m² = $ans.',
      explanationHi:
          'दूसरी संख्या पहली का वर्ग है ($n² = $sq)। अतः $m² = $ans।',
      hint: 'Check squares or cubes of the first number.',
      hintHi: 'पहली संख्या का वर्ग या घन जाँचें।',
      trick:
          '⚡ Trick: Always check Square (n²), Cube (n³), and n²±n first in number analogies.',
      trickHi:
          '⚡ ट्रिक: संख्या सादृश्यता में सबसे पहले वर्ग (n²) और घन (n³) जाँचें।',
      category: ReasoningCategory.analogy,
      difficulty: diff,
      examType: exam,
    );
  }

  static ReasoningQuestion _genClassification(
      Random rng, ReasoningDifficulty diff, ReasoningExamType exam, int idx) {
    final base = 4 + (idx % 8);
    final a = base * base;
    final b = (base + 1) * (base + 1);
    final c = (base + 2) * (base + 2);
    final odd = (base + 3) * (base + 3) + 3;
    final opts = ['$a', '$b', '$c', '$odd']..shuffle(rng);
    return ReasoningQuestion(
      id: 'gen_cl_${diff.name}_$idx',
      question: 'Find the odd number out from the given options:',
      questionHi: 'दिए गए विकल्पों में से विषम (भिन्न) संख्या चुनें:',
      options: opts,
      optionsHi: opts,
      correctIndex: opts.indexOf('$odd'),
      explanation:
          '$a, $b, $c are perfect squares, whereas $odd is not a perfect square.',
      explanationHi:
          '$a, $b, $c पूर्ण वर्ग संख्याएँ हैं, जबकि $odd पूर्ण वर्ग नहीं है।',
      hint: 'Test which numbers are perfect squares.',
      hintHi: 'जाँचें कि कौन सी संख्याएँ पूर्ण वर्ग हैं।',
      trick:
          '⚡ Trick: Check Squares/Cubes, Prime numbers, and Digit-Sum in Odd One Out.',
      trickHi:
          '⚡ ट्रिक: वर्गीकरण में वर्ग/घन, अभाज्य संख्या व अंकों का योग जाँचें।',
      category: ReasoningCategory.classification,
      difficulty: diff,
      examType: exam,
    );
  }

  static ReasoningQuestion _genClockCalendar(
      Random rng, ReasoningDifficulty diff, ReasoningExamType exam, int idx) {
    final hour = 1 + (idx % 11);
    final min = ((idx % 4) + 1) * 10;
    final rawAngle = (30 * hour - 5.5 * min).abs();
    final angle = rawAngle > 180 ? 360 - rawAngle : rawAngle;
    final ansStr = angle == angle.roundToDouble()
        ? '${angle.toInt()}°'
        : '${angle.toStringAsFixed(1)}°';
    final opts = <String>{
      ansStr,
      '${(angle + 15).toInt()}°',
      '${(angle + 30).toInt()}°',
      '${(angle - 10).abs().toInt()}°'
    }.toList();
    while (opts.length < 4) {
      opts.add('${(opts.length * 25)}°');
    }
    opts.shuffle(rng);
    return ReasoningQuestion(
      id: 'gen_cc_${diff.name}_$idx',
      question:
          'Find the smaller angle between the hour and minute hands of a clock at $hour:$min.',
      questionHi:
          'घड़ी में $hour:$min बजे घंटे और मिनट की सुइयों के बीच का छोटा कोण क्या होगा?',
      options: opts,
      optionsHi: opts,
      correctIndex: opts.indexOf(ansStr),
      explanation: 'Angle = |30H − 5.5M| = |30($hour) − 5.5($min)| = $ansStr.',
      explanationHi: 'कोण = |30H − 5.5M| = |30($hour) − 5.5($min)| = $ansStr।',
      hint: 'Use the formula |30H − (11/2)M|.',
      hintHi: 'सूत्र |30H − 5.5M| का उपयोग करें।',
      trick: '⚡ Trick: Angle = |30H − 5.5M|. If > 180°, subtract from 360°.',
      trickHi:
          '⚡ ट्रिक: कोण = |30H − 5.5M|। यदि 180° से अधिक हो तो 360° से घटाएँ।',
      category: ReasoningCategory.clockCalendar,
      difficulty: diff,
      examType: exam,
    );
  }

  static ReasoningQuestion _genDiceCube(
      Random rng, ReasoningDifficulty diff, ReasoningExamType exam, int idx) {
    final common = 1 + (idx % 6);
    final others = [1, 2, 3, 4, 5, 6]..remove(common);
    final opp = others.last;
    final opts = [opp, others[0], others[1], others[2]]..shuffle(rng);
    final optsStr = opts.map((e) => '$e').toList();
    return ReasoningQuestion(
      id: 'gen_dc_${diff.name}_$idx',
      question:
          'Two positions of a standard dice show ($common, ${others[0]}, ${others[1]}) and ($common, ${others[2]}, ${others[3]}). Which face is opposite to $common?',
      questionHi:
          'एक पासे की दो स्थितियाँ ($common, ${others[0]}, ${others[1]}) और ($common, ${others[2]}, ${others[3]}) दिखाई गई हैं। $common के विपरीत फलक पर कौन सा अंक होगा?',
      options: optsStr,
      optionsHi: optsStr,
      correctIndex: opts.indexOf(opp),
      explanation:
          '$common is adjacent to ${others[0]}, ${others[1]}, ${others[2]}, ${others[3]}. Hence $opp must be opposite to $common.',
      explanationHi:
          '$common के संलग्न (पड़ोसी) अंक ${others[0]}, ${others[1]}, ${others[2]}, ${others[3]} हैं। अतः $opp निश्चित रूप से $common के विपरीत होगा।',
      hint: 'Adjacent faces can never be opposite.',
      hintHi: 'संलग्न फलक कभी एक-दूसरे के विपरीत नहीं हो सकते।',
      trick:
          '⚡ Trick: If 1 face is common & 4 others are shown, the hidden 6th face is ALWAYS opposite.',
      trickHi:
          '⚡ ट्रिक: यदि 1 अंक उभयनिष्ठ हो और 4 अन्य अंक दिख रहे हों, तो छिपा हुआ 6ठा अंक विपरीत होता है।',
      category: ReasoningCategory.diceCube,
      difficulty: diff,
      examType: exam,
      visualType: 'dice',
      visualData: {
        'faces': [common, others[0], others[1]]
      },
    );
  }

  static ReasoningQuestion _genMirrorWater(
    Random rng,
    ReasoningDifficulty diff,
    ReasoningExamType exam,
    int idx, {
    required bool isWater,
  }) {
    const codes = ['AB3', 'F7K', 'M9P', 'R4T', 'G2X', 'Z8L', 'Q5N', 'H6J'];
    final code = codes[idx % codes.length];
    final rev = code.split('').reversed.join();
    final ans =
        isWater ? '$code (Top-Bottom flipped)' : '$rev (Left-Right flipped)';
    final ansHi =
        isWater ? '$code (ऊपर-नीचे पलटा हुआ)' : '$rev (बाएँ-दाएँ पलटा हुआ)';
    final optsEn = isWater
        ? [
            ans,
            '$rev (Left-Right flipped)',
            '$code (Unchanged)',
            '$rev (Rotated 90°)'
          ]
        : [
            ans,
            '$code (Top-Bottom flipped)',
            '$code (Unchanged)',
            '$rev (Rotated 180°)'
          ];
    final optsHiAll = isWater
        ? [
            ansHi,
            '$rev (बाएँ-दाएँ पलटा हुआ)',
            '$code (अपरिवर्तित)',
            '$rev (90° घूर्णित)'
          ]
        : [
            ansHi,
            '$code (ऊपर-नीचे पलटा हुआ)',
            '$code (अपरिवर्तित)',
            '$rev (180° घूर्णित)'
          ];
    final order = [0, 1, 2, 3]..shuffle(rng);
    final opts = order.map((k) => optsEn[k]).toList();
    final optsHi = order.map((k) => optsHiAll[k]).toList();
    return ReasoningQuestion(
      id: 'gen_${isWater ? "wi" : "mi"}_${diff.name}_$idx',
      question: isWater
          ? 'Which option correctly describes the Water Image of "$code"?'
          : 'If a vertical mirror is placed to the right of "$code", what will its Mirror Image look like?',
      questionHi: isWater
          ? '"$code" के जल प्रतिबिंब (Water Image) का सही वर्णन कौन सा है?'
          : 'यदि "$code" के दाएँ एक ऊर्ध्वाधर दर्पण रखा जाए, तो उसका दर्पण प्रतिबिंब कैसा होगा?',
      options: opts,
      optionsHi: optsHi,
      correctIndex: opts.indexOf(ans),
      explanation: isWater
          ? 'Water reflection flips Top & Bottom while keeping Left & Right in the same order ($code).'
          : 'Mirror reflection reverses Left & Right order ("$code" becomes "$rev" with each letter flipped laterally).',
      explanationHi: isWater
          ? 'जल प्रतिबिंब में ऊपर और नीचे पलट जाते हैं जबकि बाएँ-दाएँ का क्रम वही ($code) रहता है।'
          : 'दर्पण प्रतिबिंब में बाएँ-दाएँ क्रम उलट जाता है ("$code" का "$rev" बनता है और अक्षर पार्श्व रूप से पलटते हैं)।',
      hint: isWater
          ? 'Water flips vertically (top ↔ bottom).'
          : 'Mirror flips horizontally (left ↔ right).',
      hintHi: isWater
          ? 'जल में प्रतिबिंब ऊपर ↔ नीचे पलटता है।'
          : 'दर्पण में प्रतिबिंब बाएँ ↔ दाएँ पलटता है।',
      trick: isWater
          ? '⚡ Trick: Water Image = Top ↔ Bottom swap, Left-Right order stays SAME.'
          : '⚡ Trick: Mirror Image = Left ↔ Right reverse; last character comes first.',
      trickHi: isWater
          ? '⚡ ट्रिक: जल प्रतिबिंब = ऊपर ↔ नीचे बदलाव, बाएँ-दाएँ क्रम समान।'
          : '⚡ ट्रिक: दर्पण प्रतिबिंब = बाएँ ↔ दाएँ उलटफेर, अंतिम अक्षर पहले आता है।',
      category: isWater
          ? ReasoningCategory.waterImage
          : ReasoningCategory.mirrorImage,
      difficulty: diff,
      examType: exam,
      visualType: isWater ? 'water' : 'mirror',
      visualData: {'text': code},
    );
  }

  static ReasoningQuestion _genPaperFolding(
      Random rng, ReasoningDifficulty diff, ReasoningExamType exam, int idx) {
    final folds = 1 + (idx % 3);
    final punches = 1 + (idx % 2);
    final holes = (1 << folds) * punches;
    final opts = _buildNumericOptions(holes, rng);
    final optsStr = opts.map((e) => '$e').toList();
    return ReasoningQuestion(
      id: 'gen_pf_${diff.name}_$idx',
      question:
          'A square sheet is folded in half $folds time(s) and $punches hole(s) are punched away from the edges. How many holes appear when unfolded?',
      questionHi:
          'एक वर्गाकार कागज को आधे हिस्से में $folds बार मोड़ा जाता है और किनारों से दूर $punches छेद किए जाते हैं। खोलने पर कुल कितने छेद दिखाई देंगे?',
      options: optsStr,
      optionsHi: optsStr,
      correctIndex: opts.indexOf(holes),
      explanation:
          '$folds fold(s) create 2^$folds = ${1 << folds} layers. $punches punch × ${1 << folds} = $holes holes.',
      explanationHi:
          '$folds बार मोड़ने पर 2^$folds = ${1 << folds} परतें बनती हैं। $punches छेद × ${1 << folds} = $holes छेद।',
      hint: 'Each fold doubles the number of layers.',
      hintHi: 'प्रत्येक मोड़ पर कागज की परतें दोगुनी हो जाती हैं।',
      trick: '⚡ Trick: Total Holes = (2 ^ number of folds) × punches.',
      trickHi: '⚡ ट्रिक: कुल छेद = (2 ^ मोड़ों की संख्या) × किए गए छेद।',
      category: ReasoningCategory.paperFolding,
      difficulty: diff,
      examType: exam,
      visualType: 'paper',
      visualData: {'holes': holes.clamp(1, 4)},
    );
  }

  static ReasoningQuestion _genFigureCounting(
      Random rng, ReasoningDifficulty diff, ReasoningExamType exam, int idx) {
    final seg = 2 + (idx % 5);
    final ans = (seg * (seg + 1)) ~/ 2;
    final opts = _buildNumericOptions(ans, rng);
    final optsStr = opts.map((e) => '$e').toList();
    return ReasoningQuestion(
      id: 'gen_fc_${diff.name}_$idx',
      question:
          'A triangle is divided into $seg base segments by lines drawn from the top vertex. How many total triangles are formed?',
      questionHi:
          'एक त्रिभुज के शीर्ष से आधार पर रेखाएँ खींचकर उसे $seg आधार भागों में बाँटा गया है। कुल कितने त्रिभुज बनेंगे?',
      options: optsStr,
      optionsHi: optsStr,
      correctIndex: opts.indexOf(ans),
      explanation:
          'Sum of segments = 1 + 2 + ... + $seg = $seg(${seg + 1})/2 = $ans triangles.',
      explanationHi:
          'सभी भागों का योग = 1 + 2 + ... + $seg = $seg(${seg + 1})/2 = $ans त्रिभुज।',
      hint: 'Number the base parts 1, 2, ..., $seg and add them.',
      hintHi: 'आधार के भागों पर 1, 2, ..., $seg लिखकर उन्हें जोड़ दें।',
      trick:
          '⚡ Trick: Triangles from 1 vertex = n(n + 1) / 2 where n = base parts.',
      trickHi:
          '⚡ ट्रिक: कुल त्रिभुज = n(n + 1) / 2 (जहाँ n = आधार के भागों की संख्या)।',
      category: ReasoningCategory.figureCounting,
      difficulty: diff,
      examType: exam,
      visualType: 'figure',
      visualData: {'segments': seg},
    );
  }

  static ReasoningQuestion _genLogicalPuzzle(
      Random rng, ReasoningDifficulty diff, ReasoningExamType exam, int idx) {
    final step = 2 + (idx % 5);
    final a = 10 + idx;
    final b = a + step;
    final c = b + step;
    final opts = ['C', 'A', 'B', 'Cannot be determined'];
    final optsHi = ['C', 'A', 'B', 'तय नहीं किया जा सकता'];
    return ReasoningQuestion(
      id: 'gen_lp_${diff.name}_$idx',
      question:
          'A, B, and C have $a, $b, and $c books (not necessarily in order). B has more books than A, and C has more books than B. Who has the most books ($c)?',
      questionHi:
          'A, B और C के पास $a, $b और $c किताबें हैं (इसी क्रम में आवश्यक नहीं)। B के पास A से अधिक और C के पास B से अधिक किताबें हैं। सबसे अधिक किताबें ($c) किसके पास हैं?',
      options: opts,
      optionsHi: optsHi,
      correctIndex: 0,
      explanation: 'From C > B > A, C has the maximum ($c books).',
      explanationHi:
          'क्रम C > B > A के अनुसार सबसे अधिक ($c किताबें) C के पास हैं।',
      hint: 'Chain the inequalities: C > B and B > A.',
      hintHi: 'असमानताओं को क्रम में जोड़ें: C > B और B > A।',
      trick:
          '⚡ Trick: Write > arrows on one line: C > B > A, then read the leftmost.',
      trickHi:
          '⚡ ट्रिक: एक पंक्ति में क्रम लिखें: C > B > A, फिर सबसे बाईं ओर वाला नाम चुनें।',
      category: ReasoningCategory.logicalPuzzles,
      difficulty: diff,
      examType: exam,
    );
  }

  // ==================== CURATED BANK ACROSS ALL 20 CATEGORIES ====================
  static const List<ReasoningQuestion> _curatedQuestions = [
    // 1. SYLLOGISM (with interactive Venn diagram visualData)
    ReasoningQuestion(
      id: 'syl_1',
      question:
          'Statements:\n1. All Cats are Dogs.\n2. All Dogs are Lions.\n\nConclusions:\nI. All Cats are Lions.\nII. Some Lions are Cats.',
      questionHi:
          'कथन:\n1. सभी बिल्लियाँ कुत्ते हैं।\n2. सभी कुत्ते शेर हैं।\n\nनिष्कर्ष:\nI. सभी बिल्लियाँ शेर हैं।\nII. कुछ शेर बिल्लियाँ हैं।',
      options: [
        'Only Conclusion I follows',
        'Only Conclusion II follows',
        'Both I and II follow',
        'Neither I nor II follows',
      ],
      optionsHi: [
        'केवल निष्कर्ष I निकलता है',
        'केवल निष्कर्ष II निकलता है',
        'निष्कर्ष I और II दोनों निकलते हैं',
        'न तो I और न ही II निकलता है',
      ],
      correctIndex: 2,
      explanation:
          'Since Cats ⊂ Dogs ⊂ Lions, all Cats are Lions (I follows) and therefore some Lions are Cats (II follows).',
      explanationHi:
          'चूँकि बिल्लियाँ ⊂ कुत्ते ⊂ शेर हैं, अतः सभी बिल्लियाँ शेर हैं (I सत्य) और कुछ शेर बिल्लियाँ हैं (II सत्य)।',
      hint: 'Draw concentric circles: Cats inside Dogs, Dogs inside Lions.',
      hintHi: 'संकेंद्रित वृत्त बनाएँ: बिल्लियाँ < कुत्ते < शेर।',
      category: ReasoningCategory.syllogism,
      difficulty: ReasoningDifficulty.easy,
      examType: ReasoningExamType.ssc,
      visualType: 'syllogism',
      visualData: {
        'mode': 'nested3',
        'labels': ['Cats', 'Dogs', 'Lions'],
      },
    ),
    ReasoningQuestion(
      id: 'syl_2',
      question:
          'Statements:\n1. Some Pens are Books.\n2. No Book is a Pencil.\n\nConclusions:\nI. Some Pens are not Pencils.\nII. All Pencils are Pens.',
      questionHi:
          'कथन:\n1. कुछ कलम पुस्तकें हैं।\n2. कोई पुस्तक पेंसिल नहीं है।\n\nनिष्कर्ष:\nI. कुछ कलम पेंसिल नहीं हैं।\nII. सभी पेंसिल कलम हैं।',
      options: [
        'Only Conclusion I follows',
        'Only Conclusion II follows',
        'Both I and II follow',
        'Neither I nor II follows',
      ],
      optionsHi: [
        'केवल निष्कर्ष I निकलता है',
        'केवल निष्कर्ष II निकलता है',
        'निष्कर्ष I और II दोनों निकलते हैं',
        'न तो I और न ही II निकलता है',
      ],
      correctIndex: 0,
      explanation:
          'The part of Pens that overlaps with Books can never be Pencils (since No Book is Pencil). Thus Some Pens are not Pencils.',
      explanationHi:
          'कलम का वह हिस्सा जो पुस्तकों से जुड़ा है, कभी पेंसिल नहीं हो सकता। अतः केवल निष्कर्ष I सत्य है।',
      hint: 'Focus on the overlapping region between Pens and Books.',
      hintHi: 'कलम और पुस्तकों के साझा क्षेत्र पर ध्यान दें।',
      category: ReasoningCategory.syllogism,
      difficulty: ReasoningDifficulty.medium,
      examType: ReasoningExamType.banking,
      visualType: 'syllogism',
      visualData: {
        'mode': 'overlap_disjoint',
        'labels': ['Pens', 'Books', 'Pencils'],
      },
    ),
    ReasoningQuestion(
      id: 'syl_3',
      question:
          'Statements:\n1. Some Apples are Mangoes.\n2. Some Mangoes are Grapes.\n\nConclusions:\nI. All Apples being Grapes is a possibility.\nII. Some Apples are Grapes.',
      questionHi:
          'कथन:\n1. कुछ सेब आम हैं।\n2. कुछ आम अंगूर हैं।\n\nनिष्कर्ष:\nI. सभी सेबों के अंगूर होने की एक संभावना है।\nII. कुछ सेब अंगूर हैं।',
      options: [
        'Only Conclusion I follows',
        'Only Conclusion II follows',
        'Either I or II follows',
        'Both I and II follow',
      ],
      optionsHi: [
        'केवल निष्कर्ष I निकलता है',
        'केवल निष्कर्ष II निकलता है',
        'या तो I या II निकलता है',
        'निष्कर्ष I और II दोनों निकलते हैं',
      ],
      correctIndex: 0,
      explanation:
          'There is no direct negative relation between Apples and Grapes, so "All Apples being Grapes" is a valid possibility (I follows). Definite overlap (II) does not necessarily follow.',
      explanationHi:
          'सेब और अंगूर के बीच कोई नकारात्मक कथन नहीं है, इसलिए संभावना (I) सही है जबकि निश्चित निष्कर्ष (II) तय नहीं है।',
      hint: 'Possibility conclusions follow when no contradiction exists.',
      hintHi: 'जब कोई सीधा विरोध न हो तो संभावना वाले निष्कर्ष सत्य होते हैं।',
      category: ReasoningCategory.syllogism,
      difficulty: ReasoningDifficulty.hard,
      examType: ReasoningExamType.banking,
      visualType: 'syllogism',
      visualData: {
        'mode': 'chain_some',
        'labels': ['Apples', 'Mangoes', 'Grapes'],
      },
    ),
    ReasoningQuestion(
      id: 'syl_4',
      question:
          'Statements:\n1. No River is a Sea.\n2. Some Seas are Oceans.\n3. All Oceans are Lakes.\n\nConclusions:\nI. Some Lakes are not Rivers.\nII. No River is an Ocean.',
      questionHi:
          'कथन:\n1. कोई नदी समुद्र नहीं है।\n2. कुछ समुद्र महासागर हैं।\n3. सभी महासागर झीलें हैं।\n\nनिष्कर्ष:\nI. कुछ झीलें नदियाँ नहीं हैं।\nII. कोई नदी महासागर नहीं है।',
      options: [
        'Only Conclusion I follows',
        'Only Conclusion II follows',
        'Both I and II follow',
        'Neither I nor II follows',
      ],
      optionsHi: [
        'केवल निष्कर्ष I निकलता है',
        'केवल निष्कर्ष II निकलता है',
        'निष्कर्ष I और II दोनों निकलते हैं',
        'न तो I और न ही II निकलता है',
      ],
      correctIndex: 0,
      explanation:
          'Some Seas are Oceans and all Oceans are Lakes => Some Lakes are Seas, which cannot be Rivers. Thus Some Lakes are not Rivers (I follows).',
      explanationHi:
          'कुछ समुद्र महासागर हैं और सभी महासागर झीलें हैं, अतः झीलों का वह भाग जो समुद्र है कभी नदी नहीं होगा। इसलिए निष्कर्ष I सत्य है।',
      hint: 'Trace the Seas ∩ Oceans part inside Lakes.',
      hintHi: 'समुद्र और महासागर के उभयनिष्ठ भाग को झीलों के अंदर देखें।',
      category: ReasoningCategory.syllogism,
      difficulty: ReasoningDifficulty.expert,
      examType: ReasoningExamType.upsc,
      visualType: 'syllogism',
      visualData: {
        'mode': 'overlap_disjoint',
        'labels': ['Lakes', 'Seas', 'Rivers'],
      },
    ),

    // 2. VENN DIAGRAM (2, 3, 4-circle interactive)
    ReasoningQuestion(
      id: 'venn_1',
      question:
          'Which Venn diagram best represents the relationship among:\n"Doctors, Surgeons, Mothers"',
      questionHi:
          '"डॉक्टर, सर्जन, माताएँ" के बीच सबसे सही वेन आरेख कौन दर्शाता है?',
      options: [
        'Surgeons inside Doctors; Mothers intersecting both',
        'Three completely separate circles',
        'All three concentric circles',
        'Mothers inside Surgeons; Doctors separate',
      ],
      optionsHi: [
        'सर्जन, डॉक्टर के भीतर; माताएँ दोनों को प्रतिच्छेद करती हुई',
        'तीन पूर्णतः अलग-अलग वृत्त',
        'तीनों एक के अंदर एक संकेंद्रित वृत्त',
        'माताएँ सर्जन के अंदर; डॉक्टर अलग',
      ],
      correctIndex: 0,
      explanation:
          'All Surgeons are Doctors (Surgeons ⊂ Doctors), while some Mothers can be Doctors and some can be Surgeons.',
      explanationHi:
          'सभी सर्जन डॉक्टर होते हैं, जबकि कुछ माताएँ डॉक्टर और सर्जन दोनों हो सकती हैं।',
      hint:
          'Every surgeon is a doctor, and mothers can belong to either group.',
      hintHi:
          'प्रत्येक सर्जन डॉक्टर है और माताएँ दोनों वर्गों में हो सकती हैं।',
      category: ReasoningCategory.vennDiagram,
      difficulty: ReasoningDifficulty.easy,
      examType: ReasoningExamType.ssc,
      visualType: 'venn',
      visualData: {
        'circles': 3,
        'labels': ['Doctors', 'Surgeons', 'Mothers'],
        'layout': 'nested_intersect',
      },
    ),
    ReasoningQuestion(
      id: 'venn_2',
      question:
          'In a 2-circle Venn diagram of 50 students: 30 like Math, 25 like Science, and 10 like both. How many like ONLY Math?',
      questionHi:
          '50 छात्रों के वेन आरेख में 30 को गणित, 25 को विज्ञान और 10 को दोनों पसंद हैं। केवल गणित पसंद करने वाले कितने हैं?',
      options: ['15', '20', '25', '30'],
      optionsHi: ['15', '20', '25', '30'],
      correctIndex: 1,
      explanation: 'Only Math = Total Math − Both = 30 − 10 = 20 students.',
      explanationHi: 'केवल गणित = 30 − 10 = 20 छात्र।',
      hint: 'Subtract the intersection (both) from the Math circle.',
      hintHi: 'गणित के कुल छात्रों में से दोनों विषय वाले छात्र घटाएँ।',
      category: ReasoningCategory.vennDiagram,
      difficulty: ReasoningDifficulty.medium,
      examType: ReasoningExamType.railway,
      visualType: 'venn',
      visualData: {
        'circles': 2,
        'labels': ['Math (30)', 'Science (25)'],
        'both': '10',
      },
    ),
    ReasoningQuestion(
      id: 'venn_3',
      question:
          'Which relationship fits a 4-circle Venn diagram where one outer set contains two disjoint sets, and a fourth set intersects both?',
      questionHi:
          'निम्न में से कौन सा समूह ऐसे 4-वृत्त वेन आरेख को दर्शाता है जहाँ एक बड़े वर्ग में दो अलग उप-वर्ग हों और चौथा दोनों को काटे?',
      options: [
        'Vehicles, Cars, Bikes, Electric-Powered',
        'Fruits, Apples, Bananas, Tables',
        'Asia, India, Delhi, Mumbai',
        'Metals, Iron, Gold, Silver',
      ],
      optionsHi: [
        'वाहन, कार, बाइक, इलेक्ट्रिक-चालित',
        'फल, सेब, केला, मेज',
        'एशिया, भारत, दिल्ली, मुंबई',
        'धातुएँ, लोहा, सोना, चाँदी',
      ],
      correctIndex: 0,
      explanation:
          'Cars and Bikes are disjoint subsets inside Vehicles, while Electric-Powered intersects both Cars and Bikes.',
      explanationHi:
          'कार और बाइक दोनों "वाहन" के भीतर अलग समूह हैं और "इलेक्ट्रिक" दोनों से प्रतिच्छेद करता है।',
      hint:
          'Look for 1 parent category, 2 distinct types, and 1 shared attribute.',
      hintHi: '1 मुख्य श्रेणी, 2 अलग प्रकार और 1 साझा विशेषता खोजें।',
      category: ReasoningCategory.vennDiagram,
      difficulty: ReasoningDifficulty.hard,
      examType: ReasoningExamType.upsc,
      visualType: 'venn',
      visualData: {
        'circles': 4,
        'labels': ['Vehicles', 'Cars', 'Bikes', 'Electric'],
        'layout': 'four_set',
      },
    ),

    // 6. BLOOD RELATIONS
    ReasoningQuestion(
      id: 'br_1',
      question:
          'Pointing to a photograph, Amit said, "He is the son of the only son of my grandfather." How is the person in the photograph related to Amit?',
      questionHi:
          'एक तस्वीर की ओर इशारा करते हुए अमित ने कहा, "वह मेरे दादाजी के इकलौते बेटे का बेटा है।" तस्वीर वाला व्यक्ति अमित से कैसे संबंधित है?',
      options: ['Brother or Amit himself', 'Uncle', 'Cousin', 'Father'],
      optionsHi: ['भाई या स्वयं अमित', 'चाचा/ताऊ', 'चचेरा भाई', 'पिता'],
      correctIndex: 0,
      explanation:
          'Only son of Amit\'s grandfather = Amit\'s father. Son of Amit\'s father = Amit\'s brother or Amit himself.',
      explanationHi:
          'दादाजी का इकलौता बेटा = अमित के पिता। पिता का बेटा = अमित का भाई या स्वयं अमित।',
      hint:
          'Break it from the end: "only son of my grandfather" is Amit\'s father.',
      hintHi: 'अंत से शुरू करें: "दादाजी का इकलौता बेटा" = पिता।',
      category: ReasoningCategory.bloodRelations,
      difficulty: ReasoningDifficulty.easy,
      examType: ReasoningExamType.ssc,
    ),
    ReasoningQuestion(
      id: 'br_2',
      question:
          'A + B means A is the mother of B; A − B means A is the brother of B; A × B means A is the father of B. What does P × Q + R mean?',
      questionHi:
          'A + B का अर्थ है A, B की माता है; A − B का अर्थ है A, B का भाई है; A × B का अर्थ है A, B का पिता है। P × Q + R का क्या अर्थ है?',
      options: [
        'P is the grandfather of R',
        'P is the father of R',
        'P is the uncle of R',
        'R is the brother of P',
      ],
      optionsHi: [
        'P, R के नाना हैं',
        'P, R के पिता हैं',
        'P, R के मामा हैं',
        'R, P का भाई है',
      ],
      correctIndex: 0,
      explanation:
          'P × Q => P is father of Q; Q + R => Q is mother of R. So P is maternal grandfather of R.',
      explanationHi:
          'P × Q से P, Q का पिता है और Q + R से Q, R की माता है। अतः P, R के नाना हैं।',
      hint: 'Draw a 3-generation vertical family tree.',
      hintHi: '3 पीढ़ियों का ऊर्ध्वाधर पारिवारिक वृक्ष बनाएँ।',
      category: ReasoningCategory.bloodRelations,
      difficulty: ReasoningDifficulty.medium,
      examType: ReasoningExamType.banking,
    ),

    // 7. DIRECTION SENSE
    ReasoningQuestion(
      id: 'ds_1',
      question:
          'Ravi walks 10 m North, turns right and walks 15 m, then turns right and walks 10 m. How far and in which direction is he from his starting point?',
      questionHi:
          'रवि 10 मी. उत्तर चलता है, दाएँ मुड़कर 15 मी. चलता है, फिर दाएँ मुड़कर 10 मी. चलता है। वह शुरुआती बिंदु से किस दिशा और कितनी दूरी पर है?',
      options: ['15 m East', '15 m West', '10 m North', '25 m East'],
      optionsHi: [
        '15 मी. पूर्व',
        '15 मी. पश्चिम',
        '10 मी. उत्तर',
        '25 मी. पूर्व'
      ],
      correctIndex: 0,
      explanation:
          '10 m North and 10 m South cancel vertically. The 15 m right turn from North goes East.',
      explanationHi:
          '10 मी. उत्तर और 10 मी. दक्षिण कट जाते हैं। उत्तर से दाएँ मुड़ने पर वह 15 मी. पूर्व में होगा।',
      hint: 'Track North-South and East-West displacements separately.',
      hintHi: 'उत्तर-दक्षिण व पूर्व-पश्चिम की दूरियाँ अलग-अलग लिखें।',
      category: ReasoningCategory.directionSense,
      difficulty: ReasoningDifficulty.easy,
      examType: ReasoningExamType.statePolice,
    ),
    ReasoningQuestion(
      id: 'ds_2',
      question:
          'One morning after sunrise, Suresh was standing facing a pole. The shadow of the pole fell exactly to his right. Which direction was he facing?',
      questionHi:
          'एक सुबह सूर्योदय के बाद सुरेश एक खंभे की ओर मुँह करके खड़ा था। खंभे की परछाई ठीक उसके दाईं ओर पड़ रही थी। उसका मुख किस दिशा में था?',
      options: ['South', 'North', 'East', 'West'],
      optionsHi: ['दक्षिण', 'उत्तर', 'पूर्व', 'पश्चिम'],
      correctIndex: 0,
      explanation:
          'In the morning, the sun is in the East, so shadows fall towards the West. Since West is to his right, he is facing South.',
      explanationHi:
          'सुबह सूर्य पूर्व में होता है, अतः परछाई पश्चिम की ओर बनती है। चूँकि पश्चिम उसके दाईं ओर है, उसका मुख दक्षिण की ओर है।',
      hint: 'Morning shadows always point West.',
      hintHi: 'सुबह की परछाई हमेशा पश्चिम दिशा में बनती है।',
      category: ReasoningCategory.directionSense,
      difficulty: ReasoningDifficulty.medium,
      examType: ReasoningExamType.ssc,
    ),

    // 8. SEATING ARRANGEMENT (with visualType: 'seating')
    ReasoningQuestion(
      id: 'sa_1',
      question:
          'Five friends A, B, C, D, E sit in a row facing North. C sits in the middle. A sits to the immediate left of C, and E sits at the extreme right. B is not next to A. Who sits at the extreme left?',
      questionHi:
          'पाँच मित्र A, B, C, D, E उत्तर की ओर मुख करके एक पंक्ति में बैठे हैं। C बीच में है। A, C के ठीक बाएँ और E सबसे दाएँ छोर पर है। B, A के बगल में नहीं है। सबसे बाएँ छोर पर कौन बैठा है?',
      options: ['D', 'B', 'A', 'E'],
      optionsHi: ['D', 'B', 'A', 'E'],
      correctIndex: 0,
      explanation:
          'Positions (Left to Right): D, A, C, B, E. Thus D sits at the extreme left.',
      explanationHi:
          'बाएँ से दाएँ क्रम: D, A, C, B, E। अतः सबसे बाएँ D बैठा है।',
      hint: 'Place C at position 3 and E at position 5 first.',
      hintHi: 'पहले C को तीसरे और E को पाँचवें स्थान पर बैठाएँ।',
      category: ReasoningCategory.seatingArrangement,
      difficulty: ReasoningDifficulty.easy,
      examType: ReasoningExamType.railway,
      visualType: 'seating',
      visualData: {
        'shape': 'linear',
        'seats': ['D', 'A', 'C', 'B', 'E'],
        'facing': 'North',
      },
    ),
    ReasoningQuestion(
      id: 'sa_2',
      question:
          'Six friends P, Q, R, S, T, U sit around a circular table facing the center. P is opposite S. Q is to the immediate right of P. T is opposite Q. Who is to the immediate left of S?',
      questionHi:
          'छह मित्र P, Q, R, S, T, U एक वृत्ताकार मेज के चारों ओर केंद्र की तरफ मुख करके बैठे हैं। P, S के विपरीत है। Q, P के ठीक दाएँ है। T, Q के विपरीत है। S के ठीक बाएँ कौन है?',
      options: ['T', 'R', 'Q', 'U'],
      optionsHi: ['T', 'R', 'Q', 'U'],
      correctIndex: 0,
      explanation:
          'Facing center: Q is immediate right of P, so opposite to Q (T) is immediate left of S (who is opposite P).',
      explanationHi:
          'केंद्र की ओर मुख होने पर P के ठीक दाएँ बैठा Q है, अतः Q के विपरीत T, S के ठीक बाएँ बैठा है।',
      hint: 'Opposite positions mirror left and right when facing center.',
      hintHi: 'केंद्र की ओर मुख होने पर आमने-सामने बायाँ-दायाँ उलट जाता है।',
      category: ReasoningCategory.seatingArrangement,
      difficulty: ReasoningDifficulty.medium,
      examType: ReasoningExamType.banking,
      visualType: 'seating',
      visualData: {
        'shape': 'circular',
        'seats': ['P', 'Q', 'R', 'S', 'T', 'U'],
      },
    ),
    ReasoningQuestion(
      id: 'sa_3',
      question:
          'Four friends A, B, C, D sit at the 4 corners of a square table facing the center. A is diagonally opposite C. B is to the immediate right of A. Who is to the immediate left of C?',
      questionHi:
          'चार मित्र A, B, C, D एक वर्गाकार मेज के चार कोनों पर केंद्र की ओर मुख करके बैठे हैं। A, C के विकर्णतः विपरीत है। B, A के ठीक दाएँ है। C के ठीक बाएँ कौन है?',
      options: ['B', 'D', 'A', 'Cannot be determined'],
      optionsHi: ['B', 'D', 'A', 'तय नहीं किया जा सकता'],
      correctIndex: 0,
      explanation:
          'In a 4-seat square facing center, immediate right of A is the same corner as immediate left of C (diagonally opposite A). Thus B.',
      explanationHi:
          'केंद्र की ओर मुख वाले वर्ग में A के ठीक दायाँ कोना ही C के ठीक बाएँ होता है। अतः उत्तर B है।',
      hint: 'Draw a square and mark clockwise = left, anti-clockwise = right.',
      hintHi: 'एक वर्ग बनाएँ; दक्षिणावर्त = बायाँ और वामावर्त = दायाँ रखें।',
      category: ReasoningCategory.seatingArrangement,
      difficulty: ReasoningDifficulty.hard,
      examType: ReasoningExamType.ssc,
      visualType: 'seating',
      visualData: {
        'shape': 'square',
        'seats': ['A', 'B', 'C', 'D'],
      },
    ),

    // 9. RANKING AND ORDER
    ReasoningQuestion(
      id: 'ro_1',
      question:
          'In a row of 40 students, Rohan is 14th from the left end. What is his rank from the right end?',
      questionHi:
          '40 छात्रों की एक पंक्ति में रोहन बाएँ से 14वें स्थान पर है। दाएँ छोर से उसका स्थान क्या होगा?',
      options: ['27th', '26th', '28th', '25th'],
      optionsHi: ['27वां', '26वां', '28वां', '25वां'],
      correctIndex: 0,
      explanation:
          'Rank from right = Total − Rank from left + 1 = 40 − 14 + 1 = 27th.',
      explanationHi: 'दाएँ से स्थान = कुल (40) − बाएँ से (14) + 1 = 27वां।',
      hint: 'Formula: Right Rank = Total − Left Rank + 1.',
      hintHi: 'सूत्र: दायाँ स्थान = कुल − बायाँ स्थान + 1।',
      category: ReasoningCategory.rankingOrder,
      difficulty: ReasoningDifficulty.easy,
      examType: ReasoningExamType.ctet,
    ),

    // 10. ANALOGY
    ReasoningQuestion(
      id: 'an_1',
      question: 'Thermometer : Temperature :: Hygrometer : ?',
      questionHi: 'थर्मामीटर : तापमान :: हाइग्रोमीटर : ? (समान संबंध चुनें)',
      options: ['Humidity', 'Pressure', 'Wind Speed', 'Rainfall'],
      optionsHi: ['आर्द्रता (Humidity)', 'वायुदाब', 'पवन गति', 'वर्षा'],
      correctIndex: 0,
      explanation:
          'Thermometer measures Temperature; Hygrometer measures Humidity.',
      explanationHi:
          'थर्मामीटर तापमान मापता है, जबकि हाइग्रोमीटर वायु की आर्द्रता (नमी) मापता है।',
      hint: 'Think of the scientific instrument and what it measures.',
      hintHi:
          'वैज्ञानिक यंत्र और उसके द्वारा मापी जाने वाली राशि पर विचार करें।',
      category: ReasoningCategory.analogy,
      difficulty: ReasoningDifficulty.easy,
      examType: ReasoningExamType.ssc,
    ),

    // 11. CLASSIFICATION (ODD ONE OUT)
    ReasoningQuestion(
      id: 'cl_1',
      question: 'Choose the odd one out:',
      questionHi: 'दिए गए विकल्पों में से विषम (असंगत) संख्या चुनें:',
      options: ['121', '144', '169', '195'],
      optionsHi: ['121', '144', '169', '195'],
      correctIndex: 3,
      explanation:
          '121 (11²), 144 (12²), and 169 (13²) are perfect squares, whereas 195 is not.',
      explanationHi:
          '121 (11²), 144 (12²) और 169 (13²) पूर्ण वर्ग हैं, जबकि 195 पूर्ण वर्ग नहीं है।',
      hint: 'Check if the numbers are perfect squares.',
      hintHi: 'जाँचें कि इनमें से कौन सी संख्याएँ पूर्ण वर्ग हैं।',
      category: ReasoningCategory.classification,
      difficulty: ReasoningDifficulty.easy,
      examType: ReasoningExamType.stateTet,
    ),

    // 12. CLOCK AND CALENDAR
    ReasoningQuestion(
      id: 'cc_1',
      question:
          'What is the acute angle between the hour hand and minute hand of a clock at 3:30?',
      questionHi:
          'एक घड़ी में 3:30 बजे घंटे और मिनट की सुइयों के बीच कितने डिग्री का न्यून कोण बनेगा?',
      options: ['75°', '90°', '60°', '105°'],
      optionsHi: ['75°', '90°', '60°', '105°'],
      correctIndex: 0,
      explanation:
          'Angle = |30H − 5.5M| = |30(3) − 5.5(30)| = |90 − 165| = 75°.',
      explanationHi:
          'कोण = |30H − 5.5M| = |30(3) − 5.5(30)| = |90 − 165| = 75°।',
      hint: 'Use the angle formula: |30H − (11/2)M|.',
      hintHi: 'कोण सूत्र |30H − 5.5M| का उपयोग करें।',
      category: ReasoningCategory.clockCalendar,
      difficulty: ReasoningDifficulty.medium,
      examType: ReasoningExamType.railway,
    ),
    ReasoningQuestion(
      id: 'cc_2',
      question:
          'If 1st January 2024 was a Monday, what day of the week was 1st January 2025?',
      questionHi:
          'यदि 1 जनवरी 2024 को सोमवार था, तो 1 जनवरी 2025 को सप्ताह का कौन सा दिन था?',
      options: ['Wednesday', 'Tuesday', 'Thursday', 'Monday'],
      optionsHi: ['बुधवार', 'मंगलवार', 'गुरुवार', 'सोमवार'],
      correctIndex: 0,
      explanation:
          '2024 is a leap year (366 days = 52 weeks + 2 odd days). Monday + 2 days = Wednesday.',
      explanationHi:
          '2024 एक लीप वर्ष (366 दिन = 52 सप्ताह + 2 विषम दिन) है। सोमवार + 2 दिन = बुधवार।',
      hint: 'Check if 2024 is a leap year (divisible by 4).',
      hintHi: 'जाँचें कि 2024 लीप वर्ष (4 से विभाज्य) है या नहीं।',
      category: ReasoningCategory.clockCalendar,
      difficulty: ReasoningDifficulty.easy,
      examType: ReasoningExamType.ssc,
    ),

    // 13. DICE AND CUBE (with visualType: 'dice')
    ReasoningQuestion(
      id: 'dc_1',
      question:
          'Two positions of a dice are shown: (1, 2, 3) and (1, 4, 5). Which number is opposite to 1?',
      questionHi:
          'एक पासे की दो स्थितियाँ दिखाई गई हैं: (1, 2, 3) और (1, 4, 5)। अंक 1 के विपरीत कौन सा अंक होगा?',
      options: ['6', '2', '4', '5'],
      optionsHi: ['6', '2', '4', '5'],
      correctIndex: 0,
      explanation:
          'Since 1 is adjacent to 2, 3, 4, and 5, the only remaining face opposite to 1 must be 6.',
      explanationHi:
          'चूँकि 1 के पड़ोस में 2, 3, 4 और 5 हैं, अतः इसके विपरीत फलक पर शेष अंक 6 ही होगा।',
      hint:
          'List all numbers adjacent to 1; the missing number from 1–6 is opposite.',
      hintHi: '1 के पास दिखने वाले अंक हटाएँ; बचा हुआ अंक विपरीत होगा।',
      category: ReasoningCategory.diceCube,
      difficulty: ReasoningDifficulty.easy,
      examType: ReasoningExamType.ssc,
      visualType: 'dice',
      visualData: {
        'faces': [1, 2, 3]
      },
    ),

    // 14. MIRROR IMAGE (with visualType: 'mirror')
    ReasoningQuestion(
      id: 'mi_1',
      question:
          'If a vertical mirror is placed to the right of the shape/code "F7", what is the correct mirror image?',
      questionHi:
          'यदि "F7" के दाईं ओर एक ऊर्ध्वाधर दर्पण रखा जाए, तो सही दर्पण प्रतिबिंब क्या होगा?',
      options: [
        'Lateral flip: 7 flipped on left, F flipped on right',
        'Vertical flip upside down',
        'Identical F7',
        'Rotated 90° clockwise',
      ],
      optionsHi: [
        'पार्श्व पलटाव: बाएँ पलटा हुआ 7, दाएँ पलटा हुआ F',
        'ऊपर से नीचे उल्टा पलटाव',
        'बिल्कुल समान F7',
        '90° घड़ी की दिशा में घूर्णन',
      ],
      correctIndex: 0,
      explanation:
          'A vertical mirror reverses Left and Right (lateral inversion) while Top and Bottom remain unchanged.',
      explanationHi:
          'ऊर्ध्वाधर दर्पण बाएँ और दाएँ भाग को पलटता है (पार्श्व व्युत्क्रमण), जबकि ऊपर-नीचे समान रहते हैं।',
      hint:
          'The character closest to the mirror (7) appears closest to the mirror in the reflection.',
      hintHi:
          'दर्पण के सबसे पास का अक्षर (7) प्रतिबिंब में भी दर्पण के सबसे पास दिखता है।',
      category: ReasoningCategory.mirrorImage,
      difficulty: ReasoningDifficulty.easy,
      examType: ReasoningExamType.statePolice,
      visualType: 'mirror',
      visualData: {'text': 'F7'},
    ),

    // 15. WATER IMAGE (with visualType: 'water')
    ReasoningQuestion(
      id: 'wi_1',
      question:
          'What happens to a figure in its Water Image (horizontal reflection below the object)?',
      questionHi:
          'किसी आकृति के जल प्रतिबिंब (वस्तु के नीचे क्षैतिज प्रतिबिंब) में क्या परिवर्तन होता है?',
      options: [
        'Top and Bottom swap; Left and Right stay the same',
        'Left and Right swap; Top and Bottom stay the same',
        'Figure rotates 90°',
        'No change at all',
      ],
      optionsHi: [
        'ऊपर और नीचे बदलते हैं; बायाँ और दायाँ समान रहते हैं',
        'बायाँ और दायाँ बदलते हैं; ऊपर और नीचे समान रहते हैं',
        'आकृति 90° घूमती है',
        'कोई बदलाव नहीं होता',
      ],
      correctIndex: 0,
      explanation:
          'Water acts like a horizontal mirror placed below the object, inverting Top and Bottom while preserving Left and Right.',
      explanationHi:
          'जल प्रतिबिंब नीचे रखे क्षैतिज दर्पण जैसा होता है, जो ऊपर-नीचे पलटता है और बायाँ-दायाँ समान रखता है।',
      hint: 'Imagine looking at a reflection in a calm lake.',
      hintHi: 'शांत झील में दिखने वाले प्रतिबिंब की कल्पना करें।',
      category: ReasoningCategory.waterImage,
      difficulty: ReasoningDifficulty.easy,
      examType: ReasoningExamType.railway,
      visualType: 'water',
      visualData: {'text': 'A3'},
    ),

    // 16. PAPER FOLDING (with visualType: 'paper')
    ReasoningQuestion(
      id: 'pf_1',
      question:
          'A square paper is folded in half vertically, then in half horizontally, and 1 hole is punched in the center. How many holes appear when unfolded?',
      questionHi:
          'एक वर्गाकार कागज को आधे में ऊर्ध्वाधर और फिर क्षैतिज मोड़कर बीच में 1 छेद किया जाता है। खोलने पर कितने छेद दिखेंगे?',
      options: [
        '4 holes symmetrically placed',
        '2 holes',
        '1 hole in center',
        '8 holes'
      ],
      optionsHi: ['सममित रूप से 4 छेद', '2 छेद', 'बीच में 1 छेद', '8 छेद'],
      correctIndex: 0,
      explanation:
          'Two folds create 4 layers (2 × 2). Punching 1 hole through all 4 layers yields 4 symmetric holes when unfolded.',
      explanationHi:
          'दो मोड़ करने पर कागज की 4 परतें (2 × 2) बनती हैं, अतः खुलने पर 4 सममित छेद दिखाई देंगे।',
      hint: 'Count the number of paper layers after 2 folds: 2² = 4.',
      hintHi: '2 मोड़ों के बाद परतों की संख्या गिनें: 2² = 4।',
      category: ReasoningCategory.paperFolding,
      difficulty: ReasoningDifficulty.easy,
      examType: ReasoningExamType.ssc,
      visualType: 'paper',
      visualData: {'holes': 4},
    ),

    // 17. FIGURE COUNTING (with visualType: 'figure')
    ReasoningQuestion(
      id: 'fc_1',
      question:
          'How many triangles are there in a large triangle divided by 2 vertical lines from the top vertex to the base?',
      questionHi:
          'एक बड़े त्रिभुज को शीर्ष से आधार पर खींची गई 2 रेखाओं द्वारा बाँटने पर कुल कितने त्रिभुज बनेंगे?',
      options: ['6', '3', '4', '5'],
      optionsHi: ['6', '3', '4', '5'],
      correctIndex: 0,
      explanation:
          'With 2 lines dividing the base into 3 parts, total triangles = 1 + 2 + 3 = 6.',
      explanationHi:
          'आधार 3 भागों में बँटता है, इसलिए कुल त्रिभुज = 1 + 2 + 3 = 6 होंगे।',
      hint: 'Use the formula n(n+1)/2 where n is the number of base segments.',
      hintHi:
          'सूत्र n(n+1)/2 का प्रयोग करें जहाँ n आधार के भागों की संख्या है।',
      category: ReasoningCategory.figureCounting,
      difficulty: ReasoningDifficulty.easy,
      examType: ReasoningExamType.ssc,
      visualType: 'figure',
      visualData: {'segments': 3},
    ),

    // 20. LOGICAL PUZZLES
    ReasoningQuestion(
      id: 'lp_1',
      question:
          'Three boxes are labeled Apples, Oranges, and Mixed. ALL labels are wrong. You may pick 1 fruit from 1 box. Which box should you pick from to label all 3 correctly?',
      questionHi:
          'तीन डिब्बों पर सेब, संतरा और मिश्रित (Mixed) लिखा है। सभी लेबल गलत हैं। तीनों डिब्बों का सही नाम जानने के लिए आप किस डिब्बे से केवल 1 फल निकालेंगे?',
      options: ['Mixed', 'Apples', 'Oranges', 'Any box'],
      optionsHi: ['मिश्रित (Mixed)', 'सेब', 'संतरा', 'कोई भी डिब्बा'],
      correctIndex: 0,
      explanation:
          'Pick from "Mixed". Since its label is wrong, it contains only Apples or only Oranges. If you draw an Apple, that box is Apples; then "Oranges" (wrong label) cannot be Oranges or Apples, so it must be Mixed, and "Apples" must be Oranges!',
      explanationHi:
          '"मिश्रित" डिब्बे से फल निकालें, क्योंकि गलत लेबल होने से इसमें केवल एक ही प्रकार (या तो सिर्फ सेब या सिर्फ संतरा) होगा। इससे बाकी दोनों डिब्बों के नाम तुरंत तय हो जाएँगे।',
      hint:
          'Start with the box whose label gives you a guaranteed single-fruit deduction.',
      hintHi:
          'उस डिब्बे से शुरुआत करें जिससे 100% एक ही फल की पहचान सुनिश्चित हो सके।',
      category: ReasoningCategory.logicalPuzzles,
      difficulty: ReasoningDifficulty.hard,
      examType: ReasoningExamType.upsc,
    ),
  ];
}
