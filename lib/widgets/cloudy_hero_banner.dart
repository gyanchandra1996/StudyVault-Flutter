import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/weather_service.dart';

/// White rounded-square SmartDesk icon matching the home reference:
/// a graduation cap with golden tassel resting on colorful stacked books.
class SmartDeskBooksCapIcon extends StatelessWidget {
  final double size;
  final bool isDark;

  const SmartDeskBooksCapIcon({
    super.key,
    this.size = 36,
    this.isDark = false,
  });

  @override
  Widget build(BuildContext context) {
    final radius = size * 0.28;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFFF8FAFC) : Colors.white,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color:
              isDark ? Colors.white.withOpacity(0.18) : const Color(0xFFECEAF8),
          width: 0.9,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF5B3DF5).withOpacity(isDark ? 0.24 : 0.14),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius - 0.8),
        child: Padding(
          padding: EdgeInsets.all(size * 0.04),
          child: Image.asset(
            'assets/images/gyansetu_logo.png',
            width: size,
            height: size,
            fit: BoxFit.contain,
            errorBuilder: (_, __, ___) => CustomPaint(
              painter: _BooksAndCapPainter(),
            ),
          ),
        ),
      ),
    );
  }
}

class _BooksAndCapPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    void drawBook({
      required double top,
      required double left,
      required double right,
      required double thickness,
      required double skewX,
      required Color coverTop,
      required Color coverFront,
      required Color spineColor,
      bool pagesOnLeft = false,
    }) {
      // Soft book cover side/top shadow
      final cover = Path()
        ..moveTo(left + skewX, top)
        ..lineTo(right + skewX * 0.35, top - h * 0.04)
        ..lineTo(right, top + h * 0.08)
        ..lineTo(left, top + h * 0.13)
        ..close();

      canvas.drawPath(
        cover,
        Paint()
          ..shader = LinearGradient(
            colors: [coverTop, coverFront],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ).createShader(
              Rect.fromLTRB(left, top - h * 0.05, right, top + h * 0.14)),
      );

      // Front face (spine or pages)
      final front = Path()
        ..moveTo(left, top + h * 0.13)
        ..lineTo(right, top + h * 0.08)
        ..lineTo(right, top + h * 0.08 + thickness)
        ..lineTo(left, top + h * 0.13 + thickness)
        ..close();

      if (pagesOnLeft) {
        canvas.drawPath(
          front,
          Paint()..color = coverFront,
        );
        // Spine strip on bottom edge
        final edgeLine = Path()
          ..moveTo(left + w * 0.04, top + h * 0.13 + thickness * 0.25)
          ..lineTo(right - w * 0.04, top + h * 0.08 + thickness * 0.25)
          ..lineTo(right - w * 0.04, top + h * 0.08 + thickness * 0.78)
          ..lineTo(left + w * 0.04, top + h * 0.13 + thickness * 0.78)
          ..close();
        canvas.drawPath(edgeLine, Paint()..color = const Color(0xFFF8FAFC));
        // Subtle page line
        canvas.drawLine(
          Offset(left + w * 0.06, top + h * 0.13 + thickness * 0.52),
          Offset(right - w * 0.06, top + h * 0.08 + thickness * 0.52),
          Paint()
            ..color = const Color(0xFFCBD5E1)
            ..strokeWidth = h * 0.018,
        );
      } else {
        canvas.drawPath(front, Paint()..color = spineColor);
        // Bright page edge slice on the right side
        final pageStart = left + (right - left) * 0.22;
        final pages = Path()
          ..moveTo(pageStart, top + h * 0.12)
          ..lineTo(right - w * 0.02, top + h * 0.083)
          ..lineTo(right - w * 0.02, top + h * 0.083 + thickness * 0.78)
          ..lineTo(pageStart, top + h * 0.12 + thickness * 0.78)
          ..close();
        canvas.drawPath(pages, Paint()..color = const Color(0xFFF8FAFC));
        canvas.drawLine(
          Offset(pageStart + w * 0.02, top + h * 0.12 + thickness * 0.4),
          Offset(right - w * 0.04, top + h * 0.083 + thickness * 0.4),
          Paint()
            ..color = const Color(0xFFCBD5E1)
            ..strokeWidth = h * 0.018,
        );
      }
    }

    // Subtle soft shadow under stack of books
    canvas.drawOval(
      Rect.fromCenter(
          center: Offset(w * 0.50, h * 0.90),
          width: w * 0.78,
          height: h * 0.14),
      Paint()
        ..color = const Color(0xFF334155).withOpacity(0.16)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.2),
    );

    // Bottom Book (Teal-Blue)
    drawBook(
      top: h * 0.67,
      left: w * 0.10,
      right: w * 0.90,
      thickness: h * 0.135,
      skewX: w * 0.08,
      coverTop: const Color(0xFF38BDF8),
      coverFront: const Color(0xFF0284C7),
      spineColor: const Color(0xFF0369A1),
    );

    // Middle Book (Amber-Orange)
    drawBook(
      top: h * 0.54,
      left: w * 0.14,
      right: w * 0.87,
      thickness: h * 0.125,
      skewX: w * 0.06,
      coverTop: const Color(0xFFFBBF24),
      coverFront: const Color(0xFFF97316),
      spineColor: const Color(0xFFEA580C),
      pagesOnLeft: true,
    );

    // Top Book (Coral-Red)
    drawBook(
      top: h * 0.42,
      left: w * 0.17,
      right: w * 0.84,
      thickness: h * 0.12,
      skewX: w * 0.05,
      coverTop: const Color(0xFFFB7185),
      coverFront: const Color(0xFFE11D48),
      spineColor: const Color(0xFFBE123C),
    );

    // Cap Crown (Rounded dark navy-indigo base under mortarboard)
    final crownPath = Path()
      ..moveTo(w * 0.28, h * 0.29)
      ..quadraticBezierTo(w * 0.50, h * 0.41, w * 0.72, h * 0.29)
      ..lineTo(w * 0.70, h * 0.43)
      ..quadraticBezierTo(w * 0.50, h * 0.54, w * 0.30, h * 0.43)
      ..close();
    canvas.drawPath(
      crownPath,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF1E1B4B), Color(0xFF312E81), Color(0xFF1E3A8A)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ).createShader(Rect.fromLTWH(w * 0.28, h * 0.28, w * 0.44, h * 0.25)),
    );

    // Gold band accent on crown bottom edge
    final bandPath = Path()
      ..moveTo(w * 0.30, h * 0.415)
      ..quadraticBezierTo(w * 0.50, h * 0.525, w * 0.70, h * 0.415);
    canvas.drawPath(
      bandPath,
      Paint()
        ..color = const Color(0xFFF59E0B).withOpacity(0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = h * 0.025
        ..strokeCap = StrokeCap.round,
    );

    // Mortarboard (Sharp Diamond Top)
    final board = Path()
      ..moveTo(w * 0.50, h * 0.08)
      ..lineTo(w * 0.93, h * 0.24)
      ..lineTo(w * 0.50, h * 0.39)
      ..lineTo(w * 0.07, h * 0.24)
      ..close();
    canvas.drawPath(
      board,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF3B82F6), Color(0xFF312E81), Color(0xFF1E1B4B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(Rect.fromLTWH(w * 0.07, h * 0.08, w * 0.86, h * 0.32)),
    );
    // Subtle light bevel on mortarboard edges
    canvas.drawPath(
      board,
      Paint()
        ..color = const Color(0xFF60A5FA).withOpacity(0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = h * 0.018,
    );

    // Center button & Golden Tassel
    final buttonCenter = Offset(w * 0.50, h * 0.235);
    final tasselLine = Path()
      ..moveTo(buttonCenter.dx, buttonCenter.dy)
      ..quadraticBezierTo(w * 0.74, h * 0.27, w * 0.80, h * 0.33)
      ..lineTo(w * 0.81, h * 0.47);
    canvas.drawPath(
      tasselLine,
      Paint()
        ..color = const Color(0xFFFBBF24)
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.042
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(
        buttonCenter, w * 0.042, Paint()..color = const Color(0xFFFACC15));
    // Tassel brush tip
    final tasselTip = Path()
      ..moveTo(w * 0.81, h * 0.46)
      ..lineTo(w * 0.865, h * 0.56)
      ..quadraticBezierTo(w * 0.81, h * 0.59, w * 0.755, h * 0.56)
      ..close();
    canvas.drawPath(
      tasselTip,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFFDE047), Color(0xFFF59E0B)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(Rect.fromLTWH(w * 0.75, h * 0.46, w * 0.12, h * 0.13)),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Crisp purple concentric bullseye target with angled dart arrow
/// matching the "Set Target Exam" header icon in the reference.
class TargetDartIcon extends StatelessWidget {
  final double size;

  const TargetDartIcon({
    super.key,
    this.size = 20,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _TargetDartPainter()),
    );
  }
}

class _TargetDartPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final center = Offset(w * 0.44, h * 0.56);
    final outerR = math.min(w, h) * 0.42;

    // Outer target ring
    canvas.drawCircle(
      center,
      outerR,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF4F46E5), Color(0xFF7C3AED)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(Rect.fromCircle(center: center, radius: outerR))
        ..style = PaintingStyle.stroke
        ..strokeWidth = outerR * 0.25,
    );

    // Middle ring
    canvas.drawCircle(
      center,
      outerR * 0.56,
      Paint()
        ..color = const Color(0xFF6D28D9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = outerR * 0.22,
    );

    // Bullseye dot
    canvas.drawCircle(
      center,
      outerR * 0.22,
      Paint()..color = const Color(0xFF4F46E5),
    );

    // White knockout halo for crisp dart readability
    final tip = Offset(center.dx + outerR * 0.04, center.dy - outerR * 0.04);
    final tail = Offset(w * 0.87, h * 0.13);
    canvas.drawLine(
      tip,
      tail,
      Paint()
        ..color = Colors.white.withOpacity(0.95)
        ..strokeWidth = w * 0.19
        ..strokeCap = StrokeCap.round,
    );

    // Dart shaft
    canvas.drawLine(
      tip,
      tail,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF4F46E5), Color(0xFF9333EA)],
          begin: Alignment.bottomLeft,
          end: Alignment.topRight,
        ).createShader(Rect.fromPoints(tip, tail))
        ..strokeWidth = w * 0.11
        ..strokeCap = StrokeCap.round,
    );

    // Dart feathers (top-right fins)
    final feather1 = Path()
      ..moveTo(w * 0.72, h * 0.28)
      ..lineTo(w * 0.72, h * 0.09)
      ..lineTo(w * 0.83, h * 0.17)
      ..close();
    final feather2 = Path()
      ..moveTo(w * 0.72, h * 0.28)
      ..lineTo(w * 0.91, h * 0.28)
      ..lineTo(w * 0.83, h * 0.17)
      ..close();
    final featherPaint = Paint()..color = const Color(0xFF7C3AED);
    canvas.drawPath(feather1, featherPaint);
    canvas.drawPath(feather2, Paint()..color = const Color(0xFF4F46E5));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Crisp vector weather illustration for the cloudy hero banner.
