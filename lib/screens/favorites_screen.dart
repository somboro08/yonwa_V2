import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';
import '../core/constants/app_colors.dart';
import '../models/experience.dart';
import '../providers/favorites_provider.dart';
import '../widgets/experience_card.dart';
import '../widgets/skeleton_loader.dart';

class FavoritesScreen extends ConsumerWidget {
  final void Function(Experience) onExperienceTap;

  const FavoritesScreen({super.key, required this.onExperienceTap});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favoritesAsync = ref.watch(favoritesListProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final inkSoft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBg : AppColors.lightBg,
      appBar: AppBar(
        title: Text('Mes favoris', style: TextStyle(color: ink, fontWeight: FontWeight.bold)),
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.refresh(favoritesListProvider),
        child: favoritesAsync.when(
          loading: () => ListView.builder(
            padding: const EdgeInsets.all(20),
            itemCount: 4,
            itemBuilder: (context, i) => const Padding(
              padding: EdgeInsets.only(bottom: 14),
              child: ExperienceCardSkeleton(),
            ),
          ),
          error: (err, st) => Center(
            child: Text(
              'Impossible de charger tes favoris pour le moment.',
              style: TextStyle(color: inkSoft),
            ),
          ),
          data: (favorites) {
            if (favorites.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      HugeIcon(icon: HugeIcons.strokeRoundedFavourite, color: inkSoft, size: 48),
                      const SizedBox(height: 16),
                      Text(
                        'Aucun favori enregistré',
                        style: TextStyle(fontSize: 16, color: ink, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Ajoute des expériences en favori pour les retrouver facilement ici.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 13, color: inkSoft),
                      ),
                    ],
                  ),
                ),
              );
            }
            return ListView.builder(
              padding: const EdgeInsets.all(20),
              itemCount: favorites.length,
              itemBuilder: (context, i) => Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: ExperienceCard(
                  experience: favorites[i],
                  onTap: () => onExperienceTap(favorites[i]),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
