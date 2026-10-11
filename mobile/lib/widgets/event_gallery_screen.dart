import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:video_player/video_player.dart';
import 'package:hugeicons/hugeicons.dart';
import '../core/constants/app_colors.dart';
import '../models/event.dart';
import '../models/event_media.dart';
import '../providers/events_provider.dart';
import '../providers/auth_provider.dart';

class EventGalleryScreen extends ConsumerStatefulWidget {
  final Event event;
  final int initialIndex;

  const EventGalleryScreen(
      {super.key, required this.event, this.initialIndex = 0});

  @override
  ConsumerState<EventGalleryScreen> createState() => _EventGalleryScreenState();
}

class _EventGalleryScreenState extends ConsumerState<EventGalleryScreen> {
  late PageController _pageController;
  int _currentIndex = 0;
  final Map<String, bool> _likedMedia = {};
  final Map<String, int> _likeCounts = {};
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
    _loadLikes();
  }

  Future<void> _loadLikes() async {
    final service = ref.read(eventsServiceProvider);
    final authState = ref.read(authProvider);
    final mediaAsync = ref.read(eventMediaProvider(widget.event.id));

    mediaAsync.whenData((media) async {
      for (final item in media) {
        final count =
            await service.fetchLikeCount(widget.event.id, mediaId: item.id);
        if (mounted) setState(() => _likeCounts[item.id] = count);

        if (authState.isAuthenticated) {
          final liked = await service.hasUserLiked(
              authState.user!.id, widget.event.id,
              mediaId: item.id);
          if (mounted) setState(() => _likedMedia[item.id] = liked);
        }
      }
    });
  }

  Future<void> _toggleLike(String mediaId) async {
    final authState = ref.read(authProvider);
    if (!authState.isAuthenticated) return;
    final service = ref.read(eventsServiceProvider);
    await service.toggleLike(authState.user!.id, widget.event.id,
        mediaId: mediaId);
    setState(() {
      _likedMedia[mediaId] = !(_likedMedia[mediaId] ?? false);
      _likeCounts[mediaId] = (_likeCounts[mediaId] ?? 0) +
          ((_likedMedia[mediaId] ?? false) ? 1 : -1);
    });
  }

  Future<void> _toggleSaved() async {
    final authState = ref.read(authProvider);
    if (!authState.isAuthenticated) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Connecte-toi pour enregistrer cet événement.')),
      );
      return;
    }
    if (_isSaving) return;
    setState(() => _isSaving = true);
    try {
      await ref
          .read(eventsServiceProvider)
          .toggleFavorite(authState.user!.id, widget.event.id);
      ref.invalidate(eventFavoritesProvider);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(
                  'Impossible d’enregistrer : ${error.runtimeType}. Réessaie.')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _copyMediaLink(String url) async {
    await Clipboard.setData(ClipboardData(text: url));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Lien du média copié. Tu peux le partager.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final mediaAsync = ref.watch(eventMediaProvider(widget.event.id));
    final favorites =
        ref.watch(eventFavoritesProvider).valueOrNull ?? const <String>[];
    return Scaffold(
      backgroundColor: Colors.black,
      body: mediaAsync.when(
        loading: () =>
            const Center(child: CircularProgressIndicator(color: Colors.white)),
        error: (_, __) => Center(
            child: Text('Erreur de chargement',
                style: TextStyle(color: Colors.white))),
        data: (media) {
          if (media.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const HugeIcon(
                      icon: HugeIcons.strokeRoundedImage01,
                      color: Colors.white54,
                      size: 48),
                  const SizedBox(height: 12),
                  Text('Aucun média pour cet événement',
                      style: TextStyle(color: Colors.white54)),
                ],
              ),
            );
          }

          // Group by year
          final Map<int, List<EventMedia>> byYear = {};
          for (final item in media) {
            final year = item.year ?? 0;
            byYear.putIfAbsent(year, () => []).add(item);
          }
          final sortedYears = byYear.keys.toList()..sort();

          return Stack(
            children: [
              // TikTok-style vertical page view
              PageView.builder(
                controller: _pageController,
                scrollDirection: Axis.vertical,
                itemCount: media.length,
                onPageChanged: (i) => setState(() => _currentIndex = i),
                itemBuilder: (context, index) {
                  final item = media[index];
                  return _MediaPage(
                    media: item,
                    isLiked: _likedMedia[item.id] ?? false,
                    likeCount: _likeCounts[item.id] ?? 0,
                    onLike: () => _toggleLike(item.id),
                    isSaved: favorites.contains(widget.event.id),
                    onSave: _toggleSaved,
                    onShare: () => _copyMediaLink(item.mediaUrl),
                  );
                },
              ),

              // Top bar
              Positioned(
                top: MediaQuery.of(context).padding.top + 8,
                left: 0,
                right: 0,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: () => Navigator.of(context).pop(),
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.5),
                              borderRadius: BorderRadius.circular(20)),
                          child: const Icon(Icons.arrow_back,
                              color: Colors.white, size: 20),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(widget.event.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600)),
                            if (sortedYears.isNotEmpty)
                              Text(
                                sortedYears.length > 1
                                    ? '${sortedYears.first} - ${sortedYears.last}'
                                    : '${sortedYears.first}',
                                style: const TextStyle(
                                    color: Colors.white70, fontSize: 12),
                              ),
                          ],
                        ),
                      ),
                      Text('${_currentIndex + 1}/${media.length}',
                          style: const TextStyle(
                              color: Colors.white70, fontSize: 13)),
                    ],
                  ),
                ),
              ),

              // Year tabs at bottom
              if (sortedYears.length > 1)
                Positioned(
                  bottom: MediaQuery.of(context).padding.bottom + 16,
                  left: 0,
                  right: 0,
                  child: SizedBox(
                    height: 36,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      itemCount: sortedYears.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final year = sortedYears[index];
                        final yearMedia = byYear[year]!;
                        final isInThisYear =
                            _currentIndex >= media.indexOf(yearMedia.first) &&
                                _currentIndex <= media.indexOf(yearMedia.last);
                        return Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 8),
                          decoration: BoxDecoration(
                            color: isInThisYear
                                ? AppColors.accentBlue
                                : Colors.white.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Text('$year',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: isInThisYear
                                      ? FontWeight.w600
                                      : FontWeight.w400)),
                        );
                      },
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _MediaPage extends StatefulWidget {
  final EventMedia media;
  final bool isLiked;
  final int likeCount;
  final VoidCallback onLike;
  final bool isSaved;
  final VoidCallback onSave;
  final VoidCallback onShare;

  const _MediaPage(
      {required this.media,
      required this.isLiked,
      required this.likeCount,
      required this.onLike,
      required this.isSaved,
      required this.onSave,
      required this.onShare});

  @override
  State<_MediaPage> createState() => _MediaPageState();
}

