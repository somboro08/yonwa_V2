import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/constants/app_colors.dart';
import '../providers/experiences_provider.dart';
import '../providers/profile_provider.dart';
import '../widgets/experience_card.dart';
import '../widgets/skeleton_loader.dart';
import 'experience_detail_screen.dart';
import 'artisan_media_manager_screen.dart';

class ArtisanProfileScreen extends ConsumerWidget {
  final String artisanId;

  const ArtisanProfileScreen({super.key, required this.artisanId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(publicProfileProvider(artisanId));
    final experiencesAsync = ref.watch(artisanExperiencesProvider(artisanId));
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final inkSoft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;

    return Scaffold(
      appBar: AppBar(title: const Text('Profil de l\'Artisan')),
      body: profileAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, st) => Center(child: Text('Erreur lors du chargement du profil.', style: TextStyle(color: inkSoft))),
        data: (profile) {
          if (profile == null) {
            return Center(child: Text('Profil introuvable.', style: TextStyle(color: inkSoft)));
          }

          return RefreshIndicator(
            onRefresh: () async {
              // ignore: unused_result
              ref.refresh(publicProfileProvider(artisanId));
              // ignore: unused_result
              ref.refresh(artisanExperiencesProvider(artisanId));
            },
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Center(
                  child: Column(
                    children: [
                      CircleAvatar(
                        radius: 50,
                        backgroundColor: AppColors.accentBlue,
                        backgroundImage: profile.avatarUrl != null && profile.avatarUrl!.isNotEmpty
                            ? NetworkImage(profile.avatarUrl!)
                            : null,
                        child: profile.avatarUrl == null || profile.avatarUrl!.isEmpty
                            ? Text(
                                profile.displayName.isNotEmpty ? profile.displayName[0].toUpperCase() : 'A',
                                style: const TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.bold),
                              )
                            : null,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        profile.displayName,
                        style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: ink),
                      ),
                      if (profile.isArtisan) ...[
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.accentBlue.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Text(
                            'Artisan / Guide Certifié',
                            style: TextStyle(color: AppColors.accentBlue, fontSize: 12, fontWeight: FontWeight.bold),
                          ),
                        ),
                        const SizedBox(height: 14),
                        OutlinedButton.icon(
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => ArtisanMediaManagerScreen(
                                  artisanId: artisanId,
                                  artisanName: profile.displayName,
                                ),
                              ),
                            );
                          },
                          icon: const Icon(Icons.perm_media_outlined, size: 18),
                          label: const Text('Gérer les contenus médias (CRUD)'),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                if (profile.bio != null && profile.bio!.isNotEmpty) ...[
                  Text('À propos', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: ink)),
                  const SizedBox(height: 8),
                  Text(
                    profile.bio!,
                    style: TextStyle(fontSize: 14, color: inkSoft, height: 1.5),
                  ),
                  const SizedBox(height: 24),
                ],
                Text('Ses Expériences', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: ink)),
                const SizedBox(height: 12),
                experiencesAsync.when(
                  loading: () => const ExperienceCardSkeleton(),
                  error: (e, st) => Text('Impossible de charger ses expériences.', style: TextStyle(color: inkSoft)),
                  data: (exps) {
                    if (exps.isEmpty) {
                      return Text('Cet artisan n\'a pas encore publié d\'expériences.', style: TextStyle(color: inkSoft, fontSize: 13));
                    }
                    return Column(
                      children: exps.map((exp) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: ExperienceCard(
                          experience: exp,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(builder: (_) => ExperienceDetailScreen(experience: exp)),
                          ),
                        ),
                      )).toList(),
                    );
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
