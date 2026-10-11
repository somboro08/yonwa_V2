import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:intl/intl.dart';
import 'package:video_player/video_player.dart';
import '../core/constants/app_colors.dart';
import '../models/immersive_series.dart';
import '../providers/immersive_series_provider.dart';
import '../screens/immersive_gallery_screen.dart';
import '../screens/artisan_media_manager_screen.dart';

import '../providers/auth_provider.dart';

class ArtisanMediaSection extends ConsumerWidget {
  final String artisanId;
  final String artisanName;

  const ArtisanMediaSection({
    super.key,
    required this.artisanId,
    required this.artisanName,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mediaAsync = ref.watch(artisanMediaProvider(artisanId));
    final mediaList = mediaAsync.valueOrNull ?? [];
    final currentUserId = ref.watch(authProvider).user?.id;
    final isOwnProfile = currentUserId != null && currentUserId == artisanId;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final inkSoft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Contenu de l\'Artisan (9:16)',
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: ink),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Vidéos et séries de $artisanName',
                      style: TextStyle(fontSize: 12, color: inkSoft),
                    ),
                  ],
                ),
              ),
              Row(
                children: [
                  if (isOwnProfile) ...[
                    GestureDetector(
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => ArtisanMediaManagerScreen(
                              artisanId: artisanId,
                              artisanName: artisanName,
                            ),
                          ),
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: AppColors.accentGold,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.add_rounded, color: Colors.black, size: 14),
                            SizedBox(width: 3),
                            Text(
                              'Publier',
                              style: TextStyle(color: Colors.black, fontSize: 11, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  if (mediaList.isNotEmpty)
                    GestureDetector(
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => ImmersiveGalleryScreen(
                              initialIndex: 0,
                              artisanId: artisanId,
                              initialItems: mediaList,
                            ),
                          ),
                        );
                      },
                      child: const Row(
                        children: [
                          Text(
                            'Voir plus',
                            style: TextStyle(color: AppColors.accentBlue, fontSize: 12, fontWeight: FontWeight.bold),
                          ),
                          Icon(Icons.arrow_forward_ios_rounded, color: AppColors.accentBlue, size: 11),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        if (mediaAsync.isLoading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (mediaList.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
              ),
              child: Column(
                children: [
                  Icon(Icons.video_collection_outlined, color: inkSoft, size: 36),
                  const SizedBox(height: 8),
                  Text(
                    'Aucune série immersive publiée pour le moment.',
                    style: TextStyle(fontSize: 13, color: inkSoft),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          )
        else
          // Horizontal 9:16 scrollable list
          SizedBox(
            height: 260,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: mediaList.length,
              itemBuilder: (context, index) {
                final item = mediaList[index];
                return Padding(
                  padding: const EdgeInsets.only(right: 14),
                  child: ArtisanMediaCard(
                    item: item,
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => ImmersiveGalleryScreen(
                            initialIndex: index,
                            artisanId: artisanId,
                            initialItems: mediaList,
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}

class ArtisanMediaCard extends StatelessWidget {
  final ImmersiveSeriesItem item;
  final VoidCallback onTap;

  const ArtisanMediaCard({
    super.key,
    required this.item,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final formattedDate = DateFormat('dd MMM à HH:mm').format(item.createdAt);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 145, // Maintains ~9:16 aspect ratio with height 260
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          boxShadow: const [
            BoxShadow(color: Colors.black26, blurRadius: 6, offset: Offset(0, 3)),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: AspectRatio(
          aspectRatio: 9 / 16,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Media thumbnail
              if (item.isVideo && item.thumbnailUrl != null && item.thumbnailUrl!.isNotEmpty)
                CachedNetworkImage(
                  imageUrl: item.thumbnailUrl!,
                  fit: BoxFit.cover,
                  placeholder: (_, __) =>
                      Container(color: const Color(0xFFE7E9ED)),
                  errorWidget: (_, __, ___) => Container(
                    color: const Color(0xFFE7E9ED),
                    child: const Icon(Icons.movie_rounded, color: Colors.black45, size: 36),
                  ),
                )
              else if (item.isVideo)
                _InlineVideoPreview(url: item.mediaUrl)
              else
                CachedNetworkImage(
                  imageUrl: item.mediaUrl,
                  fit: BoxFit.cover,
                  placeholder: (_, __) => Container(color: const Color(0xFFE7E9ED)),
                  errorWidget: (_, __, ___) => Container(
                    color: const Color(0xFFE7E9ED),
                    child: const Icon(Icons.broken_image_outlined, color: Colors.black45, size: 36),
                  ),
                ),

              // Gradient Overlay
              Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black45,
                      Colors.transparent,
                      Colors.black87,
                    ],
                    stops: [0.0, 0.4, 1.0],
                  ),
                ),
              ),

              // Top right: Video badge + Duration if video
              Positioned(
                top: 8,
                right: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.65),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.white24, width: 0.8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        item.isVideo ? Icons.play_arrow_rounded : Icons.image_rounded,
                        color: Colors.white,
                        size: 12,
                      ),
                      if (item.isVideo && item.duration != null) ...[
                        const SizedBox(width: 3),
                        Text(
                          item.duration!,
                          style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              // Bottom Metadata (Date, Views, Likes, Comments)
              Positioned(
                left: 8,
                right: 8,
                bottom: 8,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      formattedDate,
                      style: const TextStyle(color: Colors.white70, fontSize: 9.5),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.remove_red_eye_rounded, color: Colors.white70, size: 11),
                            const SizedBox(width: 3),
                            Text('${item.viewsCount}', style: const TextStyle(color: Colors.white, fontSize: 10)),
                          ],
                        ),
                        Row(
                          children: [
                            const Icon(Icons.favorite_rounded, color: Colors.redAccent, size: 11),
                            const SizedBox(width: 2),
                            Text('${item.likesCount}', style: const TextStyle(color: Colors.white, fontSize: 10)),
                            const SizedBox(width: 6),
                            const Icon(Icons.chat_bubble_outline_rounded, color: Colors.white, size: 11),
                            const SizedBox(width: 2),
                            Text('${item.commentsCount}', style: const TextStyle(color: Colors.white, fontSize: 10)),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InlineVideoPreview extends StatefulWidget {
  final String url;
  const _InlineVideoPreview({required this.url});

  @override
  State<_InlineVideoPreview> createState() => _InlineVideoPreviewState();
}

class _InlineVideoPreviewState extends State<_InlineVideoPreview> {
  VideoPlayerController? _controller;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final controller = VideoPlayerController.networkUrl(Uri.parse(widget.url));
      _controller = controller;
      await controller.initialize().timeout(const Duration(seconds: 10));
      await controller.pause();
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void didUpdateWidget(covariant _InlineVideoPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _controller?.dispose();
      _controller = null;
      _failed = false;
      _load();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (_failed || controller == null || !controller.value.isInitialized) {
      return ColoredBox(
        color: const Color(0xFFE7E9ED),
        child: Center(child: Icon(_failed ? Icons.videocam_off_outlined : Icons.play_circle_outline_rounded, color: Colors.black45, size: 38)),
      );
    }
    return ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: controller.value.size.width,
          height: controller.value.size.height,
          child: VideoPlayer(controller),
        ),
      ),
    );
  }
}
