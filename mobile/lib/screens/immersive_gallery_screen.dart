import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:video_player/video_player.dart';
import 'package:hugeicons/hugeicons.dart';
import '../core/constants/app_colors.dart';
import '../models/immersive_series.dart';
import '../providers/immersive_series_provider.dart';
import '../widgets/immersive_comments_sheet.dart';
import 'artisan_profile_screen.dart';

class ImmersiveGalleryScreen extends ConsumerStatefulWidget {
  final int initialIndex;
  final String? artisanId;
  final List<ImmersiveSeriesItem>? initialItems;

  const ImmersiveGalleryScreen({
    super.key,
    this.initialIndex = 0,
    this.artisanId,
    this.initialItems,
  });

  @override
  ConsumerState<ImmersiveGalleryScreen> createState() =>
      _ImmersiveGalleryScreenState();
}

class _ImmersiveGalleryScreenState
    extends ConsumerState<ImmersiveGalleryScreen> {
  late PageController _pageController;
  int _currentIndex = 0;
  bool _isDownloading = false;
  final Set<String> _viewedItemIds = {};

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
    WidgetsBinding.instance.addPostFrameCallback((_) => _recordView(_currentIndex));
  }

  void _recordView(int index) {
    final items = widget.initialItems;
    final visibleItems = items != null && items.isNotEmpty
        ? items
        : (ref.read(immersiveSeriesListProvider));
    if (index < 0 || index >= visibleItems.length) return;
    final id = visibleItems[index].id;
    if (_viewedItemIds.add(id)) {
      ref.read(immersiveSeriesProvider.notifier).incrementView(id).catchError((_) {});
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _handleDownload(ImmersiveSeriesItem item) {
    if (!item.allowDownload) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Row(
            children: [
              Icon(Icons.lock_outline, color: Colors.orange, size: 24),
              SizedBox(width: 8),
              Text('Téléchargement restreint'),
            ],
          ),
          content: Text(
            'L\'artisan (${item.artisanName}) n\'a pas autorisé le téléchargement direct de cette série d\'expérience.',
            style: const TextStyle(fontSize: 14),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('J\'ai compris'),
            ),
          ],
        ),
      );
      return;
    }

    // Process download simulation / feedback
    setState(() => _isDownloading = true);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                  strokeWidth: 2, color: Colors.white),
            ),
            const SizedBox(width: 12),
            Expanded(
                child: Text('Téléchargement de "${item.title}" en cours...')),
          ],
        ),
        duration: const Duration(seconds: 2),
      ),
    );

    Future.delayed(const Duration(seconds: 2), () {
      if (!mounted) return;
      setState(() => _isDownloading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.green.shade800,
          content: Row(
            children: [
              const Icon(Icons.check_circle, color: Colors.white),
              const SizedBox(width: 12),
              Expanded(
                  child: Text(
                      'Média enregistré avec succès dans votre galerie !')),
            ],
          ),
        ),
      );
    });
  }

  void _openComments(ImmersiveSeriesItem item) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => ImmersiveCommentsSheet(item: item),
    );
  }

  @override
  Widget build(BuildContext context) {
    List<ImmersiveSeriesItem> series = [];
    if (widget.initialItems != null && widget.initialItems!.isNotEmpty) {
      final latest = ref.watch(immersiveSeriesListProvider);
      series = widget.initialItems!.map((item) {
        return latest.firstWhere((updated) => updated.id == item.id,
            orElse: () => item);
      }).toList();
    } else if (widget.artisanId != null && widget.artisanId!.isNotEmpty) {
      final artisanAsync = ref.watch(artisanMediaProvider(widget.artisanId!));
      series = artisanAsync.valueOrNull ?? [];
    } else {
      series = ref.watch(immersiveSeriesListProvider);
    }

    if (series.isEmpty) {
      return Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
            backgroundColor: Colors.transparent,
            iconTheme: const IconThemeData(color: Colors.white)),
        body: const Center(
          child: Text('Aucune série immersive disponible.',
              style: TextStyle(color: Colors.white)),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // TikTok-style page view
          PageView.builder(
            controller: _pageController,
            scrollDirection: Axis.vertical,
            itemCount: series.length,
            onPageChanged: (i) {
              setState(() => _currentIndex = i);
              _recordView(i);
            },
            itemBuilder: (context, index) {
              final item = series[index];
              return _ImmersivePageItem(
                key: ValueKey(item.id),
                item: item,
                isActive: index == _currentIndex,
                onLike: () => ref
                    .read(immersiveSeriesProvider.notifier)
                    .toggleLike(item.id),
                onSave: () => ref
                    .read(immersiveSeriesProvider.notifier)
                    .toggleSave(item.id),
                onComment: () => _openComments(item),
                onDownload: () => _handleDownload(item),
                onArtisanTap: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => ArtisanProfileScreen(artisanId: item.artisanId),
                )),
                isDownloading: _isDownloading && index == _currentIndex,
              );
            },
          ),

          // Header Bar
          Positioned(
            top: MediaQuery.of(context).padding.top + 8,
            left: 16,
            right: 16,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                GestureDetector(
                  onTap: () => Navigator.of(context).pop(),
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.5),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.arrow_back,
                        color: Colors.white, size: 20),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.5),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white24),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.movie_filter_rounded,
                          color: AppColors.accentGold, size: 16),
                      const SizedBox(width: 6),
                      const Text(
                        'Séries Immersives',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${_currentIndex + 1}/${series.length}',
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 36),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ImmersivePageItem extends StatefulWidget {
  final ImmersiveSeriesItem item;
  final bool isActive;
  final VoidCallback onLike;
  final VoidCallback onSave;
  final VoidCallback onComment;
  final VoidCallback onDownload;
  final VoidCallback onArtisanTap;
  final bool isDownloading;

  const _ImmersivePageItem({
    super.key,
    required this.item,
    required this.isActive,
    required this.onLike,
    required this.onSave,
    required this.onComment,
    required this.onDownload,
    required this.onArtisanTap,
    required this.isDownloading,
  });

  @override
  State<_ImmersivePageItem> createState() => _ImmersivePageItemState();
}

