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
  final String imageUrl;

  const ExperienceCategory({
    required this.value,
    required this.label,
    required this.subtitle,
    required this.color,
    required this.imageUrl,
  });

  String get assetPath => 'assets/images/categories/$value.png';
}

const List<ExperienceCategory> kExperienceCategories = [
  ExperienceCategory(
    value: 'culture',
    label: 'Culture',
    subtitle: 'Contes, rites, patrimoine',
    color: AppColors.accentBlue,
    imageUrl: 'https://thumb.wikimedia.org/wikipedia/commons/thumb/2/2b/Festival_des_masques.._01.jpg/960px-Festival_des_masques.._01.jpg',
  ),
  ExperienceCategory(
    value: 'artisanat',
    label: 'Artisanat',
    subtitle: 'Poterie, sculpture, tissage',
    color: AppColors.accentYellow,
    imageUrl: 'https://thumb.wikimedia.org/wikipedia/commons/thumb/3/3b/Poterie_de_S%C3%A8_%28B%C3%A9nin%29_%283%29.jpg/960px-Poterie_de_S%C3%A8_%28B%C3%A9nin%29_%283%29.jpg',
  ),
  ExperienceCategory(
    value: 'sculpture',
    label: 'Art',
    subtitle: 'Sculpture, bronze, créations',
    color: AppColors.accentYellow,
    imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/0/0b/Benin_Bronze_Artisan_Working.jpg',
  ),
  ExperienceCategory(
    value: 'danse',
    label: 'Arts & Musique',
    subtitle: 'Danse, tambours, chants',
    color: AppColors.accentRose,
    imageUrl: 'https://thumb.wikimedia.org/wikipedia/commons/thumb/f/f1/Danse_traditionnelle_du_B%C3%A9nin_02.jpg/960px-Danse_traditionnelle_du_B%C3%A9nin_02.jpg',
  ),
  ExperienceCategory(
    value: 'gastronomie',
    label: 'Gastronomie',
    subtitle: 'Saveurs du Bénin',
    color: AppColors.accentOrange,
    imageUrl: 'https://thumb.wikimedia.org/wikipedia/commons/thumb/a/a6/Arts_culinaire_du_B%C3%A9nin_-_Les_plats_de_la_cuisine_b%C3%A9ninoise_20.jpg/960px-Arts_culinaire_du_B%C3%A9nin_-_Les_plats_de_la_cuisine_b%C3%A9ninoise_20.jpg',
  ),
];
