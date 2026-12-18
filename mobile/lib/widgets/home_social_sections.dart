import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants/app_colors.dart';
import '../core/navigation/yonwa_page_transition.dart';
import '../models/immersive_series.dart';
import '../models/experience.dart';
import '../models/user_profile.dart';
import '../providers/artisan_directory_provider.dart';
import '../providers/immersive_series_provider.dart';
import '../providers/recent_experiences_provider.dart';
import '../screens/artisan_profile_screen.dart';
import '../screens/immersive_gallery_screen.dart';
import 'artisan_media_section.dart';
import 'section_load_error.dart';

class HomeRecentlyViewedSection extends ConsumerWidget {
  final void Function(Experience) onExperienceTap;

  const HomeRecentlyViewedSection({
    super.key,
    required this.onExperienceTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final experiences = ref.watch(recentExperiencesProvider);
    if (experiences.isEmpty) return const SizedBox.shrink();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Text(
            'Visités récemment',
            style: TextStyle(
                fontSize: 16, fontWeight: FontWeight.w700, color: ink),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 160,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            scrollDirection: Axis.horizontal,
            itemCount: experiences.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              final experience = experiences[index];
              return Appear(
                index: index,
                offset: const Offset(-0.10, -0.05),
                scale: 0.92,
                child: SizedBox(
                width: 210,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AspectRatio(
                      aspectRatio: 16 / 9,
                      child: GestureDetector(
                        onTap: () => onExperienceTap(experience),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(13),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              if (experience.images.isNotEmpty)
                                CachedNetworkImage(
                                  imageUrl: experience.images.first,
                                  fit: BoxFit.cover,
                                  errorWidget: (_, __, ___) =>
                                      _recentFallback(),
                                  placeholder: (_, __) => _recentFallback(),
                                )
                              else
                                _recentFallback(),
                              const DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Colors.transparent,
                                      Colors.black87
                                    ],
                                  ),
                                ),
                              ),
                              Positioned(
                                left: 10,
                                right: 10,
                                bottom: 8,
                                child: Text(
                                  experience.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(experience.city,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 11,
                            color: isDark
                                ? AppColors.darkInkSoft
                                : AppColors.lightInkSoft)),
                  ],
                ),
              ));
            },
          ),
        ),
      ],
    );
  }

  Widget _recentFallback() => Container(color: const Color(0xFFE5E7EB));
}

class HomeArtisansSection extends ConsumerWidget {
  const HomeArtisansSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final artisansAsync = ref.watch(artisanDirectoryProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final soft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;

    return artisansAsync.when(
      loading: () => const SizedBox(height: 0),
      error: (_, __) => SectionLoadError(
        message: 'Les profils artisans sont indisponibles.',
        onRetry: () => ref.invalidate(artisanDirectoryProvider),
      ),
      data: (artisans) {
        if (artisans.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Artisans a decouvrir',
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: ink),
                    ),
                  ),
                  Text('${artisans.length}',
                      style: TextStyle(fontSize: 12, color: soft)),
                ],
              ),
            ),
            const SizedBox(height: 13),
            SizedBox(
              height: 104,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                itemCount: artisans.length,
                separatorBuilder: (_, __) => const SizedBox(width: 16),
                itemBuilder: (context, index) =>
                    _ArtisanAvatarCard(artisan: artisans[index]),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ArtisanAvatarCard extends StatelessWidget {
  final UserProfile artisan;
  const _ArtisanAvatarCard({required this.artisan});

  @override
  Widget build(BuildContext context) {
    final name = artisan.displayName.trim().isEmpty
        ? 'Artisan Yonwa'
        : artisan.displayName.trim();
    return SizedBox(
      width: 76,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
              builder: (_) => ArtisanProfileScreen(artisanId: artisan.id)),
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(2.5),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                    colors: [AppColors.accentGold, AppColors.accentOrange]),
              ),
              child: CircleAvatar(
                radius: 31,
                backgroundColor: AppColors.lightSurfaceRaised,
                child: ClipOval(
                  child:
                      artisan.avatarUrl != null && artisan.avatarUrl!.isNotEmpty
                          ? CachedNetworkImage(
                              imageUrl: artisan.avatarUrl!,
                              width: 62,
                              height: 62,
                              fit: BoxFit.cover,
                              errorWidget: (_, __, ___) =>
                                  _AvatarInitial(name: name),
                            )
                          : _AvatarInitial(name: name),
                ),
              ),
            ),
            const SizedBox(height: 7),
            Text(name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 11.5, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

class _AvatarInitial extends StatelessWidget {
  final String name;
  const _AvatarInitial({required this.name});

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: AppColors.accentBlue.withValues(alpha: .12),
        child: Center(
          child: Text(name.substring(0, 1).toUpperCase(),
              style: const TextStyle(
                  color: AppColors.accentBlue,
                  fontWeight: FontWeight.w700,
                  fontSize: 20)),
        ),
      );
}

class HomeReelsSection extends ConsumerWidget {
  const HomeReelsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reelsAsync = ref.watch(immersiveSeriesProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final soft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;

    return reelsAsync.when(
      loading: () => const SizedBox.shrink(),
      error: (_, __) => SectionLoadError(
        message: 'Les Reels ne sont pas disponibles.',
        onRetry: () => ref.invalidate(immersiveSeriesProvider),
      ),
      data: (allReels) {
        final reels =
            allReels.where((item) => item.mediaUrl.isNotEmpty).toList();
        if (reels.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Expanded(
                      child: Text('Reels',
                          style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: ink))),
                  TextButton(
                    onPressed: () => _openGallery(context, reels, 0),
                    child: const Text('Tout voir'),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text('Les dernieres creations des artisans',
                  style: TextStyle(fontSize: 12, color: soft)),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 260,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                itemCount: reels.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (context, index) => Appear(
                  index: index,
                  offset: const Offset(0.18, 0),
                  scale: 0.96,
                  child: SizedBox(
                  width: 146,
                  child: ArtisanMediaCard(
                    item: reels[index],
                    onTap: () => _openGallery(context, reels, index),
                  ),
                )),
              ),
            ),
          ],
        );
      },
    );
  }

  void _openGallery(
      BuildContext context, List<ImmersiveSeriesItem> reels, int index) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            ImmersiveGalleryScreen(initialIndex: index, initialItems: reels),
      ),
    );
  }
}
