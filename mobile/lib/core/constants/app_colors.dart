import 'package:flutter/material.dart';

/// Palette : blanc épuré en light, bleu marine profond en dark.
/// Les accents vifs sont réservés aux icônes et actions clés —
/// jamais utilisés en grande surface, pour garder le rendu "document".
class AppColors {
  AppColors._();

  // --- Light mode ---
  static const Color lightBg = Color(0xFFFFFFFF);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceRaised = Color(0xFFF9FAFB);
  static const Color lightBorder = Color(0xFFEAEAEC);
  static const Color lightInk = Color(0xFF15181F);
  static const Color lightInkSoft = Color(0xFF6B7180);
  static const Color lightInkFaint = Color(0xFFA6ABB6);

  // --- Dark mode ---
  static const Color darkBg = Color(0xFF0B1220);
  static const Color darkSurface = Color(0xFF111A2E);
  static const Color darkSurfaceRaised = Color(0xFF16213A);
  static const Color darkBorder = Color(0xFF22304A);
  static const Color darkInk = Color(0xFFF3F5F9);
  static const Color darkInkSoft = Color(0xFF9AA6BC);
  static const Color darkInkFaint = Color(0xFF5C6883);

  // --- Accents (identiques dans les deux thèmes) ---
  static const Color accentBlue = Color.fromARGB(255, 239, 142, 14); // action principale
  static const Color accentRose = Color(0xFFE85D75); // catégorie: danse
  static const Color accentOrange = Color(0xFFF2994A); // catégorie: gastronomie
  static const Color accentYellow = Color(0xFFE8B93F); // catégorie: artisanat
  static const Color accentGold = Color(0xFFE8B93F); // couleur dorée pour badges et couverture

  static const Color success = Color(0xFF2E9E5B);
  static const Color successBg = Color(0xFFE8F7EE);
  static const Color warning = Color(0xFFB8860B);
  static const Color warningBg = Color(0xFFFBF3DC);
  static const Color danger = Color(0xFFE85D75);
  static const Color dangerBg = Color(0xFFFCEAEE);

  static Color categoryColor(String category) {
    switch (category) {
      case 'danse':
        return accentRose;
      case 'gastronomie':
        return accentOrange;
      case 'sculpture':
      case 'artisanat':
        return accentYellow;
      default:
        return accentBlue;
    }
  }
}
