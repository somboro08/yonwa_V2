import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../core/icons/app_icons.dart';
import '../core/navigation/yonwa_page_transition.dart';
import '../core/constants/app_colors.dart';
import '../providers/experiences_provider.dart';
import '../providers/carousel_provider.dart';
import '../providers/preferences_provider.dart';
import '../widgets/experience_card.dart';
import '../widgets/experience_masonry_card.dart';
import '../widgets/skeleton_loader.dart';
import '../core/utils/adaptive_sheet.dart';
import '../widgets/onboarding_sheet.dart';
import '../widgets/events_section.dart';
import '../widgets/category_frames.dart';
import '../widgets/home_social_sections.dart';
import '../widgets/section_load_error.dart';
import '../models/experience.dart';
import '../models/event.dart';

class HomeScreen extends ConsumerStatefulWidget {
  final void Function(Experience) onExperienceTap;
  final VoidCallback onSeeMoreTap;
  final void Function(String category) onCategoryTap;
  final void Function(Event) onEventTap;

  const HomeScreen(
      {super.key,
      required this.onExperienceTap,
      required this.onSeeMoreTap,
      required this.onCategoryTap,
      required this.onEventTap});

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
    final seen =
        await ref.read(preferencesProvider.notifier).hasSeenOnboarding();
    if (!seen && mounted) {
      // Attendre que les expériences soient chargées
      final experiences = await ref.read(experiencesProvider.future);
      // L'onboarding construit ses choix à partir des expériences. Ne pas
      // ouvrir une feuille vide si le chargement n'en retourne aucune.
      if (!mounted || experiences.isEmpty) return;
      showAdaptiveSheet(
        context: context,
        isDismissible: false,
        enableDrag: false,
        builder: (context) => OnboardingSheet(
          experiences: experiences,
          onComplete: (interests, city) {
            ref
                .read(preferencesProvider.notifier)
                .completeOnboarding(interests: interests, preferredCity: city);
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

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 1200;
        final isTablet =
            constraints.maxWidth >= 768 && constraints.maxWidth < 1200;
        final isMobile = constraints.maxWidth < 768;

        return RefreshIndicator(
          onRefresh: () async => ref.invalidate(experiencesProvider),
          child: ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              if (isMobile) ...[
                // Mobile : plus de carrousel, un cadre 9:16 illustré par catégorie.
                HomeCategoryFrames(onCategoryTap: widget.onCategoryTap, onSeeMoreTap: widget.onSeeMoreTap),
                const SizedBox(height: 24),
              ] else if (!isDesktop) ...[
                const _HeroCarousel(),
                const SizedBox(height: 16),
              ],
              if (!isDesktop)
                Appear(index: 0, offset: Offset.zero, scale: 0.88, child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Sélectionné pour vous',
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: ink),
                      ),
                      GestureDetector(
                        onTap: widget.onSeeMoreTap,
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text('Voir plus',
                                style: TextStyle(
                                    color: AppColors.accentBlue,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600)),
                            AppIcon(
                                icon: AppIcons.chevronRight,
                                color: AppColors.accentBlue,
                                size: 14),
                          ],
                        ),
                      ),
                    ],
                  ),
                )),
              const SizedBox(height: 14),
              recommendedAsync.when(
                loading: () => Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    children: List.generate(
                        3,
                        (i) => const Padding(
                              padding: EdgeInsets.only(bottom: 14),
                              child: ExperienceCardSkeleton(),
                            )),
                  ),
                ),
                error: (err, st) => Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Connexion indisponible. Vérifie Internet puis réessaie.',
                        style: TextStyle(
                            color: isDark
                                ? AppColors.darkInkSoft
                                : AppColors.lightInkSoft),
                      ),
                      TextButton(
                        onPressed: () => ref.invalidate(experiencesProvider),
                        child: const Text('Réessayer'),
                      ),
                    ],
                  ),
                ),
                data: (experiences) {
                  if (experiences.isEmpty) {
                    return _buildEmptyState(inkSoft);
                  }

                  if (isDesktop) {
                    final topExperiences = experiences.take(3).toList();
                    final gridExperiences = experiences.skip(3).toList();

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: _DesktopHeroSection(
                            topExperiences: topExperiences,
                            onExperienceTap: widget.onExperienceTap,
                          ),
                        ),
                        const SizedBox(height: 32),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: Row(
                            children: [
                              Text('À la une',
                                  style: TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w700,
                                      color: ink)),
                              const Spacer(),
                              GestureDetector(
                                onTap: widget.onSeeMoreTap,
                                child: const Text('Voir plus',
                                    style: TextStyle(
                                        color: AppColors.accentBlue,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600)),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: _MagazineGrid(
                            experiences: gridExperiences.isEmpty
                                ? experiences
                                : gridExperiences, // Fallback si < 3
                            onExperienceTap: widget.onExperienceTap,
                          ),
                        ),
                      ],
                    );
                  }

                  if (isTablet) {
                    return GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 16,
                        mainAxisSpacing: 16,
                        childAspectRatio: 0.9,
                      ),
                      itemCount: experiences.take(6).length,
                      itemBuilder: (context, i) => ExperienceCard(
                        experience: experiences[i],
                        onTap: () => widget.onExperienceTap(experiences[i]),
                      ),
                    );
                  }

                  // Mobile : Grille Masonry à deux colonnes avec décalage vertical de 80px
                  final items = experiences.isNotEmpty
                      ? experiences.take(6).toList()
                      : _featuredBeninExperiences;
                  final leftColumn = <Experience>[];
                  final rightColumn = <Experience>[];

                  for (int i = 0; i < items.length; i++) {
                    if (i % 2 == 0) {
                      leftColumn.add(items[i]);
                    } else {
                      rightColumn.add(items[i]);
                    }
                  }

                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Colonne gauche (démarre immédiatement)
                        Expanded(
                          child: Column(
                            children: leftColumn.asMap().entries.map((entry) => Padding(
                                      padding: const EdgeInsets.only(bottom: 16),
                                      child: Appear(
                                        index: entry.key,
                                        offset: const Offset(0.16, 0),
                                        scale: 0.96,
                                        child: ExperienceMasonryCard(
                                          experience: entry.value,
                                          onTap: () => widget.onExperienceTap(entry.value),
                                        ),
                                      ),
                                    )).toList(),
                          ),
                        ),
                        const SizedBox(width: 8),
                        // Colonne droite (décalée vers le bas de 80px)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(top: 80),
                            child: Column(
                              children: rightColumn.asMap().entries.map((entry) => Padding(
                                        padding: const EdgeInsets.only(bottom: 16),
                                        child: Appear(
                                          index: entry.key,
                                          offset: const Offset(-0.16, 0),
                                          scale: 0.96,
                                          child: ExperienceMasonryCard(
                                            experience: entry.value,
                                            onTap: () => widget.onExperienceTap(entry.value),
                                          ),
                                        ),
                                      )).toList(),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 24),
              Appear(index: 0, offset: Offset.zero, scale: 0.90, child: EventsSection(onEventTap: widget.onEventTap)),
              const SizedBox(height: 18),
              Appear(index: 1, offset: const Offset(0, -0.10), scale: 0.94, child: HomeRecentlyViewedSection(onExperienceTap: widget.onExperienceTap)),
              const SizedBox(height: 18),
              const Appear(index: 2, offset: Offset(0.12, 0), child: HomeArtisansSection()),
              const SizedBox(height: 18),
              const Appear(index: 3, offset: Offset(0.18, 0), child: HomeReelsSection()),
              const SizedBox(height: 16),
            ],
          ),
        );
      },
    );
  }

  Widget _buildEmptyState(Color inkSoft) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: [
          const SizedBox(height: 40),
          AppIcon(
              icon: AppIcons.discover, color: inkSoft, size: 48),
          const SizedBox(height: 16),
          Text(
            'Aucune expérience disponible pour le moment.',
            style: TextStyle(fontSize: 15, color: inkSoft),
          ),
          const SizedBox(height: 6),
          Text(
            "Reviens bientôt, de nouvelles expériences arrivent !",
            style:
                TextStyle(fontSize: 13, color: inkSoft.withValues(alpha: 0.7)),
          ),
        ],
      ),
    );
  }
}

