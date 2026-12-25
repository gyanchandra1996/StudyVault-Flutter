import 'package:flutter/material.dart';
import '../theme/app_design.dart';

/// Unified SmartDesk pastel gradient action card matching the Home
/// "Instant Study Actions" 3x3 design across screens.
class SmartActionCard extends StatelessWidget {
  final IconData icon;
  final Color bgColor;
  final Color iconColor;
  final String title;
  final String? subtitle;
  final bool isDark;
  final bool isLocked;
  final Widget? customIconWidget;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final EdgeInsetsGeometry padding;

  const SmartActionCard({
    super.key,
    required this.icon,
    required this.bgColor,
    required this.iconColor,
    required this.title,
    this.subtitle,
    required this.isDark,
    this.isLocked = false,
    this.customIconWidget,
    this.onTap,
    this.onLongPress,
    this.padding = const EdgeInsets.symmetric(horizontal: 6, vertical: 9),
  });

  @override
  Widget build(BuildContext context) {
    final brightIcon = AppDesign.brightenForDark(iconColor, isDark, 0.36);
    final lightEnd = Color.lerp(bgColor, iconColor, 0.08) ?? bgColor;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(AppDesign.innerRadius),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            gradient: isDark
                ? LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color.lerp(const Color(0xFF141D33), iconColor, 0.22) ??
                          const Color(0xFF141D33),
                      const Color(0xFF111A30),
                    ],
                  )
                : LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [bgColor, lightEnd],
                  ),
            borderRadius: BorderRadius.circular(AppDesign.innerRadius),
            border: Border.all(
              color: isDark
                  ? brightIcon.withOpacity(0.38)
                  : iconColor.withOpacity(0.15),
              width: isDark ? 1.0 : 0.85,
            ),
            boxShadow: isDark
                ? null
                : [
                    BoxShadow(
                      color: iconColor.withOpacity(0.06),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  customIconWidget ??
                      Container(
                        width: 31,
                        height: 31,
                        decoration: BoxDecoration(
                          color: iconColor.withOpacity(isDark ? 0.24 : 0.16),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isDark
                                ? brightIcon.withOpacity(0.24)
                                : Colors.white.withOpacity(0.75),
                            width: 1.0,
                          ),
                        ),
                        child: Icon(icon, color: brightIcon, size: 16.5),
                      ),
                  if (isLocked)
                    Positioned(
                      right: -3,
                      bottom: -2,
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          color: AppDesign.primary,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 1),
                        ),
                        child: const Icon(Icons.lock_rounded,
                            size: 7.5, color: Colors.white),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 5.5),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  title,
                  maxLines: 1,
                  textAlign: TextAlign.center,
                  style: AppDesign.cardTitle(isDark).copyWith(fontSize: 11.0),
                ),
              ),
              if (subtitle != null && subtitle!.isNotEmpty) ...[
                const SizedBox(height: 1.5),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    subtitle!,
                    maxLines: 1,
                    textAlign: TextAlign.center,
                    style: AppDesign.cardSubtitleStyle(isDark)
                        .copyWith(fontSize: 9.0),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Computes a soft pastel background color derived from any accent color.
Color pastelTintFor(Color accent) {
  return Color.lerp(Colors.white, accent, 0.10) ?? const Color(0xFFF3EFFF);
}
