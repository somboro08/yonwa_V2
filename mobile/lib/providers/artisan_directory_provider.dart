import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/user_profile.dart';
import '../services/supabase_client_provider.dart';

const _artisanDirectoryCacheKey = 'yonwa.artisan_directory.v1';

/// Approved public artisan profiles, displayed from cache while revalidating.
final artisanDirectoryProvider =
    AsyncNotifierProvider<ArtisanDirectoryNotifier, List<UserProfile>>(
        ArtisanDirectoryNotifier.new);

class ArtisanDirectoryNotifier extends AsyncNotifier<List<UserProfile>> {
  @override
  Future<List<UserProfile>> build() async {
    final client = ref.watch(supabaseClientProvider);
    var alive = true;
    ref.onDispose(() => alive = false);
    final cached = await _readArtisanCache();
    if (cached != null) {
      if (client != null) {
        Future<void>.delayed(Duration.zero, () async {
          try {
            final fresh = await _fetchAndCache(client);
            if (alive) state = AsyncData(fresh);
          } catch (error) {
            debugPrint(
                'Actualisation des profils artisans impossible (${error.runtimeType}): $error');
          }
        });
      }
      return cached;
    }
    if (client == null) return const [];
    return _fetchAndCache(client);
  }

  Future<List<UserProfile>> _fetchAndCache(SupabaseClient client) async {
    final rows = await client
        .from('profiles')
        .select('id, display_name, avatar_url, bio, is_artisan, created_at')
        .eq('is_artisan', true)
        .order('display_name', ascending: true)
        .limit(100)
        .timeout(const Duration(seconds: 12));
    final artisans = (rows as List<dynamic>)
        .map((row) =>
            UserProfile.fromJson(Map<String, dynamic>.from(row as Map)))
        .toList(growable: false);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
          _artisanDirectoryCacheKey,
          jsonEncode({
            'version': 1,
            'saved_at': DateTime.now().toUtc().toIso8601String(),
            'items': artisans.map((artisan) => artisan.toJson()).toList(),
          }));
    } catch (_) {
      // Public cache is optional; a successful network result must still render.
    }
    return artisans;
  }
}

Future<List<UserProfile>?> _readArtisanCache() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_artisanDirectoryCacheKey);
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
        .map((row) => UserProfile.fromJson(row as Map<String, dynamic>))
        .toList(growable: false);
  } catch (_) {
    return null;
  }
}

/// Refresh the home directory after public profile or artisan status changes.
final artisanDirectoryRealtimeProvider = StreamProvider<void>((ref) {
  final client = ref.watch(supabaseClientProvider);
  if (client == null) return const Stream<void>.empty();
  final controller = StreamController<void>();
  final channel = client
      .channel('artisan-directory-realtime')
      .onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'profiles',
        callback: (_) {
          controller.add(null);
          ref.invalidate(artisanDirectoryProvider);
        },
      )
      .subscribe();
  ref.onDispose(() {
    channel.unsubscribe();
    controller.close();
  });
  return controller.stream;
});