/// Renders the signature golden sun behind a plump fluffy white cloud
/// for partly cloudy / default conditions, and matching vector art for
/// every live weather state.
class CloudyWeatherIcon extends StatelessWidget {
  final WeatherSnapshot? weather;
  final double size;

  const CloudyWeatherIcon({
    super.key,
    this.weather,
    this.size = 38,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size * 0.88,
      child: CustomPaint(
        painter: _WeatherArtPainter(
          weatherCode: weather?.weatherCode ?? 2,
          isDay: weather?.isDay ?? true,
        ),
      ),
    );
  }
}

class _WeatherArtPainter extends CustomPainter {
  final int weatherCode;
  final bool isDay;

  const _WeatherArtPainter({
    required this.weatherCode,
    required this.isDay,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final isClear = weatherCode == 0;
    final isFog = weatherCode == 45 || weatherCode == 48;
    final isRain = (weatherCode >= 51 && weatherCode <= 67) ||
        (weatherCode >= 80 && weatherCode <= 82);
    final isSnow = weatherCode >= 71 && weatherCode <= 77;
    final isStorm = weatherCode >= 95;

    if (isClear && isDay) {
      _drawSun(canvas, Offset(w * 0.50, h * 0.50), w * 0.25, w * 0.14);
      return;
    }

    if (isClear && !isDay) {
      _drawMoon(canvas, Offset(w * 0.48, h * 0.52), w * 0.27);
      _drawStar(canvas, Offset(w * 0.78, h * 0.26), w * 0.06);
      _drawStar(canvas, Offset(w * 0.26, h * 0.22), w * 0.045);
      return;
    }

    // Back sun or moon for partly cloudy day / night
    if (!isRain && !isSnow && !isStorm && !isFog) {
      if (isDay) {
        _drawSun(canvas, Offset(w * 0.36, h * 0.38), w * 0.21, w * 0.13);
      } else {
        _drawMoon(canvas, Offset(w * 0.36, h * 0.35), w * 0.20);
        _drawStar(canvas, Offset(w * 0.76, h * 0.18), w * 0.048);
      }
    }

    if (isStorm) {
      _drawCloud(
        canvas,
        Rect.fromLTWH(w * 0.08, h * 0.14, w * 0.84, h * 0.50),
        topColor: const Color(0xFFF1F5F9),
        bottomColor: const Color(0xFF94A3B8),
      );
      final bolt = Path()
        ..moveTo(w * 0.54, h * 0.52)
        ..lineTo(w * 0.40, h * 0.75)
        ..lineTo(w * 0.51, h * 0.75)
        ..lineTo(w * 0.44, h * 0.96)
        ..lineTo(w * 0.65, h * 0.68)
        ..lineTo(w * 0.53, h * 0.68)
        ..close();
      canvas.drawPath(bolt, Paint()..color = const Color(0xFFFACC15));
      return;
    }

    if (isRain) {
      _drawCloud(
        canvas,
        Rect.fromLTWH(w * 0.08, h * 0.12, w * 0.84, h * 0.50),
        topColor: Colors.white,
        bottomColor: const Color(0xFFCBD5E1),
      );
      final dropPaint = Paint()
        ..color = const Color(0xFF7DD3FC)
        ..strokeWidth = w * 0.068
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
          Offset(w * 0.34, h * 0.68), Offset(w * 0.29, h * 0.85), dropPaint);
      canvas.drawLine(
          Offset(w * 0.52, h * 0.72), Offset(w * 0.47, h * 0.90), dropPaint);
      canvas.drawLine(
          Offset(w * 0.70, h * 0.68), Offset(w * 0.65, h * 0.85), dropPaint);
      return;
    }

    if (isSnow) {
      _drawCloud(
        canvas,
        Rect.fromLTWH(w * 0.08, h * 0.12, w * 0.84, h * 0.50),
        topColor: Colors.white,
        bottomColor: const Color(0xFFE0F2FE),
      );
      final flakePaint = Paint()..color = const Color(0xFFE0F2FE);
      canvas.drawCircle(Offset(w * 0.32, h * 0.74), w * 0.055, flakePaint);
      canvas.drawCircle(Offset(w * 0.52, h * 0.84), w * 0.055, flakePaint);
      canvas.drawCircle(Offset(w * 0.70, h * 0.74), w * 0.055, flakePaint);
      return;
    }

    if (isFog) {
      _drawCloud(
        canvas,
        Rect.fromLTWH(w * 0.10, h * 0.12, w * 0.80, h * 0.46),
        topColor: Colors.white.withOpacity(0.95),
        bottomColor: const Color(0xFFDCE2EE),
      );
      final mistPaint = Paint()
        ..color = Colors.white.withOpacity(0.80)
        ..strokeWidth = h * 0.075
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
          Offset(w * 0.16, h * 0.68), Offset(w * 0.84, h * 0.68), mistPaint);
      canvas.drawLine(
          Offset(w * 0.24, h * 0.84), Offset(w * 0.76, h * 0.84), mistPaint);
      return;
    }

