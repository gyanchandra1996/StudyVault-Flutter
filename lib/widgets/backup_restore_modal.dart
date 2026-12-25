import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:open_file/open_file.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import '../providers/settings_provider.dart';
import '../providers/study_provider.dart';
import '../services/backup_service.dart';
import '../services/share_service.dart';
import '../theme/app_design.dart';

class BackupRestoreModal extends StatefulWidget {
  final VoidCallback? onRestored;

  const BackupRestoreModal({super.key, this.onRestored});

  @override
  State<BackupRestoreModal> createState() => _BackupRestoreModalState();
}

class _BackupRestoreModalState extends State<BackupRestoreModal> {
  bool _isProcessing = false;
  String? _statusMessage;
  bool _isSuccess = false;
  String? _lastExportedPath;
  bool _includePdfs = true;
  bool _includeAudio = true;
  bool _useEncryption = false;
  final TextEditingController _passwordCtrl = TextEditingController();
  List<BackupFileInfo> _existingBackups = [];
  ({int timestampMs, String location, int sizeBytes})? _lastExternalBackup;

  @override
  void initState() {
    super.initState();
    ShareService.ensureProgressListener();
    _loadExistingBackups();
    _loadLastExternalBackup();
  }

  Future<void> _loadLastExternalBackup() async {
    final info = await BackupService.getLastExternalBackupInfo();
    if (mounted) {
      setState(() => _lastExternalBackup = info);
    }
  }

