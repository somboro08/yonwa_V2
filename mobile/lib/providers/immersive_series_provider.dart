import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/immersive_series.dart';
import '../services/supabase_client_provider.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Fallback mock data (used when Supabase is not configured)
// ─────────────────────────────────────────────────────────────────────────────
final _mockImmersiveSeries = <ImmersiveSeriesItem>[
  ImmersiveSeriesItem(
    id: 'ser_1',
    title: 'Secret de la Poterie Royale de Se',
    description: 'Découvrez la magie du modelage de l\'argile rouge.',
    artisanName: 'Maman Akossiwa',
    artisanId: 'guide_1',
    mediaUrl:
        'https://assets.mixkit.co/videos/preview/mixkit-potter-shaping-clay-on-a-wheel-41551-large.mp4',
    mediaType: 'video',
    duration: '1:15',
    viewsCount: 3420,
    city: 'Se',
    category: 'Artisanat',
    likesCount: 142,
    commentsCount: 18,
    allowDownload: true,
    createdAt: DateTime.now().subtract(const Duration(days: 2)),
  ),
  ImmersiveSeriesItem(
    id: 'ser_2',
    title: 'Rythmes et Tambours Vodoun',
    description: 'Immersion au cœur des percussions sacrées de Ouidah.',
    artisanName: 'Maître Kpanou',
    artisanId: 'guide_2',
    mediaUrl:
        'https://images.unsplash.com/photo-1516450360452-9312f5e86fc7?w=1080',
    mediaType: 'image',
    duration: null,
    viewsCount: 1890,
    city: 'Ouidah',
    category: 'Culture',
    likesCount: 289,
    commentsCount: 34,
    allowDownload: false,
    createdAt: DateTime.now().subtract(const Duration(hours: 18)),
  ),
  ImmersiveSeriesItem(
    id: 'ser_3',
    title: 'Cité Lacustre de Ganvié au Crépuscule',
    description: 'Balade majestueuse sur pirogue au coucher du soleil.',
    artisanName: 'Bio Dossou',
    artisanId: 'guide_3',
    mediaUrl:
        'https://assets.mixkit.co/videos/preview/mixkit-boat-sailing-on-a-river-during-sunset-41484-large.mp4',
    mediaType: 'video',
    duration: '0:55',
    viewsCount: 5210,
    city: 'Ganvié',
    category: 'Nature',
    likesCount: 512,
    commentsCount: 45,
    allowDownload: true,
    createdAt: DateTime.now().subtract(const Duration(days: 1)),
  ),
];

// ─────────────────────────────────────────────────────────────────────────────
// Helper: map Supabase row → ImmersiveSeriesItem
// ─────────────────────────────────────────────────────────────────────────────
ImmersiveSeriesItem _mapRow(Map<String, dynamic> row) {
  final profile = row['profiles'] as Map<String, dynamic>?;
  final artisanName = profile?['display_name'] as String? ?? 'Artisan Yonwa';
  final durationSeconds = row['duration_seconds'] as int?;
  String? durationStr;
  if (durationSeconds != null && durationSeconds > 0) {
    final m = durationSeconds ~/ 60;
    final s = durationSeconds % 60;
    durationStr = '$m:${s.toString().padLeft(2, '0')}';
  }

  return ImmersiveSeriesItem(
    id: row['id'] as String,
    title: row['title'] as String? ?? '',
    description: row['description'] as String? ?? '',
    artisanName: artisanName,
    artisanId: row['artisan_id'] as String? ?? '',
    artisanAvatar: profile?['avatar_url'] as String?,
    mediaUrl: row['media_url'] as String? ?? '',
    mediaType: row['media_type'] as String? ?? 'image',
    duration: durationStr,
    thumbnailUrl: row['thumbnail_url'] as String?,
    viewsCount: row['view_count'] as int? ?? 0,
    city: row['city'] as String? ?? '',
    category: row['category'] as String? ?? '',
    likesCount: row['reaction_count'] as int? ?? 0,
    commentsCount: row['comment_count'] as int? ?? 0,
    savedCount: row['saved_count'] as int? ?? 0,
    allowDownload: row['allow_download'] as bool? ?? false,
    createdAt:
        DateTime.tryParse(row['created_at'] as String? ?? '') ?? DateTime.now(),
    isLiked: false, // populated separately per user
    isSaved: false, // populated separately per user
  );
}

