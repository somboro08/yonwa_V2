import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../core/icons/app_icons.dart';
import 'package:intl/intl.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';
import '../core/constants/app_colors.dart';
import '../core/navigation/yonwa_page_transition.dart';
import '../models/experience.dart';
import '../models/review.dart';
import '../providers/experiences_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/favorites_provider.dart';
import '../providers/reviews_provider.dart';
import '../providers/bookings_provider.dart';
import '../providers/messaging_provider.dart';
import '../providers/recent_experiences_provider.dart';
import '../providers/companion_provider.dart';
import '../providers/profile_provider.dart';
import '../widgets/skeleton_loader.dart';
import '../widgets/experience_card.dart';
import '../core/utils/adaptive_sheet.dart';
import '../widgets/auth_sheet.dart';
import '../widgets/ai_assistant_sheet.dart';
import 'booking_form_screen.dart';
import '../widgets/ticket_checkout_sheet.dart';
import 'artisan_profile_screen.dart';
import '../widgets/video_swipe_viewer.dart';
import '../widgets/artisan_media_section.dart';
import 'chat_screen.dart';

class ExperienceDetailScreen extends ConsumerStatefulWidget {
  final Experience experience;
  const ExperienceDetailScreen({super.key, required this.experience});

  @override
  ConsumerState<ExperienceDetailScreen> createState() =>
      _ExperienceDetailScreenState();
}

