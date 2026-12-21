import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../providers/settings_provider.dart';

class SyllabusTrackerModal extends StatefulWidget {
  const SyllabusTrackerModal({super.key});

  @override
  State<SyllabusTrackerModal> createState() => _SyllabusTrackerModalState();
}

class _SyllabusTrackerModalState extends State<SyllabusTrackerModal> {
  static const Color _primary = Color(0xFF5B3DF5);
  static const Color _accent = Color(0xFF8B5CF6);
  static const Color _emerald = Color(0xFF10B981);

  String _selectedExam = 'upsc';
  final Set<String> _checkedTopics = {};
  final Set<String> _starredTopics = {};
  final Set<String> _expandedSubjects = {};
  String _filterMode = 'all'; // 'all', 'pending', 'done', 'starred'
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();
  bool _isLoading = true;

  // Default hardcoded syllabi
  final Map<String, Map<String, dynamic>> _defaultExamSyllabi = {
    'upsc': {
      'title': 'UPSC Prelims (GS-1)',
      'subjects': {
        'Indian Polity & Governance': [
          'Preamble, Fundamental Rights & Duties',
          'Directive Principles of State Policy (DPSP)',
          'Parliament, Lok Sabha & Rajya Sabha',
          'Supreme Court & High Courts',
          'Panchayati Raj & 73rd/74th Amendments',
          'Constitutional Bodies (Election Comm, UPSC, CAG)',
        ],
        'Modern Indian History': [
          'Revolt of 1857 & Early Resistance',
          'Socio-Religious Reform Movements',
          'Indian National Congress & Moderate Phase',
          'Gandhian Era (Non-Cooperation, Civil Disobedience)',
          'Quit India Movement & INA',
          'Partition & Independence 1947',
        ],
        'Geography of India & World': [
          'Physiography of India (Himalayas, Peninsular)',
          'Drainage System & River Basins',
          'Monsoon Mechanism & Indian Climate',
          'Soils & Natural Vegetation of India',
          'World Geography: Climatology & Oceanography',
        ],
        'Indian Economy': [
          'National Income & GDP Accounting',
          'Inflation & Monetary Policy (RBI, Repo Rate)',
          'Fiscal Policy & Union Budget',
          'Banking Sector Reforms & NPAs',
          'External Sector & Balance of Payments (BoP)',
        ],
      },
    },
    'ssc_cgl': {
      'title': 'SSC CGL Tier 1',
      'subjects': {
        'General Awareness': [
          'Indian Constitution & Articles',
          'Modern History & Freedom Struggle',
          'Static GK: Dances, Festivals & Awards',
          'General Science: Physics, Chemistry & Biology',
          'Economics & Financial Awareness',
        ],
        'Quantitative Aptitude': [
          'Percentages & Profit and Loss',
          'Ratio, Proportion & Mixture',
          'Time, Speed, Distance & Trains',
          'Algebra & Linear Equations',
          'Geometry & Mensuration 2D/3D',
          'Trigonometry & Heights and Distances',
        ],
        'General Intelligence & Reasoning': [
          'Analogy & Classification',
          'Blood Relations & Direction Sense',
          'Coding-Decoding & Syllogism',
          'Series Completion (Number & Letter)',
          'Non-Verbal Reasoning (Paper Folding, Mirror)',
        ],
      },
    },
    'banking': {
      'title': 'Banking (IBPS / SBI)',
      'subjects': {
        'Quantitative Aptitude': [
          'Simplification & Approximation',
          'Data Interpretation (Bar, Pie, Table)',
          'Number Series & Quadratic Equations',
          'Arithmetic: Simple & Compound Interest',
          'Probability & Permutation-Combination',
        ],
        'Reasoning Ability': [
          'Seating Arrangement (Circular & Linear)',
          'Puzzles (Floor, Box & Date-Based)',
          'Inequality & Syllogism',
          'Input-Output & Coding-Decoding',
        ],
        'Banking & Financial Awareness': [
          'RBI Functions & Monetary Policy',
          'Banking Ombudsman & Priority Sector Lending',
          'Financial Instruments (Call Money, T-Bills)',
          'Current Affairs (Last 6 Months)',
        ],
      },
    },
  };

  Map<String, Map<String, dynamic>> _examSyllabi = {};
  Map<String, Map<String, List<String>>> _customSubjects = {};
  Map<String, String> _customExams = {};

