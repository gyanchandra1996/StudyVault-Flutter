import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import '../l10n/l10n_ext.dart';
import '../providers/settings_provider.dart';
import '../providers/study_provider.dart';
import '../services/ai_service.dart';
import '../services/biometric_service.dart';
import 'flashcards_screen.dart';
import 'main_screen.dart';
import 'notes_screen.dart';
import 'recent_screen.dart';
import 'storage_screen.dart';
import 'recycle_bin_screen.dart';
import 'document_vault_screen.dart';
import 'tools_hub_screen.dart';
import 'user_manual_screen.dart';
import 'registration_screen.dart';
import '../widgets/ai_assistant_modal.dart';
import '../widgets/aarna_profile_dialog.dart';
import '../widgets/ai_notes_generator_modal.dart';
import '../widgets/pdf_tools_modal.dart';
import '../widgets/app_intro_walkthrough.dart';
import '../widgets/backup_restore_modal.dart';
import '../widgets/master_excel_import_modal.dart';
import '../widgets/api_key_generator_modal.dart';
import '../widgets/master_control_section.dart';
import '../widgets/voice_settings_sheet.dart';
import '../widgets/audio_recorder_sheet.dart';
import '../widgets/daily_briefing_dialog.dart';
import '../services/daily_briefing_service.dart';
import '../theme/app_design.dart';
import '../widgets/app_logo.dart';

class SettingsScreen extends StatefulWidget {
  final VoidCallback? onOpenDrawer;

  const SettingsScreen({super.key, this.onOpenDrawer});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _apiKeyController = TextEditingController();
  String _lastSyncedProvider = '';
  bool _biometricSupported = false;