class _ExperienceDetailScreenState
    extends ConsumerState<ExperienceDetailScreen> {
  final _galleryController = PageController();
  final _commentController = TextEditingController();
  int _userRating = 5;
  int _currentMediaIndex = 0;
  int _totalMediaCount = 0;
  List<VideoPlayerController> _videoControllers = [];
  bool _videosReady = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(recentExperiencesProvider.notifier).record(widget.experience);
      _initVideos();
    });
  }

  Future<void> _initVideos() async {
    final videos = widget.experience.videos;
    if (videos.isEmpty) return;
    final controllers = <VideoPlayerController>[];
    for (final url in videos) {
      try {
        final ctrl = VideoPlayerController.networkUrl(Uri.parse(url));
        await ctrl.initialize();
        ctrl.setVolume(0);
        ctrl.setLooping(true);
        controllers.add(ctrl);
      } catch (_) {
        // skip failed video
      }
    }
    if (!mounted) {
      for (final c in controllers) {
        c.dispose();
      }
      return;
    }
    setState(() {
      _videoControllers = controllers;
      _videosReady = true;
      _totalMediaCount = controllers.length + widget.experience.images.length;
    });
    // Play first video if any
    if (controllers.isNotEmpty) {
      controllers.first.play();
    }
  }

  @override
  void dispose() {
    _galleryController.dispose();
    _commentController.dispose();
    for (final c in _videoControllers) {
      c.dispose();
    }
    super.dispose();
  }

  void _requireAuthThen(VoidCallback action) {
    final isAuthenticated = ref.read(authProvider).isAuthenticated;
    if (isAuthenticated) {
      action();
      return;
    }
    showAdaptiveSheet(
        context: context, builder: (context) => const AuthSheet());
  }

  Future<void> _submitReview() async {
    final reviewText = _commentController.text.trim();
    if (reviewText.isEmpty) return;

    try {
      await ref.read(reviewActionProvider.notifier).submitReview(
            experienceId: widget.experience.id,
            rating: _userRating,
            comment: reviewText,
          );
      _commentController.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Avis ajouté avec succès !')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Erreur : $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final exp = widget.experience;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final inkSoft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;
    final bg = isDark ? AppColors.darkBg : AppColors.lightBg;
    final categoryColor = AppColors.categoryColor(exp.category);

    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final suggestions = ref.watch(experiencesProvider);
    final artisanAvatarUrl = exp.guideId.isNotEmpty
        ? ref.watch(publicProfileProvider(exp.guideId)).valueOrNull?.avatarUrl
        : null;
    final isFav =
        ref.watch(favoriteIdsProvider).value?.contains(exp.id) ?? false;
    final reviewsAsync = ref.watch(reviewsProvider(exp.id));
    final userReviewAsync = ref.watch(userReviewProvider(exp.id));

    final screenHeight = MediaQuery.of(context).size.height;
    final expandedHeight = (screenHeight * 0.42).clamp(260.0, 400.0);
    final isDesktop = MediaQuery.of(context).size.width >= 720;

    return Scaffold(
      backgroundColor: bg,
      body: isDesktop
          ? Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: _buildContent(
                    exp,
                    isDark,
                    ink,
                    inkSoft,
                    bg,
                    categoryColor,
                    border,
                    suggestions,
                    isFav,
                    artisanAvatarUrl,
                    reviewsAsync,
                    userReviewAsync,
                    expandedHeight),
              ),
            )
          : _buildContent(
              exp,
              isDark,
              ink,
              inkSoft,
              bg,
              categoryColor,
              border,
              suggestions,
              isFav,
              artisanAvatarUrl,
              reviewsAsync,
              userReviewAsync,
              expandedHeight),
    );
  }

  Widget _buildContent(
      Experience exp,
      bool isDark,
      Color ink,
      Color inkSoft,
      Color bg,
      Color categoryColor,
      Color border,
      AsyncValue<List<Experience>> suggestions,
      bool isFav,
      String? artisanAvatarUrl,
      AsyncValue<List<Review>> reviewsAsync,
      AsyncValue<Review?> userReviewAsync,
      double expandedHeight) {
    final bookingCountAsync = ref.watch(experienceBookingsCountProvider(exp.id));
    return Column(
      children: [
        Expanded(
          child: CustomScrollView(
            slivers: [
              SliverAppBar(
                pinned: true,
                expandedHeight: expandedHeight,
                backgroundColor: bg,
                leading: Padding(
                    padding: const EdgeInsets.all(8),
                    child: _CircleButton(
                        icon: AppIcons.back,
                        onTap: () => Navigator.of(context).pop())),
                actions: [
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: _CircleButton(
                      icon: AppIcons.heart,
                      iconColor: isFav ? AppColors.accentRose : Colors.white,
                      onTap: () => _requireAuthThen(() {
                        ref
                            .read(favoriteToggleProvider.notifier)
                            .toggle(exp.id);
                      }),
                    ),
                  ),
                  if (exp.videos.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.all(8),
                      child: _CircleButton(
                        icon: AppIcons.play,
                        iconColor: Colors.white,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => VideoSwipeViewer(
                              videoUrls: exp.videos,
                              experienceTitle: exp.title,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
                flexibleSpace: FlexibleSpaceBar(
                  title: Builder(
                    builder: (context) {
                      final settings = context.dependOnInheritedWidgetOfExactType<
                          FlexibleSpaceBarSettings>();
                      final isCollapsed = settings != null &&
                          settings.currentExtent <= settings.minExtent + 24;
                      return AnimatedDefaultTextStyle(
                        duration: const Duration(milliseconds: 120),
                        style: TextStyle(
                          color: isCollapsed ? ink : Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          shadows: isCollapsed
                              ? const []
                              : const [Shadow(color: Colors.black54, blurRadius: 8)],
                        ),
                        child: Text(
                          exp.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    },
                  ),
                  titlePadding: EdgeInsetsDirectional.only(
                    start: 72,
                    end: exp.videos.isNotEmpty ? 128 : 72,
                    bottom: 16,
                  ),
                  collapseMode: CollapseMode.parallax,
                  background: Stack(
                    fit: StackFit.expand,
                    children: [
                      NotificationListener<ScrollNotification>(
                        onNotification: (_) => true,
                        child: PageView.builder(
                          controller: _galleryController,
                          scrollDirection: Axis.horizontal,
                          physics: const PageScrollPhysics(
                              parent: ClampingScrollPhysics()),
                          onPageChanged: (index) =>
                              setState(() => _currentMediaIndex = index),
                          itemCount: _totalMediaCount > 0
                              ? _totalMediaCount
                              : (exp.images.isNotEmpty ? exp.images.length : 1),
                          itemBuilder: (context, index) {
                            final videoCount = _videoControllers.length;
                            // Videos first
                            if (index < videoCount && _videosReady) {
                              final ctrl = _videoControllers[index];
                              if (ctrl.value.isInitialized) {
                                return Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    VideoPlayer(ctrl),
                                    // Badge "Message de l'artisan"
                                    Positioned(
                                      top: 12,
                                      left: 12,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10, vertical: 5),
                                        decoration: BoxDecoration(
                                          color: AppColors.accentBlue
                                              .withValues(alpha: 0.9),
                                          borderRadius:
                                              BorderRadius.circular(20),
                                        ),
                                        child: const Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(Icons.videocam,
                                                color: Colors.white, size: 12),
                                            SizedBox(width: 4),
                                            Text("Message de l'artisan",
                                                style: TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 10.5,
                                                    fontWeight:
                                                        FontWeight.w600)),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                );
                              }
                              return const Center(
                                  child: CircularProgressIndicator());
                            }
                            // Images after videos
                            final imageIndex = index - videoCount;
                            if (exp.images.isNotEmpty &&
                                imageIndex < exp.images.length) {
                              return CachedNetworkImage(
                                imageUrl: exp.images[imageIndex],
                                fit: BoxFit.cover,
                                placeholder: (context, url) =>
                                    const SkeletonBox(
                                        height: double.infinity,
                                        borderRadius: BorderRadius.zero),
                                errorWidget: (context, url, error) => Container(
                                  color: isDark
                                      ? AppColors.darkSurface
                                      : AppColors.lightSurfaceRaised,
                                  child: Center(
                                      child: AppIcon(
                                          icon: AppIcons.image,
                                          color: inkSoft,
                                          size: 44)),
                                ),
                              );
                            }
                            // Fallback
                            return Container(
                              color: isDark
                                  ? AppColors.darkSurface
                                  : AppColors.lightSurfaceRaised,
                              child: Center(
                                  child: AppIcon(
                                      icon: AppIcons.image,
                                      color: inkSoft,
                                      size: 44)),
                            );
                          },
                        ),
                      ),
                      IgnorePointer(
                        child: Container(
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Colors.transparent, Colors.black45],
                              stops: [0.6, 1.0],
                            ),
                          ),
                        ),
                      ),
                      if (_totalMediaCount > 1 ||
                          (_totalMediaCount == 0 && exp.images.length > 1))
                        Positioned(
                          bottom: 20,
                          left: 0,
                          right: 0,
                          child: IgnorePointer(
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: List.generate(
                                _totalMediaCount > 0
                                    ? _totalMediaCount
                                    : exp.images.length,
                                (i) => AnimatedContainer(
                                  duration: const Duration(milliseconds: 250),
                                  margin:
                                      const EdgeInsets.symmetric(horizontal: 4),
                                  width: _currentMediaIndex == i ? 18 : 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: _currentMediaIndex == i
                                        ? Colors.white
                                        : Colors.white.withValues(alpha: 0.5),
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Appear(index: 0, offset: const Offset(0, -0.12), child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(exp.tagline,
                          style: TextStyle(fontSize: 14, color: inkSoft)),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          children: [
                        InkWell(
                          onTap: exp.guideId.isEmpty
                              ? null
                              : () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => ArtisanProfileScreen(
                                          artisanId: exp.guideId),
                                    ),
                                  ),
                          borderRadius: BorderRadius.circular(16),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 27,
                                  backgroundColor: categoryColor.withValues(alpha: .14),
                                  backgroundImage: artisanAvatarUrl != null &&
                                          artisanAvatarUrl.isNotEmpty
                                      ? NetworkImage(artisanAvatarUrl)
                                      : null,
                                  child: artisanAvatarUrl == null ||
                                          artisanAvatarUrl.isEmpty
                                      ? Text(
                                          exp.guideName.isNotEmpty
                                              ? exp.guideName[0].toUpperCase()
                                              : '?',
                                          style: TextStyle(
                                            color: categoryColor,
                                            fontSize: 19,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        )
                                      : null,
                                ),
                                const SizedBox(width: 13),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        exp.guideName.isEmpty
                                            ? 'Artisan'
                                            : exp.guideName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w700,
                                          color: ink,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      const Text(
                                        'Accéder au profil de l’artisan',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: AppColors.accentBlue,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (exp.guideId.isNotEmpty)
                                  Icon(Icons.chevron_right_rounded,
                                      color: inkSoft, size: 22),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        // La ville et le contact sont regroupés sous le profil.
                        Row(
                          children: [
                            Flexible(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 7),
                                decoration: BoxDecoration(
                                  color: categoryColor.withValues(alpha: .10),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.location_on_outlined,
                                        size: 14, color: categoryColor),
                                    const SizedBox(width: 4),
                                    Flexible(
                                      child: Text(
                                        exp.city,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: categoryColor,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const Spacer(),
                            if (exp.guideId.isNotEmpty)
                              TextButton.icon(
                                onPressed: () => _openChat(exp),
                                icon: const Icon(Icons.chat_bubble_outline,
                                    size: 17),
                                label: const Text('Contacter'),
                                style: TextButton.styleFrom(
                                  foregroundColor: AppColors.accentBlue,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 8),
                                ),
                              ),
                          ],
                        ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.darkSurfaceRaised : AppColors.lightSurfaceRaised,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _InfoPill(icon: AppIcons.clock, label: exp.duration, ink: ink, isDark: isDark),
                            _InfoPill(icon: AppIcons.users, label: exp.groupSize, ink: ink, isDark: isDark),
                            _InfoPill(
                              icon: AppIcons.star,
                              label: '${(reviewsAsync.valueOrNull?.isNotEmpty ?? false) ? (reviewsAsync.valueOrNull!.fold<int>(0, (sum, review) => sum + review.rating) / reviewsAsync.valueOrNull!.length).toStringAsFixed(1) : '—'} · ${reviewsAsync.valueOrNull?.length ?? 0} avis',
                              ink: ink,
                              isDark: isDark,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.darkSurfaceRaised : AppColors.lightSurfaceRaised,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('À propos', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: ink)),
                            const SizedBox(height: 8),
                            _ExpandableDescription(description: exp.description, color: inkSoft),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      if (exp.latitude != 0 && exp.longitude != 0) ...[
                        Container(
                          height: 160,
                          decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: border)),
                          clipBehavior: Clip.antiAlias,
                          child: Stack(
                            children: [
                              FlutterMap(
                                options: MapOptions(
                                  initialCenter:
                                      LatLng(exp.latitude, exp.longitude),
                                  initialZoom: 14.0,
                                  interactionOptions: const InteractionOptions(
                                      flags: InteractiveFlag.all),
                                ),
                                children: [
                                  TileLayer(
                                    urlTemplate:
                                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                                    userAgentPackageName: 'com.yonwa.app',
                                  ),
                                  RichAttributionWidget(
                                    attributions: [
                                      TextSourceAttribution(
                                        '© OpenStreetMap contributors',
                                        onTap: () => launchUrl(Uri.parse(
                                            'https://www.openstreetmap.org/copyright')),
                                      ),
                                    ],
                                  ),
                                  MarkerLayer(
                                    markers: [
                                      Marker(
                                        point:
                                            LatLng(exp.latitude, exp.longitude),
                                        width: 40,
                                        height: 40,
                                        child: const Icon(Icons.location_pin,
                                            color: AppColors.accentBlue,
                                            size: 34),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              Positioned(
                                top: 8,
                                right: 8,
                                child: GestureDetector(
                                  onTap: () async {
                                    final uri = Uri.parse(
                                        'https://www.google.com/maps/dir/?api=1&destination=${exp.latitude},${exp.longitude}');
                                    if (await canLaunchUrl(uri)) {
                                      await launchUrl(uri,
                                          mode: LaunchMode.externalApplication);
                                    }
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 6),
                                    decoration: BoxDecoration(
                                        color: isDark
                                            ? AppColors.darkSurface
                                            : AppColors.lightSurface,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(color: border)),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const AppIcon(
                                            icon: AppIcons.navigation,
                                            color: AppColors.accentBlue,
                                            size: 14),
                                        const SizedBox(width: 4),
                                        Text('Itinéraire',
                                            style: TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w600,
                                                color: AppColors.accentBlue)),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),
                      ],
                      // Statistiques calculées à partir des données Supabase.
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.darkSurfaceRaised : AppColors.lightSurfaceRaised,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          children: [
                            Expanded(child: Column(children: [
                              Text('${reviewsAsync.valueOrNull?.length ?? 0}', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: ink)),
                              Text('avis', style: TextStyle(fontSize: 11, color: inkSoft)),
                            ])),
                            Container(width: 1, height: 32, color: border),
                            Expanded(child: Column(children: [
                              bookingCountAsync.when(
                                loading: () => Text('…', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: ink)),
                                error: (_, __) => Text('—', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: ink)),
                                data: (count) => Text('$count', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: ink)),
                              ),
                              Text('réservations', style: TextStyle(fontSize: 11, color: inkSoft)),
                            ])),
                            Container(width: 1, height: 32, color: border),
                            Expanded(child: Column(children: [
                              AppIcon(icon: AppIcons.users, color: AppColors.accentBlue, size: 18),
                              const SizedBox(height: 2),
                              Text('En direct', style: TextStyle(fontSize: 11, color: AppColors.accentBlue, fontWeight: FontWeight.w600)),
                            ])),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),

                      // Section Contenu de l'artisan (Format 9:16)
                      ArtisanMediaSection(
                        artisanId:
                            exp.guideId.isNotEmpty ? exp.guideId : 'guide_1',
                        artisanName: exp.guideName,
                      ),
                      const SizedBox(height: 24),
                      // Companion tip — savoir culturel contextuel
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                              colors: [
                                AppColors.accentBlue.withValues(alpha: 0.08),
                                AppColors.accentYellow.withValues(alpha: 0.05)
                              ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                              color:
                                  AppColors.accentBlue.withValues(alpha: 0.2)),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                  color: AppColors.accentYellow
                                      .withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(10)),
                              child: const Icon(Icons.lightbulb_outline,
                                  color: AppColors.accentYellow, size: 16),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Le savais-tu ?',
                                      style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.accentYellow)),
                                  const SizedBox(height: 4),
                                  Consumer(builder: (context, ref, _) {
                                    ref.read(companionSetContextProvider)(
                                        exp.category);
                                    final tip = ref.watch(companionTipProvider);
                                    return Text(tip,
                                        style: TextStyle(
                                            fontSize: 12.5,
                                            color: ink,
                                            height: 1.4));
                                  }),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      GestureDetector(
                        onTap: () => showAdaptiveSheet(
                            context: context,
                            builder: (context) =>
                                AiAssistantSheet(experienceContext: exp)),
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                              border: Border.all(
                                  color: isDark
                                      ? AppColors.darkBorder
                                      : AppColors.lightBorder),
                              borderRadius: BorderRadius.circular(16)),
                          child: Row(
                            children: [
                              const AppIcon(
                                  icon: AppIcons.assistant,
                                  color: AppColors.accentBlue,
                                  size: 18),
                              const SizedBox(width: 10),
                              Expanded(
                                  child: Text(
                                      "Demande à l'assistant à propos de cette expérience",
                                      style:
                                          TextStyle(fontSize: 13, color: ink))),
                              AppIcon(
                                  icon: AppIcons.chevronRight,
                                  color: inkSoft,
                                  size: 16),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 28),
                      Text('Avis de la communauté',
                          style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w600,
                              color: ink)),
                      const SizedBox(height: 12),

                      // Section pour poster un avis
                      userReviewAsync.when(
                        loading: () => const SizedBox.shrink(),
                        error: (e, st) => const SizedBox.shrink(),
                        data: (userReview) {
                          if (userReview != null) {
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 16),
                              child: Text(
                                  "Vous avez déjà noté cette expérience : ${userReview.rating}/5",
                                  style: TextStyle(
                                      color: inkSoft,
                                      fontSize: 13,
                                      fontStyle: FontStyle.italic)),
                            );
                          }
                          return ref.watch(authProvider).isAuthenticated
                              ? _buildReviewForm(isDark, ink, border)
                              : Padding(
                                  padding: const EdgeInsets.only(bottom: 16),
                                  child: TextButton(
                                    onPressed: () => showAdaptiveSheet(
                                        context: context,
                                        builder: (context) =>
                                            const AuthSheet()),
                                    child: const Text(
                                        "Connectez-vous pour laisser un avis"),
                                  ),
                                );
                        },
                      ),

                      // Liste des avis
                      reviewsAsync.when(
                        loading: () =>
                            const Center(child: CircularProgressIndicator()),
                        error: (e, st) => Text(
                            'Impossible de charger les avis.',
                            style: TextStyle(color: inkSoft)),
                        data: (reviews) {
                          if (reviews.isEmpty) {
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 16),
                              child: Text('Aucun avis pour le moment.',
                                  style:
                                      TextStyle(color: inkSoft, fontSize: 13)),
                            );
                          }
                          return Column(
                            children: reviews
                                .map((r) =>
                                    _buildReviewCard(r, ink, inkSoft, border))
                                .toList(),
                          );
                        },
                      ),

                      const SizedBox(height: 28),
                      Text('Expériences similaires',
                          style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w600,
                              color: ink)),
                      const SizedBox(height: 12),
                    ],
                  ),
                )),
              ),
              SliverToBoxAdapter(
                child: suggestions.when(
                  loading: () => const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 20),
                      child: ExperienceCardSkeleton()),
                  error: (e, st) => const SizedBox.shrink(),
                  data: (experiences) {
                    final others = experiences
                        .where(
                            (e) => e.id != exp.id && e.category == exp.category)
                        .take(3)
                        .toList();
                    if (others.isEmpty) return const SizedBox.shrink();
                    return SizedBox(
                      height: 230,
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        itemCount: others.length,
                        itemBuilder: (context, i) => Appear(
                          index: i,
                          offset: const Offset(0.16, 0),
                          scale: 0.95,
                          child: Padding(
                          padding: const EdgeInsets.only(right: 12),
                          child: SizedBox(
                              width: 220,
                              child: ExperienceCard(
                                  experience: others[i],
                                  onTap: () => Navigator.of(context)
                                      .pushReplacement(MaterialPageRoute(
                                          builder: (_) =>
                                              ExperienceDetailScreen(
                                                  experience: others[i]))))),
                        )),
                      ),
                    );
                  },
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 24)),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          decoration: BoxDecoration(
              color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
              border: Border(
                  top: BorderSide(
                      color: isDark
                          ? AppColors.darkBorder
                          : AppColors.lightBorder))),
          child: SafeArea(
            top: false,
            child: Row(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${exp.priceFcfa} FCFA',
                        style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: ink)),
                    Text('par personne',
                        style: TextStyle(fontSize: 11.5, color: inkSoft)),
                  ],
                ),
                const Spacer(),
                SizedBox(
                  width: 160,
                  child: ElevatedButton(
                    onPressed: () => _requireAuthThen(
                        () => showTicketCheckout(context, ref, exp)),
                    child: const Text('Acheter un ticket'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  void _openChat(Experience exp) async {
    final userId = ref.read(authProvider).user?.id;
    if (userId == null) {
      showAdaptiveSheet(
          context: context, builder: (context) => const AuthSheet());
      return;
    }
    if (exp.guideId.isEmpty) return;
    try {
      final conversation = await ref.read(createConversationProvider).call(
            bookingId: '',
            experienceId: exp.id,
            experienceTitle: exp.title,
            participantOne: userId,
            participantTwo: exp.guideId,
          );
      if (!context.mounted) return;
      Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => ChatScreen(conversation: conversation)));
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Erreur : $e')));
    }
  }

  Widget _buildReviewForm(bool isDark, Color ink, Color border) {
    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color:
            isDark ? AppColors.darkSurfaceRaised : AppColors.lightSurfaceRaised,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Donne ton avis',
              style: TextStyle(
                  fontSize: 14, fontWeight: FontWeight.bold, color: ink)),
          const SizedBox(height: 10),
          Row(
            children: List.generate(5, (index) {
              final starValue = index + 1;
              return GestureDetector(
                onTap: () => setState(() => _userRating = starValue),
                child: Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Icon(
                    starValue <= _userRating ? Icons.star : Icons.star_border,
                    color: AppColors.accentYellow,
                    size: 24,
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _commentController,
            maxLines: 2,
            decoration: const InputDecoration(
              hintText: 'Partage ton expérience...',
              border: OutlineInputBorder(),
              contentPadding: EdgeInsets.all(12),
            ),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton(
              onPressed: _submitReview,
              style: ElevatedButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8)),
              child: const Text('Publier', style: TextStyle(fontSize: 13)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReviewCard(
      Review review, Color ink, Color inkSoft, Color border) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 14,
                backgroundImage: review.userAvatarUrl != null &&
                        review.userAvatarUrl!.isNotEmpty
                    ? NetworkImage(review.userAvatarUrl!)
                    : null,
                child: review.userAvatarUrl == null ||
                        review.userAvatarUrl!.isEmpty
                    ? Text(
                        review.userName.isNotEmpty
                            ? review.userName[0].toUpperCase()
                            : 'U',
                        style: const TextStyle(fontSize: 10))
                    : null,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(review.userName,
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: ink)),
                    Text(
                        DateFormat('dd/MM/yyyy', 'fr_FR')
                            .format(review.createdAt),
                        style: TextStyle(fontSize: 10, color: inkSoft)),
                  ],
                ),
              ),
              Row(
                children: List.generate(
                    5,
                    (index) => Icon(
                          index < review.rating
                              ? Icons.star
                              : Icons.star_border,
                          color: AppColors.accentYellow,
                          size: 14,
                        )),
              ),
            ],
          ),
          if (review.comment != null && review.comment!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(review.comment!,
                style: TextStyle(fontSize: 13, color: ink, height: 1.4)),
          ],
        ],
      ),
    );
  }
}

