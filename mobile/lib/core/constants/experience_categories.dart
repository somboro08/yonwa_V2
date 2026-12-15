import 'package:flutter/material.dart';
import 'app_colors.dart';

/// Une catégorie d'expériences de la plateforme.
///
/// [value] est la valeur stockée en base (`experiences.category`) et utilisée
/// par le filtre de l'écran Explorer. Pour ajouter une catégorie : ajouter une
/// entrée ici et déposer son illustration 9:16 dans
/// `assets/images/categories/<value>.png`.
class ExperienceCategory {
  final String value;
  final String label;
  final String subtitle;
  final Color color;

  const ExperienceCategory({
    required this.value,
    required this.label,
    required this.subtitle,
    required this.color,
  });

  String get assetPath => 'assets/images/categories/$value.png';
}

const List<ExperienceCategory> kExperienceCategories = [
  ExperienceCategory(
    value: 'culture',
    label: 'Culture',
    subtitle: 'Contes, rites, patrimoine',
    color: AppColors.accentBlue,
  ),
  ExperienceCategory(
    value: 'artisanat',
    label: 'Artisanat',
    subtitle: 'Poterie, sculpture, tissage',
    color: AppColors.accentYellow,
  ),
  ExperienceCategory(
    value: 'danse',
    label: 'Arts & Musique',
    subtitle: 'Danse, tambours, chants',
    color: AppColors.accentRose,
  ),
  ExperienceCategory(
    value: 'gastronomie',
    label: 'Gastronomie',
    subtitle: 'Saveurs du Bénin',
    color: AppColors.accentOrange,
  ),
];