// ─────────────────────────────────────────────────────────────────────────────
// Main Notifier
// ─────────────────────────────────────────────────────────────────────────────
class ImmersiveSeriesNotifier
    extends StateNotifier<AsyncValue<List<ImmersiveSeriesItem>>> {
  static const _cacheKey = 'yonwa.immersive_series.v1';
  static const _cacheLimit = 120;
  static const _cacheMaxBytes = 512 * 1024;
  final SupabaseClient? _sb;

  ImmersiveSeriesNotifier(this._sb) : super(const AsyncValue.loading()) {
    _loadCacheThenRefresh();
  }

  Future<void> _loadCacheThenRefresh() async {
    final cachedRows = await _readCache();
    if (cachedRows != null) {
      state = AsyncValue.data(cachedRows.map(_mapRow).toList());
    }
    await fetchAll();
  }

  Future<List<Map<String, dynamic>>?> _readCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_cacheKey);
      if (raw == null) return null;
      final envelope = jsonDecode(raw) as Map<String, dynamic>;
      if (envelope['version'] != 1) return null;
      final savedAt = DateTime.tryParse(envelope['saved_at'] as String? ?? '');
      if (savedAt == null ||
          DateTime.now().toUtc().difference(savedAt.toUtc()) >
              const Duration(days: 30)) {
        return null;
      }
      return (envelope['items'] as List<dynamic>)
          .map((row) => Map<String, dynamic>.from(row as Map))
          .toList(growable: false);
    } catch (_) {
      return null;
    }
  }

  Future<void> _saveCache(List<Map<String, dynamic>> rows) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final items = rows.take(_cacheLimit).toList();
      final savedAt = DateTime.now().toUtc().toIso8601String();
      var raw = jsonEncode({
        'version': 1,
        'saved_at': savedAt,
        'items': items,
      });
      while (utf8.encode(raw).length > _cacheMaxBytes && items.isNotEmpty) {
        items.removeLast();
        raw = jsonEncode({
          'version': 1,
          'saved_at': savedAt,
          'items': items,
        });
      }
      await prefs.setString(_cacheKey, raw);
    } catch (_) {
      // Cache failures must not affect the live feed.
    }
  }

  // ── Fetch all public active contents ──────────────────────────────────────
  Future<void> fetchAll() async {
    if (_sb == null) {
      state = AsyncValue.data(List.from(_mockImmersiveSeries));
      return;
    }
    try {
      final response = await _sb
          .from('immersive_contents')
          .select(
              '*, profiles!immersive_contents_artisan_id_profiles_fkey(display_name, avatar_url)')
          .eq('is_active', true)
          .order('created_at', ascending: false)
          .limit(1000)
          .timeout(const Duration(seconds: 8));

      final rows = (response as List<dynamic>)
          .map((r) => Map<String, dynamic>.from(r as Map))
          .toList();
      await _saveCache(rows);
      final items = rows.map(_mapRow).toList();

      // Try to get current user's likes/saves
      final userId = _sb.auth.currentUser?.id;
      if (userId != null && items.isNotEmpty) {
        final ids = items.map((i) => i.id).toList();
        try {
          final likesResp = await _sb
              .from('immersive_content_reactions')
              .select('content_id')
              .eq('user_id', userId)
              .inFilter('content_id', ids)
              .timeout(const Duration(seconds: 8));
          final likedIds =
              (likesResp as List).map((r) => r['content_id'] as String).toSet();

          final savesResp = await _sb
              .from('immersive_content_saves')
              .select('content_id')
              .eq('user_id', userId)
              .inFilter('content_id', ids)
              .timeout(const Duration(seconds: 8));
          final savedIds =
              (savesResp as List).map((r) => r['content_id'] as String).toSet();

          state = AsyncValue.data(items
              .map((item) => item.copyWith(
                    isLiked: likedIds.contains(item.id),
                    isSaved: savedIds.contains(item.id),
                  ))
              .toList());
          return;
        } catch (_) {
          // Non-critical: fall through without like/save status
        }
      }

      state = AsyncValue.data(items);
    } catch (error, stackTrace) {
      debugPrint(
          'Chargement des Reels impossible (${error.runtimeType}): $error');
      if (state.valueOrNull == null) {
        state = AsyncValue.error(error, stackTrace);
      }
    }
  }

  // ── Toggle Like ────────────────────────────────────────────────────────────
  Future<void> toggleLike(String itemId) async {
    final currentList = state.valueOrNull ?? [];
    final item = currentList.firstWhere((i) => i.id == itemId,
        orElse: () => currentList.first);
    final wasLiked = item.isLiked;

    // Optimistic update
    state = AsyncValue.data([
      for (final i in currentList)
        if (i.id == itemId)
          i.copyWith(
            isLiked: !wasLiked,
            likesCount: wasLiked ? i.likesCount - 1 : i.likesCount + 1,
          )
        else
          i
    ]);

    if (_sb != null) {
      final userId = _sb.auth.currentUser?.id;
      if (userId == null) {
        // Revert
        state = AsyncValue.data([
          for (final i in currentList)
            if (i.id == itemId)
              i.copyWith(isLiked: wasLiked, likesCount: item.likesCount)
            else
              i
        ]);
        return;
      }
      try {
        if (wasLiked) {
          await _sb
              .from('immersive_content_reactions')
              .delete()
              .eq('content_id', itemId)
              .eq('user_id', userId);
        } else {
          await _sb
              .from('immersive_content_reactions')
              .insert({'content_id': itemId, 'user_id': userId});
        }
      } catch (_) {
        // Revert on error
        state = AsyncValue.data([
          for (final i in state.valueOrNull ?? [])
            if (i.id == itemId)
              i.copyWith(isLiked: wasLiked, likesCount: item.likesCount)
            else
              i
        ]);
      }
    }
  }

  // ── Toggle Save ────────────────────────────────────────────────────────────
  Future<void> toggleSave(String itemId) async {
    final currentList = state.valueOrNull ?? [];
    final item = currentList.firstWhere((i) => i.id == itemId,
        orElse: () => currentList.first);
    final wasSaved = item.isSaved;

    state = AsyncValue.data([
      for (final i in currentList)
        if (i.id == itemId) i.copyWith(isSaved: !wasSaved) else i
    ]);

    if (_sb != null) {
      final userId = _sb.auth.currentUser?.id;
      if (userId == null) return;
      try {
        if (wasSaved) {
          await _sb
              .from('immersive_content_saves')
              .delete()
              .eq('content_id', itemId)
              .eq('user_id', userId);
        } else {
          await _sb
              .from('immersive_content_saves')
              .insert({'content_id': itemId, 'user_id': userId});
        }
      } catch (_) {
        // Revert
        state = AsyncValue.data([
          for (final i in state.valueOrNull ?? [])
            if (i.id == itemId) i.copyWith(isSaved: wasSaved) else i
        ]);
      }
    }
  }

  // ── Add Comment ────────────────────────────────────────────────────────────
  Future<void> addComment(String itemId, String userName, String text) async {
    if (text.trim().isEmpty) return;
    late final ImmersiveComment newComment;
    if (_sb != null) {
      final userId = _sb.auth.currentUser?.id;
      if (userId == null) throw StateError('Connecte-toi pour commenter.');
      final row = await _sb
          .from('immersive_content_comments')
          .insert({
            'content_id': itemId,
            'user_id': userId,
            'body': text.trim(),
          })
          .select(
              'id, body, created_at, profiles!immersive_comments_user_id_profiles_fkey(display_name, avatar_url)')
          .single();
      final profile = row['profiles'] as Map<String, dynamic>?;
      newComment = ImmersiveComment(
        id: row['id'] as String,
        userName: profile?['display_name'] as String? ?? userName,
        userAvatar: profile?['avatar_url'] as String?,
        text: row['body'] as String? ?? text.trim(),
        createdAt: DateTime.tryParse(row['created_at'] as String? ?? '') ??
            DateTime.now(),
      );
    } else {
      newComment = ImmersiveComment(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        userName: userName,
        text: text.trim(),
        createdAt: DateTime.now(),
      );
    }
    _replaceItem(
        itemId,
        (item) => item.copyWith(
              comments: [newComment, ...item.comments],
              commentsCount: item.commentsCount + 1,
            ));
  }

  Future<void> fetchComments(String itemId) async {
    if (_sb == null) return;
    final rows = await _sb
        .from('immersive_content_comments')
        .select(
            'id, user_id, parent_id, body, like_count, created_at, profiles!immersive_comments_user_id_profiles_fkey(display_name, avatar_url)')
        .eq('content_id', itemId)
        .order('created_at', ascending: true)
        .limit(300);
    final allRows = (rows as List).cast<Map<String, dynamic>>();
    final repliesByParent = <String, List<ImmersiveCommentReply>>{};
    for (final row in allRows.where((r) => r['parent_id'] != null)) {
      final profile = row['profiles'] as Map<String, dynamic>?;
      repliesByParent.putIfAbsent(row['parent_id'] as String, () => []).add(
            ImmersiveCommentReply(
              id: row['id'] as String,
              userName: profile?['display_name'] as String? ?? 'Voyageur',
              userAvatar: profile?['avatar_url'] as String?,
              text: row['body'] as String? ?? '',
              likesCount: (row['like_count'] as num?)?.toInt() ?? 0,
              createdAt:
                  DateTime.tryParse(row['created_at'] as String? ?? '') ??
                      DateTime.now(),
            ),
          );
    }
    final comments = <ImmersiveComment>[];
    for (final row in allRows.where((r) => r['parent_id'] == null)) {
      final profile = row['profiles'] as Map<String, dynamic>?;
      comments.add(ImmersiveComment(
        id: row['id'] as String,
        userName: profile?['display_name'] as String? ?? 'Voyageur',
        userAvatar: profile?['avatar_url'] as String?,
        text: row['body'] as String? ?? '',
        likesCount: (row['like_count'] as num?)?.toInt() ?? 0,
        replies: repliesByParent[row['id']] ?? const [],
        createdAt: DateTime.tryParse(row['created_at'] as String? ?? '') ??
            DateTime.now(),
      ));
    }
    _replaceItem(
        itemId,
        (item) =>
            item.copyWith(comments: comments, commentsCount: comments.length));
  }

  Future<void> incrementView(String itemId) async {
    if (_sb == null) return;
    final result = await _sb.rpc('increment_immersive_content_view',
        params: {'p_content_id': itemId});
    final count = (result as num?)?.toInt();
    if (count == null) return;
    _replaceItem(itemId, (item) => item.copyWith(viewsCount: count));
  }

  void _replaceItem(
      String itemId, ImmersiveSeriesItem Function(ImmersiveSeriesItem) update) {
    final items = state.valueOrNull;
    if (items == null) return;
    state = AsyncValue.data([
      for (final item in items)
        if (item.id == itemId) update(item) else item
    ]);
  }

  // ── Toggle Comment Like ────────────────────────────────────────────────────
  Future<void> toggleCommentLike(String itemId, String commentId) async {
    state = AsyncValue.data([
      for (final item in state.valueOrNull ?? [])
        if (item.id == itemId)
          item.copyWith(
            comments: [
              for (final c in item.comments)
                if (c.id == commentId)
                  c.copyWith(
                    isLiked: !c.isLiked,
                    likesCount: c.isLiked ? c.likesCount - 1 : c.likesCount + 1,
                  )
                else
                  c
            ],
          )
        else
          item
    ]);

    if (_sb != null) {
      final userId = _sb.auth.currentUser?.id;
      if (userId == null) return;
      try {
        final existing = await _sb
            .from('immersive_comment_likes')
            .select()
            .eq('comment_id', commentId)
            .eq('user_id', userId)
            .maybeSingle();
        if (existing != null) {
          await _sb
              .from('immersive_comment_likes')
              .delete()
              .eq('comment_id', commentId)
              .eq('user_id', userId);
        } else {
          await _sb
              .from('immersive_comment_likes')
              .insert({'comment_id': commentId, 'user_id': userId});
        }
      } catch (_) {/* best effort */}
    }
  }

  // ── Add Comment Reply ──────────────────────────────────────────────────────
  Future<void> addCommentReply(
      String itemId, String commentId, String userName, String text) async {
    if (text.trim().isEmpty) return;
    late final ImmersiveCommentReply reply;
    if (_sb != null) {
      final userId = _sb.auth.currentUser?.id;
      if (userId == null) throw StateError('Connecte-toi pour répondre.');
      final row = await _sb
          .from('immersive_content_comments')
          .insert({
            'content_id': itemId,
            'user_id': userId,
            'body': text.trim(),
            'parent_id': commentId,
          })
          .select(
              'id, body, created_at, profiles!immersive_comments_user_id_profiles_fkey(display_name, avatar_url)')
          .single();
      final profile = row['profiles'] as Map<String, dynamic>?;
      reply = ImmersiveCommentReply(
        id: row['id'] as String,
        userName: profile?['display_name'] as String? ?? userName,
        userAvatar: profile?['avatar_url'] as String?,
        text: row['body'] as String? ?? text.trim(),
        createdAt: DateTime.tryParse(row['created_at'] as String? ?? '') ??
            DateTime.now(),
      );
    } else {
      reply = ImmersiveCommentReply(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        userName: userName,
        text: text.trim(),
        createdAt: DateTime.now(),
      );
    }
    _replaceItem(
        itemId,
        (item) => item.copyWith(comments: [
              for (final comment in item.comments)
                if (comment.id == commentId)
                  comment.copyWith(replies: [...comment.replies, reply])
                else
                  comment,
            ]));
  }

  // ── CRUD for Artisans ──────────────────────────────────────────────────────
  Future<void> createMedia(ImmersiveSeriesItem newItem) async {
    if (_sb != null) {
      await requireActiveSession(_sb);
      final durationSec = _parseDuration(newItem.duration);
      final row = await _sb
          .from('immersive_contents')
          .insert({
            'artisan_id': newItem.artisanId,
            'title': newItem.title,
            'description': newItem.description,
            'media_url': newItem.mediaUrl,
            'media_type': newItem.mediaType,
            'thumbnail_url': newItem.thumbnailUrl,
            'duration_seconds': durationSec,
            'allow_download': newItem.allowDownload,
            'is_active': true,
          })
          .select(
              '*, profiles!immersive_contents_artisan_id_profiles_fkey(display_name, avatar_url)')
          .single();
      final persistedItem = _mapRow(row);
      state = AsyncValue.data([persistedItem, ...state.valueOrNull ?? []]);
      return;
    }
    state = AsyncValue.data([newItem, ...state.valueOrNull ?? []]);
  }

  Future<void> updateMedia(String id, ImmersiveSeriesItem updatedItem) async {
    if (_sb != null) {
      final durationSec = _parseDuration(updatedItem.duration);
      await _sb.from('immersive_contents').update({
        'title': updatedItem.title,
        'description': updatedItem.description,
        'media_url': updatedItem.mediaUrl,
        'media_type': updatedItem.mediaType,
        'thumbnail_url': updatedItem.thumbnailUrl,
        'duration_seconds': durationSec,
        'allow_download': updatedItem.allowDownload,
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('id', id);
    }
    state = AsyncValue.data([
      for (final item in state.valueOrNull ?? [])
        if (item.id == id) updatedItem else item
    ]);
  }

  Future<void> deleteMedia(String id) async {
    if (_sb != null) {
      try {
        // Soft delete
        await _sb
            .from('immersive_contents')
            .update({'is_active': false}).eq('id', id);
      } catch (_) {/* fall through to local */}
    }
    state = AsyncValue.data(
      (state.valueOrNull ?? []).where((item) => item.id != id).toList(),
    );
  }

  // ── Helper: parse "1:23" → 83 seconds ─────────────────────────────────────
  int? _parseDuration(String? duration) {
    if (duration == null || duration.isEmpty) return null;
    final parts = duration.split(':');
    if (parts.length == 2) {
      final m = int.tryParse(parts[0]) ?? 0;
      final s = int.tryParse(parts[1]) ?? 0;
      return m * 60 + s;
    }
    return int.tryParse(duration);
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Providers
// ─────────────────────────────────────────────────────────────────────────────

final immersiveSeriesProvider = StateNotifierProvider<ImmersiveSeriesNotifier,
    AsyncValue<List<ImmersiveSeriesItem>>>((ref) {
  final sb = ref.watch(supabaseClientProvider);
  return ImmersiveSeriesNotifier(sb);
});

/// Keep reels, counters and comments in sync while the main shell is open.
final immersiveSeriesRealtimeProvider = StreamProvider<void>((ref) {
  final client = ref.watch(supabaseClientProvider);
  if (client == null) return const Stream<void>.empty();
  final controller = StreamController<void>();
  Timer? refreshDebounce;
  void refresh(PostgresChangePayload _) {
    controller.add(null);
    refreshDebounce?.cancel();
    refreshDebounce = Timer(const Duration(milliseconds: 500), () {
      ref.invalidate(immersiveSeriesProvider);
    });
  }

  final channel = client
      .channel('immersive-series-realtime')
      .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'immersive_contents',
          callback: refresh)
      .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'immersive_content_comments',
          callback: refresh)
      .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'immersive_content_reactions',
          callback: refresh)
      .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'immersive_content_saves',
          callback: refresh)
      .subscribe();
  ref.onDispose(() {
    refreshDebounce?.cancel();
    channel.unsubscribe();
    controller.close();
  });
  return controller.stream;
});