  @override
  void dispose() {
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadExistingBackups() async {
    final backups = await BackupService.listBackupEntries();
    if (mounted) {
      setState(() => _existingBackups = backups);
    }
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  Future<void> _handleExport() async {
    if (_useEncryption && _passwordCtrl.text.trim().length < 4) {
      setState(() {
        _isSuccess = false;
        _statusMessage =
            'Please enter a backup password of at least 4 characters.';
      });
      return;
    }

    ShareService.resetBackupProgress();
    setState(() {
      _isProcessing = true;
      _statusMessage = (_includeAudio || _includePdfs)
          ? 'Creating zipped SmartDesk backup...'
          : 'Creating SmartDesk backup...';
      _isSuccess = false;
    });

    try {
      final file = await BackupService.exportBackup(
        includeAudio: _includeAudio,
        includePdfs: _includePdfs,
        password: _useEncryption ? _passwordCtrl.text.trim() : null,
      );
      ShareService.resetBackupProgress();
      final sizeLabel = _formatBytes(await file.length());
      if (!mounted) return;
      setState(() {
        _isProcessing = false;
        _isSuccess = true;
        _lastExportedPath = file.path;
        _statusMessage =
            'Backup created ($sizeLabel)${_useEncryption ? " • Encrypted" : ""}!\nSaved to: ${file.path}';
      });
      await _loadExistingBackups();
    } catch (e) {
      ShareService.resetBackupProgress();
      if (!mounted) return;
      setState(() {
        _isProcessing = false;
        _isSuccess = false;
        _statusMessage = 'Backup failed: $e';
      });
    }
  }

  Future<void> _shareBackupFile(String filePath) async {
    final isZip = filePath.toLowerCase().endsWith('.zip') ||
        filePath.toLowerCase().endsWith('.sbak');
    await ShareService.shareFile(
      filePath,
      title: 'SmartDesk StudyVault Backup',
      mimeType: isZip ? 'application/zip' : 'application/json',
    );
  }

  Future<void> _saveToExternalFolder(String filePath) async {
    try {
      final file = File(filePath);
      if (!await file.exists()) {
        if (!mounted) return;
        setState(() {
          _isSuccess = false;
          _statusMessage = 'Backup file not found on device.';
        });
        return;
      }
      final sizeLabel = _formatBytes(await file.length());
      final fileName = p.basename(filePath);
      ShareService.resetBackupProgress();
      if (mounted) {
        setState(() {
          _isProcessing = true;
          _isSuccess = false;
          _statusMessage =
              'Saving backup ($sizeLabel) to Documents/SmartDesk/...';
        });
      }
      final savedLocation =
          await ShareService.saveBackupFileToPublicDocuments(
              filePath, fileName);
      ShareService.resetBackupProgress();
      if (!mounted) return;
      if (savedLocation != null && savedLocation.isNotEmpty) {
        await BackupService.recordExternalBackupSaved(
          location: savedLocation,
          sizeBytes: await file.length(),
        );
        await _loadLastExternalBackup();
        if (!mounted) return;
        setState(() {
          _isProcessing = false;
          _isSuccess = true;
          _statusMessage =
              'Saved ($sizeLabel) to external folder:\n$savedLocation';
        });
      } else {
        setState(() {
          _isProcessing = false;
          _isSuccess = false;
          _statusMessage = 'Could not save backup to external folder.';
        });
      }
    } catch (e) {
      ShareService.resetBackupProgress();
      if (!mounted) return;
      setState(() {
        _isProcessing = false;
        _isSuccess = false;
        _statusMessage = 'Save failed: $e';
      });
    }
  }

  Future<void> _deleteBackupFile(BackupFileInfo info) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Backup?'),
        content: Text(
            'Delete "${info.name}" (${info.formattedSize}) permanently from device storage?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await BackupService.deleteBackup(info.path);
      await _loadExistingBackups();
    }
  }

  Future<void> _handleRestore([String? directFilePath]) async {
    String? path = directFilePath;
    if (path == null) {
      final result = await FilePicker.pickFiles(type: FileType.any);
      if (result == null || result.files.single.path == null) return;
      path = result.files.single.path!;
    }

    var inspection = await BackupService.inspectBackup(path);
    String? password;

    if (inspection.needsPassword) {
      if (!mounted) return;
      final passCtrl = TextEditingController();
      password = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.lock_rounded, color: AppDesign.primary),
              SizedBox(width: 8),
              Text('Encrypted Backup'),
            ],
          ),
          content: TextField(
            controller: passCtrl,
            obscureText: true,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Enter Backup Password',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, passCtrl.text.trim()),
              child: const Text('Decrypt & Preview'),
            ),
          ],
        ),
      );
      if (password == null || password.isEmpty) return;
      inspection = await BackupService.inspectBackup(path, password: password);
    }

    if (!mounted) return;
    if (!inspection.isValid || !inspection.checksumValid) {
      setState(() {
        _isSuccess = false;
        _statusMessage = inspection.error ?? 'Backup integrity check failed.';
      });
      return;
    }

    final selectedCategories = <String>{
      'profile_settings',
      'study_notes',
      'quizzes_games',
      'reminders_alarms',
      'reading_ebooks',
      'utilities_qr',
      if (inspection.mediaCount > 0) 'media_files',
    };
    bool replaceExisting = false;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: const Row(
            children: [
              Icon(Icons.verified_user_rounded, color: AppDesign.greenAccent),
              SizedBox(width: 8),
              Expanded(
                  child: Text('Backup Integrity & Preview',
                      style: TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w800))),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Format v${inspection.version} • ${(inspection.fileSizeBytes / 1024).toStringAsFixed(1)} KB\n'
                  'Exported: ${inspection.exportedAt.split("T").first}\n'
                  'Records: ${inspection.totalRecords}'
                  '${inspection.pdfCount > 0 ? " • PDF Files: ${inspection.pdfCount}" : ""}'
                  '${inspection.mediaCount > 0 ? " • Audio Files: ${inspection.mediaCount}" : ""}',
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.amber.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text(
                    'Warning: Restoring data updates matching IDs in your database. Select what you want to restore:',
                    style:
                        TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(height: 8),
                for (final entry in [
                  ('profile_settings', 'User Profile & App Settings'),
                  (
                    'study_notes',
                    inspection.pdfCount > 0
                        ? 'Subjects, Notes, PDFs (${inspection.pdfCount} files) & Flashcards'
                        : 'Subjects, Notes, PDFs & Flashcards'
                  ),
                  ('quizzes_games', 'Quizzes, GK & Reasoning Banks'),
                  ('reminders_alarms', 'Reminders, Alarms & Exam Targets'),
                  ('reading_ebooks', 'E-Books, History & Reading Progress'),
                  ('utilities_qr', 'Saved QR Codes'),
                  if (inspection.mediaCount > 0)
                    (
                      'media_files',
                      'Audio Recordings (${inspection.mediaCount})'
                    ),
                ])
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: selectedCategories.contains(entry.$1),
                    title:
                        Text(entry.$2, style: const TextStyle(fontSize: 12.5)),
                    onChanged: (v) {
                      setDlg(() {
                        if (v == true) {
                          selectedCategories.add(entry.$1);
                        } else {
                          selectedCategories.remove(entry.$1);
                        }
                      });
                    },
                  ),
                const Divider(),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: replaceExisting,
                  title: const Text('Clean Replace Selected Categories',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Colors.redAccent)),
                  subtitle: const Text(
                      'Off = Safe Merge (preserves non-conflicting local data)',
                      style: TextStyle(fontSize: 10.5)),
                  onChanged: (v) => setDlg(() => replaceExisting = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: AppDesign.primary,
                  foregroundColor: Colors.white),
              onPressed: selectedCategories.isEmpty
                  ? null
                  : () => Navigator.pop(ctx, true),
              child: const Text('Restore Selected'),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true) return;

    ShareService.resetBackupProgress();
    setState(() {
      _isProcessing = true;
      _statusMessage = 'Restoring selected study data...';
      _isSuccess = false;
    });

    try {
      final counts = await BackupService.restoreBackup(
        path,
        password: password,
        selectedCategories: selectedCategories,
        replaceExisting: replaceExisting,
      );
      ShareService.resetBackupProgress();
      final totalItems = counts.values.fold(0, (sum, count) => sum + count);

      if (mounted) {
        await Provider.of<SettingsProvider>(context, listen: false)
            .reloadFromPrefs();
        await Provider.of<StudyProvider>(context, listen: false)
            .loadInitialData(force: true);
        widget.onRestored?.call();

        if (!mounted) return;
        setState(() {
          _isProcessing = false;
          _isSuccess = true;
          _statusMessage =
              'Restore complete! Imported $totalItems record(s) across ${counts.length} tables.';
        });
      }
    } catch (e) {
      ShareService.resetBackupProgress();
      if (!mounted) return;
      setState(() {
        _isProcessing = false;
        _isSuccess = false;
        _statusMessage = 'Restore failed: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<SettingsProvider>(context);
    final theme = Theme.of(context);

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 540, maxHeight: 720),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              decoration: BoxDecoration(
                color: settings.activeAccentColor.withOpacity(0.08),
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(20)),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor:
                        settings.activeAccentColor.withOpacity(0.2),
                    child: Icon(Icons.cloud_sync_rounded,
                        color: settings.activeAccentColor),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Backup, Share & Restore',
                          style: TextStyle(
                              fontSize: 17, fontWeight: FontWeight.bold),
                        ),
                        Text(
                          'Versioned v6 • SHA-256 Verified • Native Android Share',
                          style: TextStyle(fontSize: 11.5, color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // Uninstall Safety / Last External Backup Status Banner
                  Builder(
                    builder: (ctx) {
                      final info = _lastExternalBackup;
                      final isDark =
                          Theme.of(ctx).brightness == Brightness.dark;
                      final ageDays = info != null
                          ? DateTime.now()
                              .difference(DateTime.fromMillisecondsSinceEpoch(
                                  info.timestampMs))
                              .inDays
                          : 999;
                      final isFresh = info != null && ageDays <= 3;
                      final tone = isFresh
                          ? const Color(0xFF059669)
                          : const Color(0xFFD97706);
                      final whenText = info != null
                          ? DateFormat('dd MMM yyyy, hh:mm a').format(
                              DateTime.fromMillisecondsSinceEpoch(
                                  info.timestampMs))
                          : 'No external backup saved yet';
                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          color: tone.withOpacity(isDark ? 0.16 : 0.08),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                              color: tone.withOpacity(isDark ? 0.40 : 0.28)),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              isFresh
                                  ? Icons.verified_user_rounded
                                  : Icons.warning_amber_rounded,
                              size: 19,
                              color: tone,
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    isFresh
                                        ? 'Uninstall Protection Active'
                                        : 'Export Backup Before Uninstalling',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: isDark ? Colors.white : tone,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    info != null
                                        ? 'Last saved: $whenText (${_formatBytes(info.sizeBytes)})\nLocation: ${info.location}'
                                        : 'Save a backup to Documents/SmartDesk/ so your data survives uninstall.',
                                    style: TextStyle(
                                      fontSize: 10.8,
                                      color: isDark
                                          ? Colors.white70
                                          : const Color(0xFF475569),
                                      height: 1.3,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  if (_statusMessage != null) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: _isSuccess
                            ? Colors.green.withOpacity(0.1)
                            : Colors.red.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _isSuccess
                              ? Colors.green.withOpacity(0.3)
                              : Colors.red.withOpacity(0.3),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                _isSuccess
                                    ? Icons.check_circle
                                    : Icons.error_outline,
                                color: _isSuccess ? Colors.green : Colors.red,
                                size: 18,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _statusMessage!,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: _isSuccess
                                        ? Colors.green.shade800
                                        : Colors.red.shade800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (_lastExportedPath != null && _isSuccess) ...[
                            const SizedBox(height: 8),
                            Wrap(
                              alignment: WrapAlignment.end,
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF059669),
                                    foregroundColor: Colors.white,
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  icon: const Icon(Icons.folder_copy_rounded,
                                      size: 15),
                                  label: const Text('Save to Folder',
                                      style: TextStyle(fontSize: 12)),
                                  onPressed: () =>
                                      _saveToExternalFolder(_lastExportedPath!),
                                ),
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppDesign.primary,
                                    foregroundColor: Colors.white,
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  icon:
                                      const Icon(Icons.share_rounded, size: 15),
                                  label: const Text('Share Backup',
                                      style: TextStyle(fontSize: 12)),
                                  onPressed: () =>
                                      _shareBackupFile(_lastExportedPath!),
                                ),
                                TextButton.icon(
                                  icon: const Icon(Icons.open_in_new, size: 14),
                                  label: const Text('Open',
                                      style: TextStyle(fontSize: 12)),
                                  onPressed: () =>
                                      OpenFile.open(_lastExportedPath!),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],

                  if (_isProcessing)
                    ValueListenableBuilder<BackupProgress?>(
                      valueListenable: ShareService.backupProgress,
                      builder: (context, prog, _) {
                        final pct = prog != null
                            ? (prog.progress * 100).round().clamp(0, 100)
                            : null;
                        String label = 'Processing...';
                        if (prog != null) {
                          if (prog.stage == 'zip') {
                            label =
                                'Compressing: $pct% (${_formatBytes(prog.bytesDone)} / ${_formatBytes(prog.bytesTotal)} • ${prog.currentIndex}/${prog.totalItems} files)';
                          } else if (prog.stage == 'save') {
                            label =
                                'Saving to folder: $pct% (${_formatBytes(prog.bytesDone)} / ${_formatBytes(prog.bytesTotal)})';
                          } else if (prog.stage == 'extract') {
                            label =
                                'Restoring media: $pct% (${prog.currentIndex}/${prog.totalItems} files)';
                          }
                        }
                        return Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 14),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: LinearProgressIndicator(
                                  value: prog?.progress,
                                  minHeight: 8,
                                  backgroundColor:
                                      AppDesign.primary.withOpacity(0.14),
                                  color: AppDesign.primary,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                label,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),

                  // Action 1: Create & Export Backup
                  Card(
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: BorderSide(color: Colors.grey.withOpacity(0.2)),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const CircleAvatar(
                                radius: 18,
                                backgroundColor: AppDesign.purpleBg,
                                child: Icon(Icons.download_rounded,
                                    color: AppDesign.primary, size: 20),
                              ),
                              const SizedBox(width: 12),
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Create Full Backup',
                                        style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 14.5)),
                                    Text(
                                        'Includes profile, notes, quizzes, GK/Reasoning, alarms, reminders & progress',
                                        style: TextStyle(
                                            fontSize: 11.5,
                                            color: Colors.grey)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          SwitchListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            value: _includePdfs,
                            title: const Text(
                                'Include All Files: PDFs, E-Books, Vault & Images',
                                style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600)),
                            subtitle: const Text(
                                'Packs all E-Books, image pages, ID Vault docs, PDFs, profile & category images (.zip)',
                                style: TextStyle(fontSize: 10.5)),
                            onChanged: (v) => setState(() => _includePdfs = v),
                          ),
                          SwitchListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            value: _includeAudio,
                            title: const Text(
                                'Include Audio Recordings (.zip bundle)',
                                style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600)),
                            onChanged: (v) => setState(() => _includeAudio = v),
                          ),
                          SwitchListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            value: _useEncryption,
                            title: const Text('Password Encrypt Backup',
                                style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600)),
                            onChanged: (v) =>
                                setState(() => _useEncryption = v),
                          ),
                          if (_useEncryption) ...[
                            const SizedBox(height: 6),
                            TextField(
                              controller: _passwordCtrl,
                              obscureText: true,
                              decoration: const InputDecoration(
                                labelText: 'Backup Password (min 4 chars)',
                                isDense: true,
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ],
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: settings.activeAccentColor,
                                foregroundColor: Colors.white,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10)),
                              ),
                              icon:
                                  const Icon(Icons.save_alt_rounded, size: 18),
                              label: const Text('Create & Export Backup'),
                              onPressed: _isProcessing ? null : _handleExport,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  // Action 2: Import / Restore
                  Card(
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: BorderSide(color: Colors.grey.withOpacity(0.2)),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const CircleAvatar(
                                radius: 18,
                                backgroundColor: Color(0xFFD1FAE5),
                                child: Icon(Icons.upload_file_rounded,
                                    color: Color(0xFF059669), size: 20),
                              ),
                              const SizedBox(width: 12),
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Import & Restore Backup',
                                        style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 14.5)),
                                    Text(
                                        'Select a .json or .zip backup from this or another device',
                                        style: TextStyle(
                                            fontSize: 11.5,
                                            color: Colors.grey)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10)),
                              ),
                              icon: const Icon(Icons.folder_open_rounded,
                                  size: 18),
                              label: const Text('Import & Preview Backup File'),
                              onPressed:
                                  _isProcessing ? null : () => _handleRestore(),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  if (_existingBackups.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    const Text(
                      'Backup History (Date, Size, Share & Restore):',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    const SizedBox(height: 8),
                    ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: _existingBackups.length,
                      itemBuilder: (ctx, idx) {
                        final info = _existingBackups[idx];
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          decoration: BoxDecoration(
                            color: theme.cardColor,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                                color: Colors.grey.withOpacity(0.18)),
                          ),
                          child: ListTile(
                            dense: true,
                            leading: Icon(
                              info.isBundle
                                  ? Icons.folder_zip_rounded
                                  : Icons.insert_drive_file_rounded,
                              color: AppDesign.primary,
                            ),
                            title: Text(
                              info.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.w700),
                            ),
                            subtitle: Text(
                              '${DateFormat("dd MMM yyyy • hh:mm a", "en_US").format(info.modifiedAt)} • ${info.formattedSize}',
                              style: const TextStyle(
                                  fontSize: 10.5, color: Colors.grey),
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: 'Save to Documents/SmartDesk folder',
                                  icon: const Icon(Icons.folder_copy_rounded,
                                      size: 18, color: Color(0xFF059669)),
                                  onPressed: () =>
                                      _saveToExternalFolder(info.path),
                                ),
                                IconButton(
                                  tooltip:
                                      'Share via WhatsApp / Gmail / Drive / Nearby',
                                  icon: const Icon(Icons.share_rounded,
                                      size: 18, color: AppDesign.primary),
                                  onPressed: () => _shareBackupFile(info.path),
                                ),
                                IconButton(
                                  tooltip: 'Restore',
                                  icon: const Icon(Icons.restore_rounded,
                                      size: 19, color: AppDesign.greenAccent),
                                  onPressed: _isProcessing
                                      ? null
                                      : () => _handleRestore(info.path),
                                ),
                                IconButton(
                                  tooltip: 'Delete Backup',
                                  icon: const Icon(Icons.delete_outline,
                                      size: 18, color: Colors.red),
                                  onPressed: () => _deleteBackupFile(info),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
