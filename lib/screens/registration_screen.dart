import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../l10n/l10n_ext.dart';
import '../providers/settings_provider.dart';
import '../services/daily_briefing_service.dart';
import '../widgets/app_logo.dart';
import 'main_screen.dart';

class RegistrationScreen extends StatefulWidget {
  final VoidCallback? onRegistered;
  final bool isAddingNewProfile;

  const RegistrationScreen({
    super.key,
    this.onRegistered,
    this.isAddingNewProfile = false,
  });

  @override
  State<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends State<RegistrationScreen>
    with TickerProviderStateMixin {
  static const Color _purple = Color(0xFF5B3DF5);
  static const Color _blueBtn = Color(0xFF5B3DF5);
  static const Color _brightPurple = Color(0xFF8B5CF6);
  static const Color _softLavenderBg = Color(0xFFF6F5FF);
  static const Color _softLavenderCard = Color(0xFFEDE9FE);

  final PageController _onboardingController = PageController();
  late final AnimationController _floatCtrl;
  int _onboardingPage = 0;
  bool _showFormStep = false;

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _pinController = TextEditingController();
  String _selectedStream = 'Computer Science & IT';
  String? _profileImagePath;
  bool _isSaving = false;
  bool _obscurePin = false;
  bool _enablePinLock = false;
  final List<String> _selectedDailyTopics = [
    'Motivation',
    'Indian Polity',
    'Science & Tech'
  ];

  final List<String> _streams = [
    'Computer Science & IT',
    'General Competitive Exams',
    'DSSSB / Teaching Exam',
    'SSC / CGL / CHSL',
    'UPSC / State PSC',
    'Banking / IBPS / SBI',
    'Railway (RRB)',
    'GATE / Engineering',
  ];

  @override
  void initState() {
    super.initState();
    _showFormStep = widget.isAddingNewProfile;
    _floatCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _floatCtrl.dispose();
    _onboardingController.dispose();
    _nameController.dispose();
    _pinController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: source,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 85,
      );
      if (picked != null) {
        setState(() {
          _profileImagePath = picked.path;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not select image: $e')),
        );
      }
    }
  }

