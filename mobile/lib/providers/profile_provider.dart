import 'dart:typed_data';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/user_profile.dart';
import '../services/profile_service.dart';
import '../services/supabase_client_provider.dart';
import 'auth_provider.dart';

final profileServiceProvider = Provider((ref) {
  final client = ref.watch(supabaseClientProvider);
  return ProfileService(client);
});

/// Profil public d'un artisan (ou de n'importe quel utilisateur)
final publicProfileProvider = FutureProvider.family<UserProfile?, String>((ref, userId) async {
  final service = ref.watch(profileServiceProvider);
  return service.fetchProfile(userId);
});

/// Upload avatar et met à jour le profil
class AvatarUploadNotifier extends StateNotifier<AsyncValue<String?>> {
  final Ref ref;

  AvatarUploadNotifier(this.ref) : super(const AsyncValue.data(null));

  Future<String?> upload(Uint8List bytes, String fileName) async {
    final userId = ref.read(authProvider).user?.id;
    if (userId == null) return null;

    state = const AsyncValue.loading();
    try {
      final service = ref.read(profileServiceProvider);
      final url = await service.uploadAvatar(userId, bytes, fileName);
      if (url != null) {
        // Refresh le profil dans authProvider
        await ref.read(authProvider.notifier).refreshProfile();
      }
      state = AsyncValue.data(url);
      return url;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return null;
    }
  }
}

final avatarUploadProvider = StateNotifierProvider<AvatarUploadNotifier, AsyncValue<String?>>((ref) {
  return AvatarUploadNotifier(ref);
});
