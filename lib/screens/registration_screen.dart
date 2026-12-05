import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../providers/settings_provider.dart';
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
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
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
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 36),
              child: Column(
                children: [
                  // ==================== TOP BRAND HEADER (Matches Screenshot + Purple Theme) ====================
                  Container(
                    width: 74,
                    height: 74,
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF312E81) : Colors.white.withOpacity(0.85),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: _purple.withOpacity(0.18)),
                      boxShadow: [
                        BoxShadow(
                          color: _purple.withOpacity(0.16),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: const Stack(
                      alignment: Alignment.center,
                      children: [
                        Positioned(
                          bottom: 12,
                          child: Icon(Icons.menu_book_rounded, color: _brightPurple, size: 32),
                        ),
                        Positioned(
                          top: 10,
                          child: Icon(Icons.school_rounded, color: _purple, size: 34),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 12),
                Text(
                  'Medhavi',
                  style: TextStyle(
                    color: isDark ? Colors.white : const Color(0xFF1E1B4B),
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.4,
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF312E81) : _softLavenderCard,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: _purple.withOpacity(0.2)),
                  ),
                  child: Text(
                    'Verified Digital Student Locker',
                    style: TextStyle(
                      color: isDark ? Colors.white : _purple,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Mandatory One-Time Registration\nSave your credentials safely to start studying',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: isDark ? Colors.white70 : const Color(0xFF475569),
                    fontSize: 12.5,
                    height: 1.4,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 16),

                // ==================== STUDENT DETAILS FORM CARD ====================
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E293B) : Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: isDark ? Colors.white12 : const Color(0xFFE9E5FF),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: _purple.withOpacity(0.08),
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(7),
                              decoration: BoxDecoration(
                                color: _softLavenderCard,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(Icons.group_rounded, color: _purple, size: 18),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              'Student Details',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                                color: isDark ? Colors.white : const Color(0xFF1E293B),
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 22),

                        // Profile Picture Avatar Picker with Flanking Leaves
                        Center(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Transform.rotate(
                                angle: -0.45,
                                child: Icon(
                                  Icons.eco_rounded,
                                  color: const Color(0xFF10B981).withOpacity(0.55),
                                  size: 24,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Stack(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(4),
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      border: Border.all(color: _purple.withOpacity(0.25), width: 2),
                                      color: isDark ? const Color(0xFF0F172A) : _softLavenderBg,
                                    ),
                                    child: CircleAvatar(
                                      radius: 44,
                                      backgroundColor: isDark ? const Color(0xFF312E81) : _softLavenderCard,
                                      backgroundImage: (_profileImagePath != null &&
                                              !kIsWeb &&
                                              File(_profileImagePath!).existsSync())
                                          ? FileImage(File(_profileImagePath!))
                                          : null,
                                      child: (_profileImagePath == null ||
                                              (kIsWeb || !File(_profileImagePath!).existsSync()))
                                          ? const Icon(Icons.person_rounded, size: 48, color: _purple)
                                          : null,
                                    ),
                                  ),
                                  Positioned(
                                    bottom: 0,
                                    right: 0,
                                    child: InkWell(
                                      onTap: _showImagePickerModal,
                                      borderRadius: BorderRadius.circular(20),
                                      child: Container(
                                        padding: const EdgeInsets.all(7),
                                        decoration: BoxDecoration(
                                          color: _purple,
                                          shape: BoxShape.circle,
                                          border: Border.all(color: Colors.white, width: 2.5),
                                          boxShadow: [
                                            BoxShadow(
                                              color: _purple.withOpacity(0.35),
                                              blurRadius: 6,
                                              offset: const Offset(0, 2),
                                            ),
                                          ],
                                        ),
                                        child: const Icon(Icons.camera_alt_rounded, color: Colors.white, size: 15),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(width: 6),
                              Transform.rotate(
                                angle: 0.45,
                                child: Icon(
                                  Icons.eco_rounded,
                                  color: const Color(0xFF10B981).withOpacity(0.55),
                                  size: 24,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 6),
                        Center(
                          child: TextButton.icon(
                            onPressed: _showImagePickerModal,
                            icon: const Icon(Icons.add_a_photo_rounded, size: 15, color: _purple),
                            label: Text(
                              _profileImagePath == null
                                  ? 'Upload Profile Picture (Optional)'
                                  : 'Change Profile Picture',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: _purple,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),

                        // Full Name
                        const Row(
                          children: [
                            Icon(Icons.star_rounded, size: 15, color: _purple),
                            SizedBox(width: 5),
                            Text(
                              'Full Name *',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: _nameController,
                          textCapitalization: TextCapitalization.words,
                          decoration: InputDecoration(
                            hintText: 'Enter your full name',
                            prefixIcon: Container(
                              margin: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: isDark ? const Color(0xFF312E81) : _softLavenderCard,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(Icons.person_rounded, color: _purple, size: 20),
                            ),
                            filled: true,
                            fillColor: isDark ? const Color(0xFF0F172A) : _softLavenderBg,
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide(
                                color: isDark ? Colors.white12 : const Color(0xFFE0DAFF),
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(color: _purple, width: 1.5),
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          ),
                          validator: (val) {
                            if (val == null || val.trim().isEmpty) {
                              return 'Please enter your full name';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 14),

                        // 4-Digit App Security PIN
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Row(
                              children: [
                                Icon(Icons.verified_user_rounded, size: 15, color: _purple),
                                SizedBox(width: 5),
                                Text(
                                  'App Security PIN (4-Digits) *',
                                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                ),
                              ],
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                              decoration: BoxDecoration(
                                color: _purple.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Text(
                                '4-Digit PIN',
                                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: _purple),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: _pinController,
                          keyboardType: TextInputType.number,
                          maxLength: 4,
                          obscureText: _obscurePin,
                          style: TextStyle(
                            fontSize: 18,
                            letterSpacing: 4,
                            fontWeight: FontWeight.bold,
                            color: isDark ? Colors.white : const Color(0xFF1E293B),
                          ),
                          decoration: InputDecoration(
                            hintText: '••••',
                            counterText: '',
                            prefixIcon: Container(
                              margin: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: isDark ? const Color(0xFF312E81) : _softLavenderCard,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(Icons.lock_rounded, color: _purple, size: 20),
                            ),
                            suffixIcon: IconButton(
                              icon: Icon(
                                _obscurePin ? Icons.visibility_off_rounded : Icons.visibility_rounded,
                                color: const Color(0xFF64748B),
                                size: 20,
                              ),
                              onPressed: () => setState(() => _obscurePin = !_obscurePin),
                            ),
                            filled: true,
                            fillColor: isDark ? const Color(0xFF0F172A) : _softLavenderBg,
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide(
                                color: isDark ? Colors.white12 : const Color(0xFFE0DAFF),
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(color: _purple, width: 1.5),
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
                        Row(
                          children: [
                            const Icon(Icons.shield_rounded, size: 14, color: Color(0xFF10B981)),
                            const SizedBox(width: 5),
                            Expanded(
                              child: Text(
                                'Set a 4-digit PIN to securely protect your study vault and results.',
                                style: TextStyle(fontSize: 11, color: isDark ? Colors.white60 : Colors.grey.shade600),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),

                        // Target Exam / Stream
                        const Text(
                          'Target Stream / Exam',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF0F172A) : _softLavenderBg,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isDark ? Colors.white12 : const Color(0xFFE0DAFF),
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(7),
                                decoration: BoxDecoration(
                                  color: isDark ? const Color(0xFF312E81) : _softLavenderCard,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(Icons.school_rounded, color: _purple, size: 19),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: DropdownButtonHideUnderline(
                                  child: DropdownButton<String>(
                                    value: _selectedStream,
                                    isExpanded: true,
                                    icon: const Icon(Icons.keyboard_arrow_down_rounded, color: _purple),
                                    items: _streams.map((s) {
                                      return DropdownMenuItem(
                                        value: s,
                                        child: Text(s, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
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
                        const SizedBox(height: 22),

                        // Gradient Submit Button
                        Container(
                          width: double.infinity,
                          height: 52,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [_purple, _brightPurple],
                              begin: Alignment.centerLeft,
                              end: Alignment.centerRight,
                            ),
                            borderRadius: BorderRadius.circular(24),
                            boxShadow: [
                              BoxShadow(
                                color: _purple.withOpacity(0.32),
                                blurRadius: 12,
                                offset: const Offset(0, 5),
                              ),
                            ],
                          ),
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.transparent,
                              shadowColor: Colors.transparent,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(24),
                              ),
                            ),
                            onPressed: _isSaving ? null : _submitRegistration,
                            child: _isSaving
                                ? const SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                                  )
                                : const Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(Icons.lock_rounded, size: 19),
                                      SizedBox(width: 8),
                                      Text(
                                        'Register & Access Medhavi',
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.bold,
                                          letterSpacing: 0.3,
                                        ),
                                      ),
                                    ],
                                  ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Center(
                          child: Text(
                            '🔒 All details are securely saved in your local database',
                            style: TextStyle(fontSize: 11, color: Colors.grey),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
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
