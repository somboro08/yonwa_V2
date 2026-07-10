import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/experience.dart';
import '../services/experiences_service.dart';
import '../services/supabase_client_provider.dart';
import 'preferences_provider.dart';

final experiencesServiceProvider = Provider((ref) {
  final client = ref.watch(supabaseClientProvider);
  return ExperiencesService(client);
});

/// Source de vérité unique. AsyncValue gère loading/data/error nativement —
/// les écrans font juste un .when() et affichent le skeleton en loading.
final experiencesProvider = FutureProvider<List<Experience>>((ref) async {
  if (!isSupabaseReady) return [];
  try {
    final service = ref.watch(experiencesServiceProvider);
    return await service.fetchAll();
  } catch (_) {
    return [];
  }
});

/// Stream temps réel via Supabase Realtime.
/// Invalide experiencesProvider à chaque changement dans la table.
final experiencesRealtimeProvider = StreamProvider<List<Experience>>((ref) async* {
  final client = ref.watch(supabaseClientProvider);
  final controller = StreamController<List<Experience>>.broadcast();

  if (client == null) {
    controller.add([]);
    yield* controller.stream;
    return;
  }

  // Écouter les changements sur la table experiences
  final channel = client.channel('experiences-realtime')
    .onPostgresChanges(
      event: PostgresChangeEvent.all,
      schema: 'public',
      table: 'experiences',
      callback: (_) {
        // Invalider le provider pour recharger les données
        ref.invalidate(experiencesProvider);
      },
    )
    .subscribe();

  // Premier chargement
  ref.listen(experiencesProvider, (prev, next) {
    controller.add(next.valueOrNull ?? []);
  });

  // Ajouter les données initiales
  ref.read(experiencesProvider.future).then((data) {
    controller.add(data);
  });

  yield* controller.stream;

  channel.unsubscribe();
  await controller.close();
});

/// Filtres jamais bloquants — juste une aide à la découverte.
class ExperienceFilters {
  final String? city;
  final String? category;
  final String query;

  const ExperienceFilters({this.city, this.category, this.query = ''});

  ExperienceFilters copyWith({String? city, String? category, String? query, bool clearCity = false, bool clearCategory = false}) {
    return ExperienceFilters(
      city: clearCity ? null : (city ?? this.city),
      category: clearCategory ? null : (category ?? this.category),
      query: query ?? this.query,
    );
  }
}

class FiltersNotifier extends StateNotifier<ExperienceFilters> {
  FiltersNotifier() : super(const ExperienceFilters());

  void setCity(String? city) => state = state.copyWith(city: city, clearCity: city == null);
  void setCategory(String? category) => state = state.copyWith(category: category, clearCategory: category == null);
  void setQuery(String query) => state = state.copyWith(query: query);
  void reset() => state = const ExperienceFilters();
}

final filtersProvider = StateNotifierProvider<FiltersNotifier, ExperienceFilters>((ref) {
  return FiltersNotifier();
});

final filteredExperiencesProvider = Provider<AsyncValue<List<Experience>>>((ref) {
  final experiencesAsync = ref.watch(experiencesProvider);
  final filters = ref.watch(filtersProvider);

  return experiencesAsync.whenData((experiences) {
    return experiences.where((exp) {
      final matchesCity = filters.city == null || exp.city == filters.city;
      final matchesCategory = filters.category == null || exp.category == filters.category;
      final matchesQuery = filters.query.isEmpty ||
          exp.title.toLowerCase().contains(filters.query.toLowerCase()) ||
          exp.city.toLowerCase().contains(filters.query.toLowerCase());
      return matchesCity && matchesCategory && matchesQuery;
    }).toList();
  });
});

/// Recommandations : intérêts d'onboarding remontent en premier, rien n'est caché.
final recommendedExperiencesProvider = Provider<AsyncValue<List<Experience>>>((ref) {
  final experiencesAsync = ref.watch(experiencesProvider);
  final prefs = ref.watch(preferencesProvider);

  return experiencesAsync.whenData((experiences) {
    if (prefs.interests.isEmpty || prefs.interests.contains('all')) return experiences;
    final matched = experiences.where((e) => prefs.interests.contains(e.category)).toList();
    final rest = experiences.where((e) => !prefs.interests.contains(e.category)).toList();
    return [...matched, ...rest];
  });
});

/// Expériences d'un artisan spécifique
final artisanExperiencesProvider = FutureProvider.family<List<Experience>, String>((ref, artisanId) async {
  if (!isSupabaseReady) return [];
  try {
    final service = ref.watch(experiencesServiceProvider);
    return await service.fetchByArtisan(artisanId);
  } catch (_) {
    return [];
  }
});
