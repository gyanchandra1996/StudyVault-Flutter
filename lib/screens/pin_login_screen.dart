import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/user_profile.dart';
import '../providers/settings_provider.dart';
import '../theme/app_design.dart';
import 'registration_screen.dart';

class PinLoginScreen extends StatefulWidget {
  final VoidCallback? onLoggedIn;

  const PinLoginScreen({super.key, this.onLoggedIn});

  @override
  State<PinLoginScreen> createState() => _PinLoginScreenState();
}

class _PinLoginScreenState extends State<PinLoginScreen> {
  String _pinInput = '';
  String _errorMessage = '';
  bool _isChecking = false;

  void _onDigitPress(String digit, SettingsProvider settings) async {
    if (_isChecking || _pinInput.length >= 4) return;

    final next = _pinInput + digit;
    setState(() {
      _pinInput = next;
      _errorMessage = '';
    });

    if (next.length == 4) {
      setState(() => _isChecking = true);
      final success = await settings.loginWithPin(next);
      if (mounted) {
        setState(() => _isChecking = false);
        if (success) {
          if (widget.onLoggedIn != null) {
            widget.onLoggedIn!();
          }
        } else {
          setState(() {
            _errorMessage = 'Incorrect PIN for ${settings.userProfile.name.isNotEmpty ? settings.userProfile.name : 'this profile'}. Please try again.';
          });
          Future.delayed(const Duration(milliseconds: 600), () {
            if (mounted) setState(() => _pinInput = '');
          });
        }
      }
    }
  }

  void _onDeletePress() {
    if (_pinInput.isNotEmpty && !_isChecking) {
      setState(() {
        _pinInput = _pinInput.substring(0, _pinInput.length - 1);
        _errorMessage = '';
      });
    }
  }

  Future<void> _confirmDeleteProfile(
    BuildContext context,
    SettingsProvider settings,
    UserProfile profile,
  ) async {
    if (settings.allProfiles.length <= 1) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove Profile?'),
        content: Text(
          'Remove "${profile.name.isNotEmpty ? profile.name : 'Student'}" from saved profiles? Your shared study library and PDFs will stay safe.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await settings.deleteProfile(profile.id);
      if (mounted) {
        setState(() {
          _pinInput = '';
          _errorMessage = '';
        });
      }
    }
  }

