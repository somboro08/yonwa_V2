import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/event.dart';
import '../models/event_media.dart';
import '../services/events_service.dart';
import '../services/supabase_client_provider.dart';
import 'auth_provider.dart';

final eventsServiceProvider = Provider((ref) {
  final client = ref.watch(supabaseClientProvider);
  return EventsService(client);
});

final eventsProvider = AsyncNotifierProvider<EventsNotifier, List<Event>>(
  EventsNotifier.new,
);

class EventsNotifier extends AsyncNotifier<List<Event>> {
  @override
  Future<List<Event>> build() async {
    final service = ref.watch(eventsServiceProvider);
    var alive = true;
    ref.onDispose(() => alive = false);
    final cached = await service.readCachedEvents();
    if (cached != null) {
      Future<void>.delayed(Duration.zero, () async {
        if (!isSupabaseReady) return;
        try {
          final fresh =
              await service.fetchAll().timeout(const Duration(seconds: 15));
          if (alive) state = AsyncData(fresh);
        } catch (error) {
          // Keep the most recent successful snapshot visible while offline.
          debugPrint(
              'Actualisation des événements impossible (${error.runtimeType}): $error');
        }
      });
      return cached;
    }
    if (!isSupabaseReady) return const [];
    return service.fetchAll().timeout(const Duration(seconds: 15));
  }
}

final eventsRealtimeProvider = StreamProvider<void>((ref) {
  final client = ref.watch(supabaseClientProvider);
  if (client == null) return const Stream<void>.empty();
  final controller = StreamController<void>();

  final channel = client
      .channel('events-realtime')
      .onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'events',
        callback: (_) {
          controller.add(null);
          ref.invalidate(eventsProvider);
        },
      )
      .subscribe();

  ref.onDispose(() {
    channel.unsubscribe();
    controller.close();
  });
  return controller.stream;
});

/// Media d'un événement spécifique
final eventMediaProvider =
    FutureProvider.family<List<EventMedia>, String>((ref, eventId) async {
  if (!isSupabaseReady) return [];
  final service = ref.watch(eventsServiceProvider);
  return service.fetchMedia(eventId);
});

/// Favoris utilisateur
final eventFavoritesProvider = FutureProvider<List<String>>((ref) async {
  if (!isSupabaseReady) return [];
  final authState = ref.watch(authProvider);
  if (!authState.isAuthenticated) return [];
  final client = Supabase.instance.client;
  final userId = authState.user!.id;
  final response = await client
      .from('event_favorites')
      .select('event_id')
      .eq('user_id', userId);
  return (response as List<dynamic>)
      .map((e) => e['event_id'] as String)
      .toList();
});
