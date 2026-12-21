import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../models/reasoning_models.dart';
import '../../theme/app_design.dart';

/// Renders interactive visual diagrams for Syllogism, Venn Diagram,
/// Seating Arrangement, Mirror/Water Image, Dice, Paper Folding, and Figure Counting.
class ReasoningVisualPanel extends StatelessWidget {
  final ReasoningQuestion question;
  final bool showSolutionOverlay;

  const ReasoningVisualPanel({
    super.key,
    required this.question,
    this.showSolutionOverlay = false,
  });

  @override
  Widget build(BuildContext context) {
    final vType = question.visualType;
    final data = question.visualData ?? const <String, dynamic>{};
    if (vType == null) return const SizedBox.shrink();

    final isDark = Theme.of(context).brightness == Brightness.dark;

    Widget content;
    switch (vType) {
      case 'syllogism':
        content = _SyllogismVennWidget(data: data, isDark: isDark);
        break;
      case 'venn':
        content = _InteractiveVennWidget(
          data: data,
          isDark: isDark,
          showSolutionOverlay: showSolutionOverlay,
        );
        break;
      case 'seating':
        content = _SeatingVisualizerWidget(
          data: data,
          isDark: isDark,
          revealSeats: showSolutionOverlay,
        );
        break;
      case 'mirror':
        content = _MirrorWaterWidget(
          text: data['text'] as String? ?? 'F7',
          isWater: false,
          showReflection: showSolutionOverlay,
          isDark: isDark,
        );
        break;
      case 'water':
        content = _MirrorWaterWidget(
          text: data['text'] as String? ?? 'A3',
          isWater: true,
          showReflection: showSolutionOverlay,
          isDark: isDark,
        );
        break;
      case 'dice':
        content = _DiceCubeWidget(
          faces: List<int>.from(data['faces'] ?? const [1, 2, 3]),
          isDark: isDark,
        );
        break;
      case 'paper':
        content = _PaperFoldingWidget(
          holes: (data['holes'] as num?)?.toInt() ?? 4,
          unfolded: showSolutionOverlay,
          isDark: isDark,
        );
        break;
      case 'figure':
        content = _FigureCountingWidget(
          segments: (data['segments'] as num?)?.toInt() ?? 3,
          isDark: isDark,
        );
        break;
      default:
        return const SizedBox.shrink();
    }

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: AppDesign.innerBoxDecoration(isDark),
      child: content,
    );
  }
}

class _SyllogismVennWidget extends StatelessWidget {
  final Map<String, dynamic> data;
  final bool isDark;

  const _SyllogismVennWidget({required this.data, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final mode = data['mode'] as String? ?? 'nested3';
    final labels = List<String>.from(data['labels'] ?? const ['A', 'B', 'C']);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'Syllogism Venn Logic',
          style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: AppDesign.primary),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 124,
          width: double.infinity,
          child: CustomPaint(
            painter:
                _SyllogismPainter(mode: mode, labels: labels, isDark: isDark),
          ),
        ),
      ],
    );
  }
}

class _SyllogismPainter extends CustomPainter {
  final String mode;
  final List<String> labels;
  final bool isDark;

  _SyllogismPainter(
      {required this.mode, required this.labels, required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final colors = [
      const Color(0xFF5B3DF5),
      const Color(0xFF059669),
      const Color(0xFFEA580C),
    ];

    void drawCircle(
        Offset c, double r, Color col, String label, Offset labelOffset) {
      final fill = Paint()..color = col.withOpacity(0.14);
      final stroke = Paint()
        ..color = col
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0;
      canvas.drawCircle(c, r, fill);
      canvas.drawCircle(c, r, stroke);

      final tp = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            color: isDark ? Colors.white : col,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
          canvas,
          Offset(c.dx + labelOffset.dx - tp.width / 2,
              c.dy + labelOffset.dy - tp.height / 2));
    }

    if (mode == 'nested3') {
      drawCircle(Offset(cx, cy), 56, colors[2],
          labels.length > 2 ? labels[2] : 'C', const Offset(0, -42));
      drawCircle(Offset(cx, cy + 6), 40, colors[1],
          labels.length > 1 ? labels[1] : 'B', const Offset(0, -24));
      drawCircle(Offset(cx, cy + 12), 22, colors[0],
          labels.isNotEmpty ? labels[0] : 'A', Offset.zero);
    } else if (mode == 'overlap_disjoint') {
      drawCircle(Offset(cx - 48, cy), 34, colors[0],
          labels.isNotEmpty ? labels[0] : 'A', const Offset(-12, 0));
      drawCircle(Offset(cx - 12, cy), 34, colors[1],
          labels.length > 1 ? labels[1] : 'B', const Offset(12, 0));
      drawCircle(Offset(cx + 68, cy), 30, colors[2],
          labels.length > 2 ? labels[2] : 'C', Offset.zero);
    } else {
      drawCircle(Offset(cx - 44, cy), 34, colors[0],
          labels.isNotEmpty ? labels[0] : 'A', const Offset(-10, 0));
      drawCircle(Offset(cx, cy), 34, colors[1],
          labels.length > 1 ? labels[1] : 'B', const Offset(0, -18));
      drawCircle(Offset(cx + 44, cy), 34, colors[2],
          labels.length > 2 ? labels[2] : 'C', const Offset(10, 0));
    }
  }

