import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Full-bleed curved wavy purple header matching the "My Document Viewer" reference.
class DocumentViewerWavyHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final VoidCallback onBack;
  final List<Widget> actions;
  final bool showLogoBadge;
  final bool isDark;

  const DocumentViewerWavyHeader({
    super.key,
    required this.title,
    this.subtitle,
    required this.onBack,
    this.actions = const [],
    this.showLogoBadge = true,
    this.isDark = false,
  });

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.of(context).padding.top;
    return SizedBox(
      width: double.infinity,
      height: topPad + 52,
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _WavyHeaderPainter(isDark: isDark),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(6, topPad, 8, 8),
            child: Row(
              children: [
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.arrow_back_rounded,
                      color: Colors.white, size: 22),
                  onPressed: onBack,
                ),
                if (showLogoBadge) ...[
                  Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(7),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.14),
                          blurRadius: 5,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: const Stack(
                      alignment: Alignment.center,
                      children: [
                        Icon(Icons.description_rounded,
                            color: Color(0xFF5B3DF5), size: 17),
                        Positioned(
                          bottom: 2,
                          right: 2,
                          child: Icon(Icons.search_rounded,
                              color: Color(0xFF1E1B4B), size: 10),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.2,
                        ),
                      ),
                      if (subtitle != null)
                        Text(
                          subtitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.82),
                            fontSize: 10,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                    ],
                  ),
                ),
                ...actions,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WavyHeaderPainter extends CustomPainter {
  final bool isDark;
  const _WavyHeaderPainter({required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Soft translucent lower lavender wave peeking out under the main purple curve
    final backWave = Path()
      ..moveTo(0, 0)
      ..lineTo(w, 0)
      ..lineTo(w, h * 0.90)
      ..cubicTo(w * 0.80, h * 0.62, w * 0.56, h * 1.06, w * 0.28, h * 0.88)
      ..cubicTo(w * 0.14, h * 0.80, w * 0.05, h * 0.86, 0, h * 0.92)
      ..close();
    canvas.drawPath(
      backWave,
      Paint()
        ..color = (isDark ? const Color(0xFF4C1D95) : const Color(0xFFA78BFA))
            .withOpacity(isDark ? 0.35 : 0.48),
    );

    // Main curved deep royal-purple header path
    final mainWave = Path()
      ..moveTo(0, 0)
      ..lineTo(w, 0)
      ..lineTo(w, h * 0.72)
      ..cubicTo(w * 0.82, h * 0.98, w * 0.58, h * 0.66, w * 0.30, h * 0.90)
      ..cubicTo(w * 0.16, h * 1.00, w * 0.06, h * 0.90, 0, h * 0.84)
      ..close();
    canvas.drawPath(
      mainWave,
      Paint()
        ..shader = LinearGradient(
          colors: isDark
              ? const [Color(0xFF1E1B4B), Color(0xFF4338CA), Color(0xFF5B21B6)]
              : const [Color(0xFF4825E3), Color(0xFF6A2DF1), Color(0xFF8348FA)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ).createShader(Offset.zero & size),
    );

    // Subtle silky inner highlight ribbon across upper right
    canvas.save();
    canvas.clipPath(mainWave);
    final ribbon = Path()
      ..moveTo(w * 0.42, 0)
      ..cubicTo(w * 0.60, h * 0.48, w * 0.82, h * 0.24, w, h * 0.58)
      ..lineTo(w, 0)
      ..close();
    canvas.drawPath(ribbon, Paint()..color = Colors.white.withOpacity(0.11));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _WavyHeaderPainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}

/// Crisp soft lavender bottom wave peeking along the bottom edge of Document Viewer.
class DocumentViewerBottomWave extends StatelessWidget {
  final bool isDark;
  const DocumentViewerBottomWave({super.key, required this.isDark});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 28,
      child: CustomPaint(painter: _BottomWavePainter(isDark: isDark)),
    );
  }
}

class _BottomWavePainter extends CustomPainter {
  final bool isDark;
  const _BottomWavePainter({required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final path1 = Path()
      ..moveTo(0, h * 0.46)
      ..cubicTo(w * 0.22, h * 0.14, w * 0.48, h * 0.86, w * 0.78, h * 0.34)
      ..quadraticBezierTo(w * 0.90, h * 0.14, w, h * 0.24)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      path1,
      Paint()
        ..color = (isDark ? const Color(0xFF4C1D95) : const Color(0xFFDDD3FF))
            .withOpacity(isDark ? 0.30 : 0.78),
    );

    final path2 = Path()
      ..moveTo(0, h * 0.70)
      ..cubicTo(w * 0.28, h * 0.42, w * 0.56, h * 0.94, w, h * 0.52)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      path2,
      Paint()
        ..color = (isDark ? const Color(0xFF5B21B6) : const Color(0xFFC4B5FD))
            .withOpacity(isDark ? 0.28 : 0.62),
    );
  }

  @override
  bool shouldRepaint(covariant _BottomWavePainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}

/// Crisp rounded square format badge matching the Document Viewer reference (PDF, X, P, W, TXT).
class DocFormatBadge extends StatelessWidget {
  final String type; // 'pdf' | 'excel' | 'ppt' | 'word' | 'txt'
  final double size;

  const DocFormatBadge({
    super.key,
    required this.type,
    this.size = 42,
  });

  @override
  Widget build(BuildContext context) {
    final color = switch (type) {
      'pdf' => const Color(0xFFE11D2A),
      'excel' => const Color(0xFF15803D),
      'ppt' => const Color(0xFFEA580C),
      'word' => const Color(0xFF2563EB),
      _ => const Color(0xFF64748B),
    };
    final label = switch (type) {
      'pdf' => 'PDF',
      'excel' => 'X',
      'ppt' => 'P',
      'word' => 'W',
      _ => 'TXT',
    };

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [color, Color.lerp(color, Colors.black, 0.14)!],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(size * 0.25),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.28),
            blurRadius: 6,
            offset: const Offset(0, 2.5),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: type == 'pdf'
          ? CustomPaint(
              size: Size(size * 0.56, size * 0.56),
              painter: _PdfSquigglePainter(),
            )
          : Text(
              label,
              style: TextStyle(
                color: Colors.white,
                fontSize: label.length > 1 ? size * 0.27 : size * 0.52,
                fontWeight: FontWeight.w900,
                height: 1.0,
              ),
            ),
    );
  }
}

