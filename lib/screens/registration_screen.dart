import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../providers/settings_provider.dart';
import '../widgets/app_logo.dart';
import 'main_screen.dart';

class RegistrationScreen extends StatefulWidget {
  final VoidCallback? onRegistered;

  const RegistrationScreen({Key? key, this.onRegistered}) : super(key: key);

  @override
  State<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends State<RegistrationScreen> {
  static const Color _purple = Color(0xFF5B3DF5);
  static const Color _brightPurple = Color(0xFF8B5CF6);
  static const Color _softLavenderBg = Color(0xFFF6F5FF);
  static const Color _softLavenderCard = Color(0xFFEDE9FE);

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _pinController = TextEditingController();
  String _selectedStream = 'Computer Science & IT';
  String? _profileImagePath;
  bool _isSaving = false;
  bool _obscurePin = false;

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
  void dispose() {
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
                  title: const Text('Remove Photo', style: TextStyle(color: Colors.red)),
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
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);
    final settings = Provider.of<SettingsProvider>(context, listen: false);

    await settings.registerUser(
      name: _nameController.text.trim(),
      pin: _pinController.text.trim(),
      profilePicturePath: _profileImagePath,
      targetExam: _selectedStream,
    );

    if (mounted) {
      setState(() => _isSaving = false);
      if (widget.onRegistered != null) {
        widget.onRegistered!();
      } else {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const MainScreen()),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F172A) : _softLavenderBg,
      body: Stack(
        children: [
          // Soft Lavender Gradient & Decorative Waves + Book Accents
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: isDark
                      ? [const Color(0xFF0F172A), const Color(0xFF1E1B4B)]
                      : [const Color(0xFFEDE9FE), _softLavenderBg, Colors.white],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
              child: CustomPaint(
                painter: _SoftLavenderWavePainter(isDark: isDark),
              ),
            ),
          ),
          // Subtle bottom-corner book & leaf accents matching screenshot
          Positioned(
            bottom: 6,
            left: 14,
            child: IgnorePointer(
              child: Opacity(
                opacity: isDark ? 0.25 : 0.75,
                child: const Row(
                  children: [
                    Icon(Icons.eco_rounded, color: Color(0xFF10B981), size: 22),
                    SizedBox(width: 2),
                    Icon(Icons.menu_book_rounded, color: Color(0xFF8B5CF6), size: 32),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 6,
            right: 14,
            child: IgnorePointer(
              child: Opacity(
                opacity: isDark ? 0.25 : 0.75,
                child: const Row(
                  children: [
                    Icon(Icons.library_books_rounded, color: Color(0xFFF59E0B), size: 30),
                    SizedBox(width: 2),
                    Icon(Icons.eco_rounded, color: Color(0xFF10B981), size: 20),
                  ],
                ),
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
                      minHeight: (constraints.maxHeight - 24).clamp(0.0, double.infinity),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // ==================== COMPACT TOP BRAND HEADER ====================
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(2.5),
                              decoration: BoxDecoration(
                                color: isDark ? const Color(0xFF312E81) : Colors.white.withOpacity(0.9),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: _purple.withOpacity(0.18)),
                                boxShadow: [
                                  BoxShadow(
                                    color: _purple.withOpacity(0.14),
                                    blurRadius: 10,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: const AppLogo(size: 40),
                            ),
                            const SizedBox(width: 10),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'GyanSetu',
                                  style: TextStyle(
                                    color: isDark ? Colors.white : const Color(0xFF1E1B4B),
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                    height: 1.1,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: isDark ? const Color(0xFF312E81) : _softLavenderCard,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: _purple.withOpacity(0.2)),
                                  ),
                                  child: Text(
                                    'Verified Digital Student Locker',
                                    style: TextStyle(
                                      color: isDark ? Colors.white : _purple,
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'One-time registration to secure your study vault',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: isDark ? Colors.white70 : const Color(0xFF475569),
                            fontSize: 10.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 10),

                        // ==================== COMPACT STUDENT DETAILS FORM CARD ====================
                        Container(
                          padding: const EdgeInsets.fromLTRB(15, 13, 15, 13),
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF1E293B) : Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: isDark ? Colors.white12 : const Color(0xFFE9E5FF),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: _purple.withOpacity(0.08),
                                blurRadius: 16,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: Form(
                            key: _formKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(5.5),
                                      decoration: BoxDecoration(
                                        color: _softLavenderCard,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: const Icon(Icons.group_rounded, color: _purple, size: 15),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Student Details',
                                      style: TextStyle(
                                        fontSize: 13.2,
                                        fontWeight: FontWeight.w700,
                                        color: isDark ? Colors.white : const Color(0xFF1E293B),
                                      ),
                                    ),
                                  ],
                                ),
                                const Divider(height: 14),

                                // Compact Profile Picture Row
                                InkWell(
                                  onTap: _showImagePickerModal,
                                  borderRadius: BorderRadius.circular(14),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                                    decoration: BoxDecoration(
                                      color: isDark ? const Color(0xFF0F172A) : _softLavenderBg,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: isDark ? Colors.white12 : const Color(0xFFE0DAFF),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Stack(
                                          children: [
                                            CircleAvatar(
                                              radius: 22,
                                              backgroundColor: isDark ? const Color(0xFF312E81) : _softLavenderCard,
                                              backgroundImage: (_profileImagePath != null &&
                                                      !kIsWeb &&
                                                      File(_profileImagePath!).existsSync())
                                                  ? FileImage(File(_profileImagePath!))
                                                  : null,
                                              child: (_profileImagePath == null ||
                                                      (kIsWeb || !File(_profileImagePath!).existsSync()))
                                                  ? const Icon(Icons.person_rounded, size: 24, color: _purple)
                                                  : null,
                                            ),
                                            Positioned(
                                              bottom: -1,
                                              right: -1,
                                              child: Container(
                                                padding: const EdgeInsets.all(3.5),
                                                decoration: BoxDecoration(
                                                  color: _purple,
                                                  shape: BoxShape.circle,
                                                  border: Border.all(color: Colors.white, width: 1.5),
                                                ),
                                                child: const Icon(Icons.camera_alt_rounded, color: Colors.white, size: 10),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                _profileImagePath == null
                                                    ? 'Profile Photo (Optional)'
                                                    : 'Profile Photo Selected',
                                                style: TextStyle(
                                                  fontSize: 12.0,
                                                  fontWeight: FontWeight.w700,
                                                  color: isDark ? Colors.white : const Color(0xFF1E293B),
                                                ),
                                              ),
                                              const Text(
                                                'Tap to choose from camera or gallery',
                                                style: TextStyle(fontSize: 9.5, color: Color(0xFF64748B)),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const Icon(Icons.add_a_photo_rounded, size: 16, color: _purple),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 10),

                                // Full Name
                                const Row(
                                  children: [
                                    Icon(Icons.star_rounded, size: 13, color: _purple),
                                    SizedBox(width: 4),
                                    Text(
                                      'Full Name *',
                                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 11.5),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                TextFormField(
                                  controller: _nameController,
                                  textCapitalization: TextCapitalization.words,
                                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                                  decoration: InputDecoration(
                                    hintText: 'Enter your full name',
                                    hintStyle: const TextStyle(fontSize: 11.5),
                                    isDense: true,
                                    prefixIcon: Container(
                                      margin: const EdgeInsets.all(5),
                                      decoration: BoxDecoration(
                                        color: isDark ? const Color(0xFF312E81) : _softLavenderCard,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: const Icon(Icons.person_rounded, color: _purple, size: 17),
                                    ),
                                    filled: true,
                                    fillColor: isDark ? const Color(0xFF0F172A) : _softLavenderBg,
                                    enabledBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      borderSide: BorderSide(
                                        color: isDark ? Colors.white12 : const Color(0xFFE0DAFF),
                                      ),
                                    ),
                                    focusedBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      borderSide: const BorderSide(color: _purple, width: 1.5),
                                    ),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                                  ),
                                  validator: (val) {
                                    if (val == null || val.trim().isEmpty) {
                                      return 'Please enter your full name';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 10),

                                // 4-Digit App Security PIN
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Row(
                                      children: [
                                        Icon(Icons.verified_user_rounded, size: 13, color: _purple),
                                        SizedBox(width: 4),
                                        Text(
                                          'App Security PIN *',
                                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 11.5),
                                        ),
                                      ],
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: _purple.withOpacity(0.12),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: const Text(
                                        '4-Digit PIN',
                                        style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: _purple),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                TextFormField(
                                  controller: _pinController,
                                  keyboardType: TextInputType.number,
                                  maxLength: 4,
                                  obscureText: _obscurePin,
                                  style: TextStyle(
                                    fontSize: 15,
                                    letterSpacing: 4,
                                    fontWeight: FontWeight.bold,
                                    color: isDark ? Colors.white : const Color(0xFF1E293B),
                                  ),
                                  decoration: InputDecoration(
                                    hintText: '••••',
                                    counterText: '',
                                    isDense: true,
                                    prefixIcon: Container(
                                      margin: const EdgeInsets.all(5),
                                      decoration: BoxDecoration(
                                        color: isDark ? const Color(0xFF312E81) : _softLavenderCard,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: const Icon(Icons.lock_rounded, color: _purple, size: 17),
                                    ),
                                    suffixIcon: IconButton(
                                      visualDensity: VisualDensity.compact,
                                      icon: Icon(
                                        _obscurePin ? Icons.visibility_off_rounded : Icons.visibility_rounded,
                                        color: const Color(0xFF64748B),
                                        size: 18,
                                      ),
                                      onPressed: () => setState(() => _obscurePin = !_obscurePin),
                                    ),
                                    filled: true,
                                    fillColor: isDark ? const Color(0xFF0F172A) : _softLavenderBg,
                                    enabledBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      borderSide: BorderSide(
                                        color: isDark ? Colors.white12 : const Color(0xFFE0DAFF),
                                      ),
                                    ),
                                    focusedBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      borderSide: const BorderSide(color: _purple, width: 1.5),
                                    ),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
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
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    const Icon(Icons.shield_rounded, size: 12, color: Color(0xFF10B981)),
                                    const SizedBox(width: 4),
                                    Expanded(
                                      child: Text(
                                        'Protects your study vault and quiz results.',
                                        style: TextStyle(fontSize: 9.5, color: isDark ? Colors.white60 : Colors.grey.shade600),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),

                                // Target Exam / Stream
                                const Text(
                                  'Target Stream / Exam',
                                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 11.5),
                                ),
                                const SizedBox(height: 4),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 0),
                                  decoration: BoxDecoration(
                                    color: isDark ? const Color(0xFF0F172A) : _softLavenderBg,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: isDark ? Colors.white12 : const Color(0xFFE0DAFF),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(6),
                                        decoration: BoxDecoration(
                                          color: isDark ? const Color(0xFF312E81) : _softLavenderCard,
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: const Icon(Icons.school_rounded, color: _purple, size: 16),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: DropdownButtonHideUnderline(
                                          child: DropdownButton<String>(
                                            value: _selectedStream,
                                            isExpanded: true,
                                            isDense: true,
                                            padding: const EdgeInsets.symmetric(vertical: 8),
                                            icon: const Icon(Icons.keyboard_arrow_down_rounded, color: _purple, size: 20),
                                            items: _streams.map((s) {
                                              return DropdownMenuItem(
                                                value: s,
                                                child: Text(s, style: const TextStyle(fontSize: 12.0, fontWeight: FontWeight.w600)),
                                              );
                                            }).toList(),
                                            onChanged: (val) {
                                              if (val != null) setState(() => _selectedStream = val);
                                            },
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 14),

                                // Gradient Submit Button
                                Container(
                                  width: double.infinity,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: [_purple, _brightPurple],
                                      begin: Alignment.centerLeft,
                                      end: Alignment.centerRight,
                                    ),
                                    borderRadius: BorderRadius.circular(22),
                                    boxShadow: [
                                      BoxShadow(
                                        color: _purple.withOpacity(0.30),
                                        blurRadius: 10,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                  child: ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.transparent,
                                      shadowColor: Colors.transparent,
                                      foregroundColor: Colors.white,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(22),
                                      ),
                                    ),
                                    onPressed: _isSaving ? null : _submitRegistration,
                                    child: _isSaving
                                        ? const SizedBox(
                                            width: 20,
                                            height: 20,
                                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.2),
                                          )
                                        : const Row(
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            children: [
                                              Icon(Icons.lock_rounded, size: 16),
                                              SizedBox(width: 7),
                                              Text(
                                                'Register & Access GyanSetu',
                                                style: TextStyle(
                                                  fontSize: 13.0,
                                                  fontWeight: FontWeight.bold,
                                                  letterSpacing: 0.2,
                                                ),
                                              ),
                                            ],
                                          ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                const Center(
                                  child: Text(
                                    '🔒 All details are securely saved locally on your device',
                                    style: TextStyle(fontSize: 9.5, color: Colors.grey),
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
      ..color = (isDark ? const Color(0xFF5B3DF5) : const Color(0xFFDDD6FE)).withOpacity(0.35)
      ..style = PaintingStyle.fill;

    final topPath = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height * 0.14)
      ..quadraticBezierTo(size.width * 0.65, size.height * 0.20, size.width * 0.32, size.height * 0.13)
      ..quadraticBezierTo(size.width * 0.12, size.height * 0.09, 0, size.height * 0.16)
      ..close();
    canvas.drawPath(topPath, topPaint);

    final bottomPaint = Paint()
      ..color = (isDark ? const Color(0xFF5B3DF5) : const Color(0xFFE0DAFF)).withOpacity(0.45)
      ..style = PaintingStyle.fill;

    final bottomPath = Path()
      ..moveTo(0, size.height)
      ..lineTo(0, size.height * 0.90)
      ..quadraticBezierTo(size.width * 0.30, size.height * 0.85, size.width * 0.62, size.height * 0.91)
      ..quadraticBezierTo(size.width * 0.85, size.height * 0.95, size.width, size.height * 0.88)
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(bottomPath, bottomPaint);
  }

  @override
  bool shouldRepaint(covariant _SoftLavenderWavePainter oldDelegate) => oldDelegate.isDark != isDark;
}