  static const List<Color> _subjectPalette = [
    Color(0xFF5B3DF5),
    Color(0xFF059669),
    Color(0xFFEA580C),
    Color(0xFF2563EB),
    Color(0xFFE11D48),
    Color(0xFF0D9488),
  ];

  @override
  void initState() {
    super.initState();
    _loadAllSyllabusData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadAllSyllabusData() async {
    final prefs = await SharedPreferences.getInstance();
    final savedChecked = prefs.getStringList('syllabus_checked_topics') ?? [];
    final savedStarred =
        prefs.getStringList('syllabus_revision_stars_v1') ?? [];
    final savedExam = prefs.getString('syllabus_selected_exam') ?? 'upsc';

    final Map<String, Map<String, dynamic>> merged = {};
    _defaultExamSyllabi.forEach((k, v) {
      final subMap = <String, List<String>>{};
      (v['subjects'] as Map<String, dynamic>).forEach((subK, subV) {
        subMap[subK] = List<String>.from(subV as List);
      });
      merged[k] = {
        'title': v['title'] as String,
        'subjects': subMap,
      };
    });

    final customExamsJson = prefs.getString('syllabus_custom_exams_v2');
    if (customExamsJson != null) {
      try {
        final decoded = jsonDecode(customExamsJson) as Map<String, dynamic>;
        _customExams = decoded.map((k, v) => MapEntry(k, v.toString()));
        _customExams.forEach((id, title) {
          merged.putIfAbsent(
              id,
              () => {
                    'title': title,
                    'subjects': <String, List<String>>{},
                  });
        });
      } catch (_) {}
    }

    final customSubjectsJson = prefs.getString('syllabus_custom_subjects_v2');
    if (customSubjectsJson != null) {
      try {
        final decoded = jsonDecode(customSubjectsJson) as Map<String, dynamic>;
        decoded.forEach((examId, subObj) {
          final examSubs = merged.putIfAbsent(
              examId,
              () => {
                    'title': _customExams[examId] ?? examId.toUpperCase(),
                    'subjects': <String, List<String>>{},
                  })['subjects'] as Map<String, List<String>>;

          final subMap = subObj as Map<String, dynamic>;
          subMap.forEach((subName, topicsList) {
            final list =
                (topicsList as List<dynamic>).map((e) => e.toString()).toList();
            examSubs[subName] = list;
            _customSubjects.putIfAbsent(examId, () => {})[subName] = list;
          });
        });
      } catch (_) {}
    }

    final activeExam = merged.containsKey(savedExam) ? savedExam : 'upsc';
    final initialSubjects =
        (merged[activeExam]?['subjects'] as Map<String, List<String>>?) ?? {};

    setState(() {
      _examSyllabi = merged;
      _checkedTopics.addAll(savedChecked);
      _starredTopics.addAll(savedStarred);
      _selectedExam = activeExam;
      if (initialSubjects.isNotEmpty) {
        _expandedSubjects.add(initialSubjects.keys.first);
      }
      _isLoading = false;
    });
  }

  Future<void> _saveCustomData() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('syllabus_custom_exams_v2', jsonEncode(_customExams));
    await prefs.setString(
        'syllabus_custom_subjects_v2', jsonEncode(_customSubjects));
    await prefs.setStringList(
        'syllabus_checked_topics', _checkedTopics.toList());
    await prefs.setStringList(
        'syllabus_revision_stars_v1', _starredTopics.toList());
    await prefs.setString('syllabus_selected_exam', _selectedExam);
  }