  @override
  bool shouldRepaint(covariant _SyllogismPainter oldDelegate) => false;
}

class _InteractiveVennWidget extends StatefulWidget {
  final Map<String, dynamic> data;
  final bool isDark;
  final bool showSolutionOverlay;

  const _InteractiveVennWidget({
    required this.data,
    required this.isDark,
    required this.showSolutionOverlay,
  });

  @override
  State<_InteractiveVennWidget> createState() => _InteractiveVennWidgetState();
}

class _InteractiveVennWidgetState extends State<_InteractiveVennWidget> {
  final Map<int, String> _placedChips = {};

  @override
  Widget build(BuildContext context) {
    final circles = (widget.data['circles'] as num?)?.toInt() ?? 3;
    final labels = List<String>.from(
        widget.data['labels'] ?? const ['Set A', 'Set B', 'Set C']);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$circles-Circle Interactive Venn Workspace (Tap or Drag)',
          style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: AppDesign.greenAccent),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          alignment: WrapAlignment.center,
          children: labels.map((lbl) {
            return Draggable<String>(
              data: lbl,
              feedback: Material(
                color: Colors.transparent,
                child: Chip(
                  label: Text(lbl,
                      style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.bold,
                          color: Colors.white)),
                  backgroundColor: AppDesign.primary,
                ),
              ),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: AppDesign.purpleBg,
                  borderRadius: BorderRadius.circular(12),
                  border:
                      Border.all(color: AppDesign.primary.withOpacity(0.25)),
                ),
                child: Text(lbl,
                    style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: AppDesign.primary)),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: List.generate(circles.clamp(2, 4), (i) {
            final placed = widget.showSolutionOverlay && i < labels.length
                ? labels[i]
                : (_placedChips[i] ?? 'Zone ${i + 1}');
            return DragTarget<String>(
              onAcceptWithDetails: (details) =>
                  setState(() => _placedChips[i] = details.data),
              builder: (ctx, cand, _) {
                return GestureDetector(
                  onTap: () {
                    if (i < labels.length) {
                      setState(() => _placedChips[i] = labels[i]);
                    }
                  },
                  child: Container(
                    width: 66,
                    height: 66,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: cand.isNotEmpty
                          ? AppDesign.primary.withOpacity(0.18)
                          : AppDesign.greenAccent.withOpacity(0.10),
                      border:
                          Border.all(color: AppDesign.greenAccent, width: 1.6),
                    ),
                    child: Text(
                      placed,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        color: widget.isDark
                            ? Colors.white
                            : AppDesign.textPrimaryLight,
                      ),
                    ),
                  ),
                );
              },
            );
          }),
        ),
      ],
    );
  }
}

class _SeatingVisualizerWidget extends StatefulWidget {
  final Map<String, dynamic> data;
  final bool isDark;
  final bool revealSeats;

  const _SeatingVisualizerWidget({
    required this.data,
    required this.isDark,
    required this.revealSeats,
  });

  @override
  State<_SeatingVisualizerWidget> createState() =>
      _SeatingVisualizerWidgetState();
}

class _SeatingVisualizerWidgetState extends State<_SeatingVisualizerWidget> {
  int? _selectedSeat;

  @override
  Widget build(BuildContext context) {
    final shape = widget.data['shape'] as String? ?? 'linear';
    final seats = List<String>.from(
        widget.data['seats'] ?? const ['1', '2', '3', '4', '5']);

    Widget seatBadge(int idx) {
      final isSel = _selectedSeat == idx;
      final label = widget.revealSeats ? seats[idx] : '${idx + 1}';
      return GestureDetector(
        onTap: () => setState(() => _selectedSeat = idx),
        child: Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isSel
                ? AppDesign.primary
                : (widget.revealSeats ? AppDesign.greenBg : Colors.white),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
                color: isSel ? AppDesign.primary : AppDesign.borderLight,
                width: 1.3),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: isSel ? Colors.white : AppDesign.textPrimaryLight,
            ),
          ),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '${shape.toUpperCase()} TABLE (Tap positions to track)',
          style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: AppDesign.primary),
        ),
        const SizedBox(height: 8),
        if (shape == 'linear')
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: List.generate(seats.length, seatBadge),
          )
        else
          SizedBox(
            height: 120,
            width: 150,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    shape: shape == 'circular'
                        ? BoxShape.circle
                        : BoxShape.rectangle,
                    borderRadius:
                        shape == 'circular' ? null : BorderRadius.circular(10),
                    color: AppDesign.primary.withOpacity(0.08),
                    border:
                        Border.all(color: AppDesign.primary.withOpacity(0.35)),
                  ),
                  child: const Center(
                    child: Text('CENTER',
                        style: TextStyle(
                            fontSize: 8.5,
                            fontWeight: FontWeight.bold,
                            color: AppDesign.primary)),
                  ),
                ),
                ...List.generate(seats.length, (i) {
                  final angle = (2 * math.pi * i / seats.length) - math.pi / 2;
                  return Transform.translate(
                    offset: Offset(52 * math.cos(angle), 44 * math.sin(angle)),
                    child: seatBadge(i),
                  );
                }),
              ],
            ),
          ),
      ],
    );
  }
}

