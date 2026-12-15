import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import '../navigation/yonwa_page_transition.dart';

/// Typographie et dimensions inspirées de GARD, en conservant intégralement
/// les couleurs, surfaces et formes propres à Yonwa.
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
    return const TextTheme(
      displayLarge: TextStyle(fontSize: 32, fontWeight: FontWeight.w700, height: 1.12),
      displayMedium: TextStyle(fontSize: 30, fontWeight: FontWeight.w700, height: 1.15),
      displaySmall: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, height: 1.2),
      headlineLarge: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, height: 1.2),
      headlineMedium: TextStyle(fontSize: 23, fontWeight: FontWeight.w700, height: 1.2),
      headlineSmall: TextStyle(fontSize: 21, fontWeight: FontWeight.w700, height: 1.2),
      titleLarge: TextStyle(fontSize: 23, fontWeight: FontWeight.w700, height: 1.2),
      titleMedium: TextStyle(fontSize: 19, fontWeight: FontWeight.w600, height: 1.25),
      titleSmall: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, height: 1.25),
      bodyLarge: TextStyle(fontSize: 18, fontWeight: FontWeight.w400, height: 1.4),
      bodyMedium: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w400, height: 1.4),
      bodySmall: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w400, height: 1.35),
      labelLarge: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, height: 1.2),
      labelMedium: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, height: 1.2),
      labelSmall: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, height: 1.2),
    ).apply(bodyColor: ink, displayColor: ink);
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
      iconTheme: const IconThemeData(size: 26),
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
              const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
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
      iconTheme: const IconThemeData(size: 26),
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
