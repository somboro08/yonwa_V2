import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/carousel_service.dart';
import '../services/supabase_client_provider.dart';

final carouselServiceProvider = Provider((ref) {
  final client = ref.watch(supabaseClientProvider);
  return CarouselService(client);
});

final carouselSlidesProvider = FutureProvider<List<CarouselSlide>>((ref) async {
  if (!isSupabaseReady) return [];
  try {
    final service = ref.watch(carouselServiceProvider);
    return await service.fetchActive();
  } catch (_) {
    return [];
  }
});
