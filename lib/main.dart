import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'l10n/app_localizations.dart';
import 'providers/settings_provider.dart';
import 'providers/study_provider.dart';
import 'providers/pomodoro_provider.dart';
import 'screens/main_screen.dart';
import 'theme/app_design.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const StudyVaultApp());
}

final TextTheme _cachedDevanagariTextTheme =
    GoogleFonts.notoSansDevanagariTextTheme();
final Map<String, ThemeData> _cachedThemes = {};

/// Lightweight fade + subtle slide page transition that avoids Android
/// ZoomPageTransitionsBuilder snapshotting and back-navigation flicker.
class _SmoothSlideFadeTransitionsBuilder extends PageTransitionsBuilder {
  const _SmoothSlideFadeTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (route.isFirst) return child;
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0.05, 0.0),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    );
  }
}

const PageTransitionsTheme _smoothPageTransitionsTheme = PageTransitionsTheme(
  builders: {
    TargetPlatform.android: _SmoothSlideFadeTransitionsBuilder(),
    TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
    TargetPlatform.windows: _SmoothSlideFadeTransitionsBuilder(),
    TargetPlatform.linux: _SmoothSlideFadeTransitionsBuilder(),
    TargetPlatform.macOS: _SmoothSlideFadeTransitionsBuilder(),
  },
);

class _SmoothScrollBehavior extends MaterialScrollBehavior {
  const _SmoothScrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    return const BouncingScrollPhysics();
  }
}

class StudyVaultApp extends StatelessWidget {
  const StudyVaultApp({super.key});

