import 'dart:async';
import 'package:flutter/foundation.dart';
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
final experiencesProvider =
    AsyncNotifierProvider<ExperiencesNotifier, List<Experience>>(
  ExperiencesNotifier.new,
);

class ExperiencesNotifier extends AsyncNotifier<List<Experience>> {
  @override
  Future<List<Experience>> build() async {
    final service = ref.watch(experiencesServiceProvider);
    var alive = true;
    ref.onDispose(() => alive = false);

    final cached = await service.readCachedCatalog();
    if (cached != null) {
      // Stale-while-revalidate: show the last successful catalog immediately,
      // then refresh it in the background. Network failures keep usable data.
      Future<void>.delayed(Duration.zero, () async {
        if (!isSupabaseReady) {
          return;
        }
        try {
          final latest = await _fetchWithRetry(service);
          if (alive) state = AsyncData(latest);
        } catch (error) {
          debugPrint(
              'Actualisation du catalogue impossible (${error.runtimeType}): $error');
        }
      });
      return cached;
    }

    if (!isSupabaseReady) return const [];
    return _fetchWithRetry(service);
  }

  Future<List<Experience>> _fetchWithRetry(ExperiencesService service) async {
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        return await service.fetchAll().timeout(const Duration(seconds: 15));
      } catch (error, stackTrace) {
        if (attempt == 1) {
          debugPrint(
              'Échec du chargement des expériences (${error.runtimeType}): $error');
          Error.throwWithStackTrace(error, stackTrace);
        }
        await Future<void>.delayed(const Duration(milliseconds: 800));
      }
    }
    return const [];
  }
}

/// Stream temps réel via Supabase Realtime.
/// Invalide experiencesProvider à chaque changement dans la table.
final experiencesRealtimeProvider = StreamProvider<void>((ref) {
  final client = ref.watch(supabaseClientProvider);
  if (client == null) return const Stream<void>.empty();
  final controller = StreamController<void>();

  // Écouter les changements sur la table experiences
  final channel = client
      .channel('experiences-realtime')
      .onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'experiences',
        callback: (_) {
          controller.add(null);
          ref.invalidate(experiencesProvider);
        },
      )
      .subscribe();

  ref.onDispose(() {
    channel.unsubscribe();
    controller.close();
  });
  return controller.stream;
});

/// Filtres jamais bloquants — juste une aide à la découverte.
class ExperienceFilters {
  final String? city;
  final String? category;
  final String query;

  const ExperienceFilters({this.city, this.category, this.query = ''});

  ExperienceFilters copyWith(
      {String? city,
      String? category,
      String? query,
      bool clearCity = false,
      bool clearCategory = false}) {
    return ExperienceFilters(
      city: clearCity ? null : (city ?? this.city),
      category: clearCategory ? null : (category ?? this.category),
      query: query ?? this.query,
    );
  }
}

class FiltersNotifier extends StateNotifier<ExperienceFilters> {
  FiltersNotifier() : super(const ExperienceFilters());

  void setCity(String? city) =>
      state = state.copyWith(city: city, clearCity: city == null);
  void setCategory(String? category) => state =
      state.copyWith(category: category, clearCategory: category == null);
  void setQuery(String query) => state = state.copyWith(query: query);
  void reset() => state = const ExperienceFilters();
}

final filtersProvider =
    StateNotifierProvider<FiltersNotifier, ExperienceFilters>((ref) {
  return FiltersNotifier();
});

final filteredExperiencesProvider =
    Provider<AsyncValue<List<Experience>>>((ref) {
  final experiencesAsync = ref.watch(experiencesProvider);
  final filters = ref.watch(filtersProvider);

  return experiencesAsync.whenData((experiences) {
    return experiences.where((exp) {
      final matchesCity = filters.city == null || exp.city == filters.city;
      final matchesCategory =
          filters.category == null || exp.category == filters.category;
      final matchesQuery = filters.query.isEmpty ||
          exp.title.toLowerCase().contains(filters.query.toLowerCase()) ||
          exp.city.toLowerCase().contains(filters.query.toLowerCase());
      return matchesCity && matchesCategory && matchesQuery;
    }).toList();
  });
});

/// Recommandations : intérêts d'onboarding remontent en premier, rien n'est caché.
final recommendedExperiencesProvider =
    Provider<AsyncValue<List<Experience>>>((ref) {
  final experiencesAsync = ref.watch(experiencesProvider);
  final prefs = ref.watch(preferencesProvider);

  return experiencesAsync.whenData((experiences) {
    if (prefs.interests.isEmpty || prefs.interests.contains('all')) {
      return experiences;
    }
    final matched =
        experiences.where((e) => prefs.interests.contains(e.category)).toList();
    final rest = experiences
        .where((e) => !prefs.interests.contains(e.category))
        .toList();
    return [...matched, ...rest];
  });
});

/// Expériences d'un artisan spécifique
final artisanExperiencesProvider =
    FutureProvider.family<List<Experience>, String>((ref, artisanId) async {
  if (!isSupabaseReady) return [];
  final service = ref.watch(experiencesServiceProvider);
  return service.fetchByArtisan(artisanId);
});
