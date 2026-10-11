import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/event.dart';
import '../models/event_media.dart';

class EventsService {
  static const _cacheKey = 'yonwa.events.catalog.v1';
  static const _cacheLimit = 100;
  static const _cacheMaxBytes = 256 * 1024;
  final SupabaseClient? _client;

  EventsService(this._client);

  bool get _ready => _client != null;

  // ── Events CRUD ──

  Future<List<Event>> fetchAll() async {
    if (!_ready) return [];
    final response = await _client!
        .from('events')
        .select()
        .eq('is_active', true)
        .order('event_date', ascending: true);
    final events = (response as List<dynamic>)
        .map((e) => Event.fromJson(e as Map<String, dynamic>))
        .toList();
    try {
      final prefs = await SharedPreferences.getInstance();
      final items =
          events.take(_cacheLimit).map((event) => event.toJson()).toList();
      final savedAt = DateTime.now().toUtc().toIso8601String();
      var raw = jsonEncode({'version': 1, 'saved_at': savedAt, 'items': items});
      while (utf8.encode(raw).length > _cacheMaxBytes && items.isNotEmpty) {
        items.removeLast();
        raw = jsonEncode({'version': 1, 'saved_at': savedAt, 'items': items});
      }
      await prefs.setString(_cacheKey, raw);
    } catch (_) {}
    return events;
  }

  Future<List<Event>?> readCachedEvents() async {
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
          .map((row) => Event.fromJson(row as Map<String, dynamic>))
          .toList(growable: false);
    } catch (_) {
      return null;
    }
  }

  Future<Event?> fetchById(String id) async {
    if (!_ready) return null;
    final response =
        await _client!.from('events').select().eq('id', id).maybeSingle();
    if (response == null) return null;
    return Event.fromJson(response);
  }

  Future<Event?> create(Event event) async {
    if (!_ready) return null;
    final response = await _client!
        .from('events')
        .insert(event.toInsertJson())
        .select()
        .single();
    return Event.fromJson(response);
  }

  Future<Event?> update(String id, Map<String, dynamic> updates) async {
    if (!_ready) return null;
    final response = await _client!
        .from('events')
        .update(updates)
        .eq('id', id)
        .select()
        .single();
    return Event.fromJson(response);
  }

  Future<void> delete(String id) async {
    if (!_ready) return;
    await _client!.from('events').delete().eq('id', id);
  }

  // ── Event Media CRUD ──

  Future<List<EventMedia>> fetchMedia(String eventId) async {
    if (!_ready) return [];
    final response = await _client!
        .from('event_media')
        .select()
        .eq('event_id', eventId)
        .order('year', ascending: true)
        .order('order_index', ascending: true);
    return (response as List<dynamic>)
        .map((e) => EventMedia.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<EventMedia?> addMedia(EventMedia media) async {
    if (!_ready) return null;
    final response = await _client!
        .from('event_media')
        .insert(media.toInsertJson())
        .select()
        .single();
    return EventMedia.fromJson(response);
  }

  Future<void> updateMedia(String id, Map<String, dynamic> updates) async {
    if (!_ready) return;
    await _client!.from('event_media').update(updates).eq('id', id);
  }

  Future<void> deleteMedia(String id) async {
    if (!_ready) return;
    await _client!.from('event_media').delete().eq('id', id);
  }

  // ── Comments ──

  Future<List<Map<String, dynamic>>> fetchComments(String eventId) async {
    if (!_ready) return [];
    final response = await _client!
        .from('event_comments')
        .select('*, profiles(display_name, avatar_url)')
        .eq('event_id', eventId)
        .order('created_at', ascending: false);
    return (response as List<dynamic>).cast<Map<String, dynamic>>();
  }

  Future<void> addComment(String eventId, String userId, String content) async {
    if (!_ready) return;
    await _client!.from('event_comments').insert({
      'event_id': eventId,
      'user_id': userId,
      'content': content,
    });
  }

  Future<void> deleteComment(String commentId) async {
    if (!_ready) return;
    await _client!.from('event_comments').delete().eq('id', commentId);
  }

  // ── Likes ──

  Future<int> fetchLikeCount(String eventId, {String? mediaId}) async {
    if (!_ready) return 0;
    var query =
        _client!.from('event_likes').select('id').eq('event_id', eventId);
    if (mediaId != null) {
      query = query.eq('media_id', mediaId);
    }
    final response = await query;
    return (response as List<dynamic>).length;
  }

  Future<bool> hasUserLiked(String userId, String eventId,
      {String? mediaId}) async {
    if (!_ready) return false;
    var query = _client!
        .from('event_likes')
        .select('id')
        .eq('user_id', userId)
        .eq('event_id', eventId);
    if (mediaId != null) {
      query = query.eq('media_id', mediaId);
    }
    final response = await query;
    return (response as List<dynamic>).isNotEmpty;
  }

  Future<void> toggleLike(String userId, String eventId,
      {String? mediaId}) async {
    if (!_ready) return;
    var query = _client!
        .from('event_likes')
        .delete()
        .eq('user_id', userId)
        .eq('event_id', eventId);
    if (mediaId != null) {
      query = query.eq('media_id', mediaId);
    }
    await query;
    // If we just removed it, we need to re-insert. Simple approach: try insert, catch if exists.
    try {
      await _client.from('event_likes').insert({
        'user_id': userId,
        'event_id': eventId,
        'media_id': mediaId,
      });
    } catch (_) {}
  }

  // ── Favorites ──

  Future<bool> isFavorited(String userId, String eventId) async {
    if (!_ready) return false;
    final response = await _client!
        .from('event_favorites')
        .select('id')
        .eq('user_id', userId)
        .eq('event_id', eventId);
    return (response as List<dynamic>).isNotEmpty;
  }

  Future<void> toggleFavorite(String userId, String eventId) async {
    if (!_ready) return;
    final existing = await _client!
        .from('event_favorites')
        .select('id')
        .eq('user_id', userId)
        .eq('event_id', eventId);
    if ((existing as List<dynamic>).isNotEmpty) {
      await _client
          .from('event_favorites')
          .delete()
          .eq('user_id', userId)
          .eq('event_id', eventId);
    } else {
      await _client.from('event_favorites').insert({
        'user_id': userId,
        'event_id': eventId,
      });
    }
  }
}