  @override
  void initState() {
    super.initState();
    BiometricService.isSupported().then((ok) {
      if (mounted) setState(() => _biometricSupported = ok);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final settings = Provider.of<SettingsProvider>(context);
    if (_lastSyncedProvider != settings.aiProvider ||
        (_apiKeyController.text.isEmpty && settings.activeApiKey.isNotEmpty)) {
      _lastSyncedProvider = settings.aiProvider;
      _apiKeyController.text = settings.activeApiKey;
    }
  }

  @override
  void dispose() {
    _apiKeyController.dispose();
    super.dispose();
  }

  void _showEditProfileDialog(BuildContext context, SettingsProvider settings) {
    final nameController =
        TextEditingController(text: settings.userProfile.name);
    const primaryBlue = Color(0xFF5B3DF5);

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final profilePic = settings.userProfile.profilePicturePath;
          final hasImage =
              profilePic.isNotEmpty && !kIsWeb && File(profilePic).existsSync();

          return AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Row(
              children: const [
                Icon(Icons.account_circle, color: primaryBlue, size: 26),
                SizedBox(width: 8),
                Text('Candidate Profile',
                    style:
                        TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Center(
                    child: Stack(
                      children: [
                        CircleAvatar(
                          radius: 46,
                          backgroundColor: primaryBlue.withOpacity(0.12),
                          backgroundImage:
                              hasImage ? FileImage(File(profilePic)) : null,
                          child: !hasImage
                              ? Text(
                                  settings.userProfile.name.isNotEmpty
                                      ? settings.userProfile.name[0]
                                          .toUpperCase()
                                      : 'M',
                                  style: const TextStyle(
                                      fontSize: 32,
                                      fontWeight: FontWeight.bold,
                                      color: primaryBlue),
                                )
                              : null,
                        ),
                        Positioned(
                          bottom: 0,
                          right: 0,
                          child: InkWell(
                            onTap: () async {
                              try {
                                final res = await FilePicker.platform.pickFiles(
                                  type: FileType.custom,
                                  allowedExtensions: [
                                    'jpg',
                                    'jpeg',
                                    'png',
                                    'webp'
                                  ],
                                );
                                if (res != null &&
                                    res.files.single.path != null) {
                                  final srcPath = res.files.single.path!;
                                  final appDir =
                                      await getApplicationDocumentsDirectory();
                                  final ext = p.extension(srcPath);
                                  final destPath = p.join(appDir.path,
                                      'profile_${DateTime.now().millisecondsSinceEpoch}$ext');
                                  await File(srcPath).copy(destPath);
                                  await settings.updateProfilePicture(destPath);
                                  setDialogState(() {});
                                  if (mounted) setState(() {});
                                }
                              } catch (e) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                      content:
                                          Text('Failed to update photo: $e')),
                                );
                              }
                            },
                            child: Container(
                              padding: const EdgeInsets.all(7),
                              decoration: const BoxDecoration(
                                  color: primaryBlue, shape: BoxShape.circle),
                              child: const Icon(Icons.camera_alt,
                                  color: Colors.white, size: 18),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: nameController,
                    decoration: const InputDecoration(
                      labelText: 'Candidate Name',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.person),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.blue.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.blue.withOpacity(0.2)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        Text('Security & App Access',
                            style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                                color: primaryBlue)),
                        SizedBox(height: 4),
                        Text(
                            '• Set custom 4-digit App PIN for daily secure access',
                            style: TextStyle(fontSize: 11)),
                        Text('• Encrypted and stored safely on this device',
                            style: TextStyle(fontSize: 11, color: Colors.grey)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                    backgroundColor: primaryBlue,
                    foregroundColor: Colors.white),
                onPressed: () {
                  final newName = nameController.text.trim();
                  if (newName.isNotEmpty) {
                    final updated =
                        settings.userProfile.copyWith(name: newName);
                    settings.updateUserProfile(updated);
                  }
                  Navigator.pop(ctx);
                  if (mounted) setState(() {});
                },
                child: const Text('Save Profile'),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<SettingsProvider>(context);
    final l10n = context.l10n;
    final isHi = settings.appLocaleCode == 'hi';
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final userProfile = settings.userProfile;
    final hasProfilePic = userProfile.profilePicturePath.isNotEmpty &&
        !kIsWeb &&
        File(userProfile.profilePicturePath).existsSync();

    return Scaffold(
      appBar: AppBar(
        leading: (!Navigator.canPop(context) && widget.onOpenDrawer != null)
            ? IconButton(
                icon: const Icon(Icons.menu_rounded),
                tooltip: 'Open Navigation Menu',
                onPressed: widget.onOpenDrawer,
              )
            : null,
        title: Text(l10n.navSettings),
      ),
      body: SmartDeskBackdrop(
        forceDark: isDark,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Candidate Profile Card (Upload Photo, Rename, Logout)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: AppDesign.heroGradient,
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                      color: AppDesign.primary.withOpacity(0.28),
                      blurRadius: 12,
                      offset: const Offset(0, 4)),
                ],
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Stack(
                        children: [
                          CircleAvatar(
                            radius: 30,
                            backgroundColor: Colors.white.withOpacity(0.2),
                            backgroundImage: hasProfilePic
                                ? FileImage(
                                    File(userProfile.profilePicturePath))
                                : null,
                            child: !hasProfilePic
                                ? Text(
                                    userProfile.name.isNotEmpty
                                        ? userProfile.name[0].toUpperCase()
                                        : 'M',
                                    style: const TextStyle(
                                        fontSize: 24,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white),
                                  )
                                : null,
                          ),
                          Positioned(
                            bottom: 0,
                            right: 0,
                            child: InkWell(
                              onTap: () =>
                                  _showEditProfileDialog(context, settings),
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: const BoxDecoration(
                                    color: Colors.amber,
                                    shape: BoxShape.circle),
                                child: const Icon(Icons.camera_alt,
                                    color: Colors.black87, size: 12),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              userProfile.name.isNotEmpty
                                  ? userProfile.name
                                  : 'Scholar Candidate',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15.0),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              settings.isLockEnabled &&
                                      settings.isBiometricEnabled
                                  ? 'Protected with PIN & Biometric'
                                  : (settings.isLockEnabled
                                      ? 'Protected with 4-Digit PIN'
                                      : (settings.isBiometricEnabled
                                          ? 'Protected with Biometric Unlock'
                                          : 'No Lock Enabled (Direct Login)')),
                              style: TextStyle(
                                  color: Colors.white.withOpacity(0.85),
                                  fontSize: 10.0),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.edit, color: Colors.white70),
                        tooltip: 'Edit Profile & Photo',
                        onPressed: () =>
                            _showEditProfileDialog(context, settings),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Divider(color: Colors.white24, height: 1),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.white,
                          backgroundColor: Colors.white.withOpacity(0.14),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: BorderSide(
                                color: Colors.white.withOpacity(0.28)),
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                        icon: const Icon(Icons.lock_reset_rounded,
                            size: 16, color: Colors.white),
                        label: const Text(
                          'Change App PIN',
                          style: TextStyle(
                              fontSize: 12,
                              color: Colors.white,
                              fontWeight: FontWeight.w600),
                        ),
                        onPressed: () => _showSetPinDialog(context, settings),
                      ),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          backgroundColor: Colors.white.withOpacity(0.14),
                          side:
                              BorderSide(color: Colors.white.withOpacity(0.55)),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 8),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                          visualDensity: VisualDensity.compact,
                        ),
                        icon: const Icon(Icons.logout_rounded,
                            size: 16, color: Colors.white),
                        label: const Text(
                          'Logout',
                          style: TextStyle(
                              fontSize: 12,
                              color: Colors.white,
                              fontWeight: FontWeight.w600),
                        ),
                        onPressed: () async {
                          final nav = Navigator.of(context);
                          await settings.logout();
                          nav.pushAndRemoveUntil(
                            MaterialPageRoute(
                                builder: (_) => const MainScreen()),
                            (route) => false,
                          );
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Quick Access to ID Vault & Exam Tools
            Card(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    const CircleAvatar(
                      backgroundColor: AppDesign.purpleBg,
                      child: Icon(Icons.translate_rounded,
                          color: AppDesign.primary),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.chooseLanguage,
                            style: const TextStyle(
                                fontSize: 13.5, fontWeight: FontWeight.bold),
                          ),
                          Text(
                            isHi
                                ? 'हिन्दी सक्रिय • डेटा सुरक्षित रहता है'
                                : 'English active • Preserves all data',
                            style: TextStyle(
                                fontSize: 11,
                                color: AppDesign.subtitleColor(isDark)),
                          ),
                        ],
                      ),
                    ),
                    SegmentedButton<String>(
                      style: isDark
                          ? ButtonStyle(
                              backgroundColor: WidgetStateProperty.resolveWith(
                                (states) =>
                                    states.contains(WidgetState.selected)
                                        ? AppDesign.primary
                                        : const Color(0xFF111A30),
                              ),
                              foregroundColor: WidgetStateProperty.resolveWith(
                                (states) =>
                                    states.contains(WidgetState.selected)
                                        ? Colors.white
                                        : const Color(0xFFCBD5E1),
                              ),
                              side: WidgetStateProperty.all(
                                const BorderSide(color: AppDesign.borderDark),
                              ),
                            )
                          : null,
                      segments: const [
                        ButtonSegment(
                            value: 'en',
                            label: Text('EN', style: TextStyle(fontSize: 11))),
                        ButtonSegment(
                            value: 'hi',
                            label:
                                Text('हिन्दी', style: TextStyle(fontSize: 11))),
                      ],
                      selected: {settings.appLocaleCode},
                      onSelectionChanged: (sel) =>
                          settings.setAppLocale(sel.first),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Quick Access to ID Vault & Exam Tools
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const DocumentVaultScreen()),
                      );
                    },
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 12),
                      decoration: AppDesign.pastelGradientDecoration(
                        isDark: isDark,
                        startColor: AppDesign.purpleBg,
                        endColor: AppDesign.purpleBgEnd,
                        accentColor: AppDesign.primary,
                        radius: 14,
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.shield_rounded,
                              color: AppDesign.accentFor(isDark), size: 20),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              'ID Vault',
                              style: TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                          ),
                          Icon(Icons.chevron_right_rounded,
                              color: AppDesign.accentFor(isDark), size: 18),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: InkWell(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const ToolsHubScreen()),
                      );
                    },
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 12),
                      decoration: AppDesign.pastelGradientDecoration(
                        isDark: isDark,
                        startColor: AppDesign.greenBg,
                        endColor: AppDesign.greenBgEnd,
                        accentColor: AppDesign.greenAccent,
                        radius: 14,
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.handyman_rounded,
                              color: AppDesign.brightenForDark(
                                  AppDesign.greenAccent, isDark),
                              size: 20),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              'Utility Suite',
                              style: TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                          ),
                          Icon(Icons.chevron_right_rounded,
                              color: AppDesign.brightenForDark(
                                  AppDesign.greenAccent, isDark),
                              size: 18),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            // Master Edit & View Control Section
            const MasterEditViewControlSection(),
            const SizedBox(height: 16),

            // App Security & PIN Lock Section
            Card(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.lock_outline_rounded,
                            color: Colors.amber),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Security for ${userProfile.name.isNotEmpty ? userProfile.name : 'This Profile'}',
                            style: const TextStyle(
                                fontSize: 13.2, fontWeight: FontWeight.bold),
                          ),
                        ),
                        TextButton.icon(
                          icon: const Icon(Icons.person_add_alt_1_rounded,
                              size: 15),
                          label: const Text('Add Profile',
                              style: TextStyle(fontSize: 11.5)),
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const RegistrationScreen(
                                    isAddingNewProfile: true)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Turn PIN lock or Biometric unlock ON/OFF separately for this profile. Only the selected profile\'s lock will be asked on login.',
                      style: TextStyle(fontSize: 11.0, color: Colors.grey),
                    ),
                    const SizedBox(height: 12),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Enable 4-Digit PIN Lock'),
                      subtitle: Text(
                        settings.isLockEnabled
                            ? 'PIN required to open this profile'
                            : 'Off • PIN not required',
                        style: const TextStyle(fontSize: 12),
                      ),
                      value: settings.isLockEnabled,
                      onChanged: (val) {
                        if (val) {
                          _showSetPinDialog(context, settings);
                        } else {
                          settings.setLockPin(false, settings.userProfile.pin);
                        }
                      },
                    ),
                    if (settings.isLockEnabled) ...[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Status: PIN Active (****)',
                            style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Colors.green),
                          ),
                          TextButton.icon(
                            icon: const Icon(Icons.edit, size: 16),
                            label: const Text('Change PIN'),
                            onPressed: () =>
                                _showSetPinDialog(context, settings),
                          ),
                        ],
                      ),
                    ],
                    const Divider(height: 16),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      secondary: Icon(
                        Icons.fingerprint_rounded,
                        color: _biometricSupported
                            ? settings.activeAccentColor
                            : Colors.grey,
                      ),
                      title: const Text('Fingerprint / Face Unlock'),
                      subtitle: Text(
                        _biometricSupported
                            ? (settings.isBiometricEnabled
                                ? 'Biometric unlock ON for this profile'
                                : 'Off • Use device fingerprint or face to unlock')
                            : 'Biometric hardware not available or not enrolled',
                        style: const TextStyle(fontSize: 12),
                      ),
                      value: settings.isBiometricEnabled && _biometricSupported,
                      onChanged: _biometricSupported
                          ? (val) async {
                              if (val) {
                                final ok = await BiometricService.authenticate(
                                  reason:
                                      'Confirm biometrics to enable Fingerprint / Face Unlock',
                                );
                                if (ok) {
                                  await settings.setBiometricEnabled(true);
                                }
                              } else {
                                await settings.setBiometricEnabled(false);
                              }
                            }
                          : null,
                    ),
                    if (settings.allProfiles.length > 1) ...[
                      const Divider(height: 16),
                      Text('Switch Saved Profile',
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppDesign.subtitleColor(isDark))),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: settings.allProfiles.map((p) {
                          final isCurrent = p.id == userProfile.id;
                          final locked =
                              p.isLockEnabled || p.isBiometricEnabled;
                          return ChoiceChip(
                            avatar: Icon(
                              isCurrent
                                  ? Icons.check_circle_rounded
                                  : (locked
                                      ? Icons.lock_rounded
                                      : Icons.person_rounded),
                              size: 15,
                              color: isCurrent
                                  ? Colors.white
                                  : AppDesign.brightenForDark(
                                      settings.activeAccentColor, isDark, 0.34),
                            ),
                            label: Text(p.name.isNotEmpty ? p.name : 'Student'),
                            selected: isCurrent,
                            onSelected: (_) async {
                              if (isCurrent) return;
                              final nav = Navigator.of(context);
                              final study = Provider.of<StudyProvider>(context,
                                  listen: false);
                              if (locked) {
                                await settings.switchProfile(p.id,
                                    keepLoggedOut: true);
                              } else {
                                await settings.switchProfile(p.id);
                                await study.resetAndReloadForProfile();
                              }
                              nav.pushAndRemoveUntil(
                                MaterialPageRoute(
                                    builder: (_) => const MainScreen()),
                                (route) => false,
                              );
                            },
                          );
                        }).toList(),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Multi-AI Agents Configuration Section
            Card(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: const [
                        Icon(Icons.auto_awesome, color: AppDesign.primary),
                        SizedBox(width: 8),
                        Text(
                          'AI Study Agents & Quiz Master',
                          style: TextStyle(
                              fontSize: 13.2, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Generate high-yield exam quizzes, explanations, and summaries with ChatGPT, Claude, Gemini, or DeepSeek.',
                      style: TextStyle(fontSize: 11.0, color: Colors.grey),
                    ),
                    const SizedBox(height: 12),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Enable AI Features'),
                      value: settings.isAiEnabled,
                      onChanged: (val) => settings.setAiEnabled(val),
                    ),
                    if (settings.isAiEnabled) ...[
                      const Divider(height: 20),
                      const Text(
                        'Select AI Agent / Engine:',
                        style: TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _buildProviderChip(
                            label: 'Google Gemini (100% Free)',
                            providerId: AiService.providerGemini,
                            icon: Icons.bolt,
                            settings: settings,
                          ),
                          _buildProviderChip(
                            label: 'OpenAI ChatGPT (Paid Key)',
                            providerId: AiService.providerOpenAi,
                            icon: Icons.smart_toy_outlined,
                            settings: settings,
                          ),
                          _buildProviderChip(
                            label: 'Anthropic Claude (Paid Key)',
                            providerId: AiService.providerClaude,
                            icon: Icons.psychology_outlined,
                            settings: settings,
                          ),
                          _buildProviderChip(
                            label: 'DeepSeek AI (Paid Key)',
                            providerId: AiService.providerDeepSeek,
                            icon: Icons.code,
                            settings: settings,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.green.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(8),
                          border:
                              Border.all(color: Colors.green.withOpacity(0.2)),
                        ),
                        child: Row(
                          children: const [
                            Icon(Icons.check_circle_outline,
                                color: Colors.green, size: 18),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Google Gemini is 100% Free (No credit card needed). OpenAI & Claude require a paid billing account.',
                                style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.green,
                                    fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${settings.activeProviderDisplayName} API Key:',
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                          TextButton.icon(
                            icon: const Icon(Icons.key, size: 16),
                            label: const Text('Generate / Get Key',
                                style: TextStyle(
                                    fontSize: 12, fontWeight: FontWeight.bold)),
                            onPressed: () {
                              showDialog(
                                context: context,
                                builder: (_) => ApiKeyGeneratorModal(
                                    initialProvider: settings.aiProvider),
                              );
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      TextField(
                        controller: _apiKeyController,
                        obscureText: true,
                        decoration: InputDecoration(
                          labelText:
                              '${settings.activeProviderDisplayName} API Key',
                          hintText: _getApiKeyHint(settings.aiProvider),
                          border: const OutlineInputBorder(),
                          suffixIcon: IconButton(
                            icon: const Icon(Icons.save),
                            tooltip: 'Save Key',
                            onPressed: () {
                              settings.setProviderApiKey(settings.aiProvider,
                                  _apiKeyController.text.trim());
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                    content: Text(
                                        '${settings.activeProviderDisplayName} API Key saved!')),
                              );
                            },
                          ),
                        ),
                        onChanged: (v) => settings.setProviderApiKey(
                            settings.aiProvider, v.trim()),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Model / Agent:'),
                          DropdownButton<String>(
                            value: _getSafeModelValue(
                                settings.aiModel, settings.aiProvider),
                            items: AiService.getModelsForProvider(
                                    settings.aiProvider)
                                .map<DropdownMenuItem<String>>((m) {
                              return DropdownMenuItem<String>(
                                value: m['id']!,
                                child: Text(m['name']!),
                              );
                            }).toList(),
                            onChanged: (v) {
                              if (v != null) settings.setAiModel(v);
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          icon: settings.isTestingApiKey
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.network_check),
                          label: Text(
                            settings.isTestingApiKey
                                ? 'Testing...'
                                : 'Test ${settings.activeProviderDisplayName} Connection',
                          ),
                          onPressed: settings.isTestingApiKey
                              ? null
                              : () async {
                                  await settings.testApiKey();
                                },
                        ),
                      ),
                      if (settings.apiTestResult != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          settings.apiTestResult!,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: settings.apiTestResult!.startsWith('✓')
                                ? Colors.green
                                : Colors.red,
                          ),
                        ),
                      ],
                      const Divider(height: 24),
                      const Row(
                        children: [
                          Icon(Icons.style_outlined,
                              size: 18, color: AppDesign.primary),
                          SizedBox(width: 8),
                          Text(
                            'AI Flashcard Generator',
                            style: TextStyle(
                                fontSize: 14, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Enable AI Flashcards Generation'),
                        subtitle: const Text(
                            'Allow generating flashcards with AI from topics or notes'),
                        value: settings.isAiFlashcardsEnabled,
                        onChanged: (val) =>
                            settings.setAiFlashcardsEnabled(val),
                      ),
                      if (settings.isAiFlashcardsEnabled) ...[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Cards Generated per Batch:'),
                            DropdownButton<int>(
                              value: [3, 5, 8, 10, 15, 20]
                                      .contains(settings.aiFlashcardCount)
                                  ? settings.aiFlashcardCount
                                  : 5,
                              items: [3, 5, 8, 10, 15, 20].map((count) {
                                return DropdownMenuItem<int>(
                                  value: count,
                                  child: Text('$count Flashcards'),
                                );
                              }).toList(),
                              onChanged: (v) {
                                if (v != null) settings.setAiFlashcardCount(v);
                              },
                            ),
                          ],
                        ),
                      ],
                      const Divider(height: 24),
                      const Row(
                        children: [
                          Icon(Icons.quiz_outlined,
                              size: 18, color: AppDesign.primary),
                          SizedBox(width: 8),
                          Text(
                            'AI Quiz & Mock Test Generator',
                            style: TextStyle(
                                fontSize: 14, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Enable AI Quiz Generator'),
                        subtitle: const Text(
                            'Generate custom MCQs with timers and negative marking'),
                        value: settings.isAiQuizEnabled,
                        onChanged: (val) => settings.setAiQuizEnabled(val),
                      ),
                      const Divider(height: 24),
                      const Row(
                        children: [
                          Icon(Icons.question_answer_outlined,
                              size: 18, color: AppDesign.blueAccent),
                          SizedBox(width: 8),
                          Text(
                            'AI Tutor / Doubt Solver',
                            style: TextStyle(
                                fontSize: 14, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Enable AI Tutor / Doubt Solver'),
                        subtitle: const Text(
                            'Interactive AI chat assistant to ask questions and clarify concepts'),
                        value: settings.isAiTutorEnabled,
                        onChanged: (val) => settings.setAiTutorEnabled(val),
                      ),
                      const Divider(height: 24),
                      const Row(
                        children: [
                          Icon(Icons.auto_stories_outlined,
                              size: 18, color: AppDesign.greenAccent),
                          SizedBox(width: 8),
                          Text(
                            'AI PDF Notes Generator',
                            style: TextStyle(
                                fontSize: 14, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Enable AI Notes to PDF'),
                        subtitle: const Text(
                            'Synthesize comprehensive study notes and compile directly into PDF'),
                        value: settings.isAiPdfNotesEnabled,
                        onChanged: (val) => settings.setAiPdfNotesEnabled(val),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Appearance & Theme Center
            Card(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: const [
                        Icon(Icons.palette_outlined, color: AppDesign.primary),
                        SizedBox(width: 8),
                        Text(
                          'Appearance & Theme Center',
                          style: TextStyle(
                              fontSize: 13.2, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const Text('Base Theme Style:',
                        style: TextStyle(
                            fontWeight: FontWeight.w600, fontSize: 11.8)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ChoiceChip(
                          label: const Text('Light Paper'),
                          selected: settings.themeStyle == 'light',
                          onSelected: (val) {
                            if (val) settings.setThemeStyle('light');
                          },
                        ),
                        ChoiceChip(
                          label: const Text('Dark Slate'),
                          selected: settings.themeStyle == 'dark',
                          onSelected: (val) {
                            if (val) settings.setThemeStyle('dark');
                          },
                        ),
                        ChoiceChip(
                          label: const Text('AMOLED Black'),
                          selected: settings.themeStyle == 'amoled',
                          onSelected: (val) {
                            if (val) settings.setThemeStyle('amoled');
                          },
                        ),
                        ChoiceChip(
                          label: const Text('Warm Sepia'),
                          selected: settings.themeStyle == 'sepia',
                          onSelected: (val) {
                            if (val) settings.setThemeStyle('sepia');
                          },
                        ),
                        ChoiceChip(
                          label: const Text('Nordic Frost'),
                          selected: settings.themeStyle == 'nordic',
                          onSelected: (val) {
                            if (val) settings.setThemeStyle('nordic');
                          },
                        ),
                        ChoiceChip(
                          label: const Text('Forest Matcha'),
                          selected: settings.themeStyle == 'forest',
                          onSelected: (val) {
                            if (val) settings.setThemeStyle('forest');
                          },
                        ),
                        ChoiceChip(
                          label: const Text('Twilight Warmth'),
                          selected: settings.themeStyle == 'twilight',
                          onSelected: (val) {
                            if (val) settings.setThemeStyle('twilight');
                          },
                        ),
                        ChoiceChip(
                          label: const Text('Ocean Breeze'),
                          selected: settings.themeStyle == 'ocean',
                          onSelected: (val) {
                            if (val) settings.setThemeStyle('ocean');
                          },
                        ),
                        ChoiceChip(
                          label: const Text('Royal Lavender'),
                          selected: settings.themeStyle == 'lavender',
                          onSelected: (val) {
                            if (val) settings.setThemeStyle('lavender');
                          },
                        ),
                        ChoiceChip(
                          label: const Text('Midnight Indigo'),
                          selected: settings.themeStyle == 'midnight',
                          onSelected: (val) {
                            if (val) settings.setThemeStyle('midnight');
                          },
                        ),
                        ChoiceChip(
                          label: const Text('Rose Petal'),
                          selected: settings.themeStyle == 'rose',
                          onSelected: (val) {
                            if (val) settings.setThemeStyle('rose');
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const Text('Accent Theme Color:',
                        style: TextStyle(
                            fontWeight: FontWeight.w600, fontSize: 13)),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 12,
                      runSpacing: 10,
                      children: [
                        _buildAccentCircle(context, settings, 'indigo',
                            AppDesign.primary, 'Indigo'),
                        _buildAccentCircle(context, settings, 'emerald',
                            const Color(0xFF10B981), 'Emerald'),
                        _buildAccentCircle(context, settings, 'amethyst',
                            const Color(0xFF8B5CF6), 'Amethyst'),
                        _buildAccentCircle(context, settings, 'amber',
                            const Color(0xFFF59E0B), 'Amber'),
                        _buildAccentCircle(context, settings, 'crimson',
                            const Color(0xFFEF4444), 'Crimson'),
                        _buildAccentCircle(context, settings, 'cyan',
                            const Color(0xFF06B6D4), 'Cyan'),
                        _buildAccentCircle(context, settings, 'coral',
                            const Color(0xFFF43F5E), 'Coral'),
                        _buildAccentCircle(context, settings, 'cobalt',
                            const Color(0xFF2563EB), 'Cobalt'),
                        _buildAccentCircle(context, settings, 'teal',
                            const Color(0xFF0D9488), 'Teal'),
                        _buildAccentCircle(context, settings, 'magenta',
                            const Color(0xFFD946EF), 'Magenta'),
                        _buildAccentCircle(context, settings, 'lime',
                            const Color(0xFF65A30D), 'Lime'),
                        _buildAccentCircle(context, settings, 'slate',
                            const Color(0xFF475569), 'Slate'),
                      ],
                    ),
                    const SizedBox(height: 18),
                    const Divider(height: 1),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        const Icon(Icons.text_fields_rounded,
                            size: 18, color: AppDesign.primary),
                        const SizedBox(width: 6),
                        const Expanded(
                          child: Text(
                            'App Font Size',
                            style: TextStyle(
                                fontWeight: FontWeight.w700, fontSize: 13),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: settings.activeAccentColor.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${(settings.fontScale * 100).round()}%',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: settings.activeAccentColor,
                            ),
                          ),
                        ),
                        if ((settings.fontScale - 1.0).abs() > 0.01) ...[
                          const SizedBox(width: 6),
                          TextButton(
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 2),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            onPressed: () => settings.resetFontScale(),
                            child: const Text('Reset',
                                style: TextStyle(fontSize: 11.5)),
                          ),
                        ],
                      ],
                    ),
                    Slider(
                      value: settings.fontScale.clamp(0.85, 1.30),
                      min: 0.85,
                      max: 1.30,
                      divisions: 9,
                      label: '${(settings.fontScale * 100).round()}%',
                      activeColor: settings.activeAccentColor,
                      onChanged: (v) => settings.setFontScale(v),
                    ),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white.withOpacity(0.05)
                            : const Color(0xFFF6F5FF),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: settings.activeAccentColor.withOpacity(0.20),
                        ),
                      ),
                      child: const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Preview Heading • अध्ययन पूर्वावलोकन',
                            style: TextStyle(
                                fontWeight: FontWeight.w700, fontSize: 13),
                          ),
                          SizedBox(height: 3),
                          Text(
                            'Adjust the slider for comfortable reading without breaking cards or layout.',
                            style:
                                TextStyle(fontSize: 11.5, color: Colors.grey),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Reading & Document Defaults
            Card(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: const [
                        Icon(Icons.menu_book_outlined, color: Colors.teal),
                        SizedBox(width: 8),
                        Text(
                          'Reading Experience Defaults',
                          style: TextStyle(
                              fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Default Eye-Comfort Filter:'),
                        DropdownButton<String>(
                          value: settings.readerFilter,
                          items: const [
                            DropdownMenuItem(
                                value: 'original', child: Text('Clear Day')),
                            DropdownMenuItem(
                                value: 'sepia', child: Text('Warm Sepia')),
                            DropdownMenuItem(
                                value: 'night', child: Text('Night Vision')),
                          ],
                          onChanged: (v) {
                            if (v != null) settings.setReaderFilter(v);
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('PDF Page Scroll Mode:'),
                        DropdownButton<String>(
                          value: settings.scrollDirection,
                          items: const [
                            DropdownMenuItem(
                                value: 'vertical',
                                child: Text('Continuous Vertical')),
                            DropdownMenuItem(
                                value: 'horizontal',
                                child: Text('Horizontal Page Flip')),
                          ],
                          onChanged: (v) {
                            if (v != null) settings.setScrollDirection(v);
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Study Data & Tools Section
            Card(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              child: Column(
                children: [
                  ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Color(0xFFF3E8FF),
                      child: Icon(Icons.style, color: Color(0xFF9333EA)),
                    ),
                    title: Text(
                        isHi
                            ? 'फ्लैशकार्ड और मेमोरी डेक'
                            : 'Flashcards & Spaced Repetition',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(isHi
                        ? 'SM-2 एल्गोरिदम मेमोरी डेक'
                        : 'SM-2 Algorithm memory deck'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const FlashcardsScreen()),
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Color(0xFFFEF3C7),
                      child: Icon(Icons.note_alt_outlined,
                          color: Color(0xFFD97706)),
                    ),
                    title: Text(
                        isHi
                            ? 'स्टडी नोट्स और बुकमार्क'
                            : 'Study Notes & Bookmarks',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(isHi
                        ? 'त्वरित परीक्षा संदर्भ और हाइलाइट्स'
                        : 'Quick exam references & highlights'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const NotesScreen()),
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Color(0xFFE0E7FF),
                      child: Icon(Icons.history, color: Color(0xFF4F46E5)),
                    ),
                    title: Text(
                        isHi
                            ? 'हालिया अध्ययन सामग्री'
                            : 'Recent Study Materials',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(isHi
                        ? 'तिथि अनुसार दस्तावेज़ इतिहास'
                        : 'Chronological document history'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const RecentScreen()),
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Color(0xFFEFF6FF),
                      child: Icon(Icons.pie_chart_outline,
                          color: AppDesign.primary),
                    ),
                    title: Text(isHi ? 'स्टोरेज उपयोग' : 'Storage Usage',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(isHi
                        ? 'ऑफ़लाइन स्टोरेज देखें और साफ़ करें'
                        : 'View and clean offline storage'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const StorageScreen()),
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Color(0xFFFEE2E2),
                      child: Icon(Icons.delete_outline, color: Colors.red),
                    ),
                    title: Text(isHi ? 'रीसायकल बिन' : 'Recycle Bin',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(isHi
                        ? 'हटाए गए दस्तावेज़'
                        : 'Soft-deleted documents'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const RecycleBinScreen()),
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Color(0xFFE0F2FE),
                      child: Icon(Icons.cloud_sync, color: Color(0xFF0284C7)),
                    ),
                    title: Text(
                        isHi
                            ? '1-क्लिक बैकअप और रिस्टोर'
                            : '1-Click Backup & Restore',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(isHi
                        ? 'ऑफ़लाइन SQLite डेटा व प्रश्न एक्सपोर्ट/इम्पोर्ट करें'
                        : 'Export/import offline SQLite data & questions'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => showDialog(
                      context: context,
                      builder: (_) => const BackupRestoreModal(),
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Color(0xFFCCFBF1),
                      child: Icon(Icons.table_view_rounded,
                          color: Color(0xFF0F766E)),
                    ),
                    title: Text(
                        isHi
                            ? 'मास्टर डेटा इम्पोर्ट (Excel / CSV)'
                            : 'Master Import Data (Excel / CSV)',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(isHi
                        ? 'हैंडबुक, क्विज़, फ्लैशकार्ड, श्रेणियां व नोट्स एक साथ इम्पोर्ट करें'
                        : 'Bulk import Handbook formulas, Quizzes, Flashcards, Categories & Notes together'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => showDialog(
                      context: context,
                      builder: (_) => const MasterExcelImportModal(),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // PDF Utilities & General Tools Suite
            Card(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.build_circle_outlined,
                            color: Colors.deepOrange),
                        const SizedBox(width: 8),
                        Text(
                          isHi
                              ? 'PDF यूटिलिटी और स्टडी टूल्स'
                              : 'PDF Utilities & Study Tools',
                          style: const TextStyle(
                              fontSize: 13.2, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      isHi
                          ? 'इमेज से PDF बनाएं, दस्तावेज़ मर्ज करें, पेज एडिट करें और AI से सवाल पूछें।'
                          : 'Convert images to PDF, merge documents, trim or delete pages, and ask AI academic questions.',
                      style:
                          const TextStyle(fontSize: 11.0, color: Colors.grey),
                    ),
                    const SizedBox(height: 12),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const CircleAvatar(
                        backgroundColor: Color(0xFFFFEDD5),
                        child: Icon(Icons.build,
                            color: Colors.deepOrange, size: 20),
                      ),
                      title: Text(
                          isHi ? 'यूटिलिटी टूल्स खोलें' : 'Open Utility Tools',
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 12.2)),
                      subtitle: Text(
                          isHi
                              ? 'इमेज से PDF • मर्ज • एडिट • PDF से इमेज'
                              : 'Image to PDF • Merge • Edit • PDF to Image',
                          style: const TextStyle(fontSize: 10.0)),
                      trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                      onTap: () {
                        showDialog(
                          context: context,
                          builder: (_) => PdfToolsModal(onUpdated: () {}),
                        );
                      },
                    ),
                    if (settings.isAiEnabled) ...[
                      const Divider(height: 8),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const CircleAvatar(
                          backgroundColor: Color(0xFFCCFBF1),
                          child: Icon(Icons.picture_as_pdf,
                              color: Colors.teal, size: 20),
                        ),
                        title: Text(
                            isHi
                                ? 'AI PDF नोट्स जनरेटर'
                                : 'AI PDF Notes Generator',
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 12.2)),
                        subtitle: Text(
                            isHi
                                ? 'असली PDF स्टडी नोट्स तैयार करें'
                                : 'Draft and compile real PDF study notes',
                            style: const TextStyle(fontSize: 10.0)),
                        trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                        onTap: () {
                          showDialog(
                            context: context,
                            builder: (_) =>
                                AiNotesGeneratorModal(onGenerated: () {}),
                          );
                        },
                      ),
                      const Divider(height: 8),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          backgroundColor:
                              settings.activeAccentColor.withOpacity(0.15),
                          child: Text('आ',
                              style: TextStyle(
                                  color: settings.activeAccentColor,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14)),
                        ),
                        title: const Text('Aarna AI Study Assistant (आर्ना)',
                            style: TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 12.2)),
                        subtitle: Text(
                          settings.isAiEnabled &&
                                  settings.activeApiKey.isNotEmpty
                              ? 'Gemini Linked • Ask doubts, problem solving, concepts'
                              : 'Built-in Offline Engine • Always replies',
                          style: const TextStyle(fontSize: 10.0),
                        ),
                        trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                        onTap: () {
                          showDialog(
                            context: context,
                            builder: (_) => const AiAssistantModal(),
                          );
                        },
                      ),
                      const Divider(height: 8),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const CircleAvatar(
                          backgroundColor: Color(0xFFE0F2FE),
                          child: Icon(Icons.record_voice_over_rounded,
                              color: Color(0xFF0284C7), size: 20),
                        ),
                        title: const Text('Aarna Voice & Speech Settings',
                            style: TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 12.2)),
                        subtitle: Text(
                          'Speed: ${settings.ttsSpeechRate.toStringAsFixed(2)} • Accent: ${settings.ttsPreferredLocale.toUpperCase()}',
                          style: const TextStyle(fontSize: 10.0),
                        ),
                        trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                        onTap: () => showVoiceSettingsSheet(context),
                      ),
                      const Divider(height: 8),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const CircleAvatar(
                          backgroundColor: Color(0xFFFEF3C7),
                          child: Icon(Icons.badge_outlined,
                              color: Colors.amber, size: 20),
                        ),
                        title: const Text(
                            'My Profile & Aarna Memory ("About Me")',
                            style: TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 12.2)),
                        subtitle: Text(
                          '${settings.userProfile.name} • ${settings.userProfile.targetExams.firstOrNull ?? "General"} • Tap to update',
                          style: const TextStyle(fontSize: 10.0),
                        ),
                        trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                        onTap: () {
                          showDialog(
                            context: context,
                            builder: (_) => const AarnaProfileDialog(),
                          );
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Daily Quotes, GK & Goals Reminder
            AnimatedBuilder(
              animation: DailyBriefingService.instance,
              builder: (context, _) {
                final db = DailyBriefingService.instance;
                return Card(
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                  child: Column(
                    children: [
                      SwitchListTile(
                        secondary: const CircleAvatar(
                          backgroundColor: Color(0xFFFEF3C7),
                          child: Icon(Icons.wb_sunny_rounded,
                              color: Color(0xFFD97706)),
                        ),
                        title: const Text(
                          'Startup Quotes, GK & Daily Goals',
                          style: TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 12.8),
                        ),
                        subtitle: Text(
                          db.enabled
                              ? 'Shown ${db.frequency == 'once_per_day' ? 'once a day' : 'on every app open'} • ${db.selectedTopics.length} topics'
                              : 'Disabled on app open',
                          style: const TextStyle(fontSize: 10.5),
                        ),
                        value: db.enabled,
                        onChanged: (v) => db.setEnabled(v),
                      ),
                      const Divider(height: 1),
                      SwitchListTile(
                        dense: true,
                        secondary: const Icon(
                            Icons.notifications_active_rounded,
                            color: Color(0xFF5B3DF5)),
                        title: const Text(
                          'Quote & GK App Notifications',
                          style: TextStyle(
                              fontSize: 12.2, fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          db.notifyQuotesEnabled
                              ? '${db.notifyContentMode == 'quote' ? 'Quotes' : (db.notifyContentMode == 'gk' ? 'GK' : 'Quotes & GK')} • ${TimeOfDay(hour: db.notifyHour, minute: db.notifyMinute).format(context)}'
                              : 'Tap to receive quote messages as phone notifications',
                          style: const TextStyle(fontSize: 10.5),
                        ),
                        value: db.notifyQuotesEnabled,
                        onChanged: (v) => db.setNotifyQuotesEnabled(v),
                      ),
                      if (db.notifyQuotesEnabled) ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  ChoiceChip(
                                    label: const Text('Quotes',
                                        style: TextStyle(fontSize: 11)),
                                    selected: db.notifyContentMode == 'quote',
                                    onSelected: (_) =>
                                        db.setNotifyContentMode('quote'),
                                  ),
                                  ChoiceChip(
                                    label: const Text('GK',
                                        style: TextStyle(fontSize: 11)),
                                    selected: db.notifyContentMode == 'gk',
                                    onSelected: (_) =>
                                        db.setNotifyContentMode('gk'),
                                  ),
                                  ChoiceChip(
                                    label: const Text('Both',
                                        style: TextStyle(fontSize: 11)),
                                    selected: db.notifyContentMode == 'both',
                                    onSelected: (_) =>
                                        db.setNotifyContentMode('both'),
                                  ),
                                  ActionChip(
                                    avatar: const Icon(Icons.schedule_rounded,
                                        size: 15),
                                    label: Text(
                                      TimeOfDay(
                                              hour: db.notifyHour,
                                              minute: db.notifyMinute)
                                          .format(context),
                                      style: const TextStyle(fontSize: 11),
                                    ),
                                    onPressed: () async {
                                      final picked = await showTimePicker(
                                        context: context,
                                        initialTime: TimeOfDay(
                                            hour: db.notifyHour,
                                            minute: db.notifyMinute),
                                      );
                                      if (picked != null) {
                                        await db.setNotifyTime(
                                            picked.hour, picked.minute);
                                      }
                                    },
                                  ),
                                  ActionChip(
                                    avatar: const Icon(Icons.send_rounded,
                                        size: 15, color: Color(0xFF5B3DF5)),
                                    label: const Text('Test Quote',
                                        style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600)),
                                    onPressed: () async {
                                      await db.sendQuoteNotificationNow();
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          const SnackBar(
                                              content: Text(
                                                  'Quote notification sent!')),
                                        );
                                      }
                                    },
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                      const Divider(height: 1),
                      ListTile(
                        dense: true,
                        leading: const Icon(Icons.tune_rounded,
                            color: Color(0xFF5B3DF5)),
                        title: Text(
                          isHi
                              ? 'कोट्स, GK और दैनिक लक्ष्य सेट करें'
                              : 'Customize Quotes, GK & Daily Checklist',
                          style: const TextStyle(
                              fontSize: 12.2, fontWeight: FontWeight.w600),
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => showDailyBriefingDialog(context),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        dense: true,
                        leading: const Icon(Icons.format_quote_rounded,
                            color: Color(0xFF5B3DF5)),
                        title: Text(
                          isHi
                              ? 'स्टार्टअप कोट्स जोड़ें / प्रबंधित करें'
                              : 'Add & Manage Startup Quotes',
                          style: const TextStyle(
                              fontSize: 12.2, fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          isHi
                              ? '${db.customItems.length} कस्टम कोट्स • बल्क पेस्ट, एडिट व डिलीट'
                              : '${db.customItems.length} custom quotes • bulk import, edit & delete',
                          style: const TextStyle(fontSize: 10.2),
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => showManageQuotesSheet(context),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        dense: true,
                        leading: const Icon(Icons.mic_rounded,
                            color: Color(0xFF5B3DF5)),
                        title: const Text('Audio Recorder & Saved Voice Memos',
                            style: TextStyle(
                                fontSize: 12.2, fontWeight: FontWeight.w600)),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => showAudioRecorderSheet(context),
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 16),

            // User Manual (Hindi & English) & Guided Tour
            Card(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              child: ListTile(
                leading: const CircleAvatar(
                  backgroundColor: AppDesign.purpleBg,
                  child:
                      Icon(Icons.menu_book_rounded, color: AppDesign.primary),
                ),
                title: Text(
                  l10n.menuUserManual,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 13),
                ),
                subtitle: Text(
                  isHi
                      ? '27 विषयों का हिन्दी व English ऑफ़लाइन गाइड'
                      : '27 illustrated step-by-step offline guides (EN / HI)',
                  style: const TextStyle(fontSize: 10.5),
                ),
                trailing: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppDesign.primary,
                    foregroundColor: Colors.white,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  ),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const UserManualScreen()),
                  ),
                  child: Text(isHi ? 'खोलें' : 'Open',
                      style: const TextStyle(fontSize: 12)),
                ),
              ),
            ),
            const SizedBox(height: 12),

            // App Guided Tour & Walkthrough
            Card(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: settings.activeAccentColor.withOpacity(0.15),
                  child: Icon(Icons.explore_outlined,
                      color: settings.activeAccentColor),
                ),
                title: const Text('App Tour & Section Walkthrough',
                    style:
                        TextStyle(fontWeight: FontWeight.bold, fontSize: 12.2)),
                subtitle: const Text(
                    'Replay the step-by-step feature intro tour',
                    style: TextStyle(fontSize: 10.0)),
                trailing: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: settings.activeAccentColor,
                    foregroundColor: Colors.white,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  ),
                  child:
                      const Text('Replay Tour', style: TextStyle(fontSize: 12)),
                  onPressed: () {
                    showDialog(
                      context: context,
                      barrierDismissible: false,
                      builder: (ctx) => AppIntroWalkthrough(
                        onComplete: () => Navigator.pop(ctx),
                      ),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Developer Credit & App Info Card
            Card(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              elevation: 2,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: LinearGradient(
                    colors: [
                      settings.activeAccentColor.withOpacity(0.08),
                      settings.activeAccentColor.withOpacity(0.02),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    const AppLogo(size: 62),
                    const SizedBox(height: 10),
                    const Text(
                      'SmartDesk',
                      style:
                          TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Version 3.0.1 • Smart Study & Exam Workspace',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: settings.activeAccentColor.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                            color:
                                settings.activeAccentColor.withOpacity(0.25)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.favorite,
                              size: 16, color: Colors.red),
                          const SizedBox(width: 8),
                          const Text(
                            'Developed by Gyanchandra',
                            style: TextStyle(
                                fontSize: 13, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      alignment: WrapAlignment.center,
                      children: [
                        _buildInfoBadge('Flutter 3.27'),
                        _buildInfoBadge('100% Offline SQLite'),
                        _buildInfoBadge('Material 3'),
                        _buildInfoBadge('Multi-AI Agent Engine'),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildProviderChip({
    required String label,
    required String providerId,
    required IconData icon,
    required SettingsProvider settings,
  }) {
    final isSelected = settings.aiProvider == providerId;
    return ChoiceChip(
      avatar: Icon(icon,
          size: 16,
          color: isSelected ? Colors.white : settings.activeAccentColor),
      label: Text(label),
      selected: isSelected,
      onSelected: (val) {
        if (val) {
          settings.setAiProvider(providerId);
          _apiKeyController.text = settings.getApiKeyForProvider(providerId);
        }
      },
    );
  }

  String _getApiKeyHint(String provider) {
    switch (provider) {
      case AiService.providerOpenAi:
        return 'sk-proj-...';
      case AiService.providerClaude:
        return 'sk-ant-...';
      case AiService.providerDeepSeek:
        return 'sk-...';
      case AiService.providerGemini:
      default:
        return 'AIzaSy...';
    }
  }

  String _getSafeModelValue(String currentModel, String provider) {
    final validModels =
        AiService.getModelsForProvider(provider).map((e) => e['id']).toList();
    if (validModels.contains(currentModel)) {
      return currentModel;
    }
    return AiService.getDefaultModel(provider);
  }

  Widget _buildInfoBadge(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.grey.withOpacity(0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(text,
          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600)),
    );
  }

  void _showSetPinDialog(BuildContext context, SettingsProvider settings) {
    final pinController = TextEditingController();
    String error = '';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Set 4-Digit Security PIN'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Enter a 4-digit numeric PIN to protect your app:'),
              const SizedBox(height: 12),
              TextField(
                controller: pinController,
                keyboardType: TextInputType.number,
                maxLength: 4,
                obscureText: true,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 24,
                    letterSpacing: 10,
                    fontWeight: FontWeight.bold),
                decoration: InputDecoration(
                  counterText: '',
                  errorText: error.isNotEmpty ? error : null,
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                final pin = pinController.text.trim();
                if (pin.length != 4 || int.tryParse(pin) == null) {
                  setDialogState(() => error = 'Please enter exactly 4 digits');
                } else {
                  settings.setLockPin(true, pin);
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text('PIN lock enabled successfully!')),
                  );
                }
              },
              child: const Text('Save PIN'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAccentCircle(BuildContext context, SettingsProvider settings,
      String accentName, Color color, String label) {
    final isSelected = settings.accentName == accentName;
    return GestureDetector(
      onTap: () => settings.setAccentName(accentName),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(
                color: isSelected ? Colors.white : Colors.transparent,
                width: 3,
              ),
              boxShadow: [
                if (isSelected)
                  BoxShadow(
                    color: color.withOpacity(0.5),
                    blurRadius: 8,
                    spreadRadius: 1,
                  ),
              ],
            ),
            child: isSelected
                ? const Icon(Icons.check, color: Colors.white, size: 20)
                : null,
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }
}
