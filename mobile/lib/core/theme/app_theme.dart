import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../constants/app_colors.dart';
import '../navigation/yonwa_page_transition.dart';

/// Thème global. Police Jost. Design plat — bordures fines,
/// une ombre douce ponctuelle pour la profondeur (sidebar, cartes).
class AppTheme {
  AppTheme._();

  static const _pageTransitions = PageTransitionsTheme(builders: {
    TargetPlatform.android: _YonwaPageTransitionsBuilder(),
    TargetPlatform.iOS: _YonwaPageTransitionsBuilder(),
    TargetPlatform.macOS: _YonwaPageTransitionsBuilder(),
    TargetPlatform.windows: _YonwaPageTransitionsBuilder(),
    TargetPlatform.linux: _YonwaPageTransitionsBuilder(),
  });

  static TextTheme _textTheme(Color ink) {
    return GoogleFonts.jostTextTheme().apply(bodyColor: ink, displayColor: ink);
  }

  static ThemeData light() {
    return ThemeData(
      useMaterial3: true,
      pageTransitionsTheme: _pageTransitions,
      brightness: Brightness.light,
      scaffoldBackgroundColor: AppColors.lightBg,
      colorScheme: const ColorScheme.light(
        primary: Color.fromARGB(255, 235, 143, 37),
        surface: AppColors.lightSurface,
        onSurface: AppColors.lightInk,
      ),
      textTheme: _textTheme(AppColors.lightInk),
      fontFamily: GoogleFonts.jost().fontFamily,
      dividerColor: AppColors.lightBorder,
      appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent,
          elevation: 0,
          surfaceTintColor: Colors.transparent),
      cardTheme: CardThemeData(
        color: AppColors.lightSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: AppColors.lightBorder, width: 1)),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.lightInk,
          foregroundColor: AppColors.lightBg,
          elevation: 0,
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle:
              GoogleFonts.jost(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  static ThemeData dark() {
    return ThemeData(
      useMaterial3: true,
      pageTransitionsTheme: _pageTransitions,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: AppColors.darkBg,
      colorScheme: const ColorScheme.dark(
        primary: Color.fromARGB(255, 235, 182, 37),
        surface: AppColors.darkSurface,
        onSurface: AppColors.darkInk,
      ),
      textTheme: _textTheme(AppColors.darkInk),
      fontFamily: GoogleFonts.jost().fontFamily,
      dividerColor: AppColors.darkBorder,
      appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent,
          elevation: 0,
          surfaceTintColor: Colors.transparent),
      cardTheme: CardThemeData(
        color: AppColors.darkSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: AppColors.darkBorder, width: 1)),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.darkInk,
          foregroundColor: AppColors.darkBg,
          elevation: 0,
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle:
              GoogleFonts.jost(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

/// Applies the shared Yonwa motion to every Material route on each platform.
class _YonwaPageTransitionsBuilder extends PageTransitionsBuilder {
  const _YonwaPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return YonwaPageTransition.buildRoute(
      context: context,
      animation: animation,
      secondaryAnimation: secondaryAnimation,
      child: child,
    );
  }
}