class _PdfSquigglePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final p = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.085
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path()
      ..moveTo(w * 0.50, h * 0.10)
      ..cubicTo(w * 0.36, h * 0.44, w * 0.20, h * 0.72, w * 0.10, h * 0.84)
      ..cubicTo(w * 0.26, h * 0.72, w * 0.62, h * 0.64, w * 0.88, h * 0.68)
      ..cubicTo(w * 0.64, h * 0.54, w * 0.52, h * 0.30, w * 0.50, h * 0.10);
    canvas.drawPath(path, p);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Cute 3D-style golden folder with white paper sheet and blue magnifying glass
/// matching the "Hello! 👋" welcome banner in the Document Viewer reference.
class DocumentViewerFolderMagnifierArt extends StatelessWidget {
  final double size;
  const DocumentViewerFolderMagnifierArt({super.key, this.size = 76});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size * 0.90,
      child: CustomPaint(painter: _FolderMagnifierPainter()),
    );
  }
}

class _FolderMagnifierPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Ground soft shadow
    canvas.drawOval(
      Rect.fromCenter(
          center: Offset(w * 0.48, h * 0.88),
          width: w * 0.76,
          height: h * 0.14),
      Paint()
        ..color = const Color(0xFF4338CA).withOpacity(0.18)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );

    // Sparkle rays top-left
    final sparkPaint = Paint()
      ..color = const Color(0xFFF59E0B)
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
        Offset(w * 0.08, h * 0.18), Offset(w * 0.14, h * 0.24), sparkPaint);
    canvas.drawLine(
        Offset(w * 0.15, h * 0.10), Offset(w * 0.18, h * 0.19), sparkPaint);

    // Back folder tab
    final back = Path()
      ..moveTo(w * 0.10, h * 0.30)
      ..lineTo(w * 0.36, h * 0.26)
      ..lineTo(w * 0.44, h * 0.34)
      ..lineTo(w * 0.76, h * 0.30)
      ..lineTo(w * 0.78, h * 0.80)
      ..lineTo(w * 0.12, h * 0.84)
      ..close();
    canvas.drawPath(
      back,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFF59E0B), Color(0xFFD97706)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(Offset.zero & size),
    );

    // Peeking white document page
    canvas.save();
    canvas.translate(w * 0.45, h * 0.44);
    canvas.rotate(-0.12);
    final paperRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: w * 0.50, height: h * 0.56),
      const Radius.circular(6),
    );
    canvas.drawRRect(paperRect, Paint()..color = Colors.white);
    canvas.drawRRect(
      paperRect,
      Paint()
        ..color = const Color(0xFFE2E8F0)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    final linePaint = Paint()
      ..color = const Color(0xFFCBD5E1)
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
        Offset(-w * 0.17, -h * 0.16), Offset(w * 0.16, -h * 0.16), linePaint);
    canvas.drawLine(
        Offset(-w * 0.17, -h * 0.06), Offset(w * 0.14, -h * 0.06), linePaint);
    canvas.drawLine(
        Offset(-w * 0.17, h * 0.04), Offset(w * 0.06, h * 0.04), linePaint);
    canvas.restore();

    // Front folder flap (tilted yellow-amber gradient)
    final front = Path()
      ..moveTo(w * 0.10, h * 0.42)
      ..quadraticBezierTo(w * 0.09, h * 0.36, w * 0.16, h * 0.36)
      ..lineTo(w * 0.72, h * 0.32)
      ..quadraticBezierTo(w * 0.80, h * 0.32, w * 0.81, h * 0.40)
      ..lineTo(w * 0.76, h * 0.78)
      ..quadraticBezierTo(w * 0.75, h * 0.84, w * 0.68, h * 0.84)
      ..lineTo(w * 0.16, h * 0.86)
      ..quadraticBezierTo(w * 0.10, h * 0.86, w * 0.10, h * 0.80)
      ..close();
    canvas.drawPath(
      front,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFFDE047), Color(0xFFFBBF24), Color(0xFFF59E0B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(Offset.zero & size),
    );

    // Blue Magnifying Glass resting on right front corner
    final lensCenter = Offset(w * 0.64, h * 0.56);
    final lensR = w * 0.165;
    // Handle
    canvas.drawLine(
      Offset(lensCenter.dx + lensR * 0.70, lensCenter.dy + lensR * 0.70),
      Offset(w * 0.90, h * 0.86),
      Paint()
        ..color = const Color(0xFF1D4ED8)
        ..strokeWidth = w * 0.085
        ..strokeCap = StrokeCap.round,
    );
    // Glass fill
    canvas.drawCircle(
      lensCenter,
      lensR,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.3, -0.3),
          colors: [
            Colors.white.withOpacity(0.92),
            const Color(0xFFBAE6FD).withOpacity(0.82),
          ],
        ).createShader(Rect.fromCircle(center: lensCenter, radius: lensR)),
    );
    // Rim
    canvas.drawCircle(
      lensCenter,
      lensR,
      Paint()
        ..color = const Color(0xFF2563EB)
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.068,
    );
    // Glint arc
    canvas.drawArc(
      Rect.fromCircle(center: lensCenter, radius: lensR * 0.62),
      math.pi * 1.05,
      math.pi * 0.45,
      false,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Cute illustration of tilted Photo card -> curved purple arrow -> red PDF card
/// matching the "Images to PDF" banner in the Document Viewer reference.
class DocumentViewerImagesToPdfArt extends StatelessWidget {
  final double width;
  final double height;

  const DocumentViewerImagesToPdfArt({
    super.key,
    this.width = 132,
    this.height = 84,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: CustomPaint(painter: _ImagesToPdfArtPainter()),
    );
  }
}

class _ImagesToPdfArtPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 1. Tilted white photo frame on the left
    canvas.save();
    canvas.translate(w * 0.27, h * 0.56);
    canvas.rotate(-0.18);
    final frameRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: w * 0.36, height: h * 0.62),
      const Radius.circular(8),
    );
    canvas.drawRRect(
      frameRect.shift(const Offset(0, 4)),
      Paint()
        ..color = const Color(0xFF4338CA).withOpacity(0.16)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    canvas.drawRRect(frameRect, Paint()..color = Colors.white);

    // Inner photo sky
    final photoRect = Rect.fromCenter(
      center: Offset(0, -h * 0.03),
      width: w * 0.29,
      height: h * 0.45,
    );
    canvas.save();
    canvas.clipRRect(
        RRect.fromRectAndRadius(photoRect, const Radius.circular(4)));
    canvas.drawRect(
      photoRect,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF7DD3FC), Color(0xFFBAE6FD)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(photoRect),
    );
    // Sun
    canvas.drawCircle(
      Offset(photoRect.right - 9, photoRect.top + 9),
      5,
      Paint()..color = const Color(0xFFFDE047),
    );
    // Mountains
    final mtn1 = Path()
      ..moveTo(photoRect.left - 2, photoRect.bottom)
      ..lineTo(photoRect.left + photoRect.width * 0.34,
          photoRect.top + photoRect.height * 0.35)
      ..lineTo(photoRect.left + photoRect.width * 0.72, photoRect.bottom)
      ..close();
    final mtn2 = Path()
      ..moveTo(photoRect.left + photoRect.width * 0.38, photoRect.bottom)
      ..lineTo(photoRect.left + photoRect.width * 0.74,
          photoRect.top + photoRect.height * 0.46)
      ..lineTo(photoRect.right + 2, photoRect.bottom)
      ..close();
    canvas.drawPath(mtn1, Paint()..color = const Color(0xFF16A34A));
    canvas.drawPath(mtn2, Paint()..color = const Color(0xFF15803D));
    canvas.restore();
    canvas.restore();

    // 2. Curved purple arrow
    final arrowPaint = Paint()
      ..color = const Color(0xFF5B3DF5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final curve = Path()
      ..moveTo(w * 0.46, h * 0.25)
      ..quadraticBezierTo(w * 0.54, h * 0.22, w * 0.60, h * 0.34);
    canvas.drawPath(curve, arrowPaint);
    final head = Path()
      ..moveTo(w * 0.55, h * 0.35)
      ..lineTo(w * 0.61, h * 0.36)
      ..lineTo(w * 0.62, h * 0.29);
    canvas.drawPath(head, arrowPaint);

    // 3. Vivid Red PDF Document Card on the right
    canvas.save();
    canvas.translate(w * 0.77, h * 0.52);
    canvas.rotate(0.10);
    final pdfRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: w * 0.34, height: h * 0.66),
      const Radius.circular(8),
    );
    canvas.drawRRect(
      pdfRect.shift(const Offset(0, 4)),
      Paint()
        ..color = const Color(0xFFE11D48).withOpacity(0.28)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
    canvas.drawRRect(
      pdfRect,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFEF4444), Color(0xFFDC2626)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(pdfRect.outerRect),
    );
    // White PDF tag bar
    final tag = RRect.fromRectAndRadius(
      Rect.fromCenter(
          center: Offset(0, h * 0.14), width: w * 0.26, height: h * 0.17),
      const Radius.circular(4),
    );
    canvas.drawRRect(tag, Paint()..color = Colors.white);
    final tp = TextPainter(
      text: const TextSpan(
        text: 'PDF',
        style: TextStyle(
            color: Color(0xFFDC2626),
            fontSize: 8.5,
            fontWeight: FontWeight.w900),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(-tp.width / 2, h * 0.14 - tp.height / 2));

    // Tiny white doc fold corner
    final fold = Path()
      ..moveTo(w * 0.08, -h * 0.33)
      ..lineTo(w * 0.17, -h * 0.20)
      ..lineTo(w * 0.08, -h * 0.20)
      ..close();
    canvas.drawPath(fold, Paint()..color = Colors.white.withOpacity(0.35));
    canvas.restore();

    // Red celebration rays top-right
    final rayPaint = Paint()
      ..color = const Color(0xFFEF4444)
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
        Offset(w * 0.87, h * 0.10), Offset(w * 0.89, h * 0.02), rayPaint);
    canvas.drawLine(
        Offset(w * 0.93, h * 0.16), Offset(w * 0.99, h * 0.10), rayPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
