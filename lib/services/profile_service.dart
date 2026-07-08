import 'dart:typed_data';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/user_profile.dart';

/// Service de gestion des profils utilisateur via Supabase.
class ProfileService {
  final SupabaseClient? _client;

  ProfileService(this._client);

  bool get _ready => _client != null;

  /// Récupère le profil d'un utilisateur par son id
  Future<UserProfile?> fetchProfile(String userId) async {
    if (!_ready) return null;
    final response = await _client!
        .from('profiles')
        .select()
        .eq('id', userId)
        .maybeSingle();
    if (response == null) return null;
    return UserProfile.fromJson(response);
  }

  /// Crée un profil pour un nouvel utilisateur (via RPC security definer pour contourner RLS)
  Future<UserProfile?> createProfile(String userId, {String? email, String? displayName, bool isArtisan = false}) async {
    if (!_ready) return null;
    try {
      await _client!.rpc('upsert_profile', params: {
        'p_id': userId,
        'p_email': email,
        'p_display_name': displayName ?? email?.split('@').first ?? 'Utilisateur',
        'p_is_artisan': isArtisan,
      });
      return await fetchProfile(userId);
    } catch (_) {
      return null;
    }
  }

  /// Met à jour le profil de l'utilisateur connecté
  Future<UserProfile?> updateProfile(UserProfile profile) async {
    if (!_ready) return null;
    final response = await _client!
        .from('profiles')
        .update(profile.toUpdateJson())
        .eq('id', profile.id)
        .select()
        .single();
    return UserProfile.fromJson(response);
  }

  /// Upload un avatar dans Supabase Storage, retourne l'URL publique
  Future<String?> uploadAvatar(String userId, Uint8List bytes, String fileName) async {
    if (!_ready) return null;
    final ext = fileName.split('.').last;
    final path = '$userId/avatar.$ext';

    await _client!.storage.from('avatars').uploadBinary(
      path,
      bytes,
      fileOptions: FileOptions(
        contentType: 'image/$ext',
        upsert: true,
      ),
    );

    final url = _client!.storage.from('avatars').getPublicUrl(path);

    // Met à jour l'avatar_url dans le profil
    await _client!.from('profiles').update({'avatar_url': url}).eq('id', userId);

    return url;
  }
}
