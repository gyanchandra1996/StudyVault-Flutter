import 'package:flutter/material.dart';

/// Unified SmartDesk design tokens & surfaces matching the Home reference
/// across every screen, card, dialog, and bottom sheet.
class AppDesign {
  AppDesign._();

  // Brand & Surface Colors (Exact Reference Palette)
  static const Color primary = Color(0xFF5B3DF5);
  static const Color primaryDeep = Color(0xFF3E24D0);
  static const Color primaryMid = Color(0xFF6D28D9);
  static const Color primaryLight = Color(0xFF8B5CF6);
  static const Color primarySoft = Color(0xFFEDE9FE);

  static const Color scaffoldLight = Color(0xFFF6F5FF);
  static const Color scaffoldDark = Color(0xFF0F172A);
  static const Color cardDark = Color(0xFF1E293B);
  static const Color innerTintLight = Color(0xFFF7F6FC);
  static const Color borderLight = Color(0xFFECEAF8);
  static const Color textPrimaryLight = Color(0xFF1E293B);
  static const Color textSecondary = Color(0xFF64748B);

  // Gradients matching the Hero Banner, Nav Pill, and CTAs
  static const List<Color> heroGradient = [
    Color(0xFF2E1E8E),
    Color(0xFF4F46E5),
    Color(0xFF6D28D9),
    Color(0xFF7C3AED),
  ];

  static const List<Color> primaryGradient = [
    Color(0xFF5B3DF5),
    Color(0xFF7C3AED),
  ];

  // Pastel Feature Card Palette (Matches Reference Screenshot)
  static const Color purpleBg = Color(0xFFF3EFFF);
  static const Color purpleBgEnd = Color(0xFFE9E0FF);
  static const Color greenBg = Color(0xFFE7FBEF);
  static const Color greenBgEnd = Color(0xFFD2F7E2);
  static const Color greenAccent = Color(0xFF059669);
  static const Color greenVivid = Color(0xFF10B981);
  static const Color orangeBg = Color(0xFFFFF2E5);
  static const Color orangeBgEnd = Color(0xFFFFE5CC);
  static const Color orangeAccent = Color(0xFFEA580C);
  static const Color amberAccent = Color(0xFFF59E0B);
  static const Color blueBg = Color(0xFFE9F2FF);
  static const Color blueBgEnd = Color(0xFFD8E9FF);
  static const Color blueAccent = Color(0xFF2563EB);
  static const Color roseBg = Color(0xFFFEE2E2);
  static const Color roseAccent = Color(0xFFDC2626);

  // Radii
  static const double cardRadius = 18.0;
  static const double innerRadius = 14.0;
  static const double tileRadius = 16.0;
  static const double badgeRadius = 12.0;

  // Typography (Matched to Home screen scale across the entire app)
  static TextStyle appTitle(bool isDark) => TextStyle(
        fontSize: 16.5,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.1,
        color: isDark ? Colors.white : textPrimaryLight,
      );

  static const TextStyle appSubtitle = TextStyle(
    fontSize: 8.2,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.85,
    color: textSecondary,
  );

  static TextStyle sectionTitle(bool isDark) => TextStyle(
        fontSize: 13.2,
        fontWeight: FontWeight.w700,
        color: isDark ? Colors.white : textPrimaryLight,
      );

  static TextStyle cardTitle(bool isDark) => TextStyle(
        fontSize: 12.0,
        fontWeight: FontWeight.w700,
        color: isDark ? Colors.white : textPrimaryLight,
      );

  static const TextStyle cardSubtitle = TextStyle(
    fontSize: 9.5,
    fontWeight: FontWeight.w500,
    color: textSecondary,
  );

  static const TextStyle seeAllStyle = TextStyle(
    fontSize: 10.5,
    fontWeight: FontWeight.w600,
    color: primary,
  );

  // Standard Card Decoration
  static BoxDecoration cardDecoration(bool isDark,
          {double radius = cardRadius}) =>
      BoxDecoration(
        color: isDark ? cardDark : Colors.white,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: isDark ? Colors.white.withOpacity(0.08) : borderLight,
          width: 0.9,
        ),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? Colors.black.withOpacity(0.22)
                : primary.withOpacity(0.055),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      );

  static BoxDecoration innerBoxDecoration(bool isDark,
          {double radius = innerRadius}) =>
      BoxDecoration(
        color: isDark ? scaffoldDark : innerTintLight,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color:
              isDark ? Colors.white.withOpacity(0.06) : const Color(0xFFEAE7FA),
          width: 0.9,
        ),
      );

  static BoxDecoration pastelGradientDecoration({
    required bool isDark,
    required Color startColor,
    required Color endColor,
    required Color accentColor,
    double radius = tileRadius,
  }) =>
      BoxDecoration(
        gradient: isDark
            ? null
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [startColor, endColor],
              ),
        color: isDark ? cardDark : null,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: isDark
              ? accentColor.withOpacity(0.25)
              : accentColor.withOpacity(0.14),
          width: 0.9,
        ),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? Colors.black.withOpacity(0.18)
                : accentColor.withOpacity(0.07),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      );
}

/// Soft ambient lavender wave backdrop used across SmartDesk screens.
/// Keeps dark/sepia/custom theme scaffolds clean when non-default themes are chosen.
class SmartDeskBackdrop extends StatelessWidget {
  final Widget child;
  final bool? forceDark;