class _MediaPageState extends State<_MediaPage> {
  VideoPlayerController? _videoController;
  bool _isVideoInitialized = false;

  @override
  void initState() {
    super.initState();
    if (widget.media.isVideo) {
      _initVideo();
    }
  }

  Future<void> _initVideo() async {
    try {
      _videoController =
          VideoPlayerController.networkUrl(Uri.parse(widget.media.mediaUrl));
      await _videoController!.initialize();
      _videoController!.setLooping(true);
      _videoController!.setVolume(0);
      if (mounted) {
        setState(() => _isVideoInitialized = true);
        _videoController!.play();
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _videoController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        // Media
        if (widget.media.isImage)
          CachedNetworkImage(
            imageUrl: widget.media.mediaUrl,
            fit: BoxFit.contain,
            errorWidget: (c, u, e) => Container(
                color: Colors.black,
                child: const Center(
                    child: Icon(Icons.error, color: Colors.white54))),
          )
        else if (_isVideoInitialized && _videoController != null)
          Center(
              child: AspectRatio(
                  aspectRatio: _videoController!.value.aspectRatio,
                  child: VideoPlayer(_videoController!)))
        else
          const Center(child: CircularProgressIndicator(color: Colors.white)),

        // Tap to play/pause for video
        if (widget.media.isVideo)
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                if (_videoController != null) {
                  _videoController!.value.isPlaying
                      ? _videoController!.pause()
                      : _videoController!.play();
                  setState(() {});
                }
              },
              child: const SizedBox.expand(),
            ),
          ),

        // Title overlay
        if (widget.media.title != null && widget.media.title!.isNotEmpty)
          Positioned(
            left: 16,
            right: 80,
            bottom: MediaQuery.of(context).padding.bottom + 80,
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(widget.media.title!,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w500)),
            ),
          ),

        // Right side actions
        Positioned(
          right: 12,
          bottom: MediaQuery.of(context).padding.bottom + 100,
          child: Column(
            children: [
              _VerticalActionButton(
                icon: widget.isLiked ? Icons.favorite : Icons.favorite_border,
                color: widget.isLiked ? Colors.red : Colors.white,
                label: '${widget.likeCount}',
                onTap: widget.onLike,
              ),
              const SizedBox(height: 20),
              _VerticalActionButton(
                icon: widget.isSaved ? Icons.bookmark : Icons.bookmark_border,
                color: widget.isSaved ? AppColors.accentBlue : Colors.white,
                label: '',
                onTap: widget.onSave,
              ),
              const SizedBox(height: 20),
              _VerticalActionButton(
                icon: Icons.share,
                color: Colors.white,
                label: '',
                onTap: widget.onShare,
              ),
            ],
          ),
        ),

        // Video indicator
        if (widget.media.isVideo && !_isVideoInitialized)
          const Center(child: CircularProgressIndicator(color: Colors.white)),
      ],
    );
  }
}

class _VerticalActionButton extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback onTap;

  const _VerticalActionButton(
      {required this.icon,
      required this.color,
      required this.label,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 48,
            height: 48,
            child: Center(child: Icon(icon, color: color, size: 28)),
          ),
          if (label.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(label, style: TextStyle(color: color, fontSize: 12)),
            ),
        ],
      ),
    );
  }
}
