import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../services/audio_recorder_service.dart';
import '../services/share_service.dart';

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

class _AudioRecorderSheetState extends State<_AudioRecorderSheet> {
  static const Color _purple = Color(0xFF5B3DF5);

  final AudioRecorderService _audio = AudioRecorderService.instance;
  late bool _showLibrary;
  bool _highQuality = true;
  AudioRecordingState _state = AudioRecordingState.idle;
  String? _draftPath;
  int _elapsedMs = 0;
  Timer? _recordTimer;
  Timer? _playbackTimer;
  final List<double> _waveBars = List.filled(28, 0.12);
  final TextEditingController _titleCtrl = TextEditingController();

  // Playback state
  String? _playingPath;
  bool _isPlaying = false;
  int _playPositionMs = 0;
  int _playDurationMs = 0;

  List<VoiceMemoItem> _savedMemos = [];
  bool _loadingMemos = true;

  @override
  void initState() {
    super.initState();
    _showLibrary = widget.initialShowLibrary;
    _titleCtrl.text = widget.linkedNoteTitle != null
        ? '${widget.linkedNoteTitle} Memo'
        : 'Study Voice Note';
    _loadMemos();
  }

  @override
  void dispose() {
    _recordTimer?.cancel();
    _playbackTimer?.cancel();
    if (_state == AudioRecordingState.recording || _state == AudioRecordingState.paused) {
      _audio.cancelRecording();
    }
    _audio.stopPlayback();
    _titleCtrl.dispose();
    super.dispose();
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
    await _stopPlayback();
    final path = await _audio.generateNewRecordingPath();
    final bitRate = _highQuality ? 128000 : 64000;
    final ok = await _audio.startRecording(path, bitRate: bitRate);
    if (!ok) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Microphone permission required to record audio')),
        );
      }
      return;
    }
    _draftPath = path;
    _elapsedMs = 0;
    setState(() => _state = AudioRecordingState.recording);
    _recordTimer?.cancel();
    _recordTimer = Timer.periodic(const Duration(milliseconds: 120), (_) async {
      if (!mounted || _state != AudioRecordingState.recording) return;
      final amp = await _audio.getMaxAmplitude();
      final norm = (amp / 18000.0).clamp(0.10, 1.0);
      if (!mounted) return;
      setState(() {
        _elapsedMs += 120;
        _waveBars.removeAt(0);
        _waveBars.add(norm);
      });
    });
  }

  Future<void> _pauseOrResumeRecording() async {
    if (_state == AudioRecordingState.recording) {
      final ok = await _audio.pauseRecording();
      if (ok && mounted) setState(() => _state = AudioRecordingState.paused);
    } else if (_state == AudioRecordingState.paused) {
      final ok = await _audio.resumeRecording();
      if (ok && mounted) setState(() => _state = AudioRecordingState.recording);
    }
  }

  Future<void> _stopAndPreview() async {
    _recordTimer?.cancel();
    final savedPath = await _audio.stopRecording();
    if (!mounted) return;
    if (savedPath == null || !File(savedPath).existsSync()) {
      setState(() => _state = AudioRecordingState.idle);
      return;
    }
    _draftPath = savedPath;
    setState(() => _state = AudioRecordingState.preview);
  }

  Future<void> _discardDraft() async {
    _recordTimer?.cancel();
    await _stopPlayback();
    if (_state == AudioRecordingState.recording || _state == AudioRecordingState.paused) {
      await _audio.cancelRecording();
    } else if (_draftPath != null) {
      try {
        final f = File(_draftPath!);
        if (await f.exists()) await f.delete();
      } catch (_) {}
    }
    _draftPath = null;
    _elapsedMs = 0;
    if (mounted) setState(() => _state = AudioRecordingState.idle);
  }

  Future<void> _saveDraft({bool popAfter = false}) async {
    final path = _draftPath;
    if (path == null) return;
    await _stopPlayback();
    final now = DateTime.now().millisecondsSinceEpoch;
    final memo = VoiceMemoItem(
      id: 'vm_$now',
      title: _titleCtrl.text.trim().isEmpty ? 'Study Voice Note' : _titleCtrl.text.trim(),
      filePath: path,
      durationMs: _elapsedMs,
      createdAtMs: now,
      qualityLabel: _highQuality ? 'High (128k)' : 'Standard (64k)',
      linkedNoteTitle: widget.linkedNoteTitle,
    );
    await _audio.saveMemo(memo);
    _draftPath = null;
    _elapsedMs = 0;
    await _loadMemos();
    if (!mounted) return;
    setState(() {
      _state = AudioRecordingState.idle;
      _showLibrary = true;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Saved "${memo.title}"')),
    );
    if (popAfter) Navigator.pop(context, memo);
  }

  Future<void> _togglePlayback(String path) async {
    if (_playingPath == path) {
      if (_isPlaying) {
        await _audio.pausePlayback();
        if (mounted) setState(() => _isPlaying = false);
      } else {
        await _audio.resumePlayback();
        if (mounted) setState(() => _isPlaying = true);
      }
      return;
    }
    final ok = await _audio.startPlayback(path);
    if (!ok) return;
    _playingPath = path;
    _isPlaying = true;
    _playPositionMs = 0;
    _playbackTimer?.cancel();
    _playbackTimer = Timer.periodic(const Duration(milliseconds: 200), (_) async {
      final st = await _audio.getPlaybackState();
      if (!mounted) return;
      setState(() {
        _isPlaying = st.isPlaying;
        _playPositionMs = st.positionMs;
        _playDurationMs = st.durationMs;
      });
      if (!st.isPlaying && st.durationMs > 0 && st.positionMs >= st.durationMs - 150) {
        _playbackTimer?.cancel();
        setState(() {
          _isPlaying = false;
          _playPositionMs = 0;
        });
      }
    });
    if (mounted) setState(() {});
  }

  Future<void> _stopPlayback() async {
    _playbackTimer?.cancel();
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

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF161B26) : Colors.white;
    final cardBg = isDark ? const Color(0xFF1F2636) : const Color(0xFFF6F5FF);

    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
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
              decoration: BoxDecoration(color: Colors.grey.shade400, borderRadius: BorderRadius.circular(2)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 12, 8),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: _purple.withOpacity(0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.mic_rounded, color: _purple, size: 20),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Audio Recorder & Memos', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                        Text('Record lectures, oral revision & voice notes', style: TextStyle(fontSize: 11, color: Colors.grey)),
                      ],
                    ),
                  ),
                  SegmentedButton<bool>(
                    segments: [
                      const ButtonSegment(value: false, label: Text('Record', style: TextStyle(fontSize: 11))),
                      ButtonSegment(value: true, label: Text('Saved (${_savedMemos.length})', style: const TextStyle(fontSize: 11))),
                    ],
                    selected: {_showLibrary},
                    showSelectedIcon: false,
                    onSelectionChanged: (s) => setState(() => _showLibrary = s.first),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Flexible(
              child: _showLibrary ? _buildLibraryView(isDark, cardBg) : _buildRecorderView(isDark, cardBg),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecorderView(bool isDark, Color cardBg) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(18),
      child: Column(
        children: [
          // Quality selector
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ChoiceChip(
                label: const Text('Standard (64 kbps)', style: TextStyle(fontSize: 11.5)),
                selected: !_highQuality,
                onSelected: _state == AudioRecordingState.idle
                    ? (_) => setState(() => _highQuality = false)
                    : null,
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('High Quality (128 kbps)', style: TextStyle(fontSize: 11.5)),
                selected: _highQuality,
                onSelected: _state == AudioRecordingState.idle
                    ? (_) => setState(() => _highQuality = true)
                    : null,
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Live Waveform & Timer Card
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _purple.withOpacity(0.18)),
            ),
            child: Column(
              children: [
                Text(
                  AudioRecorderService.formatDuration(_elapsedMs),
                  style: const TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.5,
                    color: _purple,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _state == AudioRecordingState.recording
                      ? 'Recording...'
                      : _state == AudioRecordingState.paused
                          ? 'Paused'
                          : _state == AudioRecordingState.preview
                              ? 'Recording Ready • Preview Below'
                              : 'Tap Mic to Start Recording',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _state == AudioRecordingState.recording ? Colors.redAccent : Colors.grey,
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 46,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: _waveBars.map((level) {
                      final h = _state == AudioRecordingState.recording
                          ? (8.0 + level * 36.0)
                          : 8.0 + math.min(level, 0.25) * 16.0;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 110),
                        width: 4,
                        height: h,
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        decoration: BoxDecoration(
                          color: _state == AudioRecordingState.recording
                              ? Colors.redAccent
                              : _purple.withOpacity(0.45),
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

          if (_state == AudioRecordingState.idle) ...[
            GestureDetector(
              onTap: _startRecording,
              child: Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(colors: [Color(0xFFEF4444), Color(0xFFDC2626)]),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFEF4444).withOpacity(0.35),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: const Icon(Icons.mic_rounded, color: Colors.white, size: 34),
              ),
            ),
          ] else if (_state == AudioRecordingState.recording || _state == AudioRecordingState.paused) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton.filledTonal(
                  onPressed: _discardDraft,
                  icon: const Icon(Icons.close_rounded, color: Colors.red),
                  tooltip: 'Cancel',
                ),
                const SizedBox(width: 18),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _purple,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                  ),
                  onPressed: _pauseOrResumeRecording,
                  icon: Icon(_state == AudioRecordingState.recording ? Icons.pause_rounded : Icons.play_arrow_rounded),
                  label: Text(_state == AudioRecordingState.recording ? 'Pause' : 'Resume'),
                ),
                const SizedBox(width: 18),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF10B981),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                  ),
                  onPressed: _stopAndPreview,
                  icon: const Icon(Icons.stop_rounded),
                  label: const Text('Finish'),
                ),
              ],
            ),
          ] else if (_state == AudioRecordingState.preview && _draftPath != null) ...[
            TextField(
              controller: _titleCtrl,
              decoration: InputDecoration(
                labelText: 'Recording Title',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                isDense: true,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                IconButton.filled(
                  style: IconButton.styleFrom(backgroundColor: _purple),
                  onPressed: () => _togglePlayback(_draftPath!),
                  icon: Icon(
                    (_playingPath == _draftPath && _isPlaying)
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                    color: Colors.white,
                  ),
                ),
                Expanded(
                  child: Slider(
                    value: (_playingPath == _draftPath && _playDurationMs > 0)
                        ? _playPositionMs.clamp(0, _playDurationMs).toDouble()
                        : 0,
                    max: (_playingPath == _draftPath && _playDurationMs > 0)
                        ? _playDurationMs.toDouble()
                        : math.max(1, _elapsedMs).toDouble(),
                    onChanged: _playingPath == _draftPath
                        ? (v) => _audio.seekPlayback(v.round())
                        : null,
                  ),
                ),
                Text(
                  AudioRecorderService.formatDuration(
                    _playingPath == _draftPath ? _playPositionMs : _elapsedMs,
                  ),
                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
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
                    label: const Text('Discard'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => ShareService.shareDocument(_draftPath!, title: _titleCtrl.text),
                    icon: const Icon(Icons.share_rounded, size: 18),
                    label: const Text('Share'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(backgroundColor: _purple, foregroundColor: Colors.white),
                    onPressed: () => _saveDraft(popAfter: widget.linkedNoteTitle != null),
                    icon: const Icon(Icons.save_rounded, size: 18),
                    label: const Text('Save'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLibraryView(bool isDark, Color cardBg) {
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
            const Text('No saved voice notes yet', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            TextButton.icon(
              onPressed: () => setState(() => _showLibrary = false),
              icon: const Icon(Icons.mic_rounded),
              label: const Text('Record your first voice memo'),
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      shrinkWrap: true,
      padding: const EdgeInsets.all(14),
      itemCount: _savedMemos.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final m = _savedMemos[i];
        final isThisPlaying = _playingPath == m.filePath && _isPlaying;
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _purple.withOpacity(0.15)),
          ),
          child: Row(
            children: [
              IconButton.filled(
                style: IconButton.styleFrom(backgroundColor: _purple),
                onPressed: () => _togglePlayback(m.filePath),
                icon: Icon(isThisPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded, color: Colors.white),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(m.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5)),
                    Text(
                      '${AudioRecorderService.formatDuration(m.durationMs)} • ${m.qualityLabel}',
                      style: const TextStyle(fontSize: 11, color: Colors.grey),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Share Audio',
                icon: const Icon(Icons.share_outlined, size: 20, color: _purple),
                onPressed: () => ShareService.shareDocument(m.filePath, title: m.title),
              ),
              IconButton(
                tooltip: 'Delete',
                icon: const Icon(Icons.delete_outline_rounded, size: 20, color: Colors.redAccent),
                onPressed: () async {
                  if (_playingPath == m.filePath) await _stopPlayback();
                  await _audio.deleteMemo(m.id);
                  await _loadMemos();
                },
              ),
            ],
          ),
        );
      },
    );
  }
}
