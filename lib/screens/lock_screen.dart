import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/settings_provider.dart';
import '../providers/study_provider.dart';
import '../services/biometric_service.dart';
import '../theme/app_design.dart';

class LockScreen extends StatefulWidget {
  const LockScreen({super.key});

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  String _pinInput = '';
  String _errorMessage = '';
  bool _biometricAvailable = false;
  bool _isAuthenticatingBio = false;
  bool _isChecking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initBiometric());
  }

  Future<void> _initBiometric() async {
    final supported = await BiometricService.isSupported();
    if (!mounted) return;
    setState(() => _biometricAvailable = supported);
    final settings = Provider.of<SettingsProvider>(context, listen: false);
    if (supported && settings.isBiometricEnabled) {
      await _triggerBiometric(settings);
    }
  }

  Future<void> _triggerBiometric(SettingsProvider settings) async {
    if (_isAuthenticatingBio ||
        !settings.isBiometricEnabled ||
        !_biometricAvailable) {
      return;
    }
    setState(() {
      _isAuthenticatingBio = true;
      _errorMessage = '';
    });
    final profileName = settings.userProfile.name.isNotEmpty
        ? settings.userProfile.name
        : 'SmartDesk';
    final ok = await BiometricService.authenticate(
      reason: 'Unlock $profileName with Biometrics',
    );
    if (!mounted) return;
    setState(() => _isAuthenticatingBio = false);
    if (ok) {
      settings.unlockWithBiometric();
      try {
        await Provider.of<StudyProvider>(context, listen: false)
            .resetAndReloadForProfile();
      } catch (_) {}
    }
  }

  void _onDigitPress(String digit, SettingsProvider settings) async {
    if (_isChecking || _pinInput.length >= 4) return;
    final next = _pinInput + digit;
    setState(() {
      _pinInput = next;
      _errorMessage = '';
    });

    if (next.length == 4) {
      _isChecking = true;
      try {
        final success = settings.unlockWithPin(next);
        if (success) {
          try {
            await Provider.of<StudyProvider>(context, listen: false)
                .resetAndReloadForProfile();
          } catch (_) {}
        } else {
          if (mounted) {
            setState(() {
              _errorMessage =
                  'Incorrect PIN code for ${settings.userProfile.name.isNotEmpty ? settings.userProfile.name : 'this profile'}. Try again.';
            });
          }
          await Future.delayed(const Duration(milliseconds: 600));
          if (mounted) {
            setState(() => _pinInput = '');
          }
        }
      } finally {
        _isChecking = false;
      }
    }
  }

  void _onDeletePress() {
    if (_pinInput.isNotEmpty) {
      setState(() {
        _pinInput = _pinInput.substring(0, _pinInput.length - 1);
        _errorMessage = '';
      });
    }
  }

  Widget _buildKeypadButton(
      String label, VoidCallback onTap, Color accent, bool isDark,
      {IconData? icon}) {
    final fgAccent = AppDesign.brightenForDark(accent, isDark, 0.34);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(40),
      child: Container(
        width: 72,
        height: 72,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isDark ? AppDesign.cardDark : accent.withOpacity(0.08),
          border: Border.all(
            color: isDark
                ? fgAccent.withOpacity(0.32)
                : accent.withOpacity(0.18),
          ),
        ),
        child: icon != null
            ? Icon(icon, size: 26, color: fgAccent)
            : Text(
                label,
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : AppDesign.textPrimaryLight,
                ),
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<SettingsProvider>(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isHi = Localizations.localeOf(context).languageCode == 'hi';
    final accent = settings.activeAccentColor;
    final fgAccent = AppDesign.brightenForDark(accent, isDark, 0.34);
    final profile = settings.userProfile;
    final profiles = settings.allProfiles;
    final showPin = settings.isLockEnabled;
    final showBio = settings.isBiometricEnabled && _biometricAvailable;
    final hasPic = profile.profilePicturePath.isNotEmpty &&
        !kIsWeb &&
        File(profile.profilePicturePath).existsSync();

    return Scaffold(
      backgroundColor:
          isDark ? AppDesign.scaffoldDark : AppDesign.scaffoldLight,
      body: SmartDeskBackdrop(
        forceDark: isDark,
        child: SafeArea(
          child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 28.0, vertical: 16),
          child: Column(
            children: [
              const SizedBox(height: 16),
              if (profiles.length > 1) ...[
                Text(
                  isHi
                      ? 'प्रोफ़ाइल बदलें'
                      : 'Switch Profile',
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppDesign.subtitleColor(isDark)),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 84,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    shrinkWrap: true,
                    itemCount: profiles.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 12),
                    itemBuilder: (ctx, idx) {
                      final p = profiles[idx];
                      final isSelected = p.id == profile.id;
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
                              if (!p.isLockEnabled && !p.isBiometricEnabled) {
                                await Provider.of<StudyProvider>(context,
                                        listen: false)
                                    .resetAndReloadForProfile();
                              } else if (p.isBiometricEnabled &&
                                  _biometricAvailable) {
                                await _triggerBiometric(settings);
                              }
                            }
                          }
                        },
                        child: SizedBox(
                          width: 68,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(2),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: isSelected
                                        ? accent
                                        : Colors.transparent,
                                    width: 2.5,
                                  ),
                                ),
                                child: CircleAvatar(
                                  radius: 22,
                                  backgroundColor: accent.withOpacity(0.14),
                                  backgroundImage: pHasPic
                                      ? FileImage(File(p.profilePicturePath))
                                      : null,
                                  child: !pHasPic
                                      ? Text(
                                          p.name.isNotEmpty
                                              ? p.name[0].toUpperCase()
                                              : 'S',
                                          style: TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.bold,
                                              color: accent),
                                        )
                                      : null,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                p.name.isNotEmpty ? p.name : 'Student',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: isSelected
                                      ? FontWeight.w800
                                      : FontWeight.w500,
                                  color: isSelected ? accent : Colors.grey,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 12),
              ] else ...[
                CircleAvatar(
                  radius: 38,
                  backgroundColor: accent.withOpacity(0.15),
                  backgroundImage: hasPic
                      ? FileImage(File(profile.profilePicturePath))
                      : null,
                  child: !hasPic
                      ? Icon(Icons.lock_rounded, size: 36, color: accent)
                      : null,
                ),
                const SizedBox(height: 16),
              ],
              Text(
                profile.name.isNotEmpty
                    ? '${profile.name}\'s StudyVault'
                    : 'StudyVault Protected',
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Text(
                showPin && showBio
                    ? (isHi
                        ? 'अपना 4-अंकों का पिन डालें या बायोमेट्रिक उपयोग करें'
                        : 'Enter your 4-digit PIN or use Biometrics')
                    : (showPin
                        ? (isHi
                            ? 'अनलॉक करने के लिए 4-अंकों का पिन डालें'
                            : 'Enter your 4-digit PIN to unlock')
                        : (isHi
                            ? 'अनलॉक करने के लिए फ़िंगरप्रिंट / फेस उपयोग करें'
                            : 'Use Fingerprint / Face to unlock')),
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 13, color: AppDesign.subtitleColor(isDark)),
              ),
              const SizedBox(height: 24),
              if (showPin) ...[
                // 4 PIN Dots
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(4, (index) {
                    final filled = index < _pinInput.length;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.symmetric(horizontal: 10),
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: filled ? accent : Colors.transparent,
                        border: Border.all(color: accent, width: 2),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 14),
                Text(
                  _errorMessage,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: Colors.red,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 22),

                // Circular Keypad (3x4 Grid)
                Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _buildKeypadButton('1',
                            () => _onDigitPress('1', settings), accent, isDark),
                        _buildKeypadButton('2',
                            () => _onDigitPress('2', settings), accent, isDark),
                        _buildKeypadButton('3',
                            () => _onDigitPress('3', settings), accent, isDark),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _buildKeypadButton('4',
                            () => _onDigitPress('4', settings), accent, isDark),
                        _buildKeypadButton('5',
                            () => _onDigitPress('5', settings), accent, isDark),
                        _buildKeypadButton('6',
                            () => _onDigitPress('6', settings), accent, isDark),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _buildKeypadButton('7',
                            () => _onDigitPress('7', settings), accent, isDark),
                        _buildKeypadButton('8',
                            () => _onDigitPress('8', settings), accent, isDark),
                        _buildKeypadButton('9',
                            () => _onDigitPress('9', settings), accent, isDark),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        if (showBio)
                          _buildKeypadButton(
                            '',
                            () => _triggerBiometric(settings),
                            accent,
                            isDark,
                            icon: Icons.fingerprint_rounded,
                          )
                        else
                          const SizedBox(width: 72, height: 72),
                        _buildKeypadButton('0',
                            () => _onDigitPress('0', settings), accent, isDark),
                        _buildKeypadButton('', _onDeletePress, accent, isDark,
                            icon: Icons.backspace_outlined),
                      ],
                    ),
                  ],
                ),
              ] else if (showBio) ...[
                const SizedBox(height: 20),
                InkWell(
                  onTap: () => _triggerBiometric(settings),
                  borderRadius: BorderRadius.circular(56),
                  child: Container(
                    width: 112,
                    height: 112,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: fgAccent.withOpacity(0.14),
                      border: Border.all(color: fgAccent, width: 2.5),
                    ),
                    child: _isAuthenticatingBio
                        ? Padding(
                            padding: const EdgeInsets.all(34),
                            child: CircularProgressIndicator(
                                color: fgAccent, strokeWidth: 3),
                          )
                        : Icon(Icons.fingerprint_rounded,
                            size: 58, color: fgAccent),
                  ),
                ),
                const SizedBox(height: 22),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.fingerprint_rounded,
                      color: Colors.white),
                  label: Text(
                    _isAuthenticatingBio
                        ? 'Verifying...'
                        : 'Unlock with Biometrics',
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                  onPressed: _isAuthenticatingBio
                      ? null
                      : () => _triggerBiometric(settings),
                ),
                const SizedBox(height: 28),
              ],
              const SizedBox(height: 20),
              TextButton.icon(
                icon: const Icon(Icons.logout_rounded, size: 16),
                label: Text(isHi
                    ? 'लॉगिन / अकाउंट बदलें'
                    : 'Go to Login / Switch Account'),
                onPressed: () => settings.logout(),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.verified_user_outlined,
                      size: 14, color: AppDesign.subtitleColor(isDark)),
                  const SizedBox(width: 6),
                  Text(
                    'StudyVault • Developed by Gyanchandra',
                    style: TextStyle(
                        fontSize: 12,
                        color: AppDesign.subtitleColor(isDark),
                        fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            ],
          ),
        ),
        ),
      ),
    );
  }
}
