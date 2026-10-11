import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:intl/intl.dart';
import '../core/constants/app_colors.dart';
import '../models/immersive_series.dart';
import '../providers/auth_provider.dart';
import '../providers/immersive_series_provider.dart';

class ImmersiveCommentsSheet extends ConsumerStatefulWidget {
  final ImmersiveSeriesItem item;

  const ImmersiveCommentsSheet({super.key, required this.item});

  @override
  ConsumerState<ImmersiveCommentsSheet> createState() => _ImmersiveCommentsSheetState();
}

class _ImmersiveCommentsSheetState extends ConsumerState<ImmersiveCommentsSheet> {
  final _commentController = TextEditingController();
  ImmersiveComment? _replyingToComment;
  bool _loadingComments = true;
  bool _sendingComment = false;
  String? _commentsError;

  @override
  void initState() {
    super.initState();
    _loadComments();
  }

  Future<void> _loadComments() async {
    setState(() {
      _loadingComments = true;
      _commentsError = null;
    });
    try {
      await ref.read(immersiveSeriesProvider.notifier).fetchComments(widget.item.id);
    } catch (error) {
      if (mounted) setState(() => _commentsError = 'Impossible de charger les commentaires. Réessaie.');
    } finally {
      if (mounted) setState(() => _loadingComments = false);
    }
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _submitComment() async {
    final text = _commentController.text.trim();
    if (text.isEmpty || _sendingComment) return;

    final authState = ref.read(authProvider);
    if (!authState.isAuthenticated) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Connecte-toi pour publier un commentaire.')));
      return;
    }
    final userName = authState.profile?.displayName ??
        (authState.user?.email?.split('@').first ?? 'Voyageur Yonwa');

    setState(() => _sendingComment = true);
    try {
      if (_replyingToComment != null) {
        await ref.read(immersiveSeriesProvider.notifier).addCommentReply(
            widget.item.id,
            _replyingToComment!.id,
            userName,
            text,
          );
        setState(() => _replyingToComment = null);
      } else {
        await ref.read(immersiveSeriesProvider.notifier).addComment(
            widget.item.id,
            userName,
            text,
          );
      }
      _commentController.clear();
      FocusScope.of(context).unfocus();
    } catch (error) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Le commentaire n’a pas pu être publié : $error')));
    } finally {
      if (mounted) setState(() => _sendingComment = false);
    }
  }

  void _startReply(ImmersiveComment comment) {
    setState(() => _replyingToComment = comment);
    FocusScope.of(context).requestFocus(FocusNode());
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final inkSoft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    final series = ref.watch(immersiveSeriesProvider).valueOrNull ?? const <ImmersiveSeriesItem>[];
    final currentItem = series.firstWhere((s) => s.id == widget.item.id, orElse: () => widget.item);
    final comments = currentItem.comments;

    return Container(
      height: MediaQuery.of(context).size.height * 0.8,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          // Handle
          const SizedBox(height: 12),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: inkSoft.withOpacity(0.3),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 12),

          // Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const HugeIcon(icon: HugeIcons.strokeRoundedComment01, color: AppColors.accentBlue, size: 22),
                    const SizedBox(width: 8),
                    Text(
                      'Commentaires (${comments.length})',
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: ink),
                    ),
                  ],
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: Icon(Icons.close, color: inkSoft),
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          // Comment List with Likes and Replies
          Expanded(
            child: _loadingComments
                ? const Center(child: CircularProgressIndicator())
                : _commentsError != null
                    ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [Text(_commentsError!, style: TextStyle(color: inkSoft)), TextButton(onPressed: _loadComments, child: const Text('Réessayer'))]))
                    : comments.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        HugeIcon(icon: HugeIcons.strokeRoundedBubbleChat, color: inkSoft.withOpacity(0.5), size: 48),
                        const SizedBox(height: 12),
                        Text(
                          'Soyez le premier à commenter cette série !',
                          style: TextStyle(color: inkSoft, fontSize: 14),
                        ),
                      ],
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                    itemCount: comments.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 16),
                    itemBuilder: (context, index) {
                      final c = comments[index];
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              CircleAvatar(
                                radius: 18,
                                backgroundColor: AppColors.accentBlue.withOpacity(0.2),
                                child: Text(
                                  c.userName.isNotEmpty ? c.userName[0].toUpperCase() : 'U',
                                  style: const TextStyle(color: AppColors.accentBlue, fontWeight: FontWeight.bold),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          c.userName,
                                          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: ink),
                                        ),
                                        Text(
                                          DateFormat('HH:mm').format(c.createdAt),
                                          style: TextStyle(fontSize: 11, color: inkSoft),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      c.text,
                                      style: TextStyle(fontSize: 13.5, color: ink.withOpacity(0.9), height: 1.3),
                                    ),
                                    const SizedBox(height: 8),

                                    // Like comment & Reply actions
                                    Row(
                                      children: [
                                        GestureDetector(
                                          onTap: () => ref.read(immersiveSeriesProvider.notifier).toggleCommentLike(widget.item.id, c.id),
                                          child: Row(
                                            children: [
                                              Icon(
                                                c.isLiked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                                                size: 15,
                                                color: c.isLiked ? Colors.redAccent : inkSoft,
                                              ),
                                              const SizedBox(width: 4),
                                              Text(
                                                '${c.likesCount}',
                                                style: TextStyle(fontSize: 12, color: c.isLiked ? Colors.redAccent : inkSoft),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 18),
                                        GestureDetector(
                                          onTap: () => _startReply(c),
                                          child: Row(
                                            children: [
                                              Icon(Icons.reply_rounded, size: 15, color: inkSoft),
                                              const SizedBox(width: 4),
                                              Text('Répondre', style: TextStyle(fontSize: 12, color: inkSoft, fontWeight: FontWeight.w500)),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),

                          // Replies thread
                          if (c.replies.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(left: 48, top: 10),
                              child: Column(
                                children: c.replies.map((reply) {
                                  return Container(
                                    margin: const EdgeInsets.only(bottom: 8),
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: isDark ? AppColors.darkSurfaceRaised : AppColors.lightSurfaceRaised,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        CircleAvatar(
                                          radius: 12,
                                          backgroundColor: AppColors.accentGold.withOpacity(0.3),
                                          child: Text(
                                            reply.userName[0].toUpperCase(),
                                            style: const TextStyle(fontSize: 10, color: Colors.black, fontWeight: FontWeight.bold),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                children: [
                                                  Text(reply.userName, style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: ink)),
                                                  Text(DateFormat('HH:mm').format(reply.createdAt), style: TextStyle(fontSize: 10, color: inkSoft)),
                                                ],
                                              ),
                                              const SizedBox(height: 2),
                                              Text(reply.text, style: TextStyle(fontSize: 12.5, color: ink.withOpacity(0.85))),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                }).toList(),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
          ),

          // Replying indicator banner if replying
          if (_replyingToComment != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              color: AppColors.accentBlue.withOpacity(0.1),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Réponse à @${_replyingToComment!.userName}',
                    style: const TextStyle(fontSize: 12.5, color: AppColors.accentBlue, fontWeight: FontWeight.bold),
                  ),
                  GestureDetector(
                    onTap: () => setState(() => _replyingToComment = null),
                    child: const Icon(Icons.close, size: 16, color: AppColors.accentBlue),
                  ),
                ],
              ),
            ),

          // Input field
          Container(
            padding: EdgeInsets.fromLTRB(16, 12, 16, MediaQuery.of(context).viewInsets.bottom + 12),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkSurfaceRaised : AppColors.lightSurfaceRaised,
              border: Border(top: BorderSide(color: border)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _commentController,
                    style: TextStyle(color: ink, fontSize: 14),
                    decoration: InputDecoration(
                      hintText: _replyingToComment != null
                          ? 'Écrire une réponse...'
                          : 'Ajouter un commentaire...',
                      hintStyle: TextStyle(color: inkSoft, fontSize: 13.5),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      filled: true,
                      fillColor: bg,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide(color: border),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: const BorderSide(color: AppColors.accentBlue, width: 1.5),
                      ),
                    ),
                    onSubmitted: (_) => _submitComment(),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  onPressed: _sendingComment ? null : _submitComment,
                  icon: CircleAvatar(
                    backgroundColor: AppColors.accentBlue,
                    radius: 20,
                    child: _sendingComment
                        ? const Padding(padding: EdgeInsets.all(11), child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.send_rounded, color: Colors.white, size: 18),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
