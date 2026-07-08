import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/experience.dart';

/// Service des favoris via Supabase.
class FavoritesService {
  final SupabaseClient? _client;

  FavoritesService(this._client);

  bool get _ready => _client != null;

  /// Liste des favoris avec les données d'expérience jointes
  Future<List<Experience>> fetchFavorites(String userId) async {
    if (!_ready) return [];
    final response = await _client!
        .from('favorites')
        .select('experience_id, experiences(*)')
        .eq('user_id', userId)
        .order('created_at', ascending: false);
    return (response as List<dynamic>).map((e) {
      final expData = e['experiences'] as Map<String, dynamic>;
      return Experience.fromJson(expData);
    }).toList();
  }

  /// IDs des expériences favorites (pour vérification rapide)
  Future<Set<String>> fetchFavoriteIds(String userId) async {
    if (!_ready) return {};
    final response = await _client!
        .from('favorites')
        .select('experience_id')
        .eq('user_id', userId);
    return (response as List<dynamic>)
        .map((e) => e['experience_id'] as String)
        .toSet();
  }

  /// Ajouter un favori
  Future<void> add(String userId, String experienceId) async {
    if (!_ready) return;
    await _client!.from('favorites').insert({
      'user_id': userId,
      'experience_id': experienceId,
    });
  }

  /// Retirer un favori
  Future<void> remove(String userId, String experienceId) async {
    if (!_ready) return;
    await _client!
        .from('favorites')
        .delete()
        .eq('user_id', userId)
        .eq('experience_id', experienceId);
  }
}
