import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../l10n/l10n_ext.dart';
import '../services/audio_recorder_service.dart';
import '../services/share_service.dart';
import '../theme/app_design.dart';

Future<VoiceMemoItem?> showAudioRecorderSheet(
  BuildContext context, {
  String? linkedNoteTitle,
  bool initialShowLibrary = false,
}) {
  return showModalBottomSheet<VoiceMemoItem>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _AudioRecorderSheet(
      linkedNoteTitle: linkedNoteTitle,
      initialShowLibrary: initialShowLibrary,
    ),
  );
}

class _AudioRecorderSheet extends StatefulWidget {
  final String? linkedNoteTitle;
  final bool initialShowLibrary;

  const _AudioRecorderSheet({
    this.linkedNoteTitle,
    this.initialShowLibrary = false,
  });

  @override
  State<_AudioRecorderSheet> createState() => _AudioRecorderSheetState();
}

class _AudioRecorderSheetState extends State<_AudioRecorderSheet>
    with WidgetsBindingObserver {
  final AudioRecorderService _audio = AudioRecorderService.instance;
  late bool _showLibrary;
  Timer? _clockTimer;
  Timer? _ampTimer;
  Timer? _playbackTimer;
  bool _isPollingAmp = false;
  final List<double> _waveBars = List.filled(28, 0.12);
  final TextEditingController _titleCtrl = TextEditingController();
  final TextEditingController _searchCtrl = TextEditingController();

  bool get _isRecordingSupported => !kIsWeb && Platform.isAndroid;

  String? _playingPath;
  bool _isPlaying = false;
  int _playPositionMs = 0;
  int _playDurationMs = 0;
  double _playbackSpeed = 1.0;

  List<VoiceMemoItem> _savedMemos = [];
  bool _loadingMemos = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _audio.addListener(_onServiceChanged);
    _showLibrary = widget.initialShowLibrary;
    _titleCtrl.text = widget.linkedNoteTitle != null
        ? '${widget.linkedNoteTitle} Memo'
        : 'Study Voice Note';
    _audio.syncFromNative();
    _loadMemos();
    _ensureTimerSynced();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _audio.syncFromNative();
      _ensureTimerSynced();
      if (mounted) setState(() {});
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _audio.removeListener(_onServiceChanged);
    _stopRecordingTimers();
    _playbackTimer?.cancel();
    // Only stop playback UI polling; keep active Foreground Service recording alive if running!
    _audio.stopPlayback();
    _titleCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onServiceChanged() {
    _ensureTimerSynced();
    if (mounted) setState(() {});
  }

  void _stopRecordingTimers() {
    _clockTimer?.cancel();
    _clockTimer = null;
    _ampTimer?.cancel();
    _ampTimer = null;
    _isPollingAmp = false;
  }

  void _ensureTimerSynced() {
    if (_audio.state == AudioRecordingState.recording) {
      // Dedicated lightweight clock timer decoupled from platform channel calls
      // so the HH:MM:SS display always ticks live every second.
      _clockTimer ??= Timer.periodic(const Duration(milliseconds: 250), (_) {
        if (!mounted || _audio.state != AudioRecordingState.recording) {
          _stopRecordingTimers();
          return;
        }
        setState(() {});
      });

      // Separate amplitude polling timer with timeout so a slow native call
      // can never freeze the timer display.
      _ampTimer ??=
          Timer.periodic(const Duration(milliseconds: 140), (_) async {
        if (!mounted || _audio.state != AudioRecordingState.recording) {
          _stopRecordingTimers();
          return;
        }
        if (_isPollingAmp) return;
        _isPollingAmp = true;
        try {
          final amp = await _audio
              .getMaxAmplitude()
              .timeout(const Duration(milliseconds: 400), onTimeout: () => 0);
          if (!mounted || _audio.state != AudioRecordingState.recording) return;
          final norm = (amp / 18000.0).clamp(0.10, 1.0);
          setState(() {
            _waveBars.removeAt(0);
            _waveBars.add(norm);
          });
        } catch (_) {
          // Ignore amplitude errors so timer continues ticking smoothly.
        } finally {
          _isPollingAmp = false;
        }
      });
    } else {
      _stopRecordingTimers();
    }
  }

  Future<void> _loadMemos() async {
    final memos = await _audio.loadMemos();
    if (mounted) {
      setState(() {
        _savedMemos = memos;
        _loadingMemos = false;
      });
    }
  }

  Future<void> _startRecording() async {
    if (!_isRecordingSupported) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text(
                  'Audio recording is currently supported on Android devices.')),
        );
      }
      return;
    }
    await _stopPlayback();
    final ok = await _audio.startSession();
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_audio.lastError ??
              'Microphone permission required to record audio.'),
        ),
      );
      return;
    }
    _ensureTimerSynced();
  }

  Future<void> _pauseOrResumeRecording() async {
    if (_audio.state == AudioRecordingState.recording) {
      final ok = await _audio.pauseSession();
      if (!ok && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(
                  _audio.lastError ?? 'Pause unavailable on this device.')),
        );
      }
    } else if (_audio.state == AudioRecordingState.paused) {
      final ok = await _audio.resumeSession();
      if (!ok && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(_audio.lastError ?? 'Could not resume recording.')),
        );
      }
    }
    _ensureTimerSynced();
  }

  Future<void> _stopAndPreview() async {
    _stopRecordingTimers();
    await _audio.stopSession();
  }

  Future<void> _discardDraft() async {
    _stopRecordingTimers();
    await _stopPlayback();
    await _audio.discardSession();
    if (mounted) {
      setState(() {
        for (int i = 0; i < _waveBars.length; i++) {
          _waveBars[i] = 0.12;
        }
      });
    }
  }

  Future<void> _saveDraft({bool popAfter = false}) async {
    await _stopPlayback();
    final memo = await _audio.saveDraft(
      title: _titleCtrl.text,
      linkedNoteTitle: widget.linkedNoteTitle,
    );
    if (memo == null) return;
    _titleCtrl.text = widget.linkedNoteTitle != null
        ? '${widget.linkedNoteTitle} Memo'
        : 'Study Voice Note';
    for (int i = 0; i < _waveBars.length; i++) {
      _waveBars[i] = 0.12;
    }
    await _loadMemos();
    if (!mounted) return;
    setState(() => _showLibrary = true);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
          content: Text(
              'Saved "${memo.title}" (${AudioRecorderService.formatDuration(memo.durationMs)})')),
    );
    if (popAfter) Navigator.pop(context, memo);
  }

  Future<void> _togglePlayback(String path) async {
    if (_playingPath == path) {
      if (_isPlaying) {
        await _audio.pausePlayback();
        if (mounted) setState(() => _isPlaying = false);
      } else {
        // If playback already completed (or player was released), restart cleanly from 0!
        final st = await _audio.getPlaybackState();
        if (st.completed || st.durationMs == 0) {
          await _startFreshPlayback(path);
        } else {
          await _audio.resumePlayback();
          if (mounted) setState(() => _isPlaying = true);
          _startPlaybackPolling();
        }
      }
      return;
    }
    await _startFreshPlayback(path);
  }

  Future<void> _startFreshPlayback(String path) async {
    final ok = await _audio.startPlayback(path);
    if (!ok) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content:
                  Text('Unable to play this audio file on this platform.')),
        );
      }
      return;
    }
    if (_playbackSpeed != 1.0) {
      await _audio.setPlaybackSpeed(_playbackSpeed);
    }
    _playingPath = path;
    _isPlaying = true;
    _playPositionMs = 0;
    _startPlaybackPolling();
    if (mounted) setState(() {});
  }

  void _startPlaybackPolling() {
    _playbackTimer?.cancel();
    _playbackTimer =
        Timer.periodic(const Duration(milliseconds: 200), (_) async {
      final st = await _audio.getPlaybackState();
      if (!mounted) {
        _playbackTimer?.cancel();
        return;
      }
      if (st.completed ||
          (!st.isPlaying &&
              st.durationMs > 0 &&
              st.positionMs >= st.durationMs - 150)) {
        _playbackTimer?.cancel();
        setState(() {
          _isPlaying = false;
          _playingPath = null;
          _playPositionMs = 0;
          _playDurationMs = st.durationMs;
        });
      } else {
        setState(() {
          _isPlaying = st.isPlaying;
          _playPositionMs = st.positionMs;
          _playDurationMs = st.durationMs;
        });
      }
    });
  }

  Future<void> _stopPlayback() async {
    _playbackTimer?.cancel();
    _playbackTimer = null;
    await _audio.stopPlayback();
    if (mounted) {
      setState(() {
        _playingPath = null;
        _isPlaying = false;
        _playPositionMs = 0;
        _playDurationMs = 0;
      });
    }
  }

  Future<void> _cycleSpeed() async {
    const speeds = [1.0, 1.25, 1.5, 2.0];
    final nextIdx = (speeds.indexOf(_playbackSpeed) + 1) % speeds.length;
    _playbackSpeed = speeds[nextIdx];
    await _audio.setPlaybackSpeed(_playbackSpeed);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF161B26) : Colors.white;
    final cardBg = isDark ? const Color(0xFF1F2636) : AppDesign.scaffoldLight;
    final isHi = context.isHindi;

    return PopScope(
      canPop: _audio.state != AudioRecordingState.recording &&
          _audio.state != AudioRecordingState.paused,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final choice = await showDialog<String>(
          context: context,
          builder: (dlgCtx) => AlertDialog(
            title: Text(isHi ? 'रिकॉर्डिंग चालू है' : 'Recording in progress'),
            content: Text(
              isHi
                  ? 'क्या आप इसे बैकग्राउंड में जारी रखना चाहते हैं या रद्द करना चाहते हैं?'
                  : 'Keep recording safely in background or discard?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dlgCtx, 'discard'),
                child: Text(isHi ? 'हटाएं' : 'Discard',
                    style: const TextStyle(color: Colors.red)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                    backgroundColor: AppDesign.primary,
                    foregroundColor: Colors.white),
                onPressed: () => Navigator.pop(dlgCtx, 'background'),
                child: Text(
                    isHi ? 'बैकग्राउंड में जारी रखें' : 'Keep in Background'),
              ),
            ],
          ),
        );
        if (!mounted) return;
        if (choice == 'discard') {
          await _discardDraft();
          if (mounted) Navigator.pop(context);
        } else if (choice == 'background') {
          Navigator.pop(context);
        }
      },
      child: Container(
        constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.88),
        padding:
            EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                    color: Colors.grey.shade400,
                    borderRadius: BorderRadius.circular(2)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 12, 8),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppDesign.primary.withOpacity(0.14),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.mic_rounded,
                          color: AppDesign.primary, size: 20),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.l10n.menuAudioRecorder,
                            style: const TextStyle(
                                fontSize: 16, fontWeight: FontWeight.w800),
                          ),
                          Text(
                            isHi
                                ? 'व्याख्यान, नोट्स और त्वरित रिवीज़न रिकॉर्ड करें'
                                : 'Record lectures, oral revision & voice notes',
                            style: const TextStyle(
                                fontSize: 11, color: Colors.grey),
                          ),
                        ],
                      ),
                    ),
                    SegmentedButton<bool>(
                      segments: [
                        ButtonSegment(
                            value: false,
                            label: Text(isHi ? 'रिकॉर्ड' : 'Record',
                                style: const TextStyle(fontSize: 11))),
                        ButtonSegment(
                            value: true,
                            label: Text(
                                '${isHi ? 'फ़ाइलें' : 'Saved'} (${_savedMemos.length})',
                                style: const TextStyle(fontSize: 11))),
                      ],
                      selected: {_showLibrary},
                      showSelectedIcon: false,
                      onSelectionChanged: (s) =>
                          setState(() => _showLibrary = s.first),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Flexible(
                child: _showLibrary
                    ? _buildLibraryView(isDark, cardBg, isHi)
                    : _buildRecorderView(isDark, cardBg, isHi),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRecorderView(bool isDark, Color cardBg, bool isHi) {
    final recState = _audio.state;
    final elapsedMs = _audio.elapsedMs;
    final draftPath = _audio.draftPath;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(18),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ChoiceChip(
                label: Text(isHi ? 'स्टैंडर्ड (64 kbps)' : 'Standard (64 kbps)',
                    style: const TextStyle(fontSize: 11.5)),
                selected: !_audio.highQuality,
                onSelected: recState == AudioRecordingState.idle
                    ? (_) => _audio.setQuality(false)
                    : null,
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: Text(
                    isHi
                        ? 'उच्च गुणवत्ता (128 kbps)'
                        : 'High Quality (128 kbps)',
                    style: const TextStyle(fontSize: 11.5)),
                selected: _audio.highQuality,
                onSelected: recState == AudioRecordingState.idle
                    ? (_) => _audio.setQuality(true)
                    : null,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppDesign.primary.withOpacity(0.18)),
            ),
            child: Column(
              children: [
                Text(
                  AudioRecorderService.formatDuration(elapsedMs),
                  style: const TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.5,
                    color: AppDesign.primary,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  recState == AudioRecordingState.recording
                      ? (isHi
                          ? 'रिकॉर्डिंग जारी है (बैकग्राउंड सुरक्षित)...'
                          : 'Recording (Background Safe)...')
                      : recState == AudioRecordingState.paused
                          ? (isHi ? 'रुका हुआ' : 'Paused')
                          : recState == AudioRecordingState.preview
                              ? (isHi
                                  ? 'रिकॉर्डिंग तैयार • नीचे सुनें'
                                  : 'Recording Ready • Preview Below')
                              : (isHi
                                  ? 'शुरू करने के लिए माइक दबाएं'
                                  : 'Tap Mic to Start Recording'),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: recState == AudioRecordingState.recording
                        ? Colors.redAccent
                        : Colors.grey,
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 46,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: _waveBars.map((level) {
                      final h = recState == AudioRecordingState.recording
                          ? (8.0 + level * 36.0)
                          : 8.0 + math.min(level, 0.25) * 16.0;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 110),
                        width: 4,
                        height: h,
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        decoration: BoxDecoration(
                          color: recState == AudioRecordingState.recording
                              ? Colors.redAccent
                              : AppDesign.primary.withOpacity(0.45),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          if (recState == AudioRecordingState.idle) ...[
            GestureDetector(
              onTap: _startRecording,
              child: Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                      colors: [Color(0xFFEF4444), Color(0xFFDC2626)]),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFEF4444).withOpacity(0.35),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: const Icon(Icons.mic_rounded,
                    color: Colors.white, size: 34),
              ),
            ),
          ] else if (recState == AudioRecordingState.recording ||
              recState == AudioRecordingState.paused) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton.filledTonal(
                  onPressed: _discardDraft,
                  icon: const Icon(Icons.close_rounded, color: Colors.red),
                  tooltip: context.l10n.commonCancel,
                ),
                const SizedBox(width: 18),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppDesign.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 18, vertical: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24)),
                  ),
                  onPressed: _pauseOrResumeRecording,
                  icon: Icon(
                    recState == AudioRecordingState.recording
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                    color: Colors.white,
                  ),
                  label: Text(
                    recState == AudioRecordingState.recording
                        ? context.l10n.stopwatchPause
                        : context.l10n.stopwatchResume,
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(width: 18),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppDesign.greenVivid,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 18, vertical: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24)),
                  ),
                  onPressed: _stopAndPreview,
                  icon: const Icon(Icons.stop_rounded, color: Colors.white),
                  label: Text(
                    isHi ? 'समाप्त' : 'Finish',
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ] else if (recState == AudioRecordingState.preview &&
              draftPath != null) ...[
            TextField(
              controller: _titleCtrl,
              decoration: InputDecoration(
                labelText: isHi ? 'रिकॉर्डिंग शीर्षक' : 'Recording Title',
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                isDense: true,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                IconButton.filled(
                  style:
                      IconButton.styleFrom(backgroundColor: AppDesign.primary),
                  onPressed: () => _togglePlayback(draftPath),
                  icon: Icon(
                    (_playingPath == draftPath && _isPlaying)
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                    color: Colors.white,
                  ),
                ),
                Expanded(
                  child: Slider(
                    value: (_playingPath == draftPath && _playDurationMs > 0)
                        ? _playPositionMs.clamp(0, _playDurationMs).toDouble()
                        : 0,
                    max: (_playingPath == draftPath && _playDurationMs > 0)
                        ? _playDurationMs.toDouble()
                        : math.max(1, elapsedMs).toDouble(),
                    onChanged: _playingPath == draftPath
                        ? (v) => _audio.seekPlayback(v.round())
                        : null,
                  ),
                ),
                ActionChip(
                  label: Text('${_playbackSpeed}x',
                      style: const TextStyle(
                          fontSize: 11, fontWeight: FontWeight.bold)),
                  onPressed: _cycleSpeed,
                ),
                const SizedBox(width: 6),
                Text(
                  AudioRecorderService.formatDuration(
                      _playingPath == draftPath ? _playPositionMs : elapsedMs),
                  style: const TextStyle(
                      fontSize: 11, fontWeight: FontWeight.w600),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _discardDraft,
                    icon: const Icon(Icons.delete_outline_rounded, size: 18),
                    label: Text(isHi ? 'हटाएं' : 'Discard'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final ok = await ShareService.shareDocument(draftPath,
                          title: _titleCtrl.text);
                      if (!ok && mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                              content: Text('Could not share audio file.')),
                        );
                      }
                    },
                    icon: const Icon(Icons.share_rounded, size: 18),
                    label: Text(context.l10n.commonShare),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                        backgroundColor: AppDesign.primary,
                        foregroundColor: Colors.white),
                    onPressed: () =>
                        _saveDraft(popAfter: widget.linkedNoteTitle != null),
                    icon: const Icon(Icons.save_rounded, size: 18),
                    label: Text(context.l10n.commonSave),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLibraryView(bool isDark, Color cardBg, bool isHi) {
    if (_loadingMemos) {
      return const Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_savedMemos.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.graphic_eq_rounded, size: 48, color: Colors.grey),
            const SizedBox(height: 10),
            Text(
              isHi
                  ? 'अभी तक कोई वॉयस नोट सहेजा नहीं गया है'
                  : 'No saved voice notes yet',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            TextButton.icon(
              onPressed: () => setState(() => _showLibrary = false),
              icon: const Icon(Icons.mic_rounded),
              label: Text(isHi
                  ? 'अपना पहला वॉयस नोट रिकॉर्ड करें'
                  : 'Record your first voice memo'),
            ),
          ],
        ),
      );
    }

    final query = _searchCtrl.text.trim().toLowerCase();
    final filtered = query.isEmpty
        ? _savedMemos
        : _savedMemos
            .where((m) => m.title.toLowerCase().contains(query))
            .toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: context.l10n.commonSearch,
                    prefixIcon: const Icon(Icons.search, size: 18),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                    isDense: true,
                    contentPadding:
                        const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ActionChip(
                label: Text('${_playbackSpeed}x',
                    style: const TextStyle(
                        fontSize: 11, fontWeight: FontWeight.bold)),
                onPressed: _cycleSpeed,
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.all(14),
            itemCount: filtered.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (_, i) {
              final m = filtered[i];
              final isThisLoaded = _playingPath == m.filePath;
              final isThisPlaying = isThisLoaded && _isPlaying;
              final totalMs = isThisLoaded && _playDurationMs > 0
                  ? _playDurationMs
                  : m.durationMs;
              final sizeKb = File(m.filePath).existsSync()
                  ? (File(m.filePath).lengthSync() / 1024).round()
                  : 0;

              return Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border:
                      Border.all(color: AppDesign.primary.withOpacity(0.15)),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        IconButton.filled(
                          style: IconButton.styleFrom(
                              backgroundColor: AppDesign.primary),
                          onPressed: () => _togglePlayback(m.filePath),
                          icon: Icon(
                              isThisPlaying
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              color: Colors.white),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                m.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13.5),
                              ),
                              Text(
                                '${AudioRecorderService.formatDuration(m.durationMs)} • ${sizeKb}KB • ${DateFormat('dd MMM', 'en_US').format(DateTime.fromMillisecondsSinceEpoch(m.createdAtMs))}',
                                style: const TextStyle(
                                    fontSize: 11, color: Colors.grey),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: context.l10n.commonEdit,
                          icon: const Icon(Icons.edit_outlined,
                              size: 19, color: AppDesign.textSecondary),
                          onPressed: () async {
                            final renameCtrl =
                                TextEditingController(text: m.title);
                            final newName = await showDialog<String>(
                              context: context,
                              builder: (dCtx) => AlertDialog(
                                title: Text(
                                    isHi ? 'नाम बदलें' : 'Rename Voice Memo'),
                                content: TextField(
                                  controller: renameCtrl,
                                  autofocus: true,
                                  decoration: const InputDecoration(
                                      border: OutlineInputBorder()),
                                ),
                                actions: [
                                  TextButton(
                                      onPressed: () => Navigator.pop(dCtx),
                                      child: Text(context.l10n.commonCancel)),
                                  ElevatedButton(
                                    onPressed: () => Navigator.pop(
                                        dCtx, renameCtrl.text.trim()),
                                    child: Text(context.l10n.commonSave),
                                  ),
                                ],
                              ),
                            );
                            renameCtrl.dispose();
                            if (newName != null && newName.isNotEmpty) {
                              await _audio.renameMemo(m.id, newName);
                              await _loadMemos();
                            }
                          },
                        ),
                        IconButton(
                          tooltip: context.l10n.commonShare,
                          icon: const Icon(Icons.share_outlined,
                              size: 20, color: AppDesign.primary),
                          onPressed: () async {
                            final ok = await ShareService.shareDocument(
                                m.filePath,
                                title: m.title);
                            if (!ok && mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                    content:
                                        Text('Could not share audio memo.')),
                              );
                            }
                          },
                        ),
                        IconButton(
                          tooltip: context.l10n.commonDelete,
                          icon: const Icon(Icons.delete_outline_rounded,
                              size: 20, color: Colors.redAccent),
                          onPressed: () async {
                            final ok = await showDialog<bool>(
                              context: context,
                              builder: (dCtx) => AlertDialog(
                                title: Text(isHi
                                    ? 'रिकॉर्डिंग हटाएं?'
                                    : 'Delete Recording?'),
                                content: Text(m.title),
                                actions: [
                                  TextButton(
                                      onPressed: () =>
                                          Navigator.pop(dCtx, false),
                                      child: Text(context.l10n.commonCancel)),
                                  ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.red,
                                        foregroundColor: Colors.white),
                                    onPressed: () => Navigator.pop(dCtx, true),
                                    child: Text(context.l10n.commonDelete),
                                  ),
                                ],
                              ),
                            );
                            if (ok == true) {
                              if (_playingPath == m.filePath) {
                                await _stopPlayback();
                              }
                              await _audio.deleteMemo(m.id);
                              await _loadMemos();
                            }
                          },
                        ),
                      ],
                    ),
                    if (isThisLoaded && totalMs > 0) ...[
                      Row(
                        children: [
                          Text(
                            AudioRecorderService.formatDuration(
                                _playPositionMs),
                            style: const TextStyle(
                                fontSize: 10.5, fontWeight: FontWeight.w600),
                          ),
                          Expanded(
                            child: Slider(
                              value:
                                  _playPositionMs.clamp(0, totalMs).toDouble(),
                              max: totalMs.toDouble(),
                              onChanged: (v) => _audio.seekPlayback(v.round()),
                            ),
                          ),
                          Text(
                            AudioRecorderService.formatDuration(totalMs),
                            style: const TextStyle(
                                fontSize: 10.5, color: Colors.grey),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