  void _showImagePickerModal() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Select Profile Picture',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: _softLavenderCard,
                  child: Icon(Icons.camera_alt_rounded, color: _purple),
                ),
                title: const Text('Take Photo from Camera'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickImage(ImageSource.camera);
                },
              ),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: _softLavenderCard,
                  child: Icon(Icons.photo_library_rounded, color: _purple),
                ),
                title: const Text('Choose from Gallery'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickImage(ImageSource.gallery);
                },
              ),
              if (_profileImagePath != null)
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFFFEF2F2),
                    child: Icon(Icons.delete_outline, color: Colors.red),
                  ),
                  title: const Text('Remove Photo',
                      style: TextStyle(color: Colors.red)),
                  onTap: () {
                    Navigator.pop(ctx);
                    setState(() => _profileImagePath = null);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _submitRegistration() async {
    if (_isSaving) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _isSaving = true);
    try {
      final settings = Provider.of<SettingsProvider>(context, listen: false);

      await DailyBriefingService.instance.initialize();
      await DailyBriefingService.instance
          .setSelectedTopics(_selectedDailyTopics);

      await settings.registerUser(
        name: _nameController.text.trim(),
        pin: _pinController.text.trim(),
        profilePicturePath: _profileImagePath,
        targetExam: _selectedStream,
        createNew: widget.isAddingNewProfile,
        enablePinLock: _enablePinLock,
      );

      if (!mounted) return;
      if (widget.onRegistered != null) {
        widget.onRegistered!();
      } else {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const MainScreen()),
          (route) => false,
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Could not save profile: $e'),
              backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<SettingsProvider>(context);
    if (_showFormStep) {
      return _buildRegistrationFormScaffold(context, settings);
    }
    return _buildOnboardingShowcase(context, settings);
  }

  Widget _buildRegLanguageToggle(SettingsProvider settings,
      {bool onDarkBg = true}) {
    final isHi = settings.appLocaleCode == 'hi';
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: onDarkBg
            ? Colors.white.withOpacity(0.14)
            : _purple.withOpacity(0.10),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: onDarkBg ? Colors.white24 : _purple.withOpacity(0.28),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final lang in [('en', 'EN'), ('hi', 'हिन्दी')])
            GestureDetector(
              onTap: () => settings.setAppLocale(lang.$1),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
                decoration: BoxDecoration(
                  color: ((lang.$1 == 'hi') == isHi)
                      ? _purple
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  lang.$2,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: ((lang.$1 == 'hi') == isHi)
                        ? Colors.white
                        : (onDarkBg ? Colors.white70 : _purple),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ==================== STEP 1: DARK HERO ONBOARDING SHOWCASE ====================

  Widget _buildOnboardingShowcase(
      BuildContext context, SettingsProvider settings) {
    final l10n = context.l10n;
    final isHi = settings.appLocaleCode == 'hi';
    final slides = isHi
        ? const [
            (
              title: 'आपका स्मार्ट\nस्टडी डेस्क',
              subtitle:
                  'लाइव मौसम व AQI, स्टडी कैलेंडर, परीक्षा काउंटडाउन और पठन ट्रैकर।',
              header: 'SmartDesk होम',
            ),
            (
              title: 'व्यवस्थित नोट्स,\nटॉपिक व PDF',
              subtitle:
                  'विषय वर्कस्पेस, उप-विषय, PDF आयात और गलतियों का रिवीज़न।',
              header: 'अध्ययन • नोट्स',
            ),
            (
              title: 'ऑल-इन-वन\nफ़ाइल रीडर',
              subtitle:
                  'PDF, PPTX, Word, Excel और Markdown फ़ाइलें आसानी से पढ़ें।',
              header: 'फ़ाइल व्यूअर',
            ),
            (
              title: 'AI क्विज़, वॉयस\nनोट्स व फ्लैशकार्ड',
              subtitle:
                  'लेक्चर रिकॉर्ड करें, स्मार्ट क्विज़ बनाएं और पूरी तरह ऑफ़लाइन पढ़ें।',
              header: 'क्विज़ और AI',
            ),
            (
              title: 'सुविचार, GK व\nरिमाइंडर अलार्म',
              subtitle:
                  'प्रेरक सुविचार, GK तथ्य और दैनिक रिमाइंडर अलार्म प्राप्त करें।',
              header: 'अलार्म व सुविचार',
            ),
          ]
        : const [
            (
              title: 'Your Smart\nStudy Desk',
              subtitle:
                  'Live Weather & AQI, interactive study calendar, exam countdowns, and 1-tap reading tracker.',
              header: 'SmartDesk Home',
            ),
            (
              title: 'Organized Notes,\nTopics & PDFs',
              subtitle:
                  'Subject workspaces with pastel categories, nested topics, PDF imports, and mistake revision.',
              header: 'Study • Notes',
            ),
            (
              title: 'All-in-one\nDocument Reader',
              subtitle:
                  'Open PDF, PPT, Word, Excel & Markdown files seamlessly — even from your file manager.',
              header: 'All Document Reader',
            ),
            (
              title: 'AI Quiz, Voice\nNotes & Flashcards',
              subtitle:
                  'Record lecture audio notes, generate smart quizzes, and revise anywhere completely offline.',
              header: 'Quiz & AI Tutor',
            ),
            (
              title: 'Daily Quotes, GK\n& Notifications',
              subtitle:
                  'Start every morning with motivational quote notifications, GK facts, and daily checklist reminders.',
              header: 'Quotes & Calendar',
            ),
          ];

    return Scaffold(
      backgroundColor: const Color(0xFF0E131D),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF1A1F2E),
              Color(0xFF111520),
              Color(0xFF0A0D14),
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Top bar: App badge + Skip
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 10, 14, 4),
                child: Row(
                  children: [
                    const AppLogo(size: 30),
                    const SizedBox(width: 8),
                    const Text(
                      'SmartDesk',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const Spacer(),
                    _buildRegLanguageToggle(settings, onDarkBg: true),
                    const SizedBox(width: 6),
                    TextButton(
                      onPressed: () => setState(() => _showFormStep = true),
                      child: Text(
                        l10n.regSkip,
                        style: const TextStyle(
                            color: Colors.white70, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),

              // Main PageView: Tilted Phone Preview + Headline
              Expanded(
                child: PageView.builder(
                  controller: _onboardingController,
                  itemCount: slides.length,
                  onPageChanged: (i) => setState(() => _onboardingPage = i),
                  itemBuilder: (ctx, idx) {
                    final slide = slides[idx];
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Column(
                        children: [
                          Expanded(
                            child: Center(
                              child: _buildHeroPhoneShowcase(idx, slide.header),
                            ),
                          ),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              slide.title,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 28,
                                fontWeight: FontWeight.w800,
                                height: 1.15,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              slide.subtitle,
                              style: TextStyle(
                                color: Colors.white.withOpacity(0.72),
                                fontSize: 13.5,
                                height: 1.4,
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                        ],
                      ),
                    );
                  },
                ),
              ),

              // Bottom Bar: Dot Indicators + "Next" / "Get Started" Pill Button
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 6, 22, 22),
                child: Row(
                  children: [
                    Row(
                      children: List.generate(slides.length, (i) {
                        final active = i == _onboardingPage;
                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 240),
                          margin: const EdgeInsets.only(right: 6),
                          width: active ? 22 : 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: active ? _blueBtn : Colors.white24,
                            borderRadius: BorderRadius.circular(6),
                          ),
                        );
                      }),
                    ),
                    const Spacer(),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _blueBtn,
                        foregroundColor: Colors.white,
                        elevation: 6,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 28, vertical: 13),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(26)),
                      ),
                      onPressed: () {
                        if (_onboardingPage < slides.length - 1) {
                          _onboardingController.nextPage(
                            duration: const Duration(milliseconds: 320),
                            curve: Curves.easeOutCubic,
                          );
                        } else {
                          setState(() => _showFormStep = true);
                        }
                      },
                      child: Text(
                        _onboardingPage == slides.length - 1
                            ? l10n.regGetStarted
                            : l10n.regNext,
                        style: const TextStyle(
                            fontSize: 14.5, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeroPhoneShowcase(int slideIndex, String headerTitle) {
    return AnimatedBuilder(
      animation: _floatCtrl,
      builder: (context, _) {
        final bob = math.sin(_floatCtrl.value * math.pi) * 6.0;
        return SizedBox(
          width: 310,
          height: 360,
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              // Subtle ambient glow behind phone
              Container(
                width: 240,
                height: 240,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      _purple.withOpacity(0.32),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),

              // Tilted Phone Frame
              Transform.rotate(
                angle: -0.06,
                child: Container(
                  width: 205,
                  height: 330,
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F172A),
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: Colors.white24, width: 2),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.55),
                        blurRadius: 28,
                        offset: const Offset(0, 14),
                      ),
                    ],
                  ),
                  child: Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(22),
                    ),
                    padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.menu_rounded,
                                size: 13, color: Color(0xFF1E293B)),
                            const SizedBox(width: 5),
                            Expanded(
                              child: Text(
                                headerTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 5, vertical: 2),
                              decoration: BoxDecoration(
                                color:
                                    const Color(0xFF5B3DF5).withOpacity(0.12),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text(
                                'AI',
                                style: TextStyle(
                                    fontSize: 7.5,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF5B3DF5)),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 7),
                        Expanded(child: _buildPhoneScreenContent(slideIndex)),
                      ],
                    ),
                  ),
                ),
              ),

              // Floating 3D-style Badges matching each screen
              Positioned(
                left: 6,
                top: 84 + bob,
                child: _buildFloatingAppBadge(
                  label: switch (slideIndex) {
                    0 => 'AQI',
                    1 => 'CS',
                    2 => 'W',
                    3 => 'AI',
                    _ => 'GK',
                  },
                  color: const Color(0xFF2563EB),
                  tilt: -0.14,
                ),
              ),
              Positioned(
                right: 4,
                top: 48 - bob,
                child: _buildFloatingAppBadge(
                  label: switch (slideIndex) {
                    0 => '28°',
                    1 => 'NOTE',
                    2 => 'PDF',
                    3 => 'MIC',
                    _ => '🔔',
                  },
                  color: const Color(0xFFEF4444),
                  tilt: 0.12,
                  isLarge: true,
                ),
              ),
              Positioned(
                left: 16,
                bottom: 54 - bob * 0.7,
                child: _buildFloatingAppBadge(
                  label: switch (slideIndex) {
                    0 => 'CAL',
                    1 => 'DB',
                    2 => 'P',
                    3 => 'QZ',
                    _ => '✓',
                  },
                  color: const Color(0xFFF97316),
                  tilt: 0.10,
                ),
              ),
              Positioned(
                right: 10,
                bottom: 84 + bob * 0.8,
                child: _buildFloatingAppBadge(
                  label: switch (slideIndex) {
                    0 => '★',
                    1 => 'OS',
                    2 => 'X',
                    3 => 'FC',
                    _ => 'Q',
                  },
                  color: const Color(0xFF10B981),
                  tilt: -0.10,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPhoneScreenContent(int slideIndex) {
    // 0: SmartDesk Home Dashboard Preview
    if (slideIndex == 0) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                  colors: [Color(0xFF4F46E5), Color(0xFF8B5CF6)]),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('26°C • Delhi',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 8.5,
                              fontWeight: FontWeight.w800)),
                      Text('Dec 14 • 09:30 AM',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              TextStyle(color: Colors.white70, fontSize: 6.8)),
                    ],
                  ),
                ),
                SizedBox(width: 4),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text('AQI 94',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 8.5,
                            fontWeight: FontWeight.w800)),
                    Text('Satisfactory',
                        style: TextStyle(
                            color: Color(0xFFA7F3D0),
                            fontSize: 6.8,
                            fontWeight: FontWeight.w700)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: const Row(
              children: [
                Icon(Icons.track_changes_rounded,
                    size: 14, color: Color(0xFF5B3DF5)),
                SizedBox(width: 5),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Target Exam Countdown',
                          style: TextStyle(
                              fontSize: 8,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F172A))),
                      Text('42 Days Left • Stay Focused',
                          style: TextStyle(fontSize: 6.8, color: Colors.grey)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          const Row(
            children: [
              Expanded(
                  child: _MiniFeatureCard(
                      label: 'Vault',
                      color: Color(0xFFF3EFFE),
                      accent: Color(0xFF5B3DF5),
                      icon: Icons.lock_rounded)),
              SizedBox(width: 5),
              Expanded(
                  child: _MiniFeatureCard(
                      label: 'E Book',
                      color: Color(0xFFE8FBF0),
                      accent: Color(0xFF059669),
                      icon: Icons.menu_book_rounded)),
            ],
          ),
          const SizedBox(height: 5),
          const Row(
            children: [
              Expanded(
                  child: _MiniFeatureCard(
                      label: 'Games',
                      color: Color(0xFFFFF2E6),
                      accent: Color(0xFFEA580C),
                      icon: Icons.sports_esports_rounded)),
              SizedBox(width: 5),
              Expanded(
                  child: _MiniFeatureCard(
                      label: 'Cards',
                      color: Color(0xFFEAF2FF),
                      accent: Color(0xFF2563EB),
                      icon: Icons.style_rounded)),
            ],
          ),
          const Spacer(),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF2E6),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                'PDF • XLS • PPT • DOC Viewer',
                style: TextStyle(
                    fontSize: 7.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFFEA580C)),
              ),
            ),
          ),
        ],
      );
    }

    // 1: Study Hub (Notes & Pastel Categories) Preview
    if (slideIndex == 1) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF5B3DF5),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  alignment: Alignment.center,
                  child: const Text('Notes',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 7.5,
                          fontWeight: FontWeight.w700)),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10)),
                  alignment: Alignment.center,
                  child: const Text('Quiz',
                      style: TextStyle(
                          color: Color(0xFF334155),
                          fontSize: 7.5,
                          fontWeight: FontWeight.w700)),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10)),
                  alignment: Alignment.center,
                  child: const Text('Mistake',
                      style: TextStyle(
                          color: Color(0xFF334155),
                          fontSize: 7.5,
                          fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                  colors: [Color(0xFF4F46E5), Color(0xFF8B5CF6)]),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Learn Smarter,\nGrow Better',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        height: 1.1)),
                SizedBox(height: 2),
                Text('Your smart study companion',
                    style: TextStyle(color: Colors.white70, fontSize: 7)),
              ],
            ),
          ),
          const SizedBox(height: 7),
          const Text('Categories',
              style: TextStyle(
                  fontSize: 8.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A))),
          const SizedBox(height: 5),
          const Row(
            children: [
              Expanded(
                  child: _MiniFeatureCard(
                      label: 'CS & IT',
                      color: Color(0xFFF3EFFE),
                      accent: Color(0xFF5B3DF5),
                      icon: Icons.laptop_rounded)),
              SizedBox(width: 5),
              Expanded(
                  child: _MiniFeatureCard(
                      label: 'Coding',
                      color: Color(0xFFEAF3FF),
                      accent: Color(0xFF2563EB),
                      icon: Icons.code_rounded)),
            ],
          ),
          const SizedBox(height: 5),
          const Row(
            children: [
              Expanded(
                  child: _MiniFeatureCard(
                      label: 'DBMS',
                      color: Color(0xFFEEF1FF),
                      accent: Color(0xFF4F46E5),
                      icon: Icons.storage_rounded)),
              SizedBox(width: 5),
              Expanded(
                  child: _MiniFeatureCard(
                      label: 'OS',
                      color: Color(0xFFE8FAF0),
                      accent: Color(0xFF059669),
                      icon: Icons.settings_suggest_rounded)),
            ],
          ),
        ],
      );
    }

    // 2: All-in-One Document Reader Preview
    if (slideIndex == 2) {
      final docs = [
        ('W', const Color(0xFF2563EB), 'Project Proposal_2026.docx', '3.2 MB'),
        ('PDF', const Color(0xFFEF4444), 'Polity Revision Notes.pdf', '1.8 MB'),
        ('X', const Color(0xFF10B981), 'Exam Timetable.xlsx', '420 KB'),
        ('P', const Color(0xFFF97316), 'IndiTalk Series-33.pptx', '2.5 MB'),
        ('TXT', const Color(0xFF64748B), 'Quick Formulas.txt', '48 KB'),
      ];
      return Column(
        children: [
          Container(
            height: 22,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: Colors.grey.shade200,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Row(
              children: [
                Icon(Icons.search_rounded, size: 11, color: Colors.grey),
                SizedBox(width: 4),
                Text('Search PDF, DOCX, XLSX...',
                    style: TextStyle(fontSize: 8.5, color: Colors.grey)),
              ],
            ),
          ),
          const SizedBox(height: 7),
          ...docs.map((r) => _buildMiniListRow(r.$1, r.$2, r.$3, r.$4)),
        ],
      );
    }

    // 3: AI Quiz, Voice Notes & Flashcards Preview
    if (slideIndex == 3) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                  colors: [Color(0xFF5B3DF5), Color(0xFF7C3AED)]),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Row(
              children: [
                Icon(Icons.timer_rounded, color: Colors.amberAccent, size: 16),
                SizedBox(width: 6),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Timed Mock Assessment',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 8.5,
                              fontWeight: FontWeight.w800)),
                      Text('Q 14/25 • 08:42 remaining',
                          style: TextStyle(color: Colors.white70, fontSize: 7)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 7),
          _buildMiniListRow('AI', const Color(0xFF7C3AED),
              'Aarna AI Doubt Solver', 'Instant Answers'),
          _buildMiniListRow('MIC', const Color(0xFF5B3DF5),
              'Lecture Voice Memo #1', '04:32 recorded'),
          _buildMiniListRow('FC', const Color(0xFF2563EB), 'Spaced Flashcards',
              '24 Due Cards'),
          _buildMiniListRow('88%', const Color(0xFF10B981),
              'Last Scorecard Accuracy', 'Excellent'),
        ],
      );
    }

    // 4: Daily Quotes Notifications & Calendar Preview
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: const Color(0xFFEDE9FE),
            borderRadius: BorderRadius.circular(10),
            border:
                Border.all(color: const Color(0xFF5B3DF5).withOpacity(0.28)),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.notifications_active_rounded,
                      size: 11, color: Color(0xFF5B3DF5)),
                  SizedBox(width: 4),
                  Text('DAILY QUOTE • 08:00 AM',
                      style: TextStyle(
                          fontSize: 7.2,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF5B3DF5))),
                ],
              ),
              SizedBox(height: 3),
              Text(
                '"Small daily improvements lead to extraordinary exam results."',
                style: TextStyle(
                    fontSize: 8,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1E1B4B)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 7),
        _buildMiniListRow('GK', const Color(0xFF5B3DF5),
            'Article 21A • Polity Fact', 'Today'),
        _buildMiniListRow('CAL', const Color(0xFF0284C7),
            'Interactive Study Calendar', 'Dec 2026'),
        _buildMiniListRow('✓', const Color(0xFF10B981),
            'Revise 1 Chapter Notes', 'Completed'),
        _buildMiniListRow(
            '✓', const Color(0xFFF59E0B), 'Complete 1 Mock Test', 'Pending'),
      ],
    );
  }

  Widget _buildMiniListRow(
      String badge, Color color, String title, String sub) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Container(
            width: 21,
            height: 21,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(5),
            ),
            alignment: Alignment.center,
            child: Text(
              badge,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 7,
                  fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 8.2,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0F172A)),
                ),
                Text(sub,
                    style: const TextStyle(fontSize: 6.8, color: Colors.grey)),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, size: 12, color: Colors.grey),
        ],
      ),
    );
  }

  Widget _buildFloatingAppBadge({
    required String label,
    required Color color,
    required double tilt,
    bool isLarge = false,
  }) {
    final size = isLarge ? 58.0 : 48.0;
    return Transform.rotate(
      angle: tilt,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [color.withOpacity(0.95), color],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withOpacity(0.35), width: 1.2),
          boxShadow: [
            BoxShadow(
              color: color.withOpacity(0.45),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            color: Colors.white,
            fontSize: isLarge ? 16 : 15,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
    );
  }

  // ==================== STEP 2: PROFILE REGISTRATION FORM ====================

  Widget _buildRegistrationFormScaffold(
      BuildContext context, SettingsProvider settings) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = context.l10n;
    final isHi = settings.appLocaleCode == 'hi';

    final headingColor = isDark ? Colors.white : const Color(0xFF1E1B4B);
    final labelColor =
        isDark ? const Color(0xFFE2E8F0) : const Color(0xFF1E1B4B);
    final inputTextColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final hintColor = isDark ? Colors.white54 : const Color(0xFF64748B);
    final fieldFillColor = isDark ? const Color(0xFF0F172A) : _softLavenderBg;
    final fieldBorderColor =
        isDark ? const Color(0xFF334155) : const Color(0xFFD8D0FA);

    OutlineInputBorder fieldBorder(Color color, {double width = 1.0}) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: color, width: width),
        );

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F172A) : _softLavenderBg,
      body: Stack(
        children: [
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: isDark
                      ? [const Color(0xFF0F172A), const Color(0xFF1E1B4B)]
                      : [
                          const Color(0xFFEDE9FE),
                          _softLavenderBg,
                          Colors.white
                        ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
              child: CustomPaint(
                painter: _SoftLavenderWavePainter(isDark: isDark),
              ),
            ),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: (constraints.maxHeight - 24)
                          .clamp(0.0, double.infinity),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Row(
                          children: [
                            IconButton(
                              onPressed: () {
                                if (widget.isAddingNewProfile &&
                                    Navigator.canPop(context)) {
                                  Navigator.pop(context);
                                } else {
                                  setState(() => _showFormStep = false);
                                }
                              },
                              icon: Icon(
                                Icons.arrow_back_rounded,
                                color: isDark
                                    ? Colors.white
                                    : const Color(0xFF1E1B4B),
                              ),
                            ),
                            const Spacer(),
                            const AppLogo(size: 36),
                            const SizedBox(width: 8),
                            Text(
                              'SmartDesk',
                              style: TextStyle(
                                color: isDark
                                    ? Colors.white
                                    : const Color(0xFF1E1B4B),
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const Spacer(),
                            _buildRegLanguageToggle(settings, onDarkBg: false),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                          decoration: BoxDecoration(
                            color:
                                isDark ? const Color(0xFF1E293B) : Colors.white,
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                              color: isDark
                                  ? Colors.white10
                                  : const Color(0xFFE9E5FF),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: _purple.withOpacity(0.10),
                                blurRadius: 20,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          child: Form(
                            key: _formKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Center(
                                  child: GestureDetector(
                                    onTap: _showImagePickerModal,
                                    child: Stack(
                                      children: [
                                        CircleAvatar(
                                          radius: 30,
                                          backgroundColor: _softLavenderCard,
                                          backgroundImage:
                                              _profileImagePath != null
                                                  ? FileImage(
                                                      File(_profileImagePath!))
                                                  : null,
                                          child: _profileImagePath == null
                                              ? const Icon(Icons.person_rounded,
                                                  size: 32, color: _purple)
                                              : null,
                                        ),
                                        Positioned(
                                          bottom: 0,
                                          right: 0,
                                          child: Container(
                                            padding: const EdgeInsets.all(4),
                                            decoration: const BoxDecoration(
                                              color: _purple,
                                              shape: BoxShape.circle,
                                            ),
                                            child: const Icon(
                                                Icons.camera_alt_rounded,
                                                size: 12,
                                                color: Colors.white),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Center(
                                  child: Text(
                                    l10n.regCreateProfile,
                                    style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                        color: headingColor),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Text(l10n.regFullName,
                                    style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 11.5,
                                        color: labelColor)),
                                const SizedBox(height: 4),
                                TextFormField(
                                  controller: _nameController,
                                  textCapitalization: TextCapitalization.words,
                                  style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: inputTextColor),
                                  decoration: InputDecoration(
                                    hintText: isHi
                                        ? 'अपना पूरा नाम लिखें'
                                        : 'Enter your full name',
                                    hintStyle: TextStyle(
                                        fontSize: 12.5, color: hintColor),
                                    isDense: true,
                                    prefixIcon: const Icon(Icons.person_rounded,
                                        color: _purple, size: 18),
                                    filled: true,
                                    fillColor: fieldFillColor,
                                    border: fieldBorder(fieldBorderColor),
                                    enabledBorder:
                                        fieldBorder(fieldBorderColor),
                                    focusedBorder:
                                        fieldBorder(_purple, width: 1.5),
                                  ),
                                  validator: (val) =>
                                      (val == null || val.trim().isEmpty)
                                          ? 'Please enter your full name'
                                          : null,
                                ),
                                const SizedBox(height: 10),
                                Text(l10n.regPinLabel,
                                    style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 11.5,
                                        color: labelColor)),
                                const SizedBox(height: 4),
                                TextFormField(
                                  controller: _pinController,
                                  keyboardType: TextInputType.number,
                                  maxLength: 4,
                                  obscureText: _obscurePin,
                                  style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: inputTextColor),
                                  decoration: InputDecoration(
                                    hintText: '••••',
                                    hintStyle: TextStyle(
                                        fontSize: 13, color: hintColor),
                                    counterText: '',
                                    isDense: true,
                                    prefixIcon: const Icon(Icons.lock_rounded,
                                        color: _purple, size: 18),
                                    suffixIcon: IconButton(
                                      icon: Icon(
                                        _obscurePin
                                            ? Icons.visibility_off_rounded
                                            : Icons.visibility_rounded,
                                        size: 18,
                                        color: _purple,
                                      ),
                                      onPressed: () => setState(
                                          () => _obscurePin = !_obscurePin),
                                    ),
                                    filled: true,
                                    fillColor: fieldFillColor,
                                    border: fieldBorder(fieldBorderColor),
                                    enabledBorder:
                                        fieldBorder(fieldBorderColor),
                                    focusedBorder:
                                        fieldBorder(_purple, width: 1.5),
                                  ),
                                  validator: (val) {
                                    if (val == null || val.trim().isEmpty) {
                                      return 'Please enter 4-digit PIN';
                                    }
                                    if (val.trim().length != 4) {
                                      return 'PIN must be exactly 4 digits';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: fieldFillColor,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: fieldBorderColor),
                                  ),
                                  child: SwitchListTile(
                                    contentPadding: EdgeInsets.zero,
                                    dense: true,
                                    visualDensity: VisualDensity.compact,
                                    title: Text(
                                      isHi
                                          ? 'इस प्रोफ़ाइल के लिए PIN लॉक चालू करें'
                                          : 'Enable PIN lock for this profile',
                                      style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                          color: labelColor),
                                    ),
                                    subtitle: Text(
                                      isHi
                                          ? 'आप इसे बाद में सेटिंग्स से भी ON/OFF कर सकते हैं'
                                          : 'You can toggle PIN & Biometric ON/OFF anytime in Settings',
                                      style: TextStyle(
                                          fontSize: 9.8, color: hintColor),
                                    ),
                                    value: _enablePinLock,
                                    activeColor: Colors.white,
                                    activeTrackColor: _purple,
                                    inactiveThumbColor: Colors.white,
                                    inactiveTrackColor: isDark
                                        ? const Color(0xFF334155)
                                        : const Color(0xFFCBD5E1),
                                    trackOutlineColor: WidgetStateProperty.all(
                                        Colors.transparent),
                                    onChanged: (v) =>
                                        setState(() => _enablePinLock = v),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Text(l10n.regStreamLabel,
                                    style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 11.5,
                                        color: labelColor)),
                                const SizedBox(height: 4),
                                DropdownButtonFormField<String>(
                                  value: _selectedStream,
                                  isExpanded: true,
                                  isDense: true,
                                  dropdownColor: isDark
                                      ? const Color(0xFF1E293B)
                                      : Colors.white,
                                  iconEnabledColor: _purple,
                                  style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: inputTextColor),
                                  decoration: InputDecoration(
                                    filled: true,
                                    fillColor: fieldFillColor,
                                    border: fieldBorder(fieldBorderColor),
                                    enabledBorder:
                                        fieldBorder(fieldBorderColor),
                                    focusedBorder:
                                        fieldBorder(_purple, width: 1.5),
                                  ),
                                  items: _streams
                                      .map(
                                        (s) => DropdownMenuItem(
                                          value: s,
                                          child: Text(s,
                                              style: TextStyle(
                                                  fontSize: 12.5,
                                                  color: inputTextColor)),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: (val) {
                                    if (val != null) {
                                      setState(() => _selectedStream = val);
                                    }
                                  },
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  isHi
                                      ? 'दैनिक सुविचार और GK विषय (शुरुआत में):'
                                      : 'Daily Quotes & GK Topics (On Startup):',
                                  style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 11.5,
                                      color: labelColor),
                                ),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: DailyBriefingService.allTopics
                                      .map((topic) {
                                    final sel =
                                        _selectedDailyTopics.contains(topic);
                                    return FilterChip(
                                      label: Text(
                                        topic,
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w600,
                                          color:
                                              sel ? Colors.white : labelColor,
                                        ),
                                      ),
                                      selected: sel,
                                      selectedColor: _purple,
                                      backgroundColor: fieldFillColor,
                                      checkmarkColor: Colors.white,
                                      side: BorderSide(
                                          color:
                                              sel ? _purple : fieldBorderColor),
                                      visualDensity: VisualDensity.compact,
                                      onSelected: (v) {
                                        setState(() {
                                          if (v) {
                                            if (!_selectedDailyTopics
                                                .contains(topic)) {
                                              _selectedDailyTopics.add(topic);
                                            }
                                          } else if (_selectedDailyTopics
                                                  .length >
                                              1) {
                                            _selectedDailyTopics.remove(topic);
                                          }
                                        });
                                      },
                                    );
                                  }).toList(),
                                ),
                                const SizedBox(height: 14),
                                Container(
                                  width: double.infinity,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                        colors: [_purple, _brightPurple]),
                                    borderRadius: BorderRadius.circular(22),
                                  ),
                                  child: ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.transparent,
                                      shadowColor: Colors.transparent,
                                      foregroundColor: Colors.white,
                                      shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(22)),
                                    ),
                                    onPressed:
                                        _isSaving ? null : _submitRegistration,
                                    child: _isSaving
                                        ? const SizedBox(
                                            width: 20,
                                            height: 20,
                                            child: CircularProgressIndicator(
                                                color: Colors.white,
                                                strokeWidth: 2.2),
                                          )
                                        : Text(
                                            l10n.regSubmit,
                                            style: const TextStyle(
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.bold),
                                          ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniFeatureCard extends StatelessWidget {
  final String label;
  final Color color;
  final Color accent;
  final IconData icon;

  const _MiniFeatureCard({
    required this.label,
    required this.color,
    required this.accent,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(icon, size: 12, color: accent),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 7.5, fontWeight: FontWeight.w800, color: accent),
            ),
          ),
        ],
      ),
    );
  }
}

class _SoftLavenderWavePainter extends CustomPainter {
  final bool isDark;
  const _SoftLavenderWavePainter({required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    final topPaint = Paint()
      ..color = (isDark ? const Color(0xFF5B3DF5) : const Color(0xFFDDD6FE))
          .withOpacity(0.35)
      ..style = PaintingStyle.fill;

    final topPath = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height * 0.14)
      ..quadraticBezierTo(size.width * 0.65, size.height * 0.20,
          size.width * 0.32, size.height * 0.13)
      ..quadraticBezierTo(
          size.width * 0.12, size.height * 0.09, 0, size.height * 0.16)
      ..close();
    canvas.drawPath(topPath, topPaint);

    final bottomPaint = Paint()
      ..color = (isDark ? const Color(0xFF5B3DF5) : const Color(0xFFE0DAFF))
          .withOpacity(0.45)
      ..style = PaintingStyle.fill;

    final bottomPath = Path()
      ..moveTo(0, size.height)
      ..lineTo(0, size.height * 0.90)
      ..quadraticBezierTo(size.width * 0.30, size.height * 0.85,
          size.width * 0.62, size.height * 0.91)
      ..quadraticBezierTo(
          size.width * 0.85, size.height * 0.95, size.width, size.height * 0.88)
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(bottomPath, bottomPaint);
  }

  @override
  bool shouldRepaint(covariant _SoftLavenderWavePainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}