class _MirrorWaterWidget extends StatelessWidget {
  final String text;
  final bool isWater;
  final bool showReflection;
  final bool isDark;

  const _MirrorWaterWidget({
    required this.text,
    required this.isWater,
    required this.showReflection,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final original = Text(
      text,
      style: TextStyle(
        fontSize: 28,
        fontWeight: FontWeight.w900,
        letterSpacing: 3,
        color: isDark ? Colors.white : AppDesign.textPrimaryLight,
      ),
    );

    final reflected = showReflection
        ? Transform(
            alignment: Alignment.center,
            transform: isWater
                ? (Matrix4.identity()..scale(1.0, -1.0))
                : (Matrix4.identity()..scale(-1.0, 1.0)),
            child: original,
          )
        : const Text('?',
            style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                color: AppDesign.primary));

    if (isWater) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          original,
          Container(
            margin: const EdgeInsets.symmetric(vertical: 6),
            height: 2,
            width: 120,
            color: AppDesign.blueAccent,
          ),
          reflected,
        ],
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        original,
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 14),
          width: 2.5,
          height: 46,
          color: AppDesign.primary,
        ),
        reflected,
      ],
    );
  }
}

class _DiceCubeWidget extends StatelessWidget {
  final List<int> faces;
  final bool isDark;

  const _DiceCubeWidget({required this.faces, required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: faces.map((f) {
        return Container(
          width: 44,
          height: 44,
          margin: const EdgeInsets.symmetric(horizontal: 5),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isDark ? AppDesign.cardDark : Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppDesign.primary, width: 1.6),
          ),
          child: Text(
            '$f',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w900,
              color: isDark ? Colors.white : AppDesign.primary,
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _PaperFoldingWidget extends StatelessWidget {
  final int holes;
  final bool unfolded;
  final bool isDark;

  const _PaperFoldingWidget(
      {required this.holes, required this.unfolded, required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          unfolded ? 'Unfolded Result ($holes Holes)' : 'Folded Paper Sheet',
          style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: AppDesign.primary),
        ),
        const SizedBox(height: 6),
        Container(
          width: 84,
          height: 84,
          decoration: BoxDecoration(
            color: isDark ? AppDesign.cardDark : Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppDesign.primary, width: 1.5),
          ),
          child: unfolded
              ? GridView.count(
                  crossAxisCount: 2,
                  padding: const EdgeInsets.all(14),
                  mainAxisSpacing: 16,
                  crossAxisSpacing: 16,
                  children: List.generate(
                    holes.clamp(1, 4),
                    (_) =>
                        const CircleAvatar(backgroundColor: AppDesign.primary),
                  ),
                )
              : const Center(
                  child: CircleAvatar(
                      radius: 7, backgroundColor: AppDesign.primary),
                ),
        ),
      ],
    );
  }
}

class _FigureCountingWidget extends StatelessWidget {
  final int segments;
  final bool isDark;

  const _FigureCountingWidget({required this.segments, required this.isDark});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 100,
      width: 160,
      child: CustomPaint(
        painter: _TriangleGridPainter(segments: segments, isDark: isDark),
      ),
    );
  }
}

class _TriangleGridPainter extends CustomPainter {
  final int segments;
  final bool isDark;

  _TriangleGridPainter({required this.segments, required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = AppDesign.primary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    final top = Offset(size.width / 2, 8);
    final bl = Offset(12, size.height - 8);
    final br = Offset(size.width - 12, size.height - 8);
    final path = Path()
      ..moveTo(top.dx, top.dy)
      ..lineTo(bl.dx, bl.dy)
      ..lineTo(br.dx, br.dy)
      ..close();
    canvas.drawPath(path, p);

    for (int i = 1; i < segments; i++) {
      final x = bl.dx + (br.dx - bl.dx) * (i / segments);
      canvas.drawLine(top, Offset(x, br.dy), p);
    }
  }

  @override
  bool shouldRepaint(covariant _TriangleGridPainter oldDelegate) => false;
}