  const SmartDeskBackdrop({
    super.key,
    required this.child,
    this.forceDark,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = forceDark ?? (theme.brightness == Brightness.dark);
    final scaffoldBg = theme.scaffoldBackgroundColor;

    // Preserve explicit non-default theme styles (sepia/nordic/forest/amoled/twilight)
    final isDefaultLight = !isDark &&
        (scaffoldBg == AppDesign.scaffoldLight ||
            scaffoldBg == const Color(0xFFF3F1FF) ||
            scaffoldBg == const Color(0xFFF5F3FF) ||
            scaffoldBg == const Color(0xFFFAFAFA));
    final isDefaultDark = isDark && scaffoldBg == AppDesign.scaffoldDark;

    if (!isDefaultLight && !isDefaultDark) {
      return Container(color: scaffoldBg, child: child);
    }

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isDark
              ? const [Color(0xFF0F172A), Color(0xFF141C33), Color(0xFF0F172A)]
              : const [Color(0xFFE7E0FF), Color(0xFFF2EDFF), Color(0xFFFAF8FF)],
        ),
      ),
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _SmartDeskAmbientWavesPainter(isDark: isDark),
                ),
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

class _SmartDeskAmbientWavesPainter extends CustomPainter {
  final bool isDark;
  const _SmartDeskAmbientWavesPainter({required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final topWave = Paint()
      ..color = (isDark ? AppDesign.primary : const Color(0xFFC4B5FD))
          .withOpacity(isDark ? 0.14 : 0.28)
      ..style = PaintingStyle.fill;

    final topPath = Path()
      ..moveTo(w * 0.42, 0)
      ..lineTo(w, 0)
      ..lineTo(w, h * 0.24)
      ..cubicTo(w * 0.84, h * 0.22, w * 0.72, h * 0.12, w * 0.56, h * 0.08)
      ..quadraticBezierTo(w * 0.46, h * 0.05, w * 0.42, 0)
      ..close();
    canvas.drawPath(topPath, topWave);

    final midWave = Paint()
      ..color = (isDark ? AppDesign.primaryLight : const Color(0xFFDDD6FE))
          .withOpacity(isDark ? 0.09 : 0.34)
      ..style = PaintingStyle.fill;

    final midPath = Path()
      ..moveTo(0, h * 0.28)
      ..quadraticBezierTo(w * 0.18, h * 0.35, w * 0.12, h * 0.47)
      ..quadraticBezierTo(w * 0.07, h * 0.56, 0, h * 0.62)
      ..close();
    canvas.drawPath(midPath, midWave);

    final bottomLeft = Paint()
      ..color = (isDark ? AppDesign.primary : const Color(0xFFC4B5FD))
          .withOpacity(isDark ? 0.12 : 0.28)
      ..style = PaintingStyle.fill;

    final blPath = Path()
      ..moveTo(0, h * 0.84)
      ..quadraticBezierTo(w * 0.18, h * 0.87, w * 0.36, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(blPath, bottomLeft);

    final bottomRight = Paint()
      ..color = (isDark ? AppDesign.primaryLight : const Color(0xFFD8CCFF))
          .withOpacity(isDark ? 0.10 : 0.32)
      ..style = PaintingStyle.fill;

    final brPath = Path()
      ..moveTo(w, h * 0.79)
      ..quadraticBezierTo(w * 0.82, h * 0.86, w * 0.68, h)
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(brPath, bottomRight);
  }

  @override
  bool shouldRepaint(covariant _SmartDeskAmbientWavesPainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}

/// Flowing organic violet wave overlays for hero banners matching the Home reference.
class SmartDeskHeroWavesPainter extends CustomPainter {
  final bool withSkyline;
  const SmartDeskHeroWavesPainter({this.withSkyline = true});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final softWave1 = Paint()
      ..color = Colors.white.withOpacity(0.09)
      ..style = PaintingStyle.fill;

    final wave1 = Path()
      ..moveTo(0, h * 0.52)
      ..cubicTo(w * 0.22, h * 0.18, w * 0.44, h * 0.88, w * 0.72, h * 0.42)
      ..quadraticBezierTo(w * 0.88, h * 0.18, w, h * 0.36)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(wave1, softWave1);

    final softWave2 = Paint()
      ..color = const Color(0xFFA78BFA).withOpacity(0.18)
      ..style = PaintingStyle.fill;

    final wave2 = Path()
      ..moveTo(0, 0)
      ..lineTo(w * 0.48, 0)
      ..quadraticBezierTo(w * 0.30, h * 0.34, 0, h * 0.42)
      ..close();
    canvas.drawPath(wave2, softWave2);

    if (withSkyline) {
      final monumentPaint = Paint()
        ..color = Colors.white.withOpacity(0.11)
        ..style = PaintingStyle.fill;

      const double monumentW = 46;
      final double left = w - monumentW - 10;

      final path = Path()
        ..moveTo(left, h)
        ..lineTo(left + 4, h * 0.25)
        ..lineTo(left + 10, h * 0.16)
        ..lineTo(left + monumentW - 10, h * 0.16)
        ..lineTo(left + monumentW - 4, h * 0.25)
        ..lineTo(left + monumentW, h)
        ..lineTo(left + monumentW * 0.68, h)
        ..lineTo(left + monumentW * 0.68, h * 0.58)
        ..arcToPoint(
          Offset(left + monumentW * 0.32, h * 0.58),
          radius: const Radius.circular(10),
          clockwise: false,
        )
        ..lineTo(left + monumentW * 0.32, h)
        ..close();

      canvas.drawPath(path, monumentPaint);
    }
  }

  @override
  bool shouldRepaint(covariant SmartDeskHeroWavesPainter oldDelegate) =>
      oldDelegate.withSkyline != withSkyline;
}
