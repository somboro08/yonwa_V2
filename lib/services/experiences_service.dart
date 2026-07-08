import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/experience.dart';
import 'supabase_client_provider.dart';

/// Service d'accès aux expériences via Supabase.
/// Chaque méthode vérifie que le client est prêt — sinon retourne null/vide.
class ExperiencesService {
  final SupabaseClient? _client;

  ExperiencesService(this._client);

  bool get _ready => _client != null;

  Future<List<Experience>> fetchAll() async {
    if (!_ready) return [];
    final response = await _client!
        .from('experiences')
        .select()
        .eq('is_active', true)
        .order('rating', ascending: false);
    return (response as List<dynamic>)
        .map((e) => Experience.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<Experience?> fetchById(String id) async {
    if (!_ready) return null;
    final response = await _client!
        .from('experiences')
        .select()
        .eq('id', id)
        .maybeSingle();
    if (response == null) return null;
    return Experience.fromJson(response);
  }

  Future<List<Experience>> fetchByCity(String city) async {
    if (!_ready) return [];
    final response = await _client!
        .from('experiences')
        .select()
        .eq('city', city)
        .eq('is_active', true);
    return (response as List<dynamic>)
        .map((e) => Experience.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<Experience>> fetchByCategory(String category) async {
    if (!_ready) return [];
    final response = await _client!
        .from('experiences')
        .select()
        .eq('category', category)
        .eq('is_active', true);
    return (response as List<dynamic>)
        .map((e) => Experience.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<Experience>> fetchByArtisan(String guideId) async {
    if (!_ready) return [];
    final response = await _client!
        .from('experiences')
        .select()
        .eq('guide_id', guideId)
        .order('created_at', ascending: false);
    return (response as List<dynamic>)
        .map((e) => Experience.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<Experience>> search(String query) async {
    if (!_ready || query.trim().isEmpty) return [];
    final response = await _client!
        .from('experiences')
        .select()
        .eq('is_active', true)
        .or('title.ilike.%$query%,city.ilike.%$query%,description.ilike.%$query%')
        .order('rating', ascending: false);
    return (response as List<dynamic>)
        .map((e) => Experience.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Artisan : publier une nouvelle expérience (via RPC security definer)
  Future<Experience?> create(Experience experience) async {
    if (!_ready) return null;
    try {
      final response = await _client!.rpc('create_experience', params: {
        'p_title': experience.title,
        'p_tagline': experience.tagline,
        'p_description': experience.description,
        'p_city': experience.city,
        'p_category': experience.category,
        'p_guide_name': experience.guideName,
        'p_guide_id': experience.guideId,
        'p_images': experience.images,
        'p_videos': experience.videos,
        'p_duration': experience.duration,
        'p_group_size': experience.groupSize,
        'p_price_fcfa': experience.priceFcfa,
        'p_latitude': experience.latitude,
        'p_longitude': experience.longitude,
      });
      return Experience.fromJson(response);
    } catch (e) {
      rethrow;
    }
  }

  /// Artisan : mettre à jour une expérience
  Future<Experience?> update(String id, Map<String, dynamic> updates) async {
    if (!_ready) return null;
    final response = await _client!
        .from('experiences')
        .update(updates)
        .eq('id', id)
        .select()
        .single();
    return Experience.fromJson(response);
  }

  /// Artisan : soft-delete (is_active = false)
  Future<void> deactivate(String id) async {
    if (!_ready) return;
    await _client!.from('experiences').update({'is_active': false}).eq('id', id);
  }
}
