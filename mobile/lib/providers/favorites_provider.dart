import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/experience.dart';
import '../services/favorites_service.dart';
import '../services/supabase_client_provider.dart';
import 'auth_provider.dart';

final favoritesServiceProvider = Provider((ref) {
  final client = ref.watch(supabaseClientProvider);
  return FavoritesService(client);
});

/// Set des IDs d'expériences favorites — pour vérification rapide O(1)
final favoriteIdsProvider = FutureProvider<Set<String>>((ref) async {
  final userId = ref.watch(authProvider).user?.id;
  if (userId == null) return {};
  final service = ref.watch(favoritesServiceProvider);
  return service.fetchFavoriteIds(userId);
});

/// Liste complète des expériences favorites avec leurs données
final favoritesListProvider = FutureProvider<List<Experience>>((ref) async {
  final userId = ref.watch(authProvider).user?.id;
  if (userId == null) return [];
  final service = ref.watch(favoritesServiceProvider);
  return service.fetchFavorites(userId);
});

/// Toggle favori — ajoute ou retire, puis invalide le cache
class FavoriteToggleNotifier extends StateNotifier<AsyncValue<void>> {
  final Ref ref;

  FavoriteToggleNotifier(this.ref) : super(const AsyncValue.data(null));

  Future<void> toggle(String experienceId) async {
    final userId = ref.read(authProvider).user?.id;
    if (userId == null) return;

    state = const AsyncValue.loading();
    try {
      final service = ref.read(favoritesServiceProvider);
      final ids = ref.read(favoriteIdsProvider).value ?? {};
      if (ids.contains(experienceId)) {
        await service.remove(userId, experienceId);
      } else {
        await service.add(userId, experienceId);
      }
      // Refresh les deux providers
      ref.invalidate(favoriteIdsProvider);
      ref.invalidate(favoritesListProvider);
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }
}

final favoriteToggleProvider = StateNotifierProvider<FavoriteToggleNotifier, AsyncValue<void>>((ref) {
  return FavoriteToggleNotifier(ref);
});
