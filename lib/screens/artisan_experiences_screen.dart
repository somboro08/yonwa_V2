import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';
import '../core/constants/app_colors.dart';
import '../models/experience.dart';
import '../providers/auth_provider.dart';
import '../providers/experiences_provider.dart';
import 'experience_detail_screen.dart';
import 'publish_experience_screen.dart';

class ArtisanExperiencesScreen extends ConsumerWidget {
  const ArtisanExperiencesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final inkSoft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final userId = ref.watch(authProvider).user?.id;

    if (userId == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Mes expériences')),
        body: const Center(child: Text('Non connecté')),
      );
    }

    final experiencesAsync = ref.watch(artisanExperiencesProvider(userId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mes expériences'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_circle_outline, color: AppColors.accentBlue),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const PublishExperienceScreen()),
            ),
          ),
        ],
      ),
      body: experiencesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, st) => Center(child: Text('Erreur de chargement', style: TextStyle(color: inkSoft))),
        data: (exps) {
          if (exps.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  HugeIcon(icon: HugeIcons.strokeRoundedLayers01, color: inkSoft, size: 40),
                  const SizedBox(height: 14),
                  Text('Aucune expérience publiée', style: TextStyle(fontSize: 15, color: ink, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  Text('Commence par publier ta première expérience', style: TextStyle(fontSize: 13, color: inkSoft)),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const PublishExperienceScreen()),
                    ),
                    child: const Text('Publier une expérience'),
                  ),
                ],
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: () async => ref.refresh(artisanExperiencesProvider(userId)),
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: exps.length,
              itemBuilder: (context, i) => _ExperienceEditCard(
                experience: exps[i],
                border: border,
                ink: ink,
                inkSoft: inkSoft,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => ExperienceDetailScreen(experience: exps[i])),
                ),
                onEdit: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => PublishExperienceScreen(editExperience: exps[i])),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ExperienceEditCard extends StatelessWidget {
  final Experience experience;
  final Color border;
  final Color ink;
  final Color inkSoft;
  final VoidCallback onTap;
  final VoidCallback onEdit;

  const _ExperienceEditCard({
    required this.experience,
    required this.border,
    required this.ink,
    required this.inkSoft,
    required this.onTap,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          border: Border.all(color: border),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            if (experience.images.isNotEmpty)
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.network(
                  experience.images.first,
                  width: 64,
                  height: 64,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    width: 64,
                    height: 64,
                    color: AppColors.lightSurfaceRaised,
                    child: const Icon(Icons.image, color: AppColors.lightInkSoft),
                  ),
                ),
              )
            else
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(color: AppColors.lightSurfaceRaised, borderRadius: BorderRadius.circular(10)),
                child: const Icon(Icons.image, color: AppColors.lightInkSoft),
              ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(experience.title, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: ink), maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 4),
                  Text('${experience.city} · ${experience.category}', style: TextStyle(fontSize: 12, color: inkSoft)),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(Icons.star, size: 13, color: AppColors.accentYellow),
                      const SizedBox(width: 3),
                      Text('${experience.rating}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: ink)),
                      const SizedBox(width: 10),
                      Text('${experience.priceFcfa} FCFA', style: TextStyle(fontSize: 12, color: inkSoft)),
                    ],
                  ),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.edit_outlined, size: 20, color: AppColors.accentBlue),
              onPressed: onEdit,
            ),
          ],
        ),
      ),
    );
  }
}