final List<Experience> _featuredBeninExperiences = [
  const Experience(
    id: 'exp-ouidah',
    title: 'Soirée de contes autour d’un feu de bois',
    tagline: 'Quand les étoiles illuminent les histoires de nos ancêtres.',
    description:
        'Une veillée traditionnelle au clair de lune avec les conteurs de Ouidah.',
    city: 'Ouidah',
    category: 'culture',
    guideName: 'Sênan',
    guideId: 'guide-ouidah',
    images: [
      'https://images.unsplash.com/photo-1517824806704-9040b037703b?q=80&w=700&auto=format&fit=crop'
    ],
    videos: [],
    rating: 4.9,
    reviewCount: 24,
    duration: '2h30',
    groupSize: '4-12 personnes',
    priceFcfa: 12000,
    latitude: 6.3631,
    longitude: 2.0851,
  ),
  const Experience(
    id: 'exp-porto-novo',
    title: 'Balade en pirogue au fil des rivières sacrées',
    tagline: 'Explore la nature et les traditions autour des rivières.',
    description: 'Navigation douce sur l’Ouémé et découverte de la mangrove.',
    city: 'Porto-Novo',
    category: 'nature',
    guideName: 'Dossou',
    guideId: 'guide-porto',
    images: [
      'https://images.unsplash.com/photo-1544551763-46a013bb70d5?q=80&w=700&auto=format&fit=crop'
    ],
    videos: [],
    rating: 4.8,
    reviewCount: 19,
    duration: '3h',
    groupSize: '2-8 personnes',
    priceFcfa: 15000,
    latitude: 6.4969,
    longitude: 2.6289,
  ),
  const Experience(
    id: 'exp-abomey',
    title: 'Atelier de poterie traditionnelle',
    tagline: 'Crée ton propre objet en argile avec des artisans passionnés.',
    description:
        'Immersion au cœur de la cité historique pour apprendre le modelage de l’argile.',
    city: 'Abomey',
    category: 'artisanat',
    guideName: 'Fêmi',
    guideId: 'guide-abomey',
    images: [
      'https://images.unsplash.com/photo-1578749556568-bc2c40e68b61?q=80&w=700&auto=format&fit=crop'
    ],
    videos: [],
    rating: 5.0,
    reviewCount: 31,
    duration: '2h',
    groupSize: '2-6 personnes',
    priceFcfa: 10000,
    latitude: 7.1829,
    longitude: 1.9912,
  ),
  const Experience(
    id: 'exp-ganvie',
    title: 'Découverte du lac Nokoué et de Ganvié',
    tagline: 'Visite le village lacustre et rencontre ses habitants.',
    description:
        'La Venise d’Afrique à fleur d’eau, entre marchés flottants et pirogues.',
    city: 'Ganvié',
    category: 'decouverte',
    guideName: 'Koffi',
    guideId: 'guide-ganvie',
    images: [
      'https://images.unsplash.com/photo-1507525428034-b723cf961d3e?q=80&w=700&auto=format&fit=crop'
    ],
    videos: [],
    rating: 4.9,
    reviewCount: 42,
    duration: '4h',
    groupSize: '2-10 personnes',
    priceFcfa: 18000,
    latitude: 6.4667,
    longitude: 2.6000,
  ),
];