class _ExpandableDescription extends StatefulWidget {
  final String description;
  final Color color;

  const _ExpandableDescription({
    required this.description,
    required this.color,
  });

  @override
  State<_ExpandableDescription> createState() =>
      _ExpandableDescriptionState();
}

class _ExpandableDescriptionState extends State<_ExpandableDescription> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final textStyle = TextStyle(fontSize: 14, color: widget.color, height: 1.5);
        final painter = TextPainter(
          text: TextSpan(text: widget.description, style: textStyle),
          maxLines: 3,
          textDirection: Directionality.of(context),
        )..layout(maxWidth: constraints.maxWidth);
        final canExpand = painter.didExceedMaxLines;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.description,
              maxLines: _expanded ? null : 3,
              overflow: _expanded ? TextOverflow.visible : TextOverflow.ellipsis,
              style: textStyle,
            ),
            if (canExpand) ...[
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => setState(() => _expanded = !_expanded),
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, 32),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(_expanded ? 'Réduire' : 'Lire plus'),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _CircleButton extends StatelessWidget {
  final dynamic icon;
  final Color? iconColor;
  final VoidCallback onTap;
  const _CircleButton(
      {required this.icon, required this.onTap, this.iconColor});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.35),
              shape: BoxShape.circle),
          child:
              AppIcon(icon: icon, color: iconColor ?? Colors.white, size: 18)),
    );
  }
}

class _InfoPill extends StatelessWidget {
  final dynamic icon;
  final String label;
  final Color ink;
  final bool isDark;
  const _InfoPill(
      {required this.icon,
      required this.label,
      required this.ink,
      required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
          color: isDark
              ? AppColors.darkSurfaceRaised
              : AppColors.lightSurfaceRaised,
          borderRadius: BorderRadius.circular(12)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        AppIcon(icon: icon, color: ink, size: 15),
        const SizedBox(width: 6),
        Text(label,
            style: TextStyle(
                fontSize: 12.5, color: ink, fontWeight: FontWeight.w500))
      ]),
    );
  }
}
