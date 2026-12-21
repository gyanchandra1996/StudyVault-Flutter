import 'dart:async';
import 'package:flutter/material.dart';
import '../l10n/l10n_ext.dart';
import '../services/stopwatch_service.dart';
import '../theme/app_design.dart';

class StopwatchScreen extends StatelessWidget {
  const StopwatchScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isHi = context.isHindi;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          isHi ? 'स्टॉपवॉच और लैप इतिहास' : 'Study Stopwatch & Laps',
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16.5),
        ),
        backgroundColor: AppDesign.primary,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: const SmartDeskBackdrop(
        child: StopwatchPanel(isDialog: false),
      ),
    );
  }
}

class StopwatchPanel extends StatefulWidget {
  final bool isDialog;
  const StopwatchPanel({super.key, this.isDialog = false});

  @override
  State<StopwatchPanel> createState() => _StopwatchPanelState();
}

class _StopwatchPanelState extends State<StopwatchPanel>
    with WidgetsBindingObserver {
  final StopwatchService _sw = StopwatchService.instance;
  final TextEditingController _labelCtrl =
      TextEditingController(text: 'Mock Test Section');
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _sw.initialize();
    _sw.addListener(_syncTicker);
    _syncTicker();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      setState(() {});
    }
  }

  void _syncTicker() {
    if (_sw.isRunning) {
      _ticker ??= Timer.periodic(const Duration(milliseconds: 33), (_) {
        if (mounted) setState(() {});
      });
    } else {
      _ticker?.cancel();
      _ticker = null;
      if (mounted) setState(() {});
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sw.removeListener(_syncTicker);
    _ticker?.cancel();
    _labelCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isHi = context.isHindi;
    final l10n = context.l10n;
    final elapsed = _sw.elapsedMs;
    final laps = _sw.laps;
    final fastest = _sw.fastestLap;
    final slowest = _sw.slowestLap;

    return ListView(
      padding: EdgeInsets.all(widget.isDialog ? 4 : 16),
      shrinkWrap: widget.isDialog,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 14),
          decoration: BoxDecoration(
            color: isDark ? AppDesign.cardDark : Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppDesign.primary.withOpacity(0.24)),
            boxShadow: [
              BoxShadow(
                color: AppDesign.primary.withOpacity(0.08),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  StopwatchService.formatMs(elapsed),
                  style: TextStyle(
                    fontSize: widget.isDialog ? 30 : 38,
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: isDark ? Colors.white : AppDesign.primary,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _sw.isRunning
                    ? (isHi
                        ? 'चालू है (बैकग्राउंड सुरक्षित)'
                        : 'Running (Background Accurate)')
                    : (elapsed > 0
                        ? l10n.stopwatchPause
                        : (isHi ? 'शुरू करने के लिए तैयार' : 'Ready')),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _sw.isRunning ? AppDesign.greenVivid : Colors.grey,
                ),
              ),
              if (fastest != null && slowest != null && laps.length >= 2) ...[
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _statPill(
                      '${l10n.stopwatchFastest}: L${fastest.lapNumber} (${StopwatchService.formatMs(fastest.splitMs)})',
                      AppDesign.greenBg,
                      AppDesign.greenAccent,
                    ),
                    const SizedBox(width: 8),
                    _statPill(
                      '${l10n.stopwatchSlowest}: L${slowest.lapNumber} (${StopwatchService.formatMs(slowest.splitMs)})',
                      AppDesign.orangeBg,
                      AppDesign.orangeAccent,
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12)),
                onPressed: elapsed > 0 ? _sw.addLap : null,
                icon: const Icon(Icons.flag_outlined, size: 17),
                label: Text(l10n.stopwatchLap),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _sw.isRunning
                      ? AppDesign.orangeAccent
                      : AppDesign.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: _sw.toggleRun,
                icon: Icon(
                    _sw.isRunning
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                    size: 19),
                label: Text(
                  _sw.isRunning
                      ? l10n.stopwatchPause
                      : (elapsed > 0
                          ? l10n.stopwatchResume
                          : l10n.stopwatchStart),
                ),
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(vertical: 12, horizontal: 12)),
              onPressed: elapsed > 0 || laps.isNotEmpty ? _sw.reset : null,
              icon: const Icon(Icons.refresh_rounded, size: 17),
              label: Text(l10n.stopwatchReset),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _labelCtrl,
                decoration: InputDecoration(
                  labelText: isHi ? 'सत्र नाम' : 'Session Label',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12)),
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              tooltip: l10n.commonSave,
              style:
                  IconButton.styleFrom(backgroundColor: AppDesign.greenAccent),
              onPressed: elapsed < 100
                  ? null
                  : () async {
                      await _sw.saveSession(_labelCtrl.text);
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                              content: Text(
                                  '${l10n.commonSave}: ${StopwatchService.formatMs(elapsed)}')),
                        );
                      }
                    },
              icon: const Icon(Icons.save_rounded, color: Colors.white),
            ),
          ],
        ),
        if (laps.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text(
            '${l10n.stopwatchLap} (${laps.length})',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          Container(
            decoration: AppDesign.cardDecoration(isDark),
            padding: const EdgeInsets.all(10),
            constraints: BoxConstraints(maxHeight: widget.isDialog ? 150 : 240),
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: laps.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, idx) {
                final lap = laps[idx];
                final isFast =
                    laps.length >= 2 && fastest?.lapNumber == lap.lapNumber;
                final isSlow =
                    laps.length >= 2 && slowest?.lapNumber == lap.lapNumber;
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Text(
                        'Lap ${lap.lapNumber}',
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 12),
                      ),
                      const SizedBox(width: 8),
                      if (isFast)
                        _badge(l10n.stopwatchFastest, AppDesign.greenAccent)
                      else if (isSlow)
                        _badge(l10n.stopwatchSlowest, AppDesign.orangeAccent),
                      const Spacer(),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '+${StopwatchService.formatMs(lap.splitMs)}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 12.5,
                              color: AppDesign.primary,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                          Text(
                            StopwatchService.formatMs(lap.cumulativeMs),
                            style: const TextStyle(
                              fontSize: 10.5,
                              color: Colors.grey,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
        if (_sw.savedSessions.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(
            isHi ? 'सहेजे गए सत्र' : 'Saved Stopwatch History',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          ..._sw.savedSessions.take(8).toList().asMap().entries.map((entry) {
            final idx = entry.key;
            final s = entry.value;
            final ms = (s['durationMs'] as num?)?.toInt() ??
                (((s['seconds'] as num?)?.toInt() ?? 0) * 1000);
            final lapCount = (s['laps'] as num?)?.toInt() ?? 0;
            return Card(
              margin: const EdgeInsets.only(bottom: 6),
              child: ListTile(
                dense: true,
                leading:
                    const Icon(Icons.history_rounded, color: AppDesign.primary),
                title: Text((s['label']?.toString()) ?? 'Study Session',
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 13)),
                subtitle: Text(
                  '${StopwatchService.formatMs(ms)} • $lapCount laps',
                  style: const TextStyle(fontSize: 11),
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline,
                      size: 18, color: Colors.redAccent),
                  onPressed: () => _sw.deleteSavedSession(idx),
                ),
              ),
            );
          }),
        ],
      ],
    );
  }

  Widget _statPill(String text, Color bg, Color fg) {
    return Flexible(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration:
            BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style:
              TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: fg),
        ),
      ),
    );
  }

  Widget _badge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.14),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(text,
          style: TextStyle(
              fontSize: 9.5, fontWeight: FontWeight.bold, color: color)),
    );
  }
}