  ThemeData _buildTheme(String themeStyle, String accentName, Color accent) {
    final cacheKey = '${themeStyle}_$accentName';
    final cached = _cachedThemes[cacheKey];
    if (cached != null) return cached;

    final base = _cachedDevanagariTextTheme;
    final TextTheme textTheme = base.copyWith(
      headlineLarge: base.headlineLarge
          ?.copyWith(fontSize: 18.0, fontWeight: FontWeight.w800),
      headlineMedium: base.headlineMedium
          ?.copyWith(fontSize: 16.5, fontWeight: FontWeight.w800),
      headlineSmall: base.headlineSmall
          ?.copyWith(fontSize: 15.0, fontWeight: FontWeight.w700),
      titleLarge: base.titleLarge
          ?.copyWith(fontSize: 16.5, fontWeight: FontWeight.w800),
      titleMedium: base.titleMedium
          ?.copyWith(fontSize: 13.2, fontWeight: FontWeight.w700),
      titleSmall: base.titleSmall
          ?.copyWith(fontSize: 12.0, fontWeight: FontWeight.w700),
      bodyLarge: base.bodyLarge?.copyWith(fontSize: 12.5),
      bodyMedium: base.bodyMedium?.copyWith(fontSize: 12.0),
      bodySmall: base.bodySmall?.copyWith(fontSize: 9.5),
      labelLarge: base.labelLarge
          ?.copyWith(fontSize: 12.0, fontWeight: FontWeight.w600),
      labelMedium: base.labelMedium
          ?.copyWith(fontSize: 10.5, fontWeight: FontWeight.w600),
      labelSmall:
          base.labelSmall?.copyWith(fontSize: 9.5, fontWeight: FontWeight.w600),
    );

    ThemeData makeTheme({
      required Brightness brightness,
      required Color scaffoldBg,
      required Color appBarBg,
      required Color cardBg,
      required Color borderColor,
      required Color textColor,
      double appBarElevation = 0.0,
      double navOpacity = 0.2,
    }) {
      final isDark = brightness == Brightness.dark;
      final baseScheme = ColorScheme.fromSeed(
        seedColor: accent,
        brightness: brightness,
      );
      final colorScheme = baseScheme.copyWith(
        primary: accent,
        secondary: AppDesign.primaryLight,
        surface: cardBg,
        onPrimary: Colors.white,
        outline: borderColor,
        outlineVariant: borderColor,
      );

      return ThemeData(
        useMaterial3: true,
        brightness: brightness,
        colorScheme: colorScheme,
        scaffoldBackgroundColor: scaffoldBg,
        pageTransitionsTheme: _smoothPageTransitionsTheme,
        textTheme: textTheme.apply(
          bodyColor: textColor,
          displayColor: textColor,
        ),
        appBarTheme: AppBarTheme(
          backgroundColor: appBarBg,
          foregroundColor: textColor,
          elevation: appBarElevation,
          surfaceTintColor: Colors.transparent,
          iconTheme: IconThemeData(
              color: isDark ? textColor : AppDesign.textPrimaryLight),
          titleTextStyle: (textTheme.titleLarge ?? const TextStyle()).copyWith(
            fontSize: 16.5,
            fontWeight: FontWeight.w800,
            color: textColor,
          ),
        ),
        listTileTheme: ListTileThemeData(
          iconColor: accent,
          titleTextStyle: (textTheme.titleSmall ?? const TextStyle()).copyWith(
            fontSize: 12.2,
            fontWeight: FontWeight.w600,
            color: textColor,
          ),
          subtitleTextStyle:
              (textTheme.bodySmall ?? const TextStyle()).copyWith(
            fontSize: 9.8,
            color: textColor.withOpacity(isDark ? 0.82 : 0.65),
          ),
        ),
        tabBarTheme: TabBarTheme(
          indicatorColor: accent,
          labelColor: accent,
          unselectedLabelColor: textColor.withOpacity(0.62),
          labelStyle: (textTheme.titleSmall ?? const TextStyle()).copyWith(
            fontSize: 12.0,
            fontWeight: FontWeight.w700,
          ),
          unselectedLabelStyle:
              (textTheme.bodyMedium ?? const TextStyle()).copyWith(
            fontSize: 12.0,
            fontWeight: FontWeight.w500,
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: accent,
            foregroundColor: Colors.white,
            elevation: 0,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            textStyle:
                const TextStyle(fontSize: 11.8, fontWeight: FontWeight.w700),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: accent,
            foregroundColor: Colors.white,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            textStyle:
                const TextStyle(fontSize: 11.8, fontWeight: FontWeight.w700),
          ),
        ),
        segmentedButtonTheme: SegmentedButtonThemeData(
          style: ButtonStyle(
            backgroundColor: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.selected)
                  ? accent.withOpacity(0.18)
                  : cardBg,
            ),
            foregroundColor: WidgetStateProperty.resolveWith(
              (states) =>
                  states.contains(WidgetState.selected) ? accent : textColor,
            ),
            side: WidgetStateProperty.all(BorderSide(color: borderColor)),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: accent,
            textStyle:
                const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: accent,
            side: BorderSide(color: accent.withOpacity(0.38)),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            textStyle:
                const TextStyle(fontSize: 11.8, fontWeight: FontWeight.w600),
          ),
        ),
        floatingActionButtonTheme: FloatingActionButtonThemeData(
          backgroundColor: accent,
          foregroundColor: Colors.white,
          elevation: 4,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        ),
        switchTheme: SwitchThemeData(
          thumbColor: WidgetStateProperty.resolveWith(
            (states) => Colors.white,
          ),
          trackColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? accent
                : (isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1)),
          ),
          trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
        ),
        checkboxTheme: CheckboxThemeData(
          fillColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected) ? accent : null,
          ),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
        ),
        radioTheme: RadioThemeData(
          fillColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? accent
                : textColor.withOpacity(0.55),
          ),
        ),
        sliderTheme: SliderThemeData(
          activeTrackColor: accent,
          thumbColor: accent,
          inactiveTrackColor: accent.withOpacity(0.2),
          overlayColor: accent.withOpacity(0.14),
        ),
        badgeTheme: BadgeThemeData(
          backgroundColor: accent,
          textColor: Colors.white,
        ),
        chipTheme: ChipThemeData(
          backgroundColor: isDark ? cardBg : Colors.white,
          selectedColor: accent,
          secondarySelectedColor: accent,
          checkmarkColor: Colors.white,
          side: BorderSide(color: borderColor),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          labelStyle: TextStyle(
              fontSize: 11.5, fontWeight: FontWeight.w600, color: textColor),
          secondaryLabelStyle: const TextStyle(
              fontSize: 11.5, fontWeight: FontWeight.w700, color: Colors.white),
        ),
        progressIndicatorTheme: ProgressIndicatorThemeData(
          color: accent,
          linearTrackColor: accent.withOpacity(0.14),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: isDark ? scaffoldBg : Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: borderColor),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: borderColor),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: accent, width: 1.5),
          ),
        ),
        dialogTheme: DialogTheme(
          backgroundColor: cardBg,
          surfaceTintColor: Colors.transparent,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
          titleTextStyle: (textTheme.titleMedium ?? const TextStyle()).copyWith(
            fontSize: 15.5,
            fontWeight: FontWeight.w800,
            color: textColor,
          ),
          contentTextStyle:
              (textTheme.bodyMedium ?? const TextStyle()).copyWith(
            fontSize: 12.0,
            color: textColor,
          ),
        ),
        bottomSheetTheme: BottomSheetThemeData(
          backgroundColor: cardBg,
          surfaceTintColor: Colors.transparent,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
        ),
        cardTheme: CardTheme(
          color: cardBg,
          elevation: 0,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: const BorderRadius.all(Radius.circular(18)),
            side: BorderSide(color: borderColor, width: 0.9),
          ),
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: appBarBg,
          indicatorColor: accent.withOpacity(navOpacity),
        ),
      );
    }

    final ThemeData result;
    switch (themeStyle) {
      case 'amoled':
        result = makeTheme(
          brightness: Brightness.dark,
          scaffoldBg: Colors.black,
          appBarBg: Colors.black,
          cardBg: const Color(0xFF121212),
          borderColor: const Color(0xFF262626),
          textColor: const Color(0xFFE2E8F0),
          appBarElevation: 0,
          navOpacity: 0.25,
        );
        break;
      case 'sepia':
        result = makeTheme(
          brightness: Brightness.light,
          scaffoldBg: const Color(0xFFFBF0D9),
          appBarBg: const Color(0xFFFFF9EE),
          cardBg: const Color(0xFFFFF9EE),
          borderColor: const Color(0xFFE8D7B8),
          textColor: const Color(0xFF4A3525),
        );
        break;
      case 'dark':
        result = makeTheme(
          brightness: Brightness.dark,
          scaffoldBg: AppDesign.scaffoldDark,
          appBarBg: const Color(0xFF151E33),
          cardBg: AppDesign.cardDark,
          borderColor: AppDesign.borderDark,
          textColor: const Color(0xFFF8FAFC),
          navOpacity: 0.25,
        );
        break;
      case 'nordic':
        result = makeTheme(
          brightness: Brightness.light,
          scaffoldBg: const Color(0xFFF0F4F9),
          appBarBg: Colors.white,
          cardBg: Colors.white,
          borderColor: const Color(0xFFD0DBE5),
          textColor: const Color(0xFF1E293B),
        );
        break;
      case 'forest':
        result = makeTheme(
          brightness: Brightness.light,
          scaffoldBg: const Color(0xFFF1F6F2),
          appBarBg: Colors.white,
          cardBg: Colors.white,
          borderColor: const Color(0xFFCCE0D2),
          textColor: const Color(0xFF1B3828),
        );
        break;
      case 'twilight':
        result = makeTheme(
          brightness: Brightness.dark,
          scaffoldBg: const Color(0xFF181515),
          appBarBg: const Color(0xFF262121),
          cardBg: const Color(0xFF262121),
          borderColor: const Color(0xFF383131),
          textColor: const Color(0xFFF5EFE6),
          navOpacity: 0.25,
        );
        break;
      case 'ocean':
        result = makeTheme(
          brightness: Brightness.light,
          scaffoldBg: const Color(0xFFEEF9FC),
          appBarBg: const Color(0xFFFFFFFF),
          cardBg: const Color(0xFFFFFFFF),
          borderColor: const Color(0xFFC7E6F0),
          textColor: const Color(0xFF0F2F42),
        );
        break;
      case 'lavender':
        result = makeTheme(
          brightness: Brightness.light,
          scaffoldBg: const Color(0xFFF5F0FF),
          appBarBg: const Color(0xFFFFFFFF),
          cardBg: const Color(0xFFFFFFFF),
          borderColor: const Color(0xFFDFD2FF),
          textColor: const Color(0xFF241645),
        );
        break;
      case 'midnight':
        result = makeTheme(
          brightness: Brightness.dark,
          scaffoldBg: const Color(0xFF0B1026),
          appBarBg: const Color(0xFF131A3A),
          cardBg: const Color(0xFF131A3A),
          borderColor: const Color(0xFF273262),
          textColor: const Color(0xFFE8EDFF),
          navOpacity: 0.28,
        );
        break;
      case 'rose':
        result = makeTheme(
          brightness: Brightness.light,
          scaffoldBg: const Color(0xFFFFF1F5),
          appBarBg: const Color(0xFFFFFFFF),
          cardBg: const Color(0xFFFFFFFF),
          borderColor: const Color(0xFFF9CEDC),
          textColor: const Color(0xFF3F1625),
        );
        break;
      case 'light':
      default:
        result = makeTheme(
          brightness: Brightness.light,
          scaffoldBg: const Color(0xFFF6F5FF),
          appBarBg: const Color(0xFFF6F5FF),
          cardBg: Colors.white,
          borderColor: const Color(0xFFE9E5FF),
          textColor: const Color(0xFF1E293B),
          appBarElevation: 0,
          navOpacity: 0.16,
        );
        break;
    }

    _cachedThemes[cacheKey] = result;
    return result;
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SettingsProvider()),
        ChangeNotifierProvider(create: (_) => StudyProvider()),
        ChangeNotifierProvider(create: (_) => PomodoroProvider()),
      ],
      child: Selector<
          SettingsProvider,
          ({
            String themeStyle,
            String accentName,
            double fontScale,
            String appLocaleCode
          })>(
        selector: (_, settings) => (
          themeStyle: settings.themeStyle,
          accentName: settings.accentName,
          fontScale: settings.fontScale,
          appLocaleCode: settings.appLocaleCode,
        ),
        builder: (context, themeState, _) {
          final accent = Provider.of<SettingsProvider>(context, listen: false)
              .activeAccentColor;
          return MaterialApp(
            title: 'SmartDesk',
            debugShowCheckedModeBanner: false,
            locale: Locale(themeState.appLocaleCode),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            scrollBehavior: const _SmoothScrollBehavior(),
            theme: _buildTheme(
                themeState.themeStyle, themeState.accentName, accent),
            builder: (context, child) {
              final mq = MediaQuery.of(context);
              return MediaQuery(
                data: mq.copyWith(
                  textScaler:
                      TextScaler.linear(themeState.fontScale.clamp(0.85, 1.30)),
                ),
                child: child ?? const SizedBox.shrink(),
              );
            },
            home: const MainScreen(),
          );
        },
      ),
    );
  }
}
