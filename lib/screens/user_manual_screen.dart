import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../data/user_manual_data.dart';
import '../providers/settings_provider.dart';
import '../theme/app_design.dart';

class UserManualScreen extends StatefulWidget {
  final String? initialLanguageCode; // 'en' or 'hi' (defaults to app locale)
  final int initialTopicIndex;

  const UserManualScreen({
    super.key,
    this.initialLanguageCode,
    this.initialTopicIndex = 0,
  });

  @override
  State<UserManualScreen> createState() => _UserManualScreenState();
}

class _UserManualScreenState extends State<UserManualScreen> {
  late bool _isHindi;
  int? _selectedTopicIndex;
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    final appLocale =
        Provider.of<SettingsProvider>(context, listen: false).appLocaleCode;
    _isHindi = (widget.initialLanguageCode ?? appLocale) == 'hi';
    if (widget.initialTopicIndex > 0 &&
        widget.initialTopicIndex < kUserManualTopics.length) {
      _selectedTopicIndex = widget.initialTopicIndex;
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hi = _isHindi;
    final q = _searchCtrl.text.trim().toLowerCase();

    final filtered = kUserManualTopics.where((t) {
      if (q.isEmpty) return true;
      return t.titleEn.toLowerCase().contains(q) ||
          t.titleHi.toLowerCase().contains(q) ||
          t.summaryEn.toLowerCase().contains(q) ||
          t.summaryHi.toLowerCase().contains(q) ||
          t.stepsEn.any((s) => s.toLowerCase().contains(q)) ||
          t.stepsHi.any((s) => s.toLowerCase().contains(q));
    }).toList();

    return PopScope(
      canPop: _selectedTopicIndex == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _selectedTopicIndex != null) {
          setState(() => _selectedTopicIndex = null);
        }
      },
      child: Scaffold(
        backgroundColor:
            isDark ? AppDesign.scaffoldDark : AppDesign.scaffoldLight,
        appBar: AppBar(
          leading: _selectedTopicIndex != null
              ? IconButton(
                  icon: const Icon(Icons.arrow_back_rounded),
                  onPressed: () => setState(() => _selectedTopicIndex = null),
                )
              : null,
          title: Text(
            hi ? 'SmartDesk उपयोगकर्ता मैनुअल' : 'SmartDesk User Manual',
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16.5),
          ),
          backgroundColor: AppDesign.primary,
          foregroundColor: Colors.white,
          elevation: 0,
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  backgroundColor: Colors.white.withOpacity(0.18),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18)),
                ),
                onPressed: () => setState(() => _isHindi = !_isHindi),
                icon: const Icon(Icons.translate_rounded, size: 17),
                label: Text(
                  hi ? 'English देखें' : 'हिन्दी पढ़ें',
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 12),
                ),
              ),
            ),
          ],
        ),
        body: SmartDeskBackdrop(
          forceDark: isDark,
          child: _selectedTopicIndex != null
              ? _buildTopicDetailView(
                  kUserManualTopics[_selectedTopicIndex!], isDark, hi)
              : _buildTopicIndexView(filtered, isDark, hi),
        ),
      ),
    );
  }

  Widget _buildTopicIndexView(List<ManualTopic> items, bool isDark, bool hi) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                decoration: BoxDecoration(
                  gradient:
                      const LinearGradient(colors: AppDesign.heroGradient),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.menu_book_rounded,
                        color: Colors.white, size: 28),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            hi
                                ? '27 पूर्ण ऑफ़लाइन गाइड (हिन्दी व English)'
                                : '27 Complete Offline Guides',
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            hi
                                ? 'किसी भी विषय पर टैप करें और चरण-दर-चरण निर्देश पढ़ें।'
                                : 'Tap any topic below for step-by-step illustrated instructions.',
                            style: const TextStyle(
                                color: Colors.white70, fontSize: 11.5),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _searchCtrl,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: hi
                      ? 'मैनुअल विषय या सुविधा खोजें...'
                      : 'Search manual topics or features...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: qIsEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.clear_rounded),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() {});
                          },
                        ),
                  filled: true,
                  fillColor: isDark ? AppDesign.cardDark : Colors.white,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14)),
                  isDense: true,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: items.isEmpty
              ? Center(
                  child: Text(
                    hi
                        ? 'कोई मिलता-जुलता विषय नहीं मिला।'
                        : 'No matching manual topics found.',
                    style: const TextStyle(color: Colors.grey),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 26),
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, idx) {
                    final topic = items[idx];
                    final realIdx = topic.number - 1;
                    return Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () =>
                            setState(() => _selectedTopicIndex = realIdx),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration:
                              AppDesign.cardDecoration(isDark, radius: 16),
                          child: Row(
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? topic.color.withOpacity(0.2)
                                      : topic.bgColor,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(topic.icon,
                                    color: topic.color, size: 22),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${topic.number}. ${topic.title(hi)}',
                                      style: AppDesign.cardTitle(isDark)
                                          .copyWith(fontSize: 13.5),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      topic.summary(hi),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                          fontSize: 11.5, color: Colors.grey),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(Icons.chevron_right_rounded,
                                  color: Colors.grey),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  bool get qIsEmpty => _searchCtrl.text.trim().isEmpty;

  Widget _buildTopicDetailView(ManualTopic topic, bool isDark, bool hi) {
    final steps = topic.steps(hi);
    final chips = topic.visualChips(hi);

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Illustrated Visual Preview Banner for the feature
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        topic.color.withOpacity(isDark ? 0.28 : 0.14),
                        topic.color.withOpacity(isDark ? 0.10 : 0.04),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: topic.color.withOpacity(0.28)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 26,
                            backgroundColor: topic.color,
                            child:
                                Icon(topic.icon, color: Colors.white, size: 28),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  hi
                                      ? 'अनुभाग ${topic.number} / 27'
                                      : 'Section ${topic.number} of 27',
                                  style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: topic.color),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  topic.title(hi),
                                  style: AppDesign.sectionTitle(isDark)
                                      .copyWith(fontSize: 16),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        topic.summary(hi),
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.4,
                          color: isDark
                              ? Colors.white70
                              : AppDesign.textPrimaryLight,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: chips.map((c) {
                          return Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: isDark ? Colors.white10 : Colors.white,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                  color: topic.color.withOpacity(0.3)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.check_circle_rounded,
                                    size: 13, color: topic.color),
                                const SizedBox(width: 5),
                                Text(c,
                                    style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: topic.color)),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),
                Text(
                  hi ? 'चरण-दर-चरण उपयोग विधि' : 'Step-by-Step Instructions',
                  style: AppDesign.sectionTitle(isDark),
                ),
                const SizedBox(height: 10),

                ...List.generate(steps.length, (i) {
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(13),
                    decoration: AppDesign.cardDecoration(isDark, radius: 14),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          radius: 13,
                          backgroundColor: topic.color.withOpacity(0.16),
                          child: Text(
                            '${i + 1}',
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: topic.color),
                          ),
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Text(
                            steps[i],
                            style: TextStyle(
                              fontSize: 13.5,
                              height: 1.45,
                              color: isDark
                                  ? Colors.white
                                  : AppDesign.textPrimaryLight,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }),

                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: AppDesign.orangeBg.withOpacity(isDark ? 0.16 : 0.8),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                        color: AppDesign.orangeAccent.withOpacity(0.35)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.lightbulb_rounded,
                          color: AppDesign.orangeAccent, size: 19),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          '${hi ? "सुझाव:" : "Pro Tip:"} ${topic.tip(hi)}',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: isDark
                                ? Colors.amber.shade200
                                : const Color(0xFF9A3412),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),

        // Prev / Next Topic Footer
        Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
          decoration: BoxDecoration(
            color: isDark ? AppDesign.cardDark : Colors.white,
            border:
                Border(top: BorderSide(color: Colors.grey.withOpacity(0.2))),
          ),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: topic.number > 1
                      ? () =>
                          setState(() => _selectedTopicIndex = topic.number - 2)
                      : null,
                  icon: const Icon(Icons.chevron_left_rounded),
                  label: Text(hi ? 'पिछला' : 'Previous'),
                ),
              ),
              const SizedBox(width: 10),
              TextButton(
                onPressed: () => setState(() => _selectedTopicIndex = null),
                child: Text(hi ? 'सभी विषय' : 'Index'),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                      backgroundColor: AppDesign.primary,
                      foregroundColor: Colors.white),
                  onPressed: topic.number < kUserManualTopics.length
                      ? () => setState(() => _selectedTopicIndex = topic.number)
                      : null,
                  icon: const Icon(Icons.chevron_right_rounded),
                  label: Text(hi ? 'अगला' : 'Next'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