/// Synchronous list (returns empty while loading)
final immersiveSeriesListProvider = Provider<List<ImmersiveSeriesItem>>((ref) {
  return ref.watch(immersiveSeriesProvider).valueOrNull ?? [];
});

/// Filtered list for a specific artisan — fetches from Supabase separately
final artisanMediaProvider =
    FutureProvider.family<List<ImmersiveSeriesItem>, String>(
        (ref, artisanId) async {
  final sb = ref.watch(supabaseClientProvider);
  if (sb == null) {
    // Fallback to local list
    final all = ref.watch(immersiveSeriesListProvider);
    return all
        .where((i) => i.artisanId == artisanId || artisanId.isEmpty)
        .toList();
  }
  try {
    final userId = sb.auth.currentUser?.id;
    final response = await sb
        .from('immersive_contents')
        .select(
            '*, profiles!immersive_contents_artisan_id_profiles_fkey(display_name, avatar_url)')
        .eq('artisan_id', artisanId)
        .eq('is_active', true)
        .order('created_at', ascending: false)
        .limit(50)
        .timeout(const Duration(seconds: 8));

    final items = (response as List<dynamic>)
        .map((r) => _mapRow(r as Map<String, dynamic>))
        .toList();

    if (userId != null && items.isNotEmpty) {
      final ids = items.map((i) => i.id).toList();
      try {
        final likesResp = await sb
            .from('immersive_content_reactions')
            .select('content_id')
            .eq('user_id', userId)
            .inFilter('content_id', ids);
        final likedIds =
            (likesResp as List).map((r) => r['content_id'] as String).toSet();
        final savesResp = await sb
            .from('immersive_content_saves')
            .select('content_id')
            .eq('user_id', userId)
            .inFilter('content_id', ids);
        final savedIds =
            (savesResp as List).map((r) => r['content_id'] as String).toSet();
        return items
            .map((i) => i.copyWith(
                  isLiked: likedIds.contains(i.id),
                  isSaved: savedIds.contains(i.id),
                ))
            .toList();
      } catch (_) {}
    }

    return items;
  } catch (_) {
    return ref
        .read(immersiveSeriesListProvider)
        .where((i) => i.artisanId == artisanId)
        .toList();
  }
});
