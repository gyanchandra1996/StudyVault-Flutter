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
  static const Color scaffoldDark = Color(0xFF0C1222);
  static const Color cardDark = Color(0xFF1A243C);
  static const Color borderDark = Color(0xFF33415F);
  static const Color primaryTextDark = Color(0xFFC4B5FD);
  static const Color innerTintLight = Color(0xFFF7F6FC);
  static const Color borderLight = Color(0xFFECEAF8);
  static const Color textPrimaryLight = Color(0xFF1E293B);
  static const Color textSecondary = Color(0xFF64748B);
  static const Color textSecondaryDark = Color(0xFFCBD5E1);

  static Color accentFor(bool isDark) => isDark ? primaryTextDark : primary;
  static Color subtitleColor(bool isDark) =>
      isDark ? textSecondaryDark : textSecondary;
  static Color brightenForDark(Color c, bool isDark, [double amount = 0.38]) =>
      isDark ? (Color.lerp(c, Colors.white, amount) ?? c) : c;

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

  static TextStyle cardSubtitleStyle(bool isDark) => TextStyle(
        fontSize: 9.5,
        fontWeight: FontWeight.w500,
        color: subtitleColor(isDark),
      );

  static const TextStyle seeAllStyle = TextStyle(
    fontSize: 10.5,
    fontWeight: FontWeight.w600,
    color: primary,
  );

  static TextStyle seeAllStyleFor(bool isDark) => TextStyle(
        fontSize: 10.5,
        fontWeight: FontWeight.w700,
        color: accentFor(isDark),
      );

  // Standard Card Decoration
  static BoxDecoration cardDecoration(bool isDark,
          {double radius = cardRadius}) =>
      BoxDecoration(
        color: isDark ? cardDark : Colors.white,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: isDark ? borderDark : borderLight,
          width: isDark ? 1.0 : 0.9,
        ),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? Colors.black.withOpacity(0.32)
                : primary.withOpacity(0.055),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      );

  static BoxDecoration innerBoxDecoration(bool isDark,
          {double radius = innerRadius}) =>
      BoxDecoration(
        color: isDark ? const Color(0xFF111A30) : innerTintLight,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: isDark ? const Color(0xFF2D3A58) : const Color(0xFFEAE7FA),
          width: 0.95,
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
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [
                  Color.lerp(cardDark, accentColor, 0.18) ?? cardDark,
                  cardDark,
                ]
              : [startColor, endColor],
        ),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: isDark
              ? brightenForDark(accentColor, true, 0.25).withOpacity(0.42)
              : accentColor.withOpacity(0.14),
          width: isDark ? 1.0 : 0.9,
        ),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? Colors.black.withOpacity(0.24)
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
              ? const [Color(0xFF0C1222), Color(0xFF131B35), Color(0xFF0C1222)]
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

    // 1. Lush top-right lavender cloud wave behind status bar & header pills
    final topRightPath = Path()
      ..moveTo(w * 0.26, 0)
      ..lineTo(w, 0)
      ..lineTo(w, h * 0.24)
      ..cubicTo(w * 0.82, h * 0.20, w * 0.68, h * 0.10, w * 0.48, h * 0.06)
      ..quadraticBezierTo(w * 0.34, h * 0.03, w * 0.26, 0)
      ..close();
    canvas.drawPath(
      topRightPath,
      Paint()
        ..shader = LinearGradient(
          colors: isDark
              ? [
                  AppDesign.primary.withOpacity(0.18),
                  AppDesign.primaryLight.withOpacity(0.10),
                ]
              : [
                  const Color(0xFFBCA8FE).withOpacity(0.46),
                  const Color(0xFFDAD0FF).withOpacity(0.34),
                ],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ).createShader(Offset.zero & size),
    );

    // Subtle upper-left translucent crest wave peeking behind menu/logo
    final topLeftPath = Path()
      ..moveTo(0, 0)
      ..lineTo(w * 0.34, 0)
      ..cubicTo(w * 0.22, h * 0.05, w * 0.10, h * 0.09, 0, h * 0.14)
      ..close();
    canvas.drawPath(
      topLeftPath,
      Paint()
        ..color = (isDark ? AppDesign.primaryLight : const Color(0xFFD6C8FF))
            .withOpacity(isDark ? 0.10 : 0.42),
    );

    // 2. Flowing mid-left multi-layered lavender silk ribbon along card margin
    final leftRibbon = Path()
      ..moveTo(0, h * 0.18)
      ..cubicTo(w * 0.14, h * 0.26, w * 0.20, h * 0.40, w * 0.10, h * 0.54)
      ..cubicTo(w * 0.04, h * 0.62, w * 0.14, h * 0.72, 0, h * 0.80)
      ..close();
    canvas.drawPath(
      leftRibbon,
      Paint()
        ..shader = LinearGradient(
          colors: isDark
              ? [
                  AppDesign.primary.withOpacity(0.14),
                  AppDesign.primaryLight.withOpacity(0.08),
                ]
              : [
                  const Color(0xFFCBB9FE).withOpacity(0.48),
                  const Color(0xFFDFD5FF).withOpacity(0.40),
                ],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(Offset.zero & size),
    );

    // 3. Flowing mid-right violet silk wave flanking cards top-to-bottom
    final rightRibbon = Path()
      ..moveTo(w, h * 0.28)
      ..cubicTo(w * 0.84, h * 0.34, w * 0.80, h * 0.48, w * 0.90, h * 0.60)
      ..cubicTo(w * 0.96, h * 0.68, w * 0.84, h * 0.76, w, h * 0.84)
      ..close();
    canvas.drawPath(
      rightRibbon,
      Paint()
        ..shader = LinearGradient(
          colors: isDark
              ? [
                  AppDesign.primaryLight.withOpacity(0.12),
                  AppDesign.primary.withOpacity(0.14),
                ]
              : [
                  const Color(0xFFC2AEFE).withOpacity(0.44),
                  const Color(0xFFE3DAFF).withOpacity(0.38),
                ],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ).createShader(Offset.zero & size),
    );

    // 4. Prominent bottom sweeping multi-layered lavender-violet silk swirls
    final bottomBack = Path()
      ..moveTo(0, h * 0.80)
      ..cubicTo(w * 0.24, h * 0.76, w * 0.44, h * 0.92, w * 0.70, h * 0.82)
      ..cubicTo(w * 0.84, h * 0.76, w * 0.94, h * 0.80, w, h * 0.76)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      bottomBack,
      Paint()
        ..shader = LinearGradient(
          colors: isDark
              ? [
                  AppDesign.primary.withOpacity(0.18),
                  AppDesign.primaryMid.withOpacity(0.12),
                  AppDesign.primaryLight.withOpacity(0.18),
                ]
              : [
                  const Color(0xFFB59EFE).withOpacity(0.48),
                  const Color(0xFFD9CCFF).withOpacity(0.52),
                  const Color(0xFFA78BFA).withOpacity(0.46),
                ],
          begin: Alignment.bottomLeft,
          end: Alignment.topRight,
        ).createShader(Offset.zero & size),
    );

    final bottomFront = Path()
      ..moveTo(0, h * 0.88)
      ..cubicTo(w * 0.22, h * 0.94, w * 0.46, h * 0.82, w * 0.72, h * 0.90)
      ..cubicTo(w * 0.86, h * 0.94, w * 0.95, h * 0.86, w, h * 0.84)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      bottomFront,
      Paint()
        ..color = (isDark ? const Color(0xFF4F46E5) : const Color(0xFF9F84FD))
            .withOpacity(isDark ? 0.14 : 0.34),
    );

    // Subtle crisp glossy silk highlight curve across lower band
    final highlightStroke = Path()
      ..moveTo(0, h * 0.86)
      ..cubicTo(w * 0.28, h * 0.92, w * 0.56, h * 0.78, w, h * 0.84);
    canvas.drawPath(
      highlightStroke,
      Paint()
        ..color = Colors.white.withOpacity(isDark ? 0.08 : 0.46)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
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
