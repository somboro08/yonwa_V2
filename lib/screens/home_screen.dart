import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:hugeicons/hugeicons.dart';
import '../core/constants/app_colors.dart';
import '../providers/experiences_provider.dart';
import '../providers/carousel_provider.dart';
import '../providers/preferences_provider.dart';
import '../widgets/experience_card.dart';
import '../widgets/skeleton_loader.dart';
import '../core/utils/adaptive_sheet.dart';
import '../widgets/onboarding_sheet.dart';
import '../widgets/immersive_video_screen.dart';
import '../models/experience.dart';

class HomeScreen extends ConsumerStatefulWidget {
  final void Function(Experience) onExperienceTap;
  final VoidCallback onSeeMoreTap;

  const HomeScreen({super.key, required this.onExperienceTap, required this.onSeeMoreTap});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeShowOnboarding());
  }

  Future<void> _maybeShowOnboarding() async {
    final seen = await ref.read(preferencesProvider.notifier).hasSeenOnboarding();
    if (!seen && mounted) {
      // Attendre que les expériences soient chargées
      final experiences = await ref.read(experiencesProvider.future);
      if (!mounted) return;
      showAdaptiveSheet(
        context: context,
        isDismissible: false,
        enableDrag: false,
        builder: (context) => OnboardingSheet(
          experiences: experiences,
          onComplete: (interests, city) {
            ref.read(preferencesProvider.notifier).completeOnboarding(interests: interests, preferredCity: city);
            Navigator.of(context).pop();
          },
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final recommendedAsync = ref.watch(recommendedExperiencesProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final inkSoft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(experiencesProvider),
      child: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          const _HeroCarousel(),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: GestureDetector(
              onTap: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => ImmersiveVideoScreen(onComplete: () => Navigator.of(context).pop()),
              )),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 32, height: 24,
                      decoration: BoxDecoration(color: AppColors.accentBlue.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(6)),
                      child: const Icon(Icons.play_circle_fill, color: AppColors.accentBlue, size: 16),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Immersion vidéo', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: ink)),
                          Text('Découvre le Bénin en images', style: TextStyle(fontSize: 11, color: inkSoft)),
                        ],
                      ),
                    ),
                    HugeIcon(icon: HugeIcons.strokeRoundedArrowRight01, color: inkSoft, size: 14),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Recommandé pour toi',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: ink),
                ),
                GestureDetector(
                  onTap: widget.onSeeMoreTap,
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Voir plus', style: TextStyle(color: AppColors.accentBlue, fontSize: 13, fontWeight: FontWeight.w600)),
                      HugeIcon(icon: HugeIcons.strokeRoundedArrowRight01, color: AppColors.accentBlue, size: 14),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          recommendedAsync.when(
            loading: () => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                children: List.generate(3, (i) => const Padding(
                  padding: EdgeInsets.only(bottom: 14),
                  child: ExperienceCardSkeleton(),
                )),
              ),
            ),
            error: (err, st) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                'Impossible de charger les expériences pour le moment.',
                style: TextStyle(color: isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft),
              ),
            ),
            data: (experiences) => experiences.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      children: [
                        const SizedBox(height: 40),
                        HugeIcon(icon: HugeIcons.strokeRoundedCompass01, color: inkSoft, size: 48),
                        const SizedBox(height: 16),
                        Text(
                          'Aucune expérience disponible pour le moment.',
                          style: TextStyle(fontSize: 15, color: inkSoft),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          "Reviens bientôt, de nouvelles expériences arrivent !",
                          style: TextStyle(fontSize: 13, color: inkSoft.withValues(alpha: 0.7)),
                        ),
                      ],
                    ),
                  )
                : LayoutBuilder(
                    builder: (context, constraints) {
                      final isWide = constraints.maxWidth >= 600;
                      if (isWide) {
                        return GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                            crossAxisSpacing: 14,
                            mainAxisSpacing: 14,
                            childAspectRatio: 1.1,
                          ),
                          itemCount: experiences.take(6).length,
                          itemBuilder: (context, i) => ExperienceCard(
                            experience: experiences[i],
                            onTap: () => widget.onExperienceTap(experiences[i]),
                          ),
                        );
                      }
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Column(
                          children: experiences
                              .take(6)
                              .map((exp) => Padding(
                                    padding: const EdgeInsets.only(bottom: 14),
                                    child: ExperienceCard(
                                      experience: exp,
                                      onTap: () => widget.onExperienceTap(exp),
                                    ),
                                  ))
                              .toList(),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

// ────────────────────────────────────────────────────────────────────────────
// Carrousel héro : slides depuis la table carousel_slides Supabase
// ────────────────────────────────────────────────────────────────────────────
class _HeroCarousel extends ConsumerStatefulWidget {
  const _HeroCarousel();

  @override
  ConsumerState<_HeroCarousel> createState() => _HeroCarouselState();
}

class _HeroCarouselState extends ConsumerState<_HeroCarousel> {
  late final PageController _controller;
  int _current = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _controller = PageController(viewportFraction: 0.93, initialPage: 0);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _startAutoPlay(int length) {
    _timer?.cancel();
    if (length < 2) return;
    _timer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted || !_controller.hasClients) return;
      final next = (_current + 1) % length;
      _controller.animateToPage(
        next,
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final slidesAsync = ref.watch(carouselSlidesProvider);

    return slidesAsync.when(
      loading: () => const SizedBox(height: 230, child: Center(child: CircularProgressIndicator())),
      error: (_, __) => const SizedBox.shrink(),
      data: (slides) {
        if (slides.isEmpty) return const SizedBox.shrink();
        _startAutoPlay(slides.length);

        return Column(
          children: [
            SizedBox(
              height: 230,
              child: PageView.builder(
                controller: _controller,
                onPageChanged: (i) => setState(() => _current = i),
                itemCount: slides.length,
                itemBuilder: (context, i) {
                  final slide = slides[i];
                  return AnimatedBuilder(
                    animation: _controller,
                    builder: (context, child) {
                      double scale = 1.0;
                      if (_controller.position.haveDimensions) {
                        final diff = (_controller.page! - i).abs();
                        scale = (1.0 - (diff * 0.04)).clamp(0.94, 1.0);
                      }
                      return Transform.scale(scale: scale, child: child);
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(22),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            CachedNetworkImage(
                              imageUrl: slide.imageUrl,
                              fit: BoxFit.cover,
                              placeholder: (context, url) => const SkeletonBox(
                                height: double.infinity,
                                borderRadius: BorderRadius.zero,
                              ),
                              errorWidget: (context, url, err) => Container(
                                color: Colors.grey.shade800,
                                child: const Icon(Icons.broken_image_outlined, color: Colors.white38, size: 40),
                              ),
                            ),
                            Container(
                              decoration: const BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [Colors.transparent, Colors.black87],
                                  stops: [0.35, 1.0],
                                ),
                              ),
                            ),
                            Positioned(
                              top: 14,
                              right: 14,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.45),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: Colors.white.withValues(alpha: 0.3), width: 0.8),
                                ),
                                child: Text(
                                  slide.tag,
                                  style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                                ),
                              ),
                            ),
                            Positioned(
                              left: 18,
                              right: 18,
                              bottom: 18,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    slide.title,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                      height: 1.2,
                                      shadows: [Shadow(color: Colors.black54, blurRadius: 8)],
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    slide.subtitle,
                                    style: TextStyle(
                                      color: Colors.white.withValues(alpha: 0.88),
                                      fontSize: 12.5,
                                      shadows: const [Shadow(color: Colors.black45, blurRadius: 6)],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 10),
            if (slides.length > 1)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  slides.length,
                  (i) => AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeInOut,
                    margin: const EdgeInsets.symmetric(horizontal: 2.5),
                    width: i == _current ? 20 : 5,
                    height: 5,
                    decoration: BoxDecoration(
                      color: i == _current
                          ? AppColors.accentBlue
                          : AppColors.accentBlue.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