class _ImmersivePageItemState extends State<_ImmersivePageItem> {
  VideoPlayerController? _videoController;
  bool _isVideoInitialized = false;
  bool _mediaFailed = false;

  @override
  void initState() {
    super.initState();
    if (widget.item.isVideo) {
      _initVideo();
    }
  }

  Future<void> _initVideo() async {
    try {
      _videoController =
          VideoPlayerController.networkUrl(Uri.parse(widget.item.mediaUrl));
      await _videoController!.initialize().timeout(const Duration(seconds: 12));
      _videoController!.setLooping(true);
      if (widget.isActive) _videoController!.play();
      if (mounted) setState(() => _isVideoInitialized = true);
    } catch (_) {
      _videoController?.dispose();
      _videoController = null;
      if (mounted) setState(() => _mediaFailed = true);
    }
  }

  @override
  void didUpdateWidget(covariant _ImmersivePageItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.item.id != widget.item.id) {
      _videoController?.dispose();
      _videoController = null;
      _isVideoInitialized = false;
      _mediaFailed = false;
      if (widget.item.isVideo) _initVideo();
      return;
    }
    if (widget.item.isVideo && _videoController != null) {
      if (widget.isActive) {
        _videoController!.play();
      } else {
        _videoController!.pause();
      }
    }
  }

  @override
  void dispose() {
    _videoController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;

    return Stack(
      fit: StackFit.expand,
      children: [
        // Media viewer
        if (item.isVideo)
          _isVideoInitialized && _videoController != null
              ? Center(
                  child: AspectRatio(
                    aspectRatio: _videoController!.value.aspectRatio,
                    child: VideoPlayer(_videoController!),
                  ),
                )
              : _mediaFailed
                  ? const Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.videocam_off_outlined,
                              color: Colors.white70, size: 42),
                          SizedBox(height: 10),
                          Text('Cette vidÃ©o est momentanÃ©ment indisponible.',
                              style: TextStyle(color: Colors.white70)),
                        ],
                      ),
                    )
                  : const Center(
                      child: CircularProgressIndicator(color: Colors.white))
        else
          CachedNetworkImage(
            imageUrl: item.mediaUrl,
            fit: BoxFit.cover,
            placeholder: (_, __) => const Center(
                child: CircularProgressIndicator(color: Colors.white)),
            errorWidget: (_, __, ___) => const Center(
                child:
                    Icon(Icons.broken_image, color: Colors.white54, size: 48)),
          ),

        // Gradient overlay
        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.black.withOpacity(0.4),
                Colors.transparent,
                Colors.black.withOpacity(0.85),
              ],
              stops: const [0.0, 0.4, 1.0],
            ),
          ),
        ),

        // Right side action bar (Like, Comment, Save, Download)
        Positioned(
          right: 16,
          bottom: 110,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Like
              _ActionButton(
                icon: item.isLiked
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                color: item.isLiked ? Colors.redAccent : Colors.white,
                label: '${item.likesCount}',
                onTap: widget.onLike,
              ),
              const SizedBox(height: 18),

              // Comment
              _ActionButton(
                icon: HugeIcons.strokeRoundedComment01,
                color: Colors.white,
                label: '${item.commentsCount}',
                onTap: widget.onComment,
              ),
              const SizedBox(height: 18),

              // Save / Bookmark
              _ActionButton(
                icon: item.isSaved
                    ? Icons.bookmark_rounded
                    : Icons.bookmark_border_rounded,
                color: item.isSaved ? AppColors.accentGold : Colors.white,
                label: item.isSaved ? 'Enregistré' : 'Sauver',
                onTap: widget.onSave,
              ),
              const SizedBox(height: 18),

              // Download
              _ActionButton(
                icon: widget.isDownloading
                    ? Icons.downloading_rounded
                    : item.allowDownload
                        ? Icons.download_rounded
                        : Icons.lock_outline_rounded,
                color:
                    item.allowDownload ? AppColors.accentBlue : Colors.white54,
                label: item.allowDownload ? 'Télécharger' : 'Protegé',
                onTap: widget.onDownload,
              ),
            ],
          ),
        ),

        // Bottom Info bar (Artisan info, Title, Description, Badges)
        Positioned(
          left: 16,
          right: 90,
          bottom: 40,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InkWell(
                onTap: widget.onArtisanTap,
                borderRadius: BorderRadius.circular(24),
                child: Row(
                  children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundImage: item.artisanAvatar != null
                        ? NetworkImage(item.artisanAvatar!)
                        : null,
                    backgroundColor: AppColors.accentBlue,
                    child: item.artisanAvatar == null
                        ? Text(item.artisanName[0].toUpperCase(),
                            style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold))
                        : null,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.artisanName,
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 15),
                        ),
                        Text(
                          '📍 ${item.city} • ${item.category}',
                          style: const TextStyle(
                              color: Colors.white70, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                item.title,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                item.description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    color: Colors.white70, fontSize: 13, height: 1.3),
              ),
              const SizedBox(height: 10),

              // Download permission tag badge
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: item.allowDownload
                      ? Colors.green.withOpacity(0.2)
                      : Colors.orange.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color: item.allowDownload
                          ? Colors.greenAccent
                          : Colors.orangeAccent,
                      width: 0.8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      item.allowDownload
                          ? Icons.check_circle_outline
                          : Icons.lock_clock,
                      color: item.allowDownload
                          ? Colors.greenAccent
                          : Colors.orangeAccent,
                      size: 12,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      item.allowDownload
                          ? 'Téléchargement autorisé par l\'artisan'
                          : 'Téléchargement restreint par l\'artisan',
                      style: TextStyle(
                        color: item.allowDownload
                            ? Colors.greenAccent
                            : Colors.orangeAccent,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ActionButton extends StatelessWidget {
  final dynamic icon;
  final Color color;
  final String label;
  final VoidCallback onTap;

  const _ActionButton({
    required this.icon,
    required this.color,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.4),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white12),
            ),
            child: icon is IconData
                ? Icon(icon, color: color, size: 24)
                : HugeIcon(icon: icon, color: color, size: 24),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(
                color: Colors.white, fontSize: 11, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }
}