    // Plump foreground white cloud matching reference partly-cloudy icon
    _drawCloud(
      canvas,
      Rect.fromLTWH(w * 0.22, h * 0.36, w * 0.74, h * 0.50),
      topColor: Colors.white,
      bottomColor: const Color(0xFFE2E8F0),
    );
  }

  void _drawSun(Canvas canvas, Offset center, double radius, double rayLen) {
    // Soft sun halo glow
    canvas.drawCircle(
      center,
      radius * 1.9,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFDE047).withOpacity(0.32),
            const Color(0xFFFBBF24).withOpacity(0.0),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: radius * 1.9)),
    );

    // 8 crisp rounded golden rays
    final rayPaint = Paint()
      ..color = const Color(0xFFFDE047)
      ..strokeWidth = radius * 0.28
      ..strokeCap = StrokeCap.round;
    for (int i = 0; i < 8; i++) {
      final angle = i * (math.pi / 4);
      final start = Offset(
        center.dx + math.cos(angle) * (radius * 1.28),
        center.dy + math.sin(angle) * (radius * 1.28),
      );
      final end = Offset(
        center.dx + math.cos(angle) * (radius * 1.28 + rayLen),
        center.dy + math.sin(angle) * (radius * 1.28 + rayLen),
      );
      canvas.drawLine(start, end, rayPaint);
    }

    // Radiant golden sun disc
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.25, -0.25),
          radius: 0.9,
          colors: const [
            Color(0xFFFEF08A),
            Color(0xFFFACC15),
            Color(0xFFF59E0B)
          ],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );
  }

  void _drawMoon(Canvas canvas, Offset center, double radius) {
    canvas.saveLayer(
        Rect.fromCircle(center: center, radius: radius * 1.5), Paint());
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFFEF9C3), Color(0xFFFBBF24)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );
    canvas.drawCircle(
      Offset(center.dx + radius * 0.44, center.dy - radius * 0.28),
      radius * 0.86,
      Paint()..blendMode = BlendMode.clear,
    );
    canvas.restore();
  }

  void _drawStar(Canvas canvas, Offset center, double r) {
    final p = Path()
      ..moveTo(center.dx, center.dy - r)
      ..quadraticBezierTo(center.dx, center.dy, center.dx + r, center.dy)
      ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy + r)
      ..quadraticBezierTo(center.dx, center.dy, center.dx - r, center.dy)
      ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy - r)
      ..close();
    canvas.drawPath(p, Paint()..color = const Color(0xFFFEF08A));
  }

  void _drawCloud(
    Canvas canvas,
    Rect rect, {
    required Color topColor,
    required Color bottomColor,
  }) {
    final x = rect.left;
    final y = rect.top;
    final cw = rect.width;
    final ch = rect.height;

    final cloud = Path()
      ..moveTo(x + cw * 0.20, y + ch * 0.96)
      ..lineTo(x + cw * 0.80, y + ch * 0.96)
      // Right puff
      ..arcToPoint(
        Offset(x + cw * 0.78, y + ch * 0.44),
        radius: Radius.circular(ch * 0.28),
        clockwise: false,
      )
      // High center puff
      ..arcToPoint(
        Offset(x + cw * 0.34, y + ch * 0.36),
        radius: Radius.circular(cw * 0.27),
        clockwise: false,
      )
      // Left smaller puff
      ..arcToPoint(
        Offset(x + cw * 0.20, y + ch * 0.96),
        radius: Radius.circular(ch * 0.31),
        clockwise: false,
      )
      ..close();

    // Soft drop shadow beneath cloud
    canvas.drawPath(
      cloud.shift(Offset(0, ch * 0.08)),
      Paint()
        ..color = const Color(0xFF1E1B4B).withOpacity(0.24)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.0),
    );

    canvas.drawPath(
      cloud,
      Paint()
        ..shader = LinearGradient(
          colors: [topColor, bottomColor],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant _WeatherArtPainter oldDelegate) =>
      oldDelegate.weatherCode != weatherCode || oldDelegate.isDay != isDay;
}

