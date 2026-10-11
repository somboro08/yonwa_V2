import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ArtisanApplicationService {
  final SupabaseClient client;
  ArtisanApplicationService(this.client);

  String get _userId => client.auth.currentUser!.id;

  Future<Map<String, dynamic>?> loadMine() async {
    final row = await client.from('artisan_applications').select().eq('user_id', _userId).maybeSingle();
    return row;
  }

  Future<Map<String, dynamic>> createDraft() async {
    final row = await client.from('artisan_applications').insert({'user_id': _userId}).select().single();
    return row;
  }

  Future<Map<String, dynamic>> saveDraft(Map<String, dynamic> values) async {
    return await client.from('artisan_applications').update({...values, 'updated_at': DateTime.now().toUtc().toIso8601String()})
        .eq('user_id', _userId).eq('status', 'draft').select().single();
  }

  Future<String> upload(XFile file, String applicationId, String kind) async {
    final Uint8List bytes = await file.readAsBytes();
    if (bytes.isEmpty) {
      throw Exception('Le fichier sélectionné est vide. Choisis un autre fichier.');
    }
    final originalName = file.name.isNotEmpty
        ? file.name
        : file.path.split(RegExp(r'[/\\]')).last;
    final safeName = originalName.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final contentType = _contentType(file.mimeType, safeName);
    final path = '$_userId/$applicationId/${kind}_${DateTime.now().microsecondsSinceEpoch}_$safeName';
    await client.storage.from('artisan-applications').uploadBinary(
      path,
      bytes,
      fileOptions: FileOptions(contentType: contentType, upsert: false),
    );
    return path;
  }

  String _contentType(String? reportedType, String fileName) {
    const acceptedTypes = {
      'image/jpeg',
      'image/png',
      'image/webp',
      'image/heic',
      'image/heif',
      'video/mp4',
      'video/quicktime',
      'application/pdf',
    };
    final normalizedType = reportedType?.trim().toLowerCase();
    if (normalizedType == 'image/jpg' || normalizedType == 'image/pjpeg') {
      return 'image/jpeg';
    }
    if (normalizedType != null && acceptedTypes.contains(normalizedType)) {
      return normalizedType;
    }

    final extension = fileName.contains('.')
        ? fileName.split('.').last.toLowerCase()
        : '';
    const typeByExtension = {
      'jpg': 'image/jpeg',
      'jpeg': 'image/jpeg',
      'png': 'image/png',
      'webp': 'image/webp',
      'heic': 'image/heic',
      'heif': 'image/heif',
      'mp4': 'video/mp4',
      'm4v': 'video/mp4',
      'mov': 'video/quicktime',
      'pdf': 'application/pdf',
    };
    final inferredType = typeByExtension[extension];
    if (inferredType == null) {
      throw Exception(
        'Format non pris en charge. Utilise JPG, PNG, WebP, HEIC, MP4, MOV ou PDF.',
      );
    }
    return inferredType;
  }

  Future<List<Map<String, dynamic>>> loadMessages(String applicationId) async {
    final rows = await client.from('artisan_application_messages').select().eq('application_id', applicationId).order('created_at');
    return List<Map<String, dynamic>>.from(rows);
  }
}
