import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:hugeicons/hugeicons.dart';
import '../core/constants/app_colors.dart';
import '../providers/experiences_provider.dart';
import '../providers/preferences_provider.dart';
import '../widgets/experience_card.dart';
import '../widgets/skeleton_loader.dart';
import '../widgets/onboarding_sheet.dart';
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
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        isDismissible: false,
        enableDrag: false,
        builder: (context) => OnboardingSheet(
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
          const SizedBox(height: 22),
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
                : Padding(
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
                  ),
          ),
        ],
      ),
    );
  }
}

// ────────────────────────────────────────────────────────────────────────────
// Carrousel héro : 15 slides Supabase, auto-défilement fluide
// ────────────────────────────────────────────────────────────────────────────
class _HeroCarousel extends StatefulWidget {
  const _HeroCarousel();

  @override
  State<_HeroCarousel> createState() => _HeroCarouselState();
}

class _HeroCarouselState extends State<_HeroCarousel> {
  late final PageController _controller;
  int _current = 0;
  Timer? _timer;

  // 15 slides avec images du bucket Supabase (hero10 → hero24) + labels béninois
  static const List<Map<String, String>> _slides = [
    {
      'image': 'https://wqotcsmbisxsjbybhhdn.supabase.co/storage/v1/object/public/images/hero10.jpeg',
      'title': 'Vibrez au rythme du Bénin',
      'subtitle': 'Danses, sculptures, traditions vivantes',
      'tag': 'Cotonou',
    },
    {
      'image': 'https://wqotcsmbisxsjbybhhdn.supabase.co/storage/v1/object/public/images/hero11.jpeg',
      'title': "L'artisanat comme vous ne l'avez jamais vu",
      'subtitle': 'Rencontrez les mains qui créent',
      'tag': 'Abomey',
    },
    {
      'image': 'https://wqotcsmbisxsjbybhhdn.supabase.co/storage/v1/object/public/images/hero12.jpeg',
      'title': 'Goûtez à un savoir-faire millénaire',
      'subtitle': 'Des expériences authentiques, partout au Bénin',
      'tag': 'Porto-Novo',
    },
    {
      'image': 'https://wqotcsmbisxsjbybhhdn.supabase.co/storage/v1/object/public/images/hero13.jpeg',
      'title': 'Secrets du lac Nokoué',
      'subtitle': 'Ganvié, la Venise de l\'Afrique',
      'tag': 'Ganvié',
    },
    {
      'image': 'https://wqotcsmbisxsjbybhhdn.supabase.co/storage/v1/object/public/images/hero14.jpeg',
      'title': 'La mémoire des Rois',
      'subtitle': 'Palais royaux d\'Abomey, patrimoine UNESCO',
      'tag': 'Abomey',
    },
    {
      'image': 'https://wqotcsmbisxsjbybhhdn.supabase.co/storage/v1/object/public/images/hero15.jpeg',
      'title': 'Porte du Non-Retour',
      'subtitle': 'Mémoire, spiritualité et réconciliation à Ouidah',
      'tag': 'Ouidah',
    },
    {
      'image': 'https://wqotcsmbisxsjbybhhdn.supabase.co/storage/v1/object/public/images/hero16.jpeg',
      'title': 'Forêt Sacrée de Kpasse',
      'subtitle': 'Un sanctuaire vivant au cœur d\'Ouidah',
      'tag': 'Ouidah',
    },
    {
      'image': 'https://wqotcsmbisxsjbybhhdn.supabase.co/storage/v1/object/public/images/hero17.jpeg',
      'title': 'Tissage traditionnel',
      'subtitle': 'L\'art du pagne tissé à la main',
      'tag': 'Bohicon',
    },
    {
      'image': 'https://wqotcsmbisxsjbybhhdn.supabase.co/storage/v1/object/public/images/hero18.jpeg',
      'title': 'Gastronomie béninoise',
      'subtitle': 'Saveurs d\'ici, recettes d\'antan',
      'tag': 'Cotonou',
    },
    {
      'image': 'https://wqotcsmbisxsjbybhhdn.supabase.co/storage/v1/object/public/images/hero19.jpeg',
      'title': 'Sculpture sur bois',
      'subtitle': 'Des œuvres taillées dans l\'âme du Bénin',
      'tag': 'Abomey',
    },
    {
      'image': 'https://wqotcsmbisxsjbybhhdn.supabase.co/storage/v1/object/public/images/hero20.jpeg',
      'title': 'Immersion dans la pirogue',
      'subtitle': 'Traversée lacustre à l\'aube sur le lac Ahémé',
      'tag': 'Possotomé',
    },
    {
      'image': 'https://wqotcsmbisxsjbybhhdn.supabase.co/storage/v1/object/public/images/hero21.jpeg',
      'title': 'Broderie et couture',
      'subtitle': 'La haute couture africaine à Cotonou',
      'tag': 'Cotonou',
    },
    {
      'image': 'https://wqotcsmbisxsjbybhhdn.supabase.co/storage/v1/object/public/images/hero22.jpeg',
      'title': 'Musée d\'Histoire de Ouidah',
      'subtitle': 'Revivez l\'époque de la traite et de la résistance',
      'tag': 'Ouidah',
    },
    {
      'image': 'https://wqotcsmbisxsjbybhhdn.supabase.co/storage/v1/object/public/images/hero23.jpeg',
      'title': 'Production de sel traditionnel',
      'subtitle': 'Un savoir-faire côtier transmis de génération en génération',
      'tag': 'Grand-Popo',
    },
    {
      'image': 'https://wqotcsmbisxsjbybhhdn.supabase.co/storage/v1/object/public/images/hero24.jpeg',
      'title': 'Cérémonie Vodoun',
      'subtitle': 'Spiritualité, transe et couleurs — une expérience unique',
      'tag': 'Ouidah',
    },
  ];

  @override
  void initState() {
    super.initState();
    // viewportFraction élevé → cartes quasi plein écran avec léger aperçu latéral
    _controller = PageController(viewportFraction: 0.93, initialPage: 0);
    _startAutoPlay();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _startAutoPlay() {
    _timer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted || !_controller.hasClients) return;
      final next = (_current + 1) % _slides.length;
      _controller.animateToPage(
        next,
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          height: 230,
          child: PageView.builder(
            controller: _controller,
            onPageChanged: (i) => setState(() => _current = i),
            itemCount: _slides.length,
            itemBuilder: (context, i) {
              final slide = _slides[i];
              return AnimatedBuilder(
                animation: _controller,
                builder: (context, child) {
                  // Légère mise à l'échelle de la carte active pour effet depth
                  double scale = 1.0;
                  if (_controller.position.haveDimensions) {
                    final diff = (_controller.page! - i).abs();
                    scale = (1.0 - (diff * 0.04)).clamp(0.94, 1.0);
                  }
                  return Transform.scale(
                    scale: scale,
                    child: child,
                  );
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(22),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        // Image Supabase
                        CachedNetworkImage(
                          imageUrl: slide['image']!,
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
                        // Gradient sombre en bas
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
                        // Tag ville en haut à droite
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
                              slide['tag']!,
                              style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ),
                        // Titre + sous-titre
                        Positioned(
                          left: 18,
                          right: 18,
                          bottom: 18,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                slide['title']!,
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
                                slide['subtitle']!,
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
        // Indicateurs de pagination animés
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(
            _slides.length,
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
  }
}
