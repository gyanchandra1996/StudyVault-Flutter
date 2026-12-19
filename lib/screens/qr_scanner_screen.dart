import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../database/app_database.dart';

class _QrScanHistoryItem {
  final String value;
  final String type;
  final int timestampMs;

  const _QrScanHistoryItem({
    required this.value,
    required this.type,
    required this.timestampMs,
  });

  Map<String, dynamic> toJson() => {
        'value': value,
        'type': type,
        'timestampMs': timestampMs,
      };

  factory _QrScanHistoryItem.fromJson(Map<String, dynamic> json) => _QrScanHistoryItem(
        value: (json['value'] as String?) ?? '',
        type: (json['type'] as String?) ?? 'Text',
        timestampMs: (json['timestampMs'] as num?)?.toInt() ?? 0,
      );
}

class QrScannerScreen extends StatefulWidget {
  const QrScannerScreen({super.key});

  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen> {
  static const String _historyPrefsKey = 'smartdesk_qr_scan_history_v1';
  static String get _scopedHistoryKey => AppDatabase.profileScopedKey(_historyPrefsKey);

  MobileScannerController? _controller;
  final ImagePicker _imagePicker = ImagePicker();
  bool _isTorchOn = false;
  bool _isFrontCamera = false;
  bool _isResultSheetOpen = false;
  bool _isAnalyzingGallery = false;
  String? _lastScannedValue;
  List<_QrScanHistoryItem> _history = [];

  bool get _isCameraSupported => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  @override
  void initState() {
    super.initState();
    if (_isCameraSupported) {
      _controller = MobileScannerController(
        detectionSpeed: DetectionSpeed.normal,
        facing: CameraFacing.back,
        torchEnabled: false,
      );
    }
    _loadHistory();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _loadHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_scopedHistoryKey);
      if (raw == null || raw.isEmpty) return;
      final list = (jsonDecode(raw) as List<dynamic>)
          .map((e) => _QrScanHistoryItem.fromJson(Map<String, dynamic>.from(e as Map)))
          .where((e) => e.value.isNotEmpty)
          .toList();
      if (mounted) {
        setState(() => _history = list);
      }
    } catch (_) {}
  }

  Future<void> _saveToHistory(String value) async {
    final type = _detectType(value);
    final updated = <_QrScanHistoryItem>[
      _QrScanHistoryItem(
        value: value,
        type: type,
        timestampMs: DateTime.now().millisecondsSinceEpoch,
      ),
      ..._history.where((e) => e.value != value),
    ].take(30).toList();
    setState(() => _history = updated);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _scopedHistoryKey,
        jsonEncode(updated.map((e) => e.toJson()).toList()),
      );
    } catch (_) {}
  }

  Future<void> _clearHistory() async {
    setState(() => _history = []);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_scopedHistoryKey);
    } catch (_) {}
  }

  String _detectType(String value) {
    final lower = value.trim().toLowerCase();
    if (lower.startsWith('http://') || lower.startsWith('https://')) return 'URL';
    if (lower.startsWith('mailto:')) return 'Email';
    if (lower.startsWith('tel:')) return 'Phone';
    if (lower.startsWith('wifi:')) return 'Wi-Fi';
    return 'Text';
  }

  bool _isLaunchable(String value) {
    final lower = value.trim().toLowerCase();
    return lower.startsWith('http://') ||
        lower.startsWith('https://') ||
        lower.startsWith('mailto:') ||
        lower.startsWith('tel:');
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_isResultSheetOpen || _isAnalyzingGallery) return;
    String? raw;
    for (final code in capture.barcodes) {
      final val = code.rawValue?.trim();
      if (val != null && val.isNotEmpty) {
        raw = val;
        break;
      }
    }
    if (raw == null || raw.isEmpty) return;

    _isResultSheetOpen = true;
    _lastScannedValue = raw;
    await HapticFeedback.mediumImpact();
    await _saveToHistory(raw);
    await _controller?.stop();

    if (!mounted) return;
    await _showResultSheet(raw);

    if (mounted) {
      setState(() {
        _isResultSheetOpen = false;
        _lastScannedValue = null;
      });
      await _controller?.start();
    }
  }

  Future<void> _scanFromGallery() async {
    if (_isAnalyzingGallery || _isResultSheetOpen) return;
    if (!_isCameraSupported || _controller == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gallery QR scanning is supported on Android & iOS devices.')),
      );
      return;
    }

    setState(() => _isAnalyzingGallery = true);
    try {
      await _controller?.stop();
      final picked = await _imagePicker.pickImage(source: ImageSource.gallery);
      if (picked == null) {
        if (mounted) {
          setState(() => _isAnalyzingGallery = false);
          await _controller?.start();
        }
        return;
      }

      final capture = await _controller?.analyzeImage(picked.path);
      String? raw;
      if (capture != null) {
        for (final code in capture.barcodes) {
          final val = code.rawValue?.trim();
          if (val != null && val.isNotEmpty) {
            raw = val;
            break;
          }
        }
      }

      if (!mounted) return;

      if (raw != null && raw.isNotEmpty) {
        _isResultSheetOpen = true;
        setState(() {
          _isAnalyzingGallery = false;
          _lastScannedValue = raw;
        });
        await HapticFeedback.mediumImpact();
        await _saveToHistory(raw);
        if (!mounted) return;
        await _showResultSheet(raw);
        if (mounted) {
          setState(() {
            _isResultSheetOpen = false;
            _lastScannedValue = null;
          });
          await _controller?.start();
        }
      } else {
        setState(() => _isAnalyzingGallery = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No QR code found in the selected image. Please try another photo.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
        await _controller?.start();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isAnalyzingGallery = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not scan image from gallery: $e'),
            behavior: SnackBarBehavior.floating,
          ),
        );
        await _controller?.start();
      }
    }
  }

  Future<void> _showResultSheet(String value) async {
    final type = _detectType(value);
    final isUrl = _isLaunchable(value);
    final accent = Theme.of(context).colorScheme.primary;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.withOpacity(0.4),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: accent.withOpacity(0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      isUrl ? Icons.link_rounded : Icons.qr_code_2_rounded,
                      color: accent,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'QR Code Scanned',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 2),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: accent.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            type,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: accent,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF6F5FF),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: accent.withOpacity(0.18)),
                ),
                child: SelectableText(
                  value,
                  style: const TextStyle(fontSize: 13.5, height: 1.4, fontWeight: FontWeight.w500),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.copy_rounded, size: 18),
                      label: const Text('Copy'),
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: value));
                        if (ctx.mounted) {
                          ScaffoldMessenger.of(ctx).showSnackBar(
                            const SnackBar(content: Text('Copied to clipboard')),
                          );
                        }
                      },
                    ),
                  ),
                  if (isUrl) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        icon: const Icon(Icons.open_in_new_rounded, size: 18, color: Colors.white),
                        label: const Text('Open Link', style: TextStyle(color: Colors.white)),
                        onPressed: () async {
                          final uri = Uri.tryParse(value.trim());
                          if (uri != null) {
                            await launchUrl(uri, mode: LaunchMode.externalApplication);
                          }
                        },
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: TextButton.icon(
                  icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
                  label: const Text('Scan Another QR Code'),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showHistorySheet() {
    final accent = Theme.of(context).colorScheme.primary;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.55,
        maxChildSize: 0.85,
        minChildSize: 0.35,
        builder: (_, scrollCtrl) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 10, 8),
              child: Row(
                children: [
                  Icon(Icons.history_rounded, color: accent),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Scan History',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                  ),
                  if (_history.isNotEmpty)
                    TextButton.icon(
                      icon: const Icon(Icons.delete_sweep_outlined, size: 18, color: Colors.redAccent),
                      label: const Text('Clear', style: TextStyle(color: Colors.redAccent)),
                      onPressed: () {
                        _clearHistory();
                        Navigator.pop(ctx);
                      },
                    ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: _history.isEmpty
                  ? const Center(
                      child: Text(
                        'No QR codes scanned yet.',
                        style: TextStyle(color: Colors.grey),
                      ),
                    )
                  : ListView.separated(
                      controller: scrollCtrl,
                      padding: const EdgeInsets.all(14),
                      itemCount: _history.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, idx) {
                        final item = _history[idx];
                        return ListTile(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                            side: BorderSide(color: accent.withOpacity(0.16)),
                          ),
                          leading: CircleAvatar(
                            backgroundColor: accent.withOpacity(0.12),
                            child: Icon(
                              _isLaunchable(item.value) ? Icons.link_rounded : Icons.qr_code_rounded,
                              color: accent,
                              size: 20,
                            ),
                          ),
                          title: Text(
                            item.value,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(item.type, style: const TextStyle(fontSize: 11)),
                          trailing: IconButton(
                            icon: const Icon(Icons.copy_rounded, size: 18),
                            onPressed: () async {
                              await Clipboard.setData(ClipboardData(text: item.value));
                              if (ctx.mounted) {
                                ScaffoldMessenger.of(ctx).showSnackBar(
                                  const SnackBar(content: Text('Copied to clipboard')),
                                );
                              }
                            },
                          ),
                          onTap: () {
                            Navigator.pop(ctx);
                            _showResultSheet(item.value);
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black.withOpacity(0.72),
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text(
          'QR Code Scanner',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
        ),
        actions: [
          if (_isCameraSupported) ...[
            IconButton(
              icon: Icon(
                _isTorchOn ? Icons.flash_on_rounded : Icons.flash_off_rounded,
                color: _isTorchOn ? Colors.amber : Colors.white,
              ),
              tooltip: 'Toggle Flash',
              onPressed: () async {
                await _controller?.toggleTorch();
                setState(() => _isTorchOn = !_isTorchOn);
              },
            ),
            IconButton(
              icon: const Icon(Icons.photo_library_rounded, color: Colors.white),
              tooltip: 'Choose from Gallery',
              onPressed: _isAnalyzingGallery ? null : _scanFromGallery,
            ),
            IconButton(
              icon: const Icon(Icons.cameraswitch_rounded, color: Colors.white),
              tooltip: 'Switch Camera',
              onPressed: () async {
                await _controller?.switchCamera();
                setState(() => _isFrontCamera = !_isFrontCamera);
              },
            ),
          ],
          IconButton(
            icon: const Icon(Icons.history_rounded, color: Colors.white),
            tooltip: 'Scan History',
            onPressed: _showHistorySheet,
          ),
        ],
      ),
      body: !_isCameraSupported
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.qr_code_scanner_rounded, size: 72, color: accent),
                    const SizedBox(height: 16),
                    const Text(
                      'QR Scanner is supported on Android & iOS devices.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      icon: const Icon(Icons.history_rounded, color: Colors.white),
                      label: const Text('View Scan History', style: TextStyle(color: Colors.white)),
                      onPressed: _showHistorySheet,
                    ),
                  ],
                ),
              ),
            )
          : Stack(
              children: [
                if (_controller != null)
                  MobileScanner(
                    controller: _controller!,
                    onDetect: _onDetect,
                    errorBuilder: (context, error, child) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(28),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.videocam_off_rounded, color: Colors.white70, size: 52),
                              const SizedBox(height: 12),
                              Text(
                                'Camera unavailable: ${error.errorCode.name}',
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: Colors.white, fontSize: 14),
                              ),
                              const SizedBox(height: 14),
                              ElevatedButton(
                                onPressed: () => _controller?.start(),
                                child: const Text('Retry Camera'),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                // Scan Frame Overlay
                IgnorePointer(
                  child: Center(
                    child: Container(
                      width: 250,
                      height: 250,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: accent, width: 3),
                        boxShadow: [
                          BoxShadow(
                            color: accent.withOpacity(0.32),
                            blurRadius: 18,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                // Bottom Controls: Choose from Gallery + Hint Pill
                Positioned(
                  left: 24,
                  right: 24,
                  bottom: 32,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: accent,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                          elevation: 4,
                        ),
                        icon: _isAnalyzingGallery
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                              )
                            : const Icon(Icons.photo_library_rounded, size: 19, color: Colors.white),
                        label: Text(
                          _isAnalyzingGallery ? 'Scanning Image...' : 'Choose from Gallery',
                          style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w700),
                        ),
                        onPressed: _isAnalyzingGallery ? null : _scanFromGallery,
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.68),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: Colors.white24),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.qr_code_scanner_rounded, color: accent, size: 18),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                _lastScannedValue != null
                                    ? 'QR Code Detected!'
                                    : 'Point camera at any QR code or choose from gallery',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12.0,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}
