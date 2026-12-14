import 'package:flutter/material.dart';

/// Unified SmartDesk design tokens matching the crisp, compact Home reference.
class AppDesign {
  AppDesign._();

  // Brand & Surface Colors
  static const Color primary = Color(0xFF5B3DF5);
  static const Color primaryLight = Color(0xFF7C5DFA);
  static const Color primarySoft = Color(0xFFEDE9FE);
  static const Color scaffoldLight = Color(0xFFF6F5FF);
  static const Color scaffoldDark = Color(0xFF0F172A);
  static const Color cardDark = Color(0xFF1E293B);
  static const Color innerTintLight = Color(0xFFF7F6FC);
  static const Color borderLight = Color(0xFFECEAF8);
  static const Color textPrimaryLight = Color(0xFF1E293B);
  static const Color textSecondary = Color(0xFF64748B);

  // Pastel Feature Card Palette (Matches Image 1)
  static const Color purpleBg = Color(0xFFF3EFFF);
  static const Color greenBg = Color(0xFFE8FBF0);
  static const Color greenAccent = Color(0xFF059669);
  static const Color orangeBg = Color(0xFFFFF2E6);
  static const Color orangeAccent = Color(0xFFEA580C);
  static const Color blueBg = Color(0xFFEAF2FF);
  static const Color blueAccent = Color(0xFF2563EB);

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
  static BoxDecoration cardDecoration(bool isDark, {double radius = cardRadius}) => BoxDecoration(
        color: isDark ? cardDark : Colors.white,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: isDark ? Colors.white.withOpacity(0.08) : borderLight,
          width: 0.9,
        ),
        boxShadow: [
          BoxShadow(
            color: isDark ? Colors.black.withOpacity(0.22) : primary.withOpacity(0.045),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      );

  static BoxDecoration innerBoxDecoration(bool isDark, {double radius = innerRadius}) => BoxDecoration(
        color: isDark ? scaffoldDark : innerTintLight,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: isDark ? Colors.white.withOpacity(0.06) : const Color(0xFFEAE7FA),
          width: 0.9,
        ),
      );
}
