import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/carousel_service.dart';
import '../services/supabase_client_provider.dart';

final carouselServiceProvider = Provider((ref) {
  final client = ref.watch(supabaseClientProvider);
  return CarouselService(client);
});

final carouselSlidesProvider =
    AsyncNotifierProvider<CarouselSlidesNotifier, List<CarouselSlide>>(
        CarouselSlidesNotifier.new);

class CarouselSlidesNotifier extends AsyncNotifier<List<CarouselSlide>> {
  @override
  Future<List<CarouselSlide>> build() async {
    final service = ref.watch(carouselServiceProvider);
    var alive = true;
    ref.onDispose(() => alive = false);
    final cached = await service.readCachedActive();
    if (cached != null) {
      if (isSupabaseReady) {
        Future<void>.delayed(Duration.zero, () async {
          try {
            final fresh = await service
                .fetchActive()
                .timeout(const Duration(seconds: 12));
            if (alive) state = AsyncData(fresh);
          } catch (error) {
            debugPrint(
                'Actualisation du carrousel impossible (${error.runtimeType}): $error');
          }
        });
      }
      return cached;
    }
    if (!isSupabaseReady) return const [];
    return service.fetchActive().timeout(const Duration(seconds: 12));
  }
}

final carouselRealtimeProvider = StreamProvider<void>((ref) {
  final client = ref.watch(supabaseClientProvider);
  if (client == null) return const Stream<void>.empty();
  final controller = StreamController<void>();
  final channel = client
      .channel('carousel-realtime')
      .onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'carousel_slides',
        callback: (_) {
          controller.add(null);
          ref.invalidate(carouselSlidesProvider);
        },
      )
      .subscribe();
  ref.onDispose(() {
    channel.unsubscribe();
    controller.close();
  });
  return controller.stream;
});
