import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/review.dart';

/// Service d'accès aux avis via Supabase.
class ReviewsService {
  final SupabaseClient? _client;

  ReviewsService(this._client);

  bool get _ready => _client != null;

  /// Tous les avis d'une expérience, avec le profil de l'auteur jointé
  Future<List<Review>> fetchByExperience(String experienceId) async {
    if (!_ready) return [];
    final response = await _client!
        .from('reviews')
        .select('*, profiles!reviews_user_id_fkey(display_name, avatar_url)')
        .eq('experience_id', experienceId)
        .order('created_at', ascending: false);
    return (response as List<dynamic>)
        .map((e) => Review.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Poster un avis (1 par user par expérience — contrainte UNIQUE en BDD)
  Future<Review?> create({
    required String experienceId,
    required String userId,
    required int rating,
    String? comment,
  }) async {
    if (!_ready) return null;
    final response = await _client!
        .from('reviews')
        .insert({
          'experience_id': experienceId,
          'user_id': userId,
          'rating': rating,
          'comment': comment,
        })
        .select('*, profiles!reviews_user_id_fkey(display_name, avatar_url)')
        .single();
    return Review.fromJson(response);
  }

  /// Supprimer son propre avis
  Future<void> delete(String reviewId) async {
    if (!_ready) return;
    await _client!.from('reviews').delete().eq('id', reviewId);
  }

  /// Vérifier si l'utilisateur a déjà donné un avis sur cette expérience
  Future<Review?> findUserReview(String experienceId, String userId) async {
    if (!_ready) return null;
    final response = await _client!
        .from('reviews')
        .select('*, profiles!reviews_user_id_fkey(display_name, avatar_url)')
        .eq('experience_id', experienceId)
        .eq('user_id', userId)
        .maybeSingle();
    if (response == null) return null;
    return Review.fromJson(response);
  }
}
