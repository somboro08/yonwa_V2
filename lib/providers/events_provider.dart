import 'dart:async';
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

final eventsProvider = FutureProvider<List<Event>>((ref) async {
  if (!isSupabaseReady) return [];
  try {
    final service = ref.watch(eventsServiceProvider);
    return await service.fetchAll();
  } catch (_) {
    return [];
  }
});

final eventsRealtimeProvider = StreamProvider<List<Event>>((ref) async* {
  final client = ref.watch(supabaseClientProvider);
  final controller = StreamController<List<Event>>.broadcast();

  if (client == null) {
    controller.add([]);
    yield* controller.stream;
    return;
  }

  final channel = client.channel('events-realtime')
    .onPostgresChanges(
      event: PostgresChangeEvent.all,
      schema: 'public',
      table: 'events',
      callback: (_) {
        ref.invalidate(eventsProvider);
      },
    )
    .subscribe();

  ref.listen(eventsProvider, (prev, next) {
    controller.add(next.valueOrNull ?? []);
  });

  ref.read(eventsProvider.future).then((data) {
    controller.add(data);
  });

  yield* controller.stream;

  channel.unsubscribe();
  await controller.close();
});

/// Media d'un événement spécifique
final eventMediaProvider = FutureProvider.family<List<EventMedia>, String>((ref, eventId) async {
  if (!isSupabaseReady) return [];
  try {
    final service = ref.watch(eventsServiceProvider);
    return await service.fetchMedia(eventId);
  } catch (_) {
    return [];
  }
});

/// Favoris utilisateur
final eventFavoritesProvider = FutureProvider<List<String>>((ref) async {
  if (!isSupabaseReady) return [];
  final authState = ref.watch(authProvider);
  if (!authState.isAuthenticated) return [];
  try {
    final client = Supabase.instance.client;
    final userId = authState.user!.id;
    final response = await client
        .from('event_favorites')
        .select('event_id')
        .eq('user_id', userId);
    return (response as List<dynamic>).map((e) => e['event_id'] as String).toList();
  } catch (_) {
    return [];
  }
});
