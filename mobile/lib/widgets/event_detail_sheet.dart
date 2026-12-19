import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../core/icons/app_icons.dart';
import 'package:intl/intl.dart';
import '../core/constants/app_colors.dart';
import '../core/navigation/yonwa_page_transition.dart';
import '../models/event.dart';
import '../providers/events_provider.dart';
import '../providers/auth_provider.dart';
import 'event_gallery_screen.dart';

class EventDetailSheet extends ConsumerStatefulWidget {
  final Event event;

  const EventDetailSheet({super.key, required this.event});

  @override
  ConsumerState<EventDetailSheet> createState() => _EventDetailSheetState();
}

class _EventDetailSheetState extends ConsumerState<EventDetailSheet> {
  final _commentController = TextEditingController();
  List<Map<String, dynamic>> _comments = [];
  bool _isFavorited = false;
  int _likeCount = 0;
  bool _hasLiked = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final service = ref.read(eventsServiceProvider);
    final authState = ref.read(authProvider);
    
    final comments = await service.fetchComments(widget.event.id);
    if (mounted) setState(() => _comments = comments);

    if (authState.isAuthenticated) {
      final fav = await service.isFavorited(authState.user!.id, widget.event.id);
      final liked = await service.hasUserLiked(authState.user!.id, widget.event.id);
      final likes = await service.fetchLikeCount(widget.event.id);
      if (mounted) {
        setState(() {
          _isFavorited = fav;
          _hasLiked = liked;
          _likeCount = likes;
        });
      }
    }
  }

  Future<void> _toggleFavorite() async {
    final authState = ref.read(authProvider);
    if (!authState.isAuthenticated) return;
    final service = ref.read(eventsServiceProvider);
    await service.toggleFavorite(authState.user!.id, widget.event.id);
    setState(() => _isFavorited = !_isFavorited);
  }

  Future<void> _toggleLike() async {
    final authState = ref.read(authProvider);
    if (!authState.isAuthenticated) return;
    final service = ref.read(eventsServiceProvider);
    await service.toggleLike(authState.user!.id, widget.event.id);
    setState(() {
      _hasLiked = !_hasLiked;
      _likeCount += _hasLiked ? 1 : -1;
    });
  }

  Future<void> _addComment() async {
    final authState = ref.read(authProvider);
    if (!authState.isAuthenticated || _commentController.text.trim().isEmpty) return;
    final service = ref.read(eventsServiceProvider);
    await service.addComment(widget.event.id, authState.user!.id, _commentController.text.trim());
    _commentController.clear();
    final comments = await service.fetchComments(widget.event.id);
    if (mounted) setState(() => _comments = comments);
  }

  String _formatDate(DateTime? date) {
    if (date == null) return 'Date à confirmer';
    return DateFormat('EEEE dd MMMM yyyy', 'fr').format(date);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final inkSoft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;
    final surface = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final authState = ref.watch(authProvider);
    final mediaAsync = ref.watch(eventMediaProvider(widget.event.id));

    return DraggableScrollableSheet(
      initialChildSize: 0.92,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            children: [
              // Handle
              const SizedBox(height: 12),
              Container(width: 36, height: 4, decoration: BoxDecoration(color: isDark ? AppColors.darkBorder : AppColors.lightBorder, borderRadius: BorderRadius.circular(4))),
              
              Expanded(
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.all(20),
                  children: [
                    // Poster
                    if (widget.event.posterUrl != null && widget.event.posterUrl!.isNotEmpty)
                      Appear(index: 0, offset: const Offset(0, -0.10), scale: 0.90, child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: CachedNetworkImage(
                          imageUrl: widget.event.posterUrl!,
                          width: double.infinity,
                          height: 200,
                          fit: BoxFit.cover,
                          errorWidget: (c, u, e) => Container(
                            height: 200,
                            color: AppColors.accentBlue.withValues(alpha: 0.1),
                            child: const Center(child: AppIcon(icon: AppIcons.calendar, color: AppColors.accentBlue, size: 48)),
                          ),
                        ),
                      )),
                    const SizedBox(height: 16),

                    // Title + Date
                    Appear(index: 1, offset: const Offset(0, -0.12), child: Text(widget.event.title, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: ink))),
                    if (widget.event.subtitle != null && widget.event.subtitle!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Appear(index: 2, offset: const Offset(0, -0.10), child: Text(widget.event.subtitle!, style: TextStyle(fontSize: 15, color: inkSoft))),
                    ],
                    const SizedBox(height: 12),
                    Appear(index: 3, offset: const Offset(0, -0.10), child: Row(
                      children: [
                        const Icon(Icons.calendar_today, color: AppColors.accentBlue, size: 16),
                        const SizedBox(width: 6),
                        Text(_formatDate(widget.event.eventDate), style: const TextStyle(color: AppColors.accentBlue, fontSize: 13, fontWeight: FontWeight.w500)),
                      ],
                    )),

                    // Actions
                    const SizedBox(height: 16),
                    Appear(index: 4, offset: Offset.zero, scale: 0.84, child: Row(
                      children: [
                        _ActionChip(
                          icon: _hasLiked ? Icons.favorite : Icons.favorite_border,
                          label: '$_likeCount',
                          color: _hasLiked ? Colors.red : inkSoft,
                          onTap: _toggleLike,
                        ),
                        const SizedBox(width: 12),
                        _ActionChip(
                          icon: _isFavorited ? Icons.bookmark : Icons.bookmark_border,
                          label: 'Favori',
                          color: _isFavorited ? AppColors.accentBlue : inkSoft,
                          onTap: _toggleFavorite,
                        ),
                      ],
                    )),

                    // Description
                    if (widget.event.description != null && widget.event.description!.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      Text('Description', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: ink)),
                      const SizedBox(height: 8),
                      Appear(index: 5, offset: const Offset(0, -0.08), child: Text(widget.event.description!, style: TextStyle(fontSize: 14, color: inkSoft, height: 1.5))),
                    ],

                    // Explanation
                    if (widget.event.explanation != null && widget.event.explanation!.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      Text('En savoir plus', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: ink)),
                      const SizedBox(height: 8),
                      Appear(index: 6, offset: const Offset(0, -0.08), child: Text(widget.event.explanation!, style: TextStyle(fontSize: 14, color: inkSoft, height: 1.5))),
                    ],

                    // Gallery section
                    mediaAsync.when(
                      loading: () => const SizedBox(),
                      error: (_, __) => const SizedBox(),
                      data: (media) {
                        if (media.isEmpty) return const SizedBox();
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 20),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text('Galerie & Vidéos', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: ink)),
                                GestureDetector(
                                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                                    builder: (_) => EventGalleryScreen(event: widget.event),
                                  )),
                                  child: const Text('Voir tout', style: TextStyle(color: AppColors.accentBlue, fontSize: 13, fontWeight: FontWeight.w600)),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            SizedBox(
                              height: 120,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                itemCount: media.length.clamp(0, 8),
                                separatorBuilder: (_, __) => const SizedBox(width: 10),
                                itemBuilder: (context, index) {
                                  final item = media[index];
                                  return GestureDetector(
                                    onTap: () => Navigator.of(context).push(MaterialPageRoute(
                                      builder: (_) => EventGalleryScreen(event: widget.event, initialIndex: index),
                                    )),
                                    child: Container(
                                      width: 120,
                                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(12)),
                                      child: Stack(
                                        fit: StackFit.expand,
                                        children: [
                                          ClipRRect(
                                            borderRadius: BorderRadius.circular(12),
                                            child: item.isVideo
                                                ? Container(color: Colors.black, child: const Center(child: Icon(Icons.play_circle_fill, color: Colors.white, size: 32)))
                                                : CachedNetworkImage(imageUrl: item.mediaUrl, fit: BoxFit.cover, errorWidget: (c, u, e) => Container(color: Colors.grey.shade300)),
                                          ),
                                          if (item.title != null && item.title!.isNotEmpty)
                                            Positioned(
                                              bottom: 0,
                                              left: 0,
                                              right: 0,
                                              child: Container(
                                                padding: const EdgeInsets.all(6),
                                                decoration: BoxDecoration(
                                                  gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Colors.black.withValues(alpha: 0.7)]),
                                                  borderRadius: const BorderRadius.vertical(bottom: Radius.circular(12)),
                                                ),
                                                child: Text(item.title!, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w500)),
                                              ),
                                            ),
                                          if (item.isVideo)
                                            const Positioned(
                                              top: 8,
                                              right: 8,
                                              child: Icon(Icons.videocam, color: Colors.white, size: 16),
                                            ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        );
                      },
                    ),

                    // Comments
                    const SizedBox(height: 20),
                    Text('Commentaires (${_comments.length})', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: ink)),
                    const SizedBox(height: 12),
                    if (authState.isAuthenticated)
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _commentController,
                              decoration: InputDecoration(
                                hintText: 'Ajouter un commentaire...',
                                filled: true,
                                fillColor: isDark ? AppColors.darkSurfaceRaised : AppColors.lightSurfaceRaised,
                                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          GestureDetector(
                            onTap: _addComment,
                            child: const CircleAvatar(
                              backgroundColor: AppColors.accentBlue,
                              child: Icon(Icons.send, color: Colors.white, size: 18),
                            ),
                          ),
                        ],
                      )
                    else
                      Text('Connecte-toi pour commenter', style: TextStyle(fontSize: 13, color: inkSoft)),
                    const SizedBox(height: 12),
                    ...(_comments.map((c) => _CommentTile(
                      comment: c,
                      isDark: isDark,
                      ink: ink,
                      inkSoft: inkSoft,
                    ))),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ActionChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _ActionChip({required this.icon, required this.label, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 16),
            const SizedBox(width: 4),
            Text(label, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w500)),
          ],
        ),
      ),
    );
  }
}

class _CommentTile extends StatelessWidget {
  final Map<String, dynamic> comment;
  final bool isDark;
  final Color ink;
  final Color inkSoft;

  const _CommentTile({required this.comment, required this.isDark, required this.ink, required this.inkSoft});

  @override
  Widget build(BuildContext context) {
    final profile = comment['profiles'] as Map<String, dynamic>?;
    final displayName = profile?['display_name'] as String? ?? 'Utilisateur';
    final avatarUrl = profile?['avatar_url'] as String?;
    final content = comment['content'] as String? ?? '';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurfaceRaised : AppColors.lightSurfaceRaised,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: AppColors.accentBlue,
            backgroundImage: avatarUrl != null && avatarUrl.isNotEmpty ? NetworkImage(avatarUrl) : null,
            child: avatarUrl == null || avatarUrl.isEmpty
                ? Text(displayName.isNotEmpty ? displayName[0].toUpperCase() : 'U', style: const TextStyle(color: Colors.white, fontSize: 12))
                : null,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(displayName, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: ink)),
                const SizedBox(height: 4),
                Text(content, style: TextStyle(fontSize: 13, color: inkSoft)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
