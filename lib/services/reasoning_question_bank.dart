import 'dart:math';
import '../models/reasoning_models.dart';
import 'reasoning_progress_service.dart';

/// Provides curated + procedurally generated offline questions for all 20
/// Reasoning Game Zone categories, merged with any CSV/Excel imported questions.
class ReasoningQuestionBank {
  ReasoningQuestionBank._();

  static Future<List<ReasoningQuestion>> getQuestions({
    required ReasoningCategory category,
    required ReasoningDifficulty difficulty,
    ReasoningExamType examType = ReasoningExamType.all,
    int count = 50,
  }) async {
    final imported = await ReasoningProgressService.instance.getImportedQuestions(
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

    final generated = _generateProcedural(category, difficulty, examType, count);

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
        return List.generate(count, (i) => _genNumberSeries(rng, difficulty, examType, i));
      case ReasoningCategory.alphabetSeries:
        return List.generate(count, (i) => _genAlphabetSeries(rng, difficulty, examType, i));
      case ReasoningCategory.codingDecoding:
        return List.generate(count, (i) => _genCodingDecoding(rng, difficulty, examType, i));
      case ReasoningCategory.mathOperations:
        return List.generate(count, (i) => _genMathOps(rng, difficulty, examType, i));
      case ReasoningCategory.missingNumber:
        return List.generate(count, (i) => _genMissingNumber(rng, difficulty, examType, i));
      case ReasoningCategory.syllogism:
        return List.generate(count, (i) => _genSyllogism(rng, difficulty, examType, i));
      case ReasoningCategory.vennDiagram:
        return List.generate(count, (i) => _genVenn(rng, difficulty, examType, i));
      case ReasoningCategory.bloodRelations:
        return List.generate(count, (i) => _genBloodRelation(rng, difficulty, examType, i));
      case ReasoningCategory.directionSense:
        return List.generate(count, (i) => _genDirection(rng, difficulty, examType, i));
      case ReasoningCategory.seatingArrangement:
        return List.generate(count, (i) => _genSeating(rng, difficulty, examType, i));
      case ReasoningCategory.rankingOrder:
        return List.generate(count, (i) => _genRanking(rng, difficulty, examType, i));
      case ReasoningCategory.analogy:
        return List.generate(count, (i) => _genAnalogy(rng, difficulty, examType, i));
      case ReasoningCategory.classification:
        return List.generate(count, (i) => _genClassification(rng, difficulty, examType, i));
      case ReasoningCategory.clockCalendar:
        return List.generate(count, (i) => _genClockCalendar(rng, difficulty, examType, i));
      case ReasoningCategory.diceCube:
        return List.generate(count, (i) => _genDiceCube(rng, difficulty, examType, i));
      case ReasoningCategory.mirrorImage:
        return List.generate(count, (i) => _genMirrorWater(rng, difficulty, examType, i, isWater: false));
      case ReasoningCategory.waterImage:
        return List.generate(count, (i) => _genMirrorWater(rng, difficulty, examType, i, isWater: true));
      case ReasoningCategory.paperFolding:
        return List.generate(count, (i) => _genPaperFolding(rng, difficulty, examType, i));
      case ReasoningCategory.figureCounting:
        return List.generate(count, (i) => _genFigureCounting(rng, difficulty, examType, i));
      case ReasoningCategory.logicalPuzzles:
        return List.generate(count, (i) => _genLogicalPuzzle(rng, difficulty, examType, i));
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
    final String hint;

    if (diff == ReasoningDifficulty.easy) {
      final step = rng.nextInt(7) + 3;
      seq = List.generate(6, (i) => start + i * step);
      ruleDesc = 'Each term increases by +$step.';
      hint = 'Find the constant difference between consecutive numbers.';
    } else if (diff == ReasoningDifficulty.medium) {
      final base = rng.nextInt(4) + 2;
      final diffStep = rng.nextInt(3) + 2;
      seq = [start];
      for (int i = 0; i < 5; i++) {
        seq.add(seq.last + base + i * diffStep);
      }
      ruleDesc = 'Differences increase by +$diffStep each step (+$base, +${base + diffStep}, ...).';
      hint = 'Write down the differences between adjacent terms.';
    } else if (diff == ReasoningDifficulty.hard) {
      final mult = rng.nextInt(2) + 2;
      final add = rng.nextInt(3) + 1;
      seq = [start];
      for (int i = 0; i < 5; i++) {
        seq.add(seq.last * mult + add);
      }
      ruleDesc = 'Pattern is (previous × $mult) + $add.';
      hint = 'Check multiplication combined with a small addition.';
    } else {
      // Expert: alternating squares/cubes + offset
      final offset = rng.nextInt(3) + 1;
      seq = List.generate(6, (i) => (i + 2) * (i + 2) + offset * (i.isEven ? 1 : -1));
      ruleDesc = 'Pattern is n² ± $offset alternating for n = 2, 3, 4, 5, 6, 7.';
      hint = 'Compare each number with nearby perfect squares (4, 9, 16, 25, 36, 49).';
    }

    final ans = seq[5];
    final opts = _buildNumericOptions(ans, rng);
    return ReasoningQuestion(
      id: 'gen_ns_${diff.name}_${DateTime.now().microsecondsSinceEpoch}_$idx',
      question: 'Find the missing number in the series:\n${seq[0]}, ${seq[1]}, ${seq[2]}, ${seq[3]}, ${seq[4]}, ?',
      options: opts.map((e) => '$e').toList(),
      correctIndex: opts.indexOf(ans),
      explanation: '$ruleDesc Therefore, the next number is $ans.',
      hint: hint,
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
      question: 'Complete the alphabet series:\n${terms[0]}, ${terms[1]}, ${terms[2]}, ${terms[3]}, ?',
      options: opts,
      correctIndex: opts.indexOf(ans),
      explanation: 'Each letter shifts forward by +$shift positions in the alphabet.',
      hint: 'Convert letters to A=1, B=2, ..., Z=26 and check the gap.',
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
    const words = ['BRAIN', 'LOGIC', 'SMART', 'STUDY', 'FOCUS', 'EXAM', 'RANK', 'PRIZE'];
    final word1 = words[rng.nextInt(words.length)];
    final word2 = words[(words.indexOf(word1) + 3) % words.length];
    final shift = diff == ReasoningDifficulty.easy ? 1 : (rng.nextInt(3) + 2);

    String encode(String w) => _shiftTerm(w, shift);

    final coded1 = encode(word1);
    final ans = encode(word2);
    final opts = [ans, _shiftTerm(word2, shift + 1), _shiftTerm(word2, shift - 1), _shiftTerm(word2, shift + 2)]
      ..shuffle(rng);

    return ReasoningQuestion(
      id: 'gen_cd_${diff.name}_${DateTime.now().microsecondsSinceEpoch}_$idx',
      question: 'In a certain code language, "$word1" is written as "$coded1". How will "$word2" be written in that code?',
      options: opts,
      correctIndex: opts.indexOf(ans),
      explanation: 'Every letter in "$word1" is shifted forward by +$shift to get "$coded1". Applying +$shift to "$word2" gives "$ans".',
      hint: 'Compare the first letter of $word1 and $coded1.',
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

    return ReasoningQuestion(
      id: 'gen_mo_${diff.name}_${DateTime.now().microsecondsSinceEpoch}_$idx',
      question: 'If "+" means "×", and "−" means "+", what is the value of:\n$a + $b − $c = ?',
      options: opts.map((e) => '$e').toList(),
      correctIndex: opts.indexOf(ans),
      explanation: 'Replacing symbols: $a × $b + $c = ${a * b} + $c = $ans (using BODMAS).',
      hint: 'First replace the symbols, then apply BODMAS (multiplication before addition).',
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

    return ReasoningQuestion(
      id: 'gen_mn_${diff.name}_${DateTime.now().microsecondsSinceEpoch}_$idx',
      question: 'Find the missing number (?):\nRow 1: [$r1a, $r1b, $c1]\nRow 2: [$r2a, $r2b, $c2]\nRow 3: [$r3a, $r3b, ?]',
      options: opts.map((e) => '$e').toList(),
      correctIndex: opts.indexOf(ans),
      explanation: 'In each row: (1st × 2nd) + 1 = 3rd. So ($r3a × $r3b) + 1 = $ans.',
      hint: 'Multiply the first two numbers in each row and check how close you get to the third.',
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

  static ReasoningQuestion _genSyllogism(Random rng, ReasoningDifficulty diff, ReasoningExamType exam, int idx) {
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
    final s = sets[idx % sets.length];
    final isMedium = diff.index >= ReasoningDifficulty.medium.index && idx.isOdd;
    if (!isMedium) {
      return ReasoningQuestion(
        id: 'gen_syl_${diff.name}_$idx',
        question: 'Statements:\n1. All ${s[0]} are ${s[1]}.\n2. All ${s[1]} are ${s[2]}.\n\nConclusions:\nI. All ${s[0]} are ${s[2]}.\nII. Some ${s[2]} are ${s[0]}.',
        options: const ['Only I follows', 'Only II follows', 'Both I and II follow', 'Neither I nor II follows'],
        correctIndex: 2,
        explanation: 'Because ${s[0]} ⊂ ${s[1]} ⊂ ${s[2]}, both "All ${s[0]} are ${s[2]}" and "Some ${s[2]} are ${s[0]}" are 100% true.',
        hint: 'Draw concentric circles from inner to outer.',
        trick: '⚡ Trick: "All A are B" + "All B are C" ALWAYS gives "All A are C" & "Some C are A".',
        category: ReasoningCategory.syllogism,
        difficulty: diff,
        examType: exam,
        visualType: 'syllogism',
        visualData: {'mode': 'nested3', 'labels': s},
      );
    }
    return ReasoningQuestion(
      id: 'gen_syl_${diff.name}_$idx',
      question: 'Statements:\n1. Some ${s[0]} are ${s[1]}.\n2. No ${s[1]} is ${s[2]}.\n\nConclusions:\nI. Some ${s[0]} are not ${s[2]}.\nII. All ${s[2]} are ${s[0]}.',
      options: const ['Only I follows', 'Only II follows', 'Both I and II follow', 'Neither I nor II follows'],
      correctIndex: 0,
      explanation: 'The ${s[0]} overlapping ${s[1]} can never be ${s[2]}. Thus Some ${s[0]} are not ${s[2]} follows.',
      hint: 'Check the intersection of ${s[0]} and ${s[1]}.',
      trick: '⚡ Trick: "Some A are B" + "No B is C" ALWAYS gives "Some A are not C".',
      category: ReasoningCategory.syllogism,
      difficulty: diff,
      examType: exam,
      visualType: 'syllogism',
      visualData: {'mode': 'overlap_disjoint', 'labels': s},
    );
  }

  static ReasoningQuestion _genVenn(Random rng, ReasoningDifficulty diff, ReasoningExamType exam, int idx) {
    final total = 40 + (idx % 5) * 10;
    final a = 20 + (idx % 4) * 5;
    final b = 18 + (idx % 3) * 4;
    final both = 6 + (idx % 5) * 2;
    final onlyA = a - both;
    final opts = _buildNumericOptions(onlyA, rng);
    return ReasoningQuestion(
      id: 'gen_venn_${diff.name}_$idx',
      question: 'In a group of $total students, $a like Reasoning, $b like Math, and $both like both. How many like ONLY Reasoning?',
      options: opts.map((e) => '$e').toList(),
      correctIndex: opts.indexOf(onlyA),
      explanation: 'Only Reasoning = Total Reasoning ($a) − Both ($both) = $onlyA.',
      hint: 'Subtract the common intersection from the Reasoning circle.',
      trick: '⚡ Trick: Only A = n(A) − n(A ∩ B). Ignore total unless finding "Neither".',
      category: ReasoningCategory.vennDiagram,
      difficulty: diff,
      examType: exam,
      visualType: 'venn',
      visualData: {'circles': 2, 'labels': ['Reasoning ($a)', 'Math ($b)'], 'both': '$both'},
    );
  }

  static ReasoningQuestion _genBloodRelation(Random rng, ReasoningDifficulty diff, ReasoningExamType exam, int idx) {
    const names = ['Ravi', 'Neha', 'Amit', 'Priya', 'Karan', 'Sonia', 'Vikas', 'Meera'];
    final n = names[idx % names.length];
    final isDaughter = idx.isOdd;
    final ans = isDaughter ? 'Sister' : 'Brother';
    return ReasoningQuestion(
      id: 'gen_br_${diff.name}_$idx',
      question: 'Pointing to a person, $n said, "This person is the ${isDaughter ? "daughter" : "son"} of my father\'s only ${isDaughter ? "wife" : "son"}." How is the person related to $n?',
      options: const ['Brother', 'Sister', 'Cousin', 'Uncle'],
      correctIndex: isDaughter ? 1 : 0,
      explanation: isDaughter
          ? 'Father\'s only wife = Mother. Mother\'s daughter = Sister.'
          : 'Father\'s only son = $n himself (or brother). Thus Brother.',
      hint: 'Decode from "my father\'s..." backwards.',
      trick: '⚡ Trick: Always replace "my father\'s only wife" with "my mother" immediately.',
      category: ReasoningCategory.bloodRelations,
      difficulty: diff,
      examType: exam,
    );
  }

  static ReasoningQuestion _genDirection(Random rng, ReasoningDifficulty diff, ReasoningExamType exam, int idx) {
    final north = 5 + (idx % 6) * 3;
    final east = 4 + (idx % 5) * 4;
    final south = north;
    final opts = _buildNumericOptions(east, rng);
    return ReasoningQuestion(
      id: 'gen_ds_${diff.name}_$idx',
      question: 'A person walks $north m North, turns right and walks $east m, then turns right and walks $south m. How far is the person from the starting point?',
      options: opts.map((e) => '$e m').toList(),
      correctIndex: opts.indexOf(east),
      explanation: 'North ($north m) and South ($south m) cancel out. Net distance = $east m East.',
      hint: 'Opposite directions (North & South) cancel each other.',
      trick: '⚡ Trick: N−S and E−W cancel directly; distance = √(Δx² + Δy²).',
      category: ReasoningCategory.directionSense,
      difficulty: diff,
      examType: exam,
    );
  }

  static ReasoningQuestion _genSeating(Random rng, ReasoningDifficulty diff, ReasoningExamType exam, int idx) {
    const groups = [
      ['A', 'B', 'C', 'D', 'E'],
      ['P', 'Q', 'R', 'S', 'T'],
      ['M', 'N', 'O', 'P', 'Q'],
      ['K', 'L', 'M', 'N', 'O'],
    ];
    final g = groups[idx % groups.length];
    final ans = g[0];
    return ReasoningQuestion(
      id: 'gen_sa_${diff.name}_$idx',
      question: '5 friends ${g.join(", ")} sit in a row facing North. ${g[2]} is in the middle. ${g[1]} is immediate left of ${g[2]}, and ${g[4]} is at the extreme right. ${g[3]} sits between ${g[2]} and ${g[4]}. Who is at the extreme left?',
      options: [g[0], g[1], g[2], g[3]],
      correctIndex: 0,
      explanation: 'Order from left to right: ${g.join(" - ")}. So ${g[0]} is at the extreme left.',
      hint: 'Fix the middle person (${g[2]}) at seat 3 and ${g[4]} at seat 5 first.',
      trick: '⚡ Trick: For North-facing rows, Left is your left and Right is your right.',
      category: ReasoningCategory.seatingArrangement,
      difficulty: diff,
      examType: exam,
      visualType: 'seating',
      visualData: {'shape': 'linear', 'seats': g, 'facing': 'North'},
    );
  }

  static ReasoningQuestion _genRanking(Random rng, ReasoningDifficulty diff, ReasoningExamType exam, int idx) {
    final total = 30 + (idx % 10) * 3;
    final left = 8 + (idx % 12);
    final right = total - left + 1;
    final opts = _buildNumericOptions(right, rng);
    return ReasoningQuestion(
      id: 'gen_ro_${diff.name}_$idx',
      question: 'In a class of $total students, Ankit ranks ${left}th from the top. What is his rank from the bottom?',
      options: opts.map((e) => '${e}th').toList(),
      correctIndex: opts.indexOf(right),
      explanation: 'Rank from bottom = Total ($total) − Top ($left) + 1 = $right.',
      hint: 'Don\'t forget to add +1 after subtracting.',
      trick: '⚡ Trick: Bottom = Total − Top + 1 (and Total = Left + Right − 1).',
      category: ReasoningCategory.rankingOrder,
      difficulty: diff,
      examType: exam,
    );
  }

  static ReasoningQuestion _genAnalogy(Random rng, ReasoningDifficulty diff, ReasoningExamType exam, int idx) {
    final n = 3 + (idx % 12);
    final sq = n * n;
    final m = n + 2;
    final ans = m * m;
    final opts = _buildNumericOptions(ans, rng);
    return ReasoningQuestion(
      id: 'gen_an_${diff.name}_$idx',
      question: '$n : $sq :: $m : ?',
      options: opts.map((e) => '$e').toList(),
      correctIndex: opts.indexOf(ans),
      explanation: 'The second number is the square of the first ($n² = $sq). So $m² = $ans.',
      hint: 'Check squares or cubes of the first number.',
      trick: '⚡ Trick: Always check Square (n²), Cube (n³), and n²±n first in number analogies.',
      category: ReasoningCategory.analogy,
      difficulty: diff,
      examType: exam,
    );
  }

  static ReasoningQuestion _genClassification(Random rng, ReasoningDifficulty diff, ReasoningExamType exam, int idx) {
    final base = 4 + (idx % 8);
    final a = base * base;
    final b = (base + 1) * (base + 1);
    final c = (base + 2) * (base + 2);
    final odd = (base + 3) * (base + 3) + 3;
    final opts = ['$a', '$b', '$c', '$odd']..shuffle(rng);
    return ReasoningQuestion(
      id: 'gen_cl_${diff.name}_$idx',
      question: 'Find the odd number out from the given options:',
      options: opts,
      correctIndex: opts.indexOf('$odd'),
      explanation: '$a, $b, $c are perfect squares, whereas $odd is not a perfect square.',
      hint: 'Test which numbers are perfect squares.',
      trick: '⚡ Trick: Check Squares/Cubes, Prime numbers, and Digit-Sum in Odd One Out.',
      category: ReasoningCategory.classification,
      difficulty: diff,
      examType: exam,
    );
  }

  static ReasoningQuestion _genClockCalendar(Random rng, ReasoningDifficulty diff, ReasoningExamType exam, int idx) {
    final hour = 1 + (idx % 11);
    final min = ((idx % 4) + 1) * 10;
    final rawAngle = (30 * hour - 5.5 * min).abs();
    final angle = rawAngle > 180 ? 360 - rawAngle : rawAngle;
    final ansStr = angle == angle.roundToDouble() ? '${angle.toInt()}°' : '${angle.toStringAsFixed(1)}°';
    final opts = <String>{ansStr, '${(angle + 15).toInt()}°', '${(angle + 30).toInt()}°', '${(angle - 10).abs().toInt()}°'}
        .toList();
    while (opts.length < 4) {
      opts.add('${(opts.length * 25)}°');
    }
    opts.shuffle(rng);
    return ReasoningQuestion(
      id: 'gen_cc_${diff.name}_$idx',
      question: 'Find the smaller angle between the hour and minute hands of a clock at $hour:$min.',
      options: opts,
      correctIndex: opts.indexOf(ansStr),
      explanation: 'Angle = |30H − 5.5M| = |30($hour) − 5.5($min)| = $ansStr.',
      hint: 'Use the formula |30H − (11/2)M|.',
      trick: '⚡ Trick: Angle = |30H − 5.5M|. If > 180°, subtract from 360°.',
      category: ReasoningCategory.clockCalendar,
      difficulty: diff,
      examType: exam,
    );
  }

  static ReasoningQuestion _genDiceCube(Random rng, ReasoningDifficulty diff, ReasoningExamType exam, int idx) {
    final common = 1 + (idx % 6);
    final others = [1, 2, 3, 4, 5, 6]..remove(common);
    final opp = others.last;
    final opts = [opp, others[0], others[1], others[2]]..shuffle(rng);
    return ReasoningQuestion(
      id: 'gen_dc_${diff.name}_$idx',
      question: 'Two positions of a standard dice show ($common, ${others[0]}, ${others[1]}) and ($common, ${others[2]}, ${others[3]}). Which face is opposite to $common?',
      options: opts.map((e) => '$e').toList(),
      correctIndex: opts.indexOf(opp),
      explanation: '$common is adjacent to ${others[0]}, ${others[1]}, ${others[2]}, ${others[3]}. Hence $opp must be opposite to $common.',
      hint: 'Adjacent faces can never be opposite.',
      trick: '⚡ Trick: If 1 face is common & 4 others are shown, the hidden 6th face is ALWAYS opposite.',
      category: ReasoningCategory.diceCube,
      difficulty: diff,
      examType: exam,
      visualType: 'dice',
      visualData: {'faces': [common, others[0], others[1]]},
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
    final ans = isWater ? '$code (Top-Bottom flipped)' : '$rev (Left-Right flipped)';
    final opts = isWater
        ? [ans, '$rev (Left-Right flipped)', '$code (Unchanged)', '$rev (Rotated 90°)']
        : [ans, '$code (Top-Bottom flipped)', '$code (Unchanged)', '$rev (Rotated 180°)'];
    opts.shuffle(rng);
    return ReasoningQuestion(
      id: 'gen_${isWater ? "wi" : "mi"}_${diff.name}_$idx',
      question: isWater
          ? 'Which option correctly describes the Water Image of "$code"?'
          : 'If a vertical mirror is placed to the right of "$code", what will its Mirror Image look like?',
      options: opts,
      correctIndex: opts.indexOf(ans),
      explanation: isWater
          ? 'Water reflection flips Top & Bottom while keeping Left & Right in the same order ($code).'
          : 'Mirror reflection reverses Left & Right order ("$code" becomes "$rev" with each letter flipped laterally).',
      hint: isWater ? 'Water flips vertically (top ↔ bottom).' : 'Mirror flips horizontally (left ↔ right).',
      trick: isWater
          ? '⚡ Trick: Water Image = Top ↔ Bottom swap, Left-Right order stays SAME.'
          : '⚡ Trick: Mirror Image = Left ↔ Right reverse; last character comes first.',
      category: isWater ? ReasoningCategory.waterImage : ReasoningCategory.mirrorImage,
      difficulty: diff,
      examType: exam,
      visualType: isWater ? 'water' : 'mirror',
      visualData: {'text': code},
    );
  }

  static ReasoningQuestion _genPaperFolding(Random rng, ReasoningDifficulty diff, ReasoningExamType exam, int idx) {
    final folds = 1 + (idx % 3);
    final punches = 1 + (idx % 2);
    final holes = (1 << folds) * punches;
    final opts = _buildNumericOptions(holes, rng);
    return ReasoningQuestion(
      id: 'gen_pf_${diff.name}_$idx',
      question: 'A square sheet is folded in half $folds time(s) and $punches hole(s) are punched away from the edges. How many holes appear when unfolded?',
      options: opts.map((e) => '$e').toList(),
      correctIndex: opts.indexOf(holes),
      explanation: '$folds fold(s) create 2^$folds = ${1 << folds} layers. $punches punch × ${1 << folds} = $holes holes.',
      hint: 'Each fold doubles the number of layers.',
      trick: '⚡ Trick: Total Holes = (2 ^ number of folds) × punches.',
      category: ReasoningCategory.paperFolding,
      difficulty: diff,
      examType: exam,
      visualType: 'paper',
      visualData: {'holes': holes.clamp(1, 4)},
    );
  }

  static ReasoningQuestion _genFigureCounting(Random rng, ReasoningDifficulty diff, ReasoningExamType exam, int idx) {
    final seg = 2 + (idx % 5);
    final ans = (seg * (seg + 1)) ~/ 2;
    final opts = _buildNumericOptions(ans, rng);
    return ReasoningQuestion(
      id: 'gen_fc_${diff.name}_$idx',
      question: 'A triangle is divided into $seg base segments by lines drawn from the top vertex. How many total triangles are formed?',
      options: opts.map((e) => '$e').toList(),
      correctIndex: opts.indexOf(ans),
      explanation: 'Sum of segments = 1 + 2 + ... + $seg = $seg(${seg + 1})/2 = $ans triangles.',
      hint: 'Number the base parts 1, 2, ..., $seg and add them.',
      trick: '⚡ Trick: Triangles from 1 vertex = n(n + 1) / 2 where n = base parts.',
      category: ReasoningCategory.figureCounting,
      difficulty: diff,
      examType: exam,
      visualType: 'figure',
      visualData: {'segments': seg},
    );
  }

  static ReasoningQuestion _genLogicalPuzzle(Random rng, ReasoningDifficulty diff, ReasoningExamType exam, int idx) {
    final step = 2 + (idx % 5);
    final a = 10 + idx;
    final b = a + step;
    final c = b + step;
    final opts = ['C', 'A', 'B', 'Cannot be determined'];
    return ReasoningQuestion(
      id: 'gen_lp_${diff.name}_$idx',
      question: 'A, B, and C have $a, $b, and $c books (not necessarily in order). B has more books than A, and C has more books than B. Who has the most books ($c)?',
      options: opts,
      correctIndex: 0,
      explanation: 'From C > B > A, C has the maximum ($c books).',
      hint: 'Chain the inequalities: C > B and B > A.',
      trick: '⚡ Trick: Write > arrows on one line: C > B > A, then read the leftmost.',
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
      question: 'Statements:\n1. All Cats are Dogs.\n2. All Dogs are Lions.\n\nConclusions:\nI. All Cats are Lions.\nII. Some Lions are Cats.',
      options: [
        'Only Conclusion I follows',
        'Only Conclusion II follows',
        'Both I and II follow',
        'Neither I nor II follows',
      ],
      correctIndex: 2,
      explanation: 'Since Cats ⊂ Dogs ⊂ Lions, all Cats are Lions (I follows) and therefore some Lions are Cats (II follows).',
      hint: 'Draw concentric circles: Cats inside Dogs, Dogs inside Lions.',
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
      question: 'Statements:\n1. Some Pens are Books.\n2. No Book is a Pencil.\n\nConclusions:\nI. Some Pens are not Pencils.\nII. All Pencils are Pens.',
      options: [
        'Only Conclusion I follows',
        'Only Conclusion II follows',
        'Both I and II follow',
        'Neither I nor II follows',
      ],
      correctIndex: 0,
      explanation: 'The part of Pens that overlaps with Books can never be Pencils (since No Book is Pencil). Thus Some Pens are not Pencils.',
      hint: 'Focus on the overlapping region between Pens and Books.',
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
      question: 'Statements:\n1. Some Apples are Mangoes.\n2. Some Mangoes are Grapes.\n\nConclusions:\nI. All Apples being Grapes is a possibility.\nII. Some Apples are Grapes.',
      options: [
        'Only Conclusion I follows',
        'Only Conclusion II follows',
        'Either I or II follows',
        'Both I and II follow',
      ],
      correctIndex: 0,
      explanation: 'There is no direct negative relation between Apples and Grapes, so "All Apples being Grapes" is a valid possibility (I follows). Definite overlap (II) does not necessarily follow.',
      hint: 'Possibility conclusions follow when no contradiction exists.',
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
      question: 'Statements:\n1. No River is a Sea.\n2. Some Seas are Oceans.\n3. All Oceans are Lakes.\n\nConclusions:\nI. Some Lakes are not Rivers.\nII. No River is an Ocean.',
      options: [
        'Only Conclusion I follows',
        'Only Conclusion II follows',
        'Both I and II follow',
        'Neither I nor II follows',
      ],
      correctIndex: 0,
      explanation: 'Some Seas are Oceans and all Oceans are Lakes => Some Lakes are Seas, which cannot be Rivers. Thus Some Lakes are not Rivers (I follows).',
      hint: 'Trace the Seas ∩ Oceans part inside Lakes.',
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
      question: 'Which Venn diagram best represents the relationship among:\n"Doctors, Surgeons, Mothers"',
      options: [
        'Surgeons inside Doctors; Mothers intersecting both',
        'Three completely separate circles',
        'All three concentric circles',
        'Mothers inside Surgeons; Doctors separate',
      ],
      correctIndex: 0,
      explanation: 'All Surgeons are Doctors (Surgeons ⊂ Doctors), while some Mothers can be Doctors and some can be Surgeons.',
      hint: 'Every surgeon is a doctor, and mothers can belong to either group.',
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
      question: 'In a 2-circle Venn diagram of 50 students: 30 like Math, 25 like Science, and 10 like both. How many like ONLY Math?',
      options: ['15', '20', '25', '30'],
      correctIndex: 1,
      explanation: 'Only Math = Total Math − Both = 30 − 10 = 20 students.',
      hint: 'Subtract the intersection (both) from the Math circle.',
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
      question: 'Which relationship fits a 4-circle Venn diagram where one outer set contains two disjoint sets, and a fourth set intersects both?',
      options: [
        'Vehicles, Cars, Bikes, Electric-Powered',
        'Fruits, Apples, Bananas, Tables',
        'Asia, India, Delhi, Mumbai',
        'Metals, Iron, Gold, Silver',
      ],
      correctIndex: 0,
      explanation: 'Cars and Bikes are disjoint subsets inside Vehicles, while Electric-Powered intersects both Cars and Bikes.',
      hint: 'Look for 1 parent category, 2 distinct types, and 1 shared attribute.',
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
      question: 'Pointing to a photograph, Amit said, "He is the son of the only son of my grandfather." How is the person in the photograph related to Amit?',
      options: ['Brother or Amit himself', 'Uncle', 'Cousin', 'Father'],
      correctIndex: 0,
      explanation: 'Only son of Amit\'s grandfather = Amit\'s father. Son of Amit\'s father = Amit\'s brother or Amit himself.',
      hint: 'Break it from the end: "only son of my grandfather" is Amit\'s father.',
      category: ReasoningCategory.bloodRelations,
      difficulty: ReasoningDifficulty.easy,
      examType: ReasoningExamType.ssc,
    ),
    ReasoningQuestion(
      id: 'br_2',
      question: 'A + B means A is the mother of B; A − B means A is the brother of B; A × B means A is the father of B. What does P × Q + R mean?',
      options: [
        'P is the grandfather of R',
        'P is the father of R',
        'P is the uncle of R',
        'R is the brother of P',
      ],
      correctIndex: 0,
      explanation: 'P × Q => P is father of Q; Q + R => Q is mother of R. So P is maternal grandfather of R.',
      hint: 'Draw a 3-generation vertical family tree.',
      category: ReasoningCategory.bloodRelations,
      difficulty: ReasoningDifficulty.medium,
      examType: ReasoningExamType.banking,
    ),

    // 7. DIRECTION SENSE
    ReasoningQuestion(
      id: 'ds_1',
      question: 'Ravi walks 10 m North, turns right and walks 15 m, then turns right and walks 10 m. How far and in which direction is he from his starting point?',
      options: ['15 m East', '15 m West', '10 m North', '25 m East'],
      correctIndex: 0,
      explanation: '10 m North and 10 m South cancel vertically. The 15 m right turn from North goes East.',
      hint: 'Track North-South and East-West displacements separately.',
      category: ReasoningCategory.directionSense,
      difficulty: ReasoningDifficulty.easy,
      examType: ReasoningExamType.statePolice,
    ),
    ReasoningQuestion(
      id: 'ds_2',
      question: 'One morning after sunrise, Suresh was standing facing a pole. The shadow of the pole fell exactly to his right. Which direction was he facing?',
      options: ['South', 'North', 'East', 'West'],
      correctIndex: 0,
      explanation: 'In the morning, the sun is in the East, so shadows fall towards the West. Since West is to his right, he is facing South.',
      hint: 'Morning shadows always point West.',
      category: ReasoningCategory.directionSense,
      difficulty: ReasoningDifficulty.medium,
      examType: ReasoningExamType.ssc,
    ),

    // 8. SEATING ARRANGEMENT (with visualType: 'seating')
    ReasoningQuestion(
      id: 'sa_1',
      question: 'Five friends A, B, C, D, E sit in a row facing North. C sits in the middle. A sits to the immediate left of C, and E sits at the extreme right. B is not next to A. Who sits at the extreme left?',
      options: ['D', 'B', 'A', 'E'],
      correctIndex: 0,
      explanation: 'Positions (Left to Right): D, A, C, B, E. Thus D sits at the extreme left.',
      hint: 'Place C at position 3 and E at position 5 first.',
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
      question: 'Six friends P, Q, R, S, T, U sit around a circular table facing the center. P is opposite S. Q is to the immediate right of P. T is opposite Q. Who is to the immediate left of S?',
      options: ['T', 'R', 'Q', 'U'],
      correctIndex: 0,
      explanation: 'Facing center: Q is immediate right of P, so opposite to Q (T) is immediate left of S (who is opposite P).',
      hint: 'Opposite positions mirror left and right when facing center.',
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
      question: 'Four friends A, B, C, D sit at the 4 corners of a square table facing the center. A is diagonally opposite C. B is to the immediate right of A. Who is to the immediate left of C?',
      options: ['B', 'D', 'A', 'Cannot be determined'],
      correctIndex: 0,
      explanation: 'In a 4-seat square facing center, immediate right of A is the same corner as immediate left of C (diagonally opposite A). Thus B.',
      hint: 'Draw a square and mark clockwise = left, anti-clockwise = right.',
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
      question: 'In a row of 40 students, Rohan is 14th from the left end. What is his rank from the right end?',
      options: ['27th', '26th', '28th', '25th'],
      correctIndex: 0,
      explanation: 'Rank from right = Total − Rank from left + 1 = 40 − 14 + 1 = 27th.',
      hint: 'Formula: Right Rank = Total − Left Rank + 1.',
      category: ReasoningCategory.rankingOrder,
      difficulty: ReasoningDifficulty.easy,
      examType: ReasoningExamType.ctet,
    ),

    // 10. ANALOGY
    ReasoningQuestion(
      id: 'an_1',
      question: 'Thermometer : Temperature :: Hygrometer : ?',
      options: ['Humidity', 'Pressure', 'Wind Speed', 'Rainfall'],
      correctIndex: 0,
      explanation: 'Thermometer measures Temperature; Hygrometer measures Humidity.',
      hint: 'Think of the scientific instrument and what it measures.',
      category: ReasoningCategory.analogy,
      difficulty: ReasoningDifficulty.easy,
      examType: ReasoningExamType.ssc,
    ),

    // 11. CLASSIFICATION (ODD ONE OUT)
    ReasoningQuestion(
      id: 'cl_1',
      question: 'Choose the odd one out:',
      options: ['121', '144', '169', '195'],
      correctIndex: 3,
      explanation: '121 (11²), 144 (12²), and 169 (13²) are perfect squares, whereas 195 is not.',
      hint: 'Check if the numbers are perfect squares.',
      category: ReasoningCategory.classification,
      difficulty: ReasoningDifficulty.easy,
      examType: ReasoningExamType.stateTet,
    ),

    // 12. CLOCK AND CALENDAR
    ReasoningQuestion(
      id: 'cc_1',
      question: 'What is the acute angle between the hour hand and minute hand of a clock at 3:30?',
      options: ['75°', '90°', '60°', '105°'],
      correctIndex: 0,
      explanation: 'Angle = |30H − 5.5M| = |30(3) − 5.5(30)| = |90 − 165| = 75°.',
      hint: 'Use the angle formula: |30H − (11/2)M|.',
      category: ReasoningCategory.clockCalendar,
      difficulty: ReasoningDifficulty.medium,
      examType: ReasoningExamType.railway,
    ),
    ReasoningQuestion(
      id: 'cc_2',
      question: 'If 1st January 2024 was a Monday, what day of the week was 1st January 2025?',
      options: ['Wednesday', 'Tuesday', 'Thursday', 'Monday'],
      correctIndex: 0,
      explanation: '2024 is a leap year (366 days = 52 weeks + 2 odd days). Monday + 2 days = Wednesday.',
      hint: 'Check if 2024 is a leap year (divisible by 4).',
      category: ReasoningCategory.clockCalendar,
      difficulty: ReasoningDifficulty.easy,
      examType: ReasoningExamType.ssc,
    ),

    // 13. DICE AND CUBE (with visualType: 'dice')
    ReasoningQuestion(
      id: 'dc_1',
      question: 'Two positions of a dice are shown: (1, 2, 3) and (1, 4, 5). Which number is opposite to 1?',
      options: ['6', '2', '4', '5'],
      correctIndex: 0,
      explanation: 'Since 1 is adjacent to 2, 3, 4, and 5, the only remaining face opposite to 1 must be 6.',
      hint: 'List all numbers adjacent to 1; the missing number from 1–6 is opposite.',
      category: ReasoningCategory.diceCube,
      difficulty: ReasoningDifficulty.easy,
      examType: ReasoningExamType.ssc,
      visualType: 'dice',
      visualData: {'faces': [1, 2, 3]},
    ),

    // 14. MIRROR IMAGE (with visualType: 'mirror')
    ReasoningQuestion(
      id: 'mi_1',
      question: 'If a vertical mirror is placed to the right of the shape/code "F7", what is the correct mirror image?',
      options: [
        'Lateral flip: 7 flipped on left, F flipped on right',
        'Vertical flip upside down',
        'Identical F7',
        'Rotated 90° clockwise',
      ],
      correctIndex: 0,
      explanation: 'A vertical mirror reverses Left and Right (lateral inversion) while Top and Bottom remain unchanged.',
      hint: 'The character closest to the mirror (7) appears closest to the mirror in the reflection.',
      category: ReasoningCategory.mirrorImage,
      difficulty: ReasoningDifficulty.easy,
      examType: ReasoningExamType.statePolice,
      visualType: 'mirror',
      visualData: {'text': 'F7'},
    ),

    // 15. WATER IMAGE (with visualType: 'water')
    ReasoningQuestion(
      id: 'wi_1',
      question: 'What happens to a figure in its Water Image (horizontal reflection below the object)?',
      options: [
        'Top and Bottom swap; Left and Right stay the same',
        'Left and Right swap; Top and Bottom stay the same',
        'Figure rotates 90°',
        'No change at all',
      ],
      correctIndex: 0,
      explanation: 'Water acts like a horizontal mirror placed below the object, inverting Top and Bottom while preserving Left and Right.',
      hint: 'Imagine looking at a reflection in a calm lake.',
      category: ReasoningCategory.waterImage,
      difficulty: ReasoningDifficulty.easy,
      examType: ReasoningExamType.railway,
      visualType: 'water',
      visualData: {'text': 'A3'},
    ),

    // 16. PAPER FOLDING (with visualType: 'paper')
    ReasoningQuestion(
      id: 'pf_1',
      question: 'A square paper is folded in half vertically, then in half horizontally, and 1 hole is punched in the center. How many holes appear when unfolded?',
      options: ['4 holes symmetrically placed', '2 holes', '1 hole in center', '8 holes'],
      correctIndex: 0,
      explanation: 'Two folds create 4 layers (2 × 2). Punching 1 hole through all 4 layers yields 4 symmetric holes when unfolded.',
      hint: 'Count the number of paper layers after 2 folds: 2² = 4.',
      category: ReasoningCategory.paperFolding,
      difficulty: ReasoningDifficulty.easy,
      examType: ReasoningExamType.ssc,
      visualType: 'paper',
      visualData: {'holes': 4},
    ),

    // 17. FIGURE COUNTING (with visualType: 'figure')
    ReasoningQuestion(
      id: 'fc_1',
      question: 'How many triangles are there in a large triangle divided by 2 vertical lines from the top vertex to the base?',
      options: ['6', '3', '4', '5'],
      correctIndex: 0,
      explanation: 'With 2 lines dividing the base into 3 parts, total triangles = 1 + 2 + 3 = 6.',
      hint: 'Use the formula n(n+1)/2 where n is the number of base segments.',
      category: ReasoningCategory.figureCounting,
      difficulty: ReasoningDifficulty.easy,
      examType: ReasoningExamType.ssc,
      visualType: 'figure',
      visualData: {'segments': 3},
    ),

    // 20. LOGICAL PUZZLES
    ReasoningQuestion(
      id: 'lp_1',
      question: 'Three boxes are labeled Apples, Oranges, and Mixed. ALL labels are wrong. You may pick 1 fruit from 1 box. Which box should you pick from to label all 3 correctly?',
      options: ['Mixed', 'Apples', 'Oranges', 'Any box'],
      correctIndex: 0,
      explanation: 'Pick from "Mixed". Since its label is wrong, it contains only Apples or only Oranges. If you draw an Apple, that box is Apples; then "Oranges" (wrong label) cannot be Oranges or Apples, so it must be Mixed, and "Apples" must be Oranges!',
      hint: 'Start with the box whose label gives you a guaranteed single-fruit deduction.',
      category: ReasoningCategory.logicalPuzzles,
      difficulty: ReasoningDifficulty.hard,
      examType: ReasoningExamType.upsc,
    ),
  ];
}