/// Full-bleed cloudy/wavy purple hero banner matching the reference screenshot,
/// displaying live weather, date & time, AQI status badge, and personalized greeting.
class SmartDeskCloudyHeroBanner extends StatelessWidget {
  final WeatherSnapshot? weather;
  final String greetingPrefix;
  final String userName;
  final bool hasTodayReminder;
  final bool isDark;
  final VoidCallback onWeatherTap;
  final VoidCallback onDateTimeTap;
  final VoidCallback onAqiTap;
  final VoidCallback onGreetingTap;

  const SmartDeskCloudyHeroBanner({
    super.key,
    required this.weather,
    required this.greetingPrefix,
    required this.userName,
    required this.hasTodayReminder,
    required this.isDark,
    required this.onWeatherTap,
    required this.onDateTimeTap,
    required this.onAqiTap,
    required this.onGreetingTap,
  });

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final w = weather;

    return MediaQuery.withClampedTextScaling(
      minScaleFactor: 0.90,
      maxScaleFactor: 1.05,
      child: SizedBox(
        width: double.infinity,
        height: 118,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // Layered translucent lavender waves + organic royal-purple cloud silhouette
            const Positioned.fill(
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: _CloudyBannerBackground(),
                ),
              ),
            ),
            // Foreground interactive 4-section metrics row centered in safe wave band
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 22, 18, 22),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // 1. Weather icon + temperature + city
                    Flexible(
                      flex: 29,
                      fit: FlexFit.tight,
                      child: InkWell(
                        onTap: onWeatherTap,
                        borderRadius: BorderRadius.circular(12),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                CloudyWeatherIcon(weather: w, size: 36),
                                const SizedBox(width: 5),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      w != null
                                          ? '${w.temperatureC.round()}°C'
                                          : '--°C',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 18.5,
                                        fontWeight: FontWeight.w800,
                                        height: 1.05,
                                        letterSpacing: -0.3,
                                      ),
                                    ),
                                    const SizedBox(height: 2.5),
                                    ConstrainedBox(
                                      constraints:
                                          const BoxConstraints(maxWidth: 68),
                                      child: Text(
                                        w?.city ?? 'Delhi',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: Colors.white.withOpacity(0.92),
                                          fontSize: 10.2,
                                          fontWeight: FontWeight.w500,
                                          height: 1.1,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),

                    _buildDivider(),

                    // 2. Date + Live Time (Tap -> Study Calendar)
                    Flexible(
                      flex: 27,
                      fit: FlexFit.tight,
                      child: InkWell(
                        onTap: onDateTimeTap,
                        borderRadius: BorderRadius.circular(10),
                        child: Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.calendar_today_outlined,
                                      size: 11.5,
                                      color: Colors.white.withOpacity(0.90),
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      DateFormat('MMM d, yyyy').format(now),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 10.3,
                                        fontWeight: FontWeight.w600,
                                        height: 1.15,
                                      ),
                                    ),
                                    if (hasTodayReminder) ...[
                                      const SizedBox(width: 3.5),
                                      Container(
                                        width: 5.5,
                                        height: 5.5,
                                        decoration: const BoxDecoration(
                                          color: Color(0xFFFBBF24),
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 5.5),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.schedule_rounded,
                                      size: 12,
                                      color: Colors.white.withOpacity(0.90),
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      DateFormat('hh:mm a').format(now),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 10.6,
                                        fontWeight: FontWeight.w700,
                                        height: 1.15,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),

                    _buildDivider(),

                    // 3. AQI + Status Pill Badge
                    Flexible(
                      flex: 19,
                      fit: FlexFit.tight,
                      child: InkWell(
                        onTap: onAqiTap,
                        borderRadius: BorderRadius.circular(10),
                        child: Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'AQI',
                                  style: TextStyle(
                                    color: Colors.white.withOpacity(0.90),
                                    fontSize: 10.0,
                                    fontWeight: FontWeight.w600,
                                    height: 1.05,
                                    letterSpacing: 0.4,
                                  ),
                                ),
                                const SizedBox(height: 1),
                                Text(
                                  w != null && w.aqi != null
                                      ? '${w.aqi}'
                                      : '--',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 17.0,
                                    fontWeight: FontWeight.w800,
                                    height: 1.05,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 7, vertical: 2),
                                  decoration: BoxDecoration(
                                    color:
                                        w?.aqiColor ?? const Color(0xFF22C55E),
                                    borderRadius: BorderRadius.circular(10),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(0.16),
                                        blurRadius: 3,
                                        offset: const Offset(0, 1),
                                      ),
                                    ],
                                  ),
                                  child: Text(
                                    w != null && w.aqi != null
                                        ? w.aqiLabel
                                        : '...',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 8.2,
                                      fontWeight: FontWeight.w800,
                                      height: 1.05,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),

                    _buildDivider(),

                    // 4. Greeting + User Name + Wave Emoji
                    Flexible(
                      flex: 25,
                      fit: FlexFit.tight,
                      child: InkWell(
                        onTap: onGreetingTap,
                        borderRadius: BorderRadius.circular(10),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  greetingPrefix,
                                  maxLines: 1,
                                  style: TextStyle(
                                    color: Colors.white.withOpacity(0.90),
                                    fontSize: 10.2,
                                    fontWeight: FontWeight.w500,
                                    height: 1.15,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: Text(
                                      userName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 14.0,
                                        fontWeight: FontWeight.w800,
                                        height: 1.1,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 3),
                                  const Text(
                                    '👋',
                                    style:
                                        TextStyle(fontSize: 14.5, height: 1.05),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDivider() {
    return Container(
      width: 1,
      height: 38,
      margin: const EdgeInsets.symmetric(horizontal: 6),
      color: Colors.white.withOpacity(0.28),
    );
  }
}

class _CloudyBannerBackground extends StatelessWidget {
  const _CloudyBannerBackground();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return CustomPaint(
      painter: _CloudyHeroPainter(isDark: isDark),
    );
  }
}

class _CloudyHeroPainter extends CustomPainter {
  final bool isDark;

  const _CloudyHeroPainter({required this.isDark});

  Path _buildMainCloudPath(Size size) {
    final w = size.width;
    final h = size.height;
    final left = w * 0.022;
    final right = w * 0.978;

    return Path()
      // Left capsule midpoint
      ..moveTo(left, h * 0.50)
      // Smooth rounded upper-left shoulder rising to a sleek high left crest
      ..cubicTo(
        left - w * 0.004,
        h * 0.16,
        w * 0.080,
        h * 0.075,
        w * 0.235,
        h * 0.125,
      )
      // Graceful continuous wave dipping gently across center
      ..cubicTo(
        w * 0.370,
        h * 0.170,
        w * 0.455,
        h * 0.255,
        w * 0.625,
        h * 0.230,
      )
      // Soft right crest before rounding into right end cap
      ..cubicTo(
        w * 0.765,
        h * 0.210,
        w * 0.900,
        h * 0.145,
        right - w * 0.022,
        h * 0.245,
      )
      // Sleek rounded right edge cap
      ..cubicTo(
        right + w * 0.005,
        h * 0.320,
        right + w * 0.005,
        h * 0.690,
        right - w * 0.024,
        h * 0.785,
      )
      // Smooth lower-right double-wave swelling softly beneath AQI & Greeting
      ..cubicTo(
        w * 0.875,
        h * 0.885,
        w * 0.730,
        h * 0.895,
        w * 0.565,
        h * 0.800,
      )
      // Graceful wave curving down beneath weather & date
      ..cubicTo(
        w * 0.415,
        h * 0.715,
        w * 0.265,
        h * 0.935,
        w * 0.110,
        h * 0.880,
      )
      // Smooth rounded lower-left shoulder returning to midpoint
      ..cubicTo(
        left + w * 0.006,
        h * 0.845,
        left - w * 0.004,
        h * 0.660,
        left,
        h * 0.50,
      )
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 1. Broad soft periwinkle halo sweeping behind the entire hero band
    final backWash = Path()
      ..moveTo(0, h * 0.22)
      ..cubicTo(w * 0.14, -h * 0.05, w * 0.38, -h * 0.04, w * 0.56, h * 0.12)
      ..cubicTo(w * 0.74, h * 0.26, w * 0.88, -h * 0.02, w, h * 0.05)
      ..lineTo(w, h * 0.92)
      ..cubicTo(w * 0.82, h * 1.05, w * 0.60, h * 0.84, w * 0.38, h * 0.96)
      ..cubicTo(w * 0.18, h * 1.06, w * 0.06, h * 0.94, 0, h * 0.86)
      ..close();
    canvas.drawPath(
      backWash,
      Paint()
        ..shader = LinearGradient(
          colors: isDark
              ? [
                  const Color(0xFF4C1D95).withOpacity(0.32),
                  const Color(0xFF6D28D9).withOpacity(0.22),
                  const Color(0xFF4F46E5).withOpacity(0.30),
                ]
              : [
                  const Color(0xFFB5A0FE).withOpacity(0.56),
                  const Color(0xFFD9CCFF).withOpacity(0.46),
                  const Color(0xFFAC92FD).withOpacity(0.54),
                ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(Offset.zero & size),
    );

    // 2. Signature glossy lavender silk ribbon arching above left crest & sweeping off right edge
    final backRibbon = Path()
      ..moveTo(0, h * 0.28)
      ..cubicTo(w * 0.16, -h * 0.03, w * 0.44, h * 0.20, w * 0.72, h * 0.06)
      ..cubicTo(w * 0.88, -h * 0.02, w * 0.96, h * 0.10, w, h * 0.18)
      ..lineTo(w, h * 0.82)
      ..cubicTo(w * 0.86, h * 0.98, w * 0.64, h * 0.76, w * 0.42, h * 0.94)
      ..cubicTo(w * 0.20, h * 1.08, w * 0.06, h * 0.88, 0, h * 0.76)
      ..close();
    canvas.drawPath(
      backRibbon,
      Paint()
        ..shader = LinearGradient(
          colors: isDark
              ? [
                  const Color(0xFF5B21B6).withOpacity(0.28),
                  const Color(0xFF7C3AED).withOpacity(0.22),
                  const Color(0xFF6366F1).withOpacity(0.26),
                ]
              : [
                  const Color(0xFF9E84FD).withOpacity(0.50),
                  const Color(0xFFCBB9FE).withOpacity(0.58),
                  const Color(0xFF936DFB).withOpacity(0.48),
                ],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ).createShader(Offset.zero & size),
    );

    // Extra delicate upper-right silky translucent lip peeking behind right crest
    final upperAccent = Path()
      ..moveTo(w * 0.56, h * 0.20)
      ..cubicTo(w * 0.72, h * 0.00, w * 0.88, h * 0.04, w, h * 0.14)
      ..lineTo(w, h * 0.36)
      ..cubicTo(w * 0.86, h * 0.22, w * 0.70, h * 0.26, w * 0.56, h * 0.20)
      ..close();
    canvas.drawPath(
      upperAccent,
      Paint()
        ..color = (isDark ? const Color(0xFF7C3AED) : const Color(0xFFE9E0FF))
            .withOpacity(isDark ? 0.18 : 0.60),
    );

    // 3. Soft purple ambient elevation shadow beneath the floating silk banner
    final cloudPath = _buildMainCloudPath(size);
    canvas.drawPath(
      cloudPath.shift(const Offset(0, 5)),
      Paint()
        ..color = (isDark ? Colors.black : const Color(0xFF4320C8))
            .withOpacity(isDark ? 0.42 : 0.24)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
    );

    // 4. Target cobalt-indigo -> royal blue-violet -> vivid orchid-violet silky gradient
    final bodyPaint = Paint()
      ..shader = const LinearGradient(
        colors: [
          Color(0xFF26249E),
          Color(0xFF3729CF),
          Color(0xFF4E2FE3),
          Color(0xFF6F32F2),
          Color(0xFF7C3AED),
        ],
        stops: [0.0, 0.24, 0.50, 0.78, 1.0],
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
      ).createShader(Offset.zero & size);
    canvas.drawPath(cloudPath, bodyPaint);

    // 5. Smooth glossy overlapping silk wave sheets inside banner (no dots / harsh dark pockets)
    canvas.save();
    canvas.clipPath(cloudPath);

    // Soft cool sky-blue luminous glow behind weather icon on the left
    canvas.drawCircle(
      Offset(w * 0.13, h * 0.48),
      w * 0.20,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFF60A5FA).withOpacity(0.28),
            const Color(0xFF818CF8).withOpacity(0.10),
            Colors.transparent,
          ],
          stops: const [0.0, 0.48, 1.0],
        ).createShader(Rect.fromCircle(
            center: Offset(w * 0.13, h * 0.48), radius: w * 0.20)),
    );

    // Silky luminous lavender-blue wave sweeping across top-left & center
    final innerTopWave = Path()
      ..moveTo(0, 0)
      ..lineTo(w * 0.62, 0)
      ..cubicTo(w * 0.46, h * 0.36, w * 0.26, h * 0.16, w * 0.08, h * 0.42)
      ..lineTo(0, h * 0.48)
      ..close();
    canvas.drawPath(
      innerTopWave,
      Paint()
        ..shader = LinearGradient(
          colors: [
            const Color(0xFF818CF8).withOpacity(0.32),
            const Color(0xFFA78BFA).withOpacity(0.14),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(Offset.zero & size),
    );

    // Bright translucent orchid silk crest across upper-right
    final innerTopRight = Path()
      ..moveTo(w * 0.48, h * 0.16)
      ..cubicTo(w * 0.66, h * 0.42, w * 0.84, h * 0.08, w, h * 0.30)
      ..lineTo(w, 0)
      ..lineTo(w * 0.48, 0)
      ..close();
    canvas.drawPath(
      innerTopRight,
      Paint()
        ..shader = LinearGradient(
          colors: [
            const Color(0xFFC4B5FD).withOpacity(0.24),
            const Color(0xFFE9D5FF).withOpacity(0.20),
          ],
          begin: Alignment.topCenter,
          end: Alignment.bottomRight,
        ).createShader(Offset.zero & size),
    );

    // Gentle cobalt-violet silk wave along the bottom contour (airy, never black)
    final innerBottomWave = Path()
      ..moveTo(0, h * 0.66)
      ..cubicTo(w * 0.20, h * 0.50, w * 0.40, h * 0.78, w * 0.62, h * 0.58)
      ..cubicTo(w * 0.78, h * 0.44, w * 0.90, h * 0.66, w, h * 0.52)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      innerBottomWave,
      Paint()
        ..shader = LinearGradient(
          colors: [
            const Color(0xFF231B96).withOpacity(0.28),
            const Color(0xFF3B24C9).withOpacity(0.20),
            const Color(0xFF5B2AE0).withOpacity(0.22),
          ],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ).createShader(Offset.zero & size),
    );

    // Sweeping silky highlight ribbon gliding cleanly from lower-center to right edge
    final silkSweep = Path()
      ..moveTo(w * 0.26, h * 1.02)
      ..cubicTo(w * 0.48, h * 0.64, w * 0.72, h * 0.80, w * 1.02, h * 0.40)
      ..lineTo(w * 1.02, h * 1.02)
      ..close();
    canvas.drawPath(
      silkSweep,
      Paint()
        ..shader = LinearGradient(
          colors: [
            const Color(0xFFD8B4FE).withOpacity(0.08),
            const Color(0xFFC4B5FD).withOpacity(0.26),
            const Color(0xFFE9D5FF).withOpacity(0.28),
          ],
          begin: Alignment.bottomLeft,
          end: Alignment.topRight,
        ).createShader(Offset.zero & size),
    );

    // Subtle secondary translucent silk sheen ribbon on right flank
    final silkSheen = Path()
      ..moveTo(w * 0.60, h * 1.02)
      ..cubicTo(w * 0.74, h * 0.70, w * 0.88, h * 0.66, w * 1.02, h * 0.58)
      ..lineTo(w * 1.02, h * 1.02)
      ..close();
    canvas.drawPath(
      silkSheen,
      Paint()..color = const Color(0xFFE0D4FF).withOpacity(0.20),
    );

    canvas.restore();

    // 6. Crisp glossy rim highlight tracing the silk wave silhouette
    canvas.drawPath(
      cloudPath,
      Paint()
        ..shader = LinearGradient(
          colors: [
            Colors.white.withOpacity(0.38),
            Colors.white.withOpacity(0.14),
            Colors.white.withOpacity(0.34),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(Offset.zero & size)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
  }

  @override
  bool shouldRepaint(covariant _CloudyHeroPainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}