class _DesktopHeroSection extends StatelessWidget {
  final List<Experience> topExperiences;
  final void Function(Experience) onExperienceTap;

  const _DesktopHeroSection(
      {required this.topExperiences, required this.onExperienceTap});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 45% Carousel
        const Expanded(
          flex: 45,
          child: _HeroCarousel(),
        ),
        const SizedBox(width: 20),
        // 55% Right block
        Expanded(
          flex: 55,
          child: SizedBox(
            height: 240, // Match the carousel height approximately
            child: topExperiences.isEmpty
                ? const SizedBox()
                : Column(
                    children: [
                      Expanded(
                        flex: 12,
                        child: ExperienceCard(
                          experience: topExperiences[0],
                          onTap: () => onExperienceTap(topExperiences[0]),
                          height: null, // Let it expand
                        ),
                      ),
                      const SizedBox(height: 16),
                      Expanded(
                        flex: 10,
                        child: Row(
                          children: [
                            if (topExperiences.length > 1)
                              Expanded(
                                child: ExperienceCard(
                                  experience: topExperiences[1],
                                  onTap: () =>
                                      onExperienceTap(topExperiences[1]),
                                  height: null,
                                ),
                              ),
                            const SizedBox(width: 16),
                            if (topExperiences.length > 2)
                              Expanded(
                                child: ExperienceCard(
                                  experience: topExperiences[2],
                                  onTap: () =>
                                      onExperienceTap(topExperiences[2]),
                                  height: null,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }
}

class _MagazineGrid extends StatelessWidget {
  final List<Experience> experiences;
  final void Function(Experience) onExperienceTap;

  const _MagazineGrid(
      {required this.experiences, required this.onExperienceTap});

  @override
  Widget build(BuildContext context) {
    if (experiences.isEmpty) return const SizedBox();

    // Microsoft Start style asymmetrical grid
    // Row 1: Large (left, 2 flex), 2 Small (right, column, 1 flex each)
    // Row 2: 3 Medium (1 flex each)
    // For simplicity, we just use Row and Column based on how many items we have.

    return Column(
      children: [
        if (experiences.isNotEmpty)
          SizedBox(
            height: 300,
            child: Row(
              children: [
                Expanded(
                  flex: 2,
                  child: ExperienceCard(
                    experience: experiences[0],
                    onTap: () => onExperienceTap(experiences[0]),
                    height: null,
                  ),
                ),
                if (experiences.length > 1) const SizedBox(width: 16),
                if (experiences.length > 1)
                  Expanded(
                    flex: 1,
                    child: Column(
                      children: [
                        Expanded(
                          child: ExperienceCard(
                            experience: experiences[1],
                            onTap: () => onExperienceTap(experiences[1]),
                            height: null,
                          ),
                        ),
                        if (experiences.length > 2) const SizedBox(height: 16),
                        if (experiences.length > 2)
                          Expanded(
                            child: ExperienceCard(
                              experience: experiences[2],
                              onTap: () => onExperienceTap(experiences[2]),
                              height: null,
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        if (experiences.length > 3) const SizedBox(height: 16),
        if (experiences.length > 3)
          SizedBox(
            height: 220,
            child: Row(
              children: [
                Expanded(
                  child: ExperienceCard(
                    experience: experiences[3],
                    onTap: () => onExperienceTap(experiences[3]),
                    height: null,
                  ),
                ),
                if (experiences.length > 4) const SizedBox(width: 16),
                if (experiences.length > 4)
                  Expanded(
                    child: ExperienceCard(
                      experience: experiences[4],
                      onTap: () => onExperienceTap(experiences[4]),
                      height: null,
                    ),
                  ),
                if (experiences.length > 5) const SizedBox(width: 16),
                if (experiences.length > 5)
                  Expanded(
                    child: ExperienceCard(
                      experience: experiences[5],
                      onTap: () => onExperienceTap(experiences[5]),
                      height: null,
                    ),
                  ),
              ],
            ),
          ),
      ],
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
      // Garder l'espace du carrousel sans bloquer l'accueil avec un spinner
      // pendant que le réseau charge les slides.
      loading: () => const SizedBox(height: 230),
      error: (_, __) => SizedBox(
        height: 230,
        child: Center(
          child: SectionLoadError(
            message: 'La sélection du moment ne charge pas.',
            onRetry: () => ref.invalidate(carouselSlidesProvider),
          ),
        ),
      ),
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
                                child: const Icon(Icons.broken_image_outlined,
                                    color: Colors.white38, size: 40),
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
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.45),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                      color:
                                          Colors.white.withValues(alpha: 0.3),
                                      width: 0.8),
                                ),
                                child: Text(
                                  slide.tag,
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600),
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
                                      shadows: [
                                        Shadow(
                                            color: Colors.black54,
                                            blurRadius: 8)
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    slide.subtitle,
                                    style: TextStyle(
                                      color:
                                          Colors.white.withValues(alpha: 0.88),
                                      fontSize: 12.5,
                                      shadows: const [
                                        Shadow(
                                            color: Colors.black45,
                                            blurRadius: 6)
                                      ],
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
