import 'dart:typed_data';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Service générique pour Supabase Storage.
class StorageService {
  final SupabaseClient? _client;

  StorageService(this._client);

  bool get _ready => _client != null;

  /// Upload un fichier dans un bucket, retourne l'URL publique
  Future<String?> uploadFile({
    required String bucket,
    required String path,
    required Uint8List bytes,
    String contentType = 'image/jpeg',
    bool upsert = true,
  }) async {
    if (!_ready) return null;
    try {
      await _client!.storage.from(bucket).uploadBinary(
        path,
        bytes,
        fileOptions: FileOptions(contentType: contentType, upsert: upsert),
      );
      return _client!.storage.from(bucket).getPublicUrl(path);
    } catch (e) {
      throw Exception('Storage $bucket : $e');
    }
  }

  /// Récupère l'URL publique d'un fichier
  String? getPublicUrl(String bucket, String path) {
    if (!_ready) return null;
    return _client!.storage.from(bucket).getPublicUrl(path);
  }

  /// Supprime un fichier
  Future<void> deleteFile(String bucket, String path) async {
    if (!_ready) return;
    await _client!.storage.from(bucket).remove([path]);
  }
}