  Widget _buildKeypadButton({
    required String label,
    required VoidCallback onTap,
    required Color accent,
    required Color cardBg,
    required Color textColor,
    required bool isDark,
    IconData? icon,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(40),
      child: Container(
        width: 68,
        height: 68,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: cardBg,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(isDark ? 0.28 : 0.06),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
          border: Border.all(color: accent.withOpacity(isDark ? 0.35 : 0.18)),
        ),
        child: icon != null
            ? Icon(icon, size: 24, color: accent)
            : Text(
                label,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: textColor,
                ),
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<SettingsProvider>(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = theme.colorScheme.primary;
    final textColor = theme.colorScheme.onSurface;
    final mutedText = textColor.withOpacity(0.62);
    final cardBg = theme.colorScheme.surface;

    final user = settings.userProfile;
    final profiles = settings.allProfiles;

    final bool hasValidPic = user.profilePicturePath.isNotEmpty &&
        !kIsWeb &&
        File(user.profilePicturePath).existsSync();

    return Scaffold(
      body: SmartDeskBackdrop(
        forceDark: isDark,
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: Column(
              children: [
                const SizedBox(height: 12),

                // Shield Emblem
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [accent, accent.withOpacity(0.75)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: accent.withOpacity(0.30),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: const Icon(Icons.verified_user_rounded, color: Colors.white, size: 30),
                ),
                const SizedBox(height: 14),

                // Multi-Profile Picker (shown when multiple profiles exist)
                if (profiles.length > 1) ...[
                  Text(
                    'Select Profile',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: mutedText),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 86,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      shrinkWrap: true,
                      itemCount: profiles.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 12),
                      itemBuilder: (ctx, idx) {
                        final p = profiles[idx];
                        final isSelected = p.id == user.id;
                        final pHasPic = p.profilePicturePath.isNotEmpty &&
                            !kIsWeb &&
                            File(p.profilePicturePath).existsSync();
                        return GestureDetector(
                          onTap: () async {
                            if (!isSelected) {
                              await settings.switchProfile(p.id);
                              if (mounted) {
                                setState(() {
                                  _pinInput = '';
                                  _errorMessage = '';
                                });
                              }
                            }
                          },
                          onLongPress: () => _confirmDeleteProfile(context, settings, p),
                          child: SizedBox(
                            width: 68,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  padding: const EdgeInsets.all(2.5),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: isSelected ? accent : Colors.transparent,
                                      width: 2.5,
                                    ),
                                  ),
                                  child: CircleAvatar(
                                    radius: 24,
                                    backgroundColor: accent.withOpacity(0.14),
                                    backgroundImage: pHasPic ? FileImage(File(p.profilePicturePath)) : null,
                                    child: !pHasPic
                                        ? Text(
                                            p.name.isNotEmpty ? p.name[0].toUpperCase() : 'S',
                                            style: TextStyle(
                                              fontSize: 18,
                                              fontWeight: FontWeight.bold,
                                              color: accent,
                                            ),
                                          )
                                        : null,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  p.name.isNotEmpty ? p.name : 'Student',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: isSelected ? FontWeight.w800 : FontWeight.w500,
                                    color: isSelected ? accent : mutedText,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                ] else ...[
                  // Single Profile Avatar
                  CircleAvatar(
                    radius: 38,
                    backgroundColor: accent.withOpacity(0.14),
                    backgroundImage: hasValidPic ? FileImage(File(user.profilePicturePath)) : null,
                    child: !hasValidPic
                        ? Text(
                            user.name.isNotEmpty ? user.name[0].toUpperCase() : 'G',
                            style: TextStyle(fontSize: 30, fontWeight: FontWeight.bold, color: accent),
                          )
                        : null,
                  ),
                  const SizedBox(height: 12),
                ],

                Text(
                  'Welcome Back, ${user.name.isNotEmpty ? user.name : 'Scholar'}!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Enter your 4-digit PIN to access your study locker',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12.5, color: mutedText),
                ),
                const SizedBox(height: 20),

                // 4 PIN Dots
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(4, (index) {
                    final filled = index < _pinInput.length;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      margin: const EdgeInsets.symmetric(horizontal: 10),
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: filled ? accent : cardBg,
                        border: Border.all(color: accent, width: 2),
                        boxShadow: filled
                            ? [
                                BoxShadow(
                                  color: accent.withOpacity(0.35),
                                  blurRadius: 6,
                                ),
                              ]
                            : null,
                      ),
                    );
                  }),
                ),

                const SizedBox(height: 12),
                if (_errorMessage.isNotEmpty)
                  Text(
                    _errorMessage,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.redAccent, fontSize: 12, fontWeight: FontWeight.w600),
                  )
                else
                  const SizedBox(height: 16),

                const SizedBox(height: 14),

                // Keypad (3x4)
                Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _buildKeypadButton(label: '1', onTap: () => _onDigitPress('1', settings), accent: accent, cardBg: cardBg, textColor: textColor, isDark: isDark),
                        _buildKeypadButton(label: '2', onTap: () => _onDigitPress('2', settings), accent: accent, cardBg: cardBg, textColor: textColor, isDark: isDark),
                        _buildKeypadButton(label: '3', onTap: () => _onDigitPress('3', settings), accent: accent, cardBg: cardBg, textColor: textColor, isDark: isDark),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _buildKeypadButton(label: '4', onTap: () => _onDigitPress('4', settings), accent: accent, cardBg: cardBg, textColor: textColor, isDark: isDark),
                        _buildKeypadButton(label: '5', onTap: () => _onDigitPress('5', settings), accent: accent, cardBg: cardBg, textColor: textColor, isDark: isDark),
                        _buildKeypadButton(label: '6', onTap: () => _onDigitPress('6', settings), accent: accent, cardBg: cardBg, textColor: textColor, isDark: isDark),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _buildKeypadButton(label: '7', onTap: () => _onDigitPress('7', settings), accent: accent, cardBg: cardBg, textColor: textColor, isDark: isDark),
                        _buildKeypadButton(label: '8', onTap: () => _onDigitPress('8', settings), accent: accent, cardBg: cardBg, textColor: textColor, isDark: isDark),
                        _buildKeypadButton(label: '9', onTap: () => _onDigitPress('9', settings), accent: accent, cardBg: cardBg, textColor: textColor, isDark: isDark),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        const SizedBox(width: 68, height: 68),
                        _buildKeypadButton(label: '0', onTap: () => _onDigitPress('0', settings), accent: accent, cardBg: cardBg, textColor: textColor, isDark: isDark),
                        _buildKeypadButton(label: '', onTap: _onDeletePress, accent: accent, cardBg: cardBg, textColor: textColor, isDark: isDark, icon: Icons.backspace_outlined),
                      ],
                    ),
                  ],
                ),

                const SizedBox(height: 22),
                const Divider(height: 20),

                // Safely Add New Profile (keeps all existing profiles & their PINs!)
                TextButton.icon(
                  icon: Icon(Icons.person_add_alt_1_rounded, size: 17, color: accent),
                  label: Text(
                    profiles.length > 1 ? 'Add Another Profile' : 'Add New Profile / Switch Account',
                    style: TextStyle(fontSize: 12.5, color: accent, fontWeight: FontWeight.w700),
                  ),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const RegistrationScreen(isAddingNewProfile: true),
                      ),
                    );
                  },
                ),
                if (profiles.length > 1)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      'Tip: Long-press a profile avatar to remove it',
                      style: TextStyle(fontSize: 10.5, color: mutedText),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