  Future<void> _toggleTopic(String topicKey) async {
    setState(() {
      if (_checkedTopics.contains(topicKey)) {
        _checkedTopics.remove(topicKey);
      } else {
        _checkedTopics.add(topicKey);
      }
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
        'syllabus_checked_topics', _checkedTopics.toList());
  }

  Future<void> _toggleStar(String topicKey) async {
    setState(() {
      if (_starredTopics.contains(topicKey)) {
        _starredTopics.remove(topicKey);
      } else {
        _starredTopics.add(topicKey);
      }
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
        'syllabus_revision_stars_v1', _starredTopics.toList());
  }

  Future<void> _setExam(String examId) async {
    final subs =
        (_examSyllabi[examId]?['subjects'] as Map<String, List<String>>?) ?? {};
    setState(() {
      _selectedExam = examId;
      _expandedSubjects.clear();
      if (subs.isNotEmpty) {
        _expandedSubjects.add(subs.keys.first);
      }
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('syllabus_selected_exam', examId);
  }

  void _showAddSubjectCategoryDialog() {
    final nameController = TextEditingController();
    final firstTopicController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Row(
          children: [
            Icon(Icons.create_new_folder_outlined, color: _primary),
            SizedBox(width: 8),
            Text('Add Subject / Category',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Add a new subject to ${_examSyllabi[_selectedExam]?['title'] ?? 'this exam'}:',
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: nameController,
              decoration: InputDecoration(
                labelText: 'Category / Subject Name *',
                hintText: 'e.g. General Science, Ethics',
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: firstTopicController,
              decoration: InputDecoration(
                labelText: 'First Topic Title (Optional)',
                hintText: 'e.g. Fundamental Concepts & Principles',
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                isDense: true,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () {
              final subName = nameController.text.trim();
              final topic = firstTopicController.text.trim();
              if (subName.isNotEmpty) {
                final currentExam = _examSyllabi[_selectedExam]!;
                final subjects =
                    currentExam['subjects'] as Map<String, List<String>>;

                setState(() {
                  final list = subjects.putIfAbsent(subName, () => []);
                  if (topic.isNotEmpty && !list.contains(topic)) {
                    list.add(topic);
                  }
                  final customList = _customSubjects
                      .putIfAbsent(_selectedExam, () => {})
                      .putIfAbsent(subName, () => []);
                  if (topic.isNotEmpty && !customList.contains(topic)) {
                    customList.add(topic);
                  }
                  _expandedSubjects.add(subName);
                });

                _saveCustomData();
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Subject "$subName" added to Syllabus!'),
                    backgroundColor: _emerald,
                  ),
                );
              }
            },
            child: const Text('Save Category'),
          ),
        ],
      ),
    );
  }

  void _showAddCustomExamDialog() {
    final examTitleController = TextEditingController();
    final firstSubjectController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Row(
          children: [
            Icon(Icons.school_outlined, color: _primary),
            SizedBox(width: 8),
            Text('Add Target Exam / Syllabus',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Create a new exam track with its own subjects & topics:',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: examTitleController,
              decoration: InputDecoration(
                labelText: 'Exam Name *',
                hintText: 'e.g. State PSC, Railway RRB, CTET',
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: firstSubjectController,
              decoration: InputDecoration(
                labelText: 'First Subject (Optional)',
                hintText: 'e.g. General Studies & Aptitude',
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                isDense: true,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () {
              final title = examTitleController.text.trim();
              final firstSub = firstSubjectController.text.trim();
              if (title.isNotEmpty) {
                final id = 'custom_${DateTime.now().millisecondsSinceEpoch}';
                final subMap = <String, List<String>>{};
                if (firstSub.isNotEmpty) {
                  subMap[firstSub] = [];
                  _customSubjects.putIfAbsent(id, () => {})[firstSub] = [];
                }

                setState(() {
                  _customExams[id] = title;
                  _examSyllabi[id] = {
                    'title': title,
                    'subjects': subMap,
                  };
                  _selectedExam = id;
                  _expandedSubjects.clear();
                  if (firstSub.isNotEmpty) _expandedSubjects.add(firstSub);
                });

                _saveCustomData();
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('New Syllabus "$title" created!'),
                    backgroundColor: _emerald,
                  ),
                );
              }
            },
            child: const Text('Create Exam'),
          ),
        ],
      ),
    );
  }

  void _showAddTopicDialog(String subjectName) {
    final topicController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text('Add Topic to $subjectName',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
        content: TextField(
          controller: topicController,
          autofocus: true,
          decoration: InputDecoration(
            labelText: 'Topic Title *',
            hintText: 'e.g. Monetary Policy & RBI Functions',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            isDense: true,
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () {
              final top = topicController.text.trim();
              if (top.isNotEmpty) {
                final currentExam = _examSyllabi[_selectedExam]!;
                final subjects =
                    currentExam['subjects'] as Map<String, List<String>>;

                setState(() {
                  subjects.putIfAbsent(subjectName, () => []).add(top);
                  _customSubjects
                      .putIfAbsent(_selectedExam, () => {})
                      .putIfAbsent(subjectName, () => [])
                      .add(top);
                  _expandedSubjects.add(subjectName);
                });

                _saveCustomData();
                Navigator.pop(ctx);
              }
            },
            child: const Text('Add Topic'),
          ),
        ],
      ),
    );
  }

  void _deleteCustomTopic(String subjectName, String topic) {
    final key = '$_selectedExam::$subjectName::$topic';
    final wasChecked = _checkedTopics.contains(key);
    final wasStarred = _starredTopics.contains(key);
    setState(() {
      final currentExam = _examSyllabi[_selectedExam]!;
      final subjects = currentExam['subjects'] as Map<String, List<String>>;
      subjects[subjectName]?.remove(topic);
      _customSubjects[_selectedExam]?[subjectName]?.remove(topic);
      _checkedTopics.remove(key);
      _starredTopics.remove(key);
    });
    _saveCustomData();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Removed "$topic"'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () {
            setState(() {
              final subjects = _examSyllabi[_selectedExam]!['subjects']
                  as Map<String, List<String>>;
              subjects.putIfAbsent(subjectName, () => []).add(topic);
              _customSubjects
                  .putIfAbsent(_selectedExam, () => {})
                  .putIfAbsent(subjectName, () => [])
                  .add(topic);
              if (wasChecked) _checkedTopics.add(key);
              if (wasStarred) _starredTopics.add(key);
            });
            _saveCustomData();
          },
        ),
      ),
    );
  }

  void _deleteCustomExam(String examId) {
    final title = _customExams[examId] ?? 'Custom Exam';
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Delete Custom Exam?',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        content: Text(
            'Remove "$title" and all its custom subjects from Syllabus Tracker?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () {
              Navigator.pop(ctx);
              setState(() {
                _customExams.remove(examId);
                _customSubjects.remove(examId);
                _examSyllabi.remove(examId);
                _checkedTopics.removeWhere((k) => k.startsWith('$examId::'));
                _starredTopics.removeWhere((k) => k.startsWith('$examId::'));
                _selectedExam = 'upsc';
              });
              _saveCustomData();
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<SettingsProvider>(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final screenH = MediaQuery.of(context).size.height;

    if (_isLoading) {
      return const Dialog(
        child: Padding(
            padding: EdgeInsets.all(28), child: CircularProgressIndicator()),
      );
    }

    final examData = _examSyllabi[_selectedExam] ?? _examSyllabi['upsc']!;
    final subjects = examData['subjects'] as Map<String, List<String>>;

    int totalTopics = 0;
    int completedTopics = 0;
    int starredCount = 0;

    subjects.forEach((sub, topics) {
      totalTopics += topics.length;
      for (final t in topics) {
        final key = '$_selectedExam::$sub::$t';
        if (_checkedTopics.contains(key)) completedTopics++;
        if (_starredTopics.contains(key)) starredCount++;
      }
    });

    final pendingTopics = (totalTopics - completedTopics).clamp(0, totalTopics);
    final progressRatio =
        totalTopics > 0 ? (completedTopics / totalTopics).clamp(0.0, 1.0) : 0.0;
    final pct = (progressRatio * 100).round();
    final query = _searchQuery.trim().toLowerCase();

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 18),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      clipBehavior: Clip.antiAlias,
      child: Container(
        constraints: BoxConstraints(maxWidth: 560, maxHeight: screenH * 0.90),
        color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF6F5FF),
        child: Column(
          children: [
            // 1. Sleek Indigo-Purple Header
            Container(
              padding: const EdgeInsets.fromLTRB(16, 14, 10, 12),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [_primary, _accent],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.18),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.fact_check_rounded,
                        color: Colors.white, size: 22),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Syllabus Tracker',
                          style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 17),
                        ),
                        Text(
                          'Track chapters, pending topics & revision stars',
                          style:
                              TextStyle(color: Colors.white70, fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
                  if (settings.canDelete &&
                      _customExams.containsKey(_selectedExam))
                    IconButton(
                      tooltip: 'Delete Custom Exam',
                      icon: const Icon(Icons.delete_outline_rounded,
                          color: Colors.white70, size: 20),
                      onPressed: () => _deleteCustomExam(_selectedExam),
                    ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),

            // 2. Exam Switcher Pill Row
            Container(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
              color: isDark ? const Color(0xFF1E293B) : Colors.white,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _buildExamChip('upsc', 'UPSC CSE'),
                    const SizedBox(width: 7),
                    _buildExamChip('ssc_cgl', 'SSC CGL'),
                    const SizedBox(width: 7),
                    _buildExamChip('banking', 'Banking'),
                    ..._customExams.entries.map((e) => Padding(
                          padding: const EdgeInsets.only(left: 7),
                          child: _buildExamChip(e.key, e.value),
                        )),
                    if (settings.canEdit) ...[
                      const SizedBox(width: 7),
                      InkWell(
                        onTap: _showAddCustomExamDialog,
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 11, vertical: 7),
                          decoration: BoxDecoration(
                            color: _primary.withOpacity(0.10),
                            borderRadius: BorderRadius.circular(20),
                            border:
                                Border.all(color: _primary.withOpacity(0.35)),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.add_rounded,
                                  size: 15, color: _primary),
                              SizedBox(width: 3),
                              Text(
                                'New Exam',
                                style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.bold,
                                    color: _primary),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            // 3. Hero Progress Dashboard Card + Search & Filter
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF1E293B) : Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                          color: isDark
                              ? Colors.white10
                              : const Color(0xFFE9E5FF)),
                      boxShadow: [
                        BoxShadow(
                          color: _primary.withOpacity(0.06),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 62,
                          height: 62,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              CircularProgressIndicator(
                                value: progressRatio,
                                strokeWidth: 6.5,
                                backgroundColor: isDark
                                    ? Colors.white12
                                    : const Color(0xFFEDE9FE),
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  pct == 100 ? _emerald : _primary,
                                ),
                              ),
                              Text(
                                '$pct%',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                  color: pct == 100 ? _emerald : _primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                examData['title'] as String,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14.5,
                                  color: isDark
                                      ? Colors.white
                                      : const Color(0xFF1E293B),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                children: [
                                  _miniStatBadge(
                                      '$completedTopics Done', _emerald),
                                  _miniStatBadge('$pendingTopics Left',
                                      const Color(0xFFEA580C)),
                                  _miniStatBadge('$starredCount Rev ★',
                                      const Color(0xFFF59E0B)),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  // Search + Filter Row
                  TextField(
                    controller: _searchController,
                    onChanged: (v) => setState(() => _searchQuery = v),
                    decoration: InputDecoration(
                      hintText: 'Search subjects or topics...',
                      hintStyle: const TextStyle(fontSize: 12.5),
                      prefixIcon: const Icon(Icons.search_rounded,
                          size: 19, color: _primary),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.close_rounded, size: 18),
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _searchQuery = '');
                              },
                            )
                          : null,
                      filled: true,
                      fillColor:
                          isDark ? const Color(0xFF1E293B) : Colors.white,
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(
                            color: isDark
                                ? Colors.white12
                                : const Color(0xFFE2E8F0)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(
                            color: isDark
                                ? Colors.white12
                                : const Color(0xFFE2E8F0)),
                      ),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _filterPill('all', 'All ($totalTopics)'),
                        const SizedBox(width: 6),
                        _filterPill('pending', 'Pending ($pendingTopics)'),
                        const SizedBox(width: 6),
                        _filterPill('done', 'Done ($completedTopics)'),
                        const SizedBox(width: 6),
                        _filterPill('starred', 'Revision ★ ($starredCount)'),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // 4. Subjects Accordion List
            Expanded(
              child: subjects.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.folder_open_rounded,
                                size: 48, color: _primary.withOpacity(0.5)),
                            const SizedBox(height: 10),
                            Text(
                              'No subjects added to ${examData['title']} yet.\nTap "Add Subject / Category" below to start!',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                  color: Colors.grey, fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                      itemCount: subjects.length,
                      itemBuilder: (ctx, idx) {
                        final entry = subjects.entries.elementAt(idx);
                        final subName = entry.key;
                        final allTopicList = entry.value;
                        final color =
                            _subjectPalette[idx % _subjectPalette.length];

                        final subCompleted = allTopicList.where((t) {
                          return _checkedTopics
                              .contains('$_selectedExam::$subName::$t');
                        }).length;
                        final subRatio = allTopicList.isNotEmpty
                            ? subCompleted / allTopicList.length
                            : 0.0;

                        // Filter topics by search & filter chip
                        final subMatchesQuery = query.isNotEmpty &&
                            subName.toLowerCase().contains(query);
                        final visibleTopics = allTopicList.where((t) {
                          final key = '$_selectedExam::$subName::$t';
                          final isDone = _checkedTopics.contains(key);
                          final isStar = _starredTopics.contains(key);

                          if (_filterMode == 'pending' && isDone) return false;
                          if (_filterMode == 'done' && !isDone) return false;
                          if (_filterMode == 'starred' && !isStar) return false;
                          if (query.isNotEmpty &&
                              !subMatchesQuery &&
                              !t.toLowerCase().contains(query)) {
                            return false;
                          }
                          return true;
                        }).toList();

                        if ((query.isNotEmpty || _filterMode != 'all') &&
                            visibleTopics.isEmpty) {
                          return const SizedBox.shrink();
                        }

                        final isExpanded = query.isNotEmpty ||
                            _filterMode != 'all' ||
                            _expandedSubjects.contains(subName);

                        return Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          decoration: BoxDecoration(
                            color:
                                isDark ? const Color(0xFF1E293B) : Colors.white,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: isExpanded
                                  ? color.withOpacity(0.40)
                                  : (isDark
                                      ? Colors.white10
                                      : const Color(0xFFE9E5FF)),
                            ),
                          ),
                          child: Column(
                            children: [
                              InkWell(
                                borderRadius: BorderRadius.circular(18),
                                onTap: () {
                                  setState(() {
                                    if (_expandedSubjects.contains(subName)) {
                                      _expandedSubjects.remove(subName);
                                    } else {
                                      _expandedSubjects.add(subName);
                                    }
                                  });
                                },
                                child: Padding(
                                  padding:
                                      const EdgeInsets.fromLTRB(12, 12, 10, 12),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 38,
                                        height: 38,
                                        decoration: BoxDecoration(
                                          color: color.withOpacity(0.12),
                                          borderRadius:
                                              BorderRadius.circular(11),
                                        ),
                                        child: Icon(Icons.menu_book_rounded,
                                            color: color, size: 19),
                                      ),
                                      const SizedBox(width: 11),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    subName,
                                                    style: TextStyle(
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      fontSize: 13.5,
                                                      color: isDark
                                                          ? Colors.white
                                                          : const Color(
                                                              0xFF1E293B),
                                                    ),
                                                  ),
                                                ),
                                                Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                      horizontal: 8,
                                                      vertical: 2),
                                                  decoration: BoxDecoration(
                                                    color: (allTopicList
                                                                .isNotEmpty &&
                                                            subCompleted ==
                                                                allTopicList
                                                                    .length)
                                                        ? _emerald
                                                            .withOpacity(0.14)
                                                        : color
                                                            .withOpacity(0.10),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            10),
                                                  ),
                                                  child: Text(
                                                    '$subCompleted/${allTopicList.length}',
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      color: (allTopicList
                                                                  .isNotEmpty &&
                                                              subCompleted ==
                                                                  allTopicList
                                                                      .length)
                                                          ? _emerald
                                                          : color,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 6),
                                            ClipRRect(
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                              child: LinearProgressIndicator(
                                                value: subRatio,
                                                minHeight: 5,
                                                backgroundColor: isDark
                                                    ? Colors.white10
                                                    : Colors.grey.shade200,
                                                valueColor:
                                                    AlwaysStoppedAnimation<
                                                        Color>(
                                                  subRatio == 1.0
                                                      ? _emerald
                                                      : color,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Icon(
                                        isExpanded
                                            ? Icons.keyboard_arrow_up_rounded
                                            : Icons.keyboard_arrow_down_rounded,
                                        color: Colors.grey,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              if (isExpanded) ...[
                                Divider(
                                    height: 1,
                                    color: isDark
                                        ? Colors.white10
                                        : Colors.grey.shade200),
                                if (visibleTopics.isEmpty)
                                  const Padding(
                                    padding: EdgeInsets.all(14),
                                    child: Text(
                                        'No topics in this subject yet.',
                                        style: TextStyle(
                                            fontSize: 12, color: Colors.grey)),
                                  )
                                else
                                  ...visibleTopics.map((topic) {
                                    final key =
                                        '$_selectedExam::$subName::$topic';
                                    final isChecked =
                                        _checkedTopics.contains(key);
                                    final isStarred =
                                        _starredTopics.contains(key);
                                    final isCustomTopic =
                                        _customSubjects[_selectedExam]?[subName]
                                                ?.contains(topic) ==
                                            true;

                                    return InkWell(
                                      onTap: () => _toggleTopic(key),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 12, vertical: 8),
                                        child: Row(
                                          children: [
                                            AnimatedContainer(
                                              duration: const Duration(
                                                  milliseconds: 160),
                                              width: 22,
                                              height: 22,
                                              decoration: BoxDecoration(
                                                color: isChecked
                                                    ? _emerald
                                                    : Colors.transparent,
                                                borderRadius:
                                                    BorderRadius.circular(7),
                                                border: Border.all(
                                                  color: isChecked
                                                      ? _emerald
                                                      : Colors.grey.shade400,
                                                  width: 1.8,
                                                ),
                                              ),
                                              child: isChecked
                                                  ? const Icon(
                                                      Icons.check_rounded,
                                                      size: 15,
                                                      color: Colors.white)
                                                  : null,
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Text(
                                                topic,
                                                style: TextStyle(
                                                  fontSize: 12.8,
                                                  height: 1.3,
                                                  decoration: isChecked
                                                      ? TextDecoration
                                                          .lineThrough
                                                      : null,
                                                  color: isChecked
                                                      ? Colors.grey
                                                      : (isDark
                                                          ? Colors.white
                                                          : const Color(
                                                              0xFF1E293B)),
                                                  fontWeight: isChecked
                                                      ? FontWeight.normal
                                                      : FontWeight.w500,
                                                ),
                                              ),
                                            ),
                                            IconButton(
                                              visualDensity:
                                                  VisualDensity.compact,
                                              tooltip: isStarred
                                                  ? 'Remove Revision Star'
                                                  : 'Flag for Revision',
                                              icon: Icon(
                                                isStarred
                                                    ? Icons.star_rounded
                                                    : Icons
                                                        .star_outline_rounded,
                                                size: 19,
                                                color: isStarred
                                                    ? const Color(0xFFF59E0B)
                                                    : Colors.grey.shade400,
                                              ),
                                              onPressed: () => _toggleStar(key),
                                            ),
                                            if (settings.canDelete &&
                                                isCustomTopic)
                                              IconButton(
                                                visualDensity:
                                                    VisualDensity.compact,
                                                tooltip: 'Remove Topic',
                                                icon: const Icon(
                                                    Icons
                                                        .delete_outline_rounded,
                                                    size: 17,
                                                    color: Colors.redAccent),
                                                onPressed: () =>
                                                    _deleteCustomTopic(
                                                        subName, topic),
                                              ),
                                          ],
                                        ),
                                      ),
                                    );
                                  }),
                                if (settings.canEdit)
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                        12, 2, 12, 10),
                                    child: Align(
                                      alignment: Alignment.centerLeft,
                                      child: TextButton.icon(
                                        icon: Icon(
                                            Icons.add_circle_outline_rounded,
                                            size: 15,
                                            color: color),
                                        label: Text(
                                          'Add topic to $subName',
                                          style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: color),
                                        ),
                                        style: TextButton.styleFrom(
                                          visualDensity: VisualDensity.compact,
                                        ),
                                        onPressed: () =>
                                            _showAddTopicDialog(subName),
                                      ),
                                    ),
                                  ),
                              ],
                            ],
                          ),
                        );
                      },
                    ),
            ),

            // 5. Footer CTA
            if (settings.canManageFolders)
              Container(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E293B) : Colors.white,
                  border: Border(
                    top: BorderSide(
                        color:
                            isDark ? Colors.white10 : const Color(0xFFE9E5FF)),
                  ),
                ),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    icon:
                        const Icon(Icons.add_circle_outline_rounded, size: 18),
                    label: const Text('Add Subject / Category',
                        style: TextStyle(
                            fontSize: 13.5, fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: _showAddSubjectCategoryDialog,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _miniStatBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(
            fontSize: 10.8, fontWeight: FontWeight.bold, color: color),
      ),
    );
  }

  Widget _filterPill(String mode, String label) {
    final sel = _filterMode == mode;
    return InkWell(
      onTap: () => setState(() => _filterMode = mode),
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: sel ? _primary : _primary.withOpacity(0.08),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: sel ? Colors.white : _primary,
          ),
        ),
      ),
    );
  }

  Widget _buildExamChip(String id, String label) {
    final isSel = _selectedExam == id;
    return InkWell(
      onTap: () => _setExam(id),
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        decoration: BoxDecoration(
          color: isSel ? _primary : _primary.withOpacity(0.08),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: isSel ? Colors.white : _primary,
          ),
        ),
      ),
    );
  }
}
