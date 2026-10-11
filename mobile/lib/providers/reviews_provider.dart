import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/review.dart';
import '../services/reviews_service.dart';
import '../services/supabase_client_provider.dart';

import 'auth_provider.dart';

final reviewsServiceProvider = Provider((ref) {
  final client = ref.watch(supabaseClientProvider);
  return ReviewsService(client);
});

/// Avis d'une expérience — FutureProvider.family pour cache par experienceId
final reviewsProvider = FutureProvider.family<List<Review>, String>((ref, experienceId) async {
  final service = ref.watch(reviewsServiceProvider);
  return service.fetchByExperience(experienceId);
});

/// Avis de l'utilisateur sur une expérience (null si pas encore donné)
final userReviewProvider = FutureProvider.family<Review?, String>((ref, experienceId) async {
  final userId = ref.watch(authProvider).user?.id;
  if (userId == null) return null;
  final service = ref.watch(reviewsServiceProvider);
  return service.findUserReview(experienceId, userId);
});

/// Notifier pour soumettre/supprimer des avis
class ReviewActionNotifier extends StateNotifier<AsyncValue<void>> {
  final Ref ref;

  ReviewActionNotifier(this.ref) : super(const AsyncValue.data(null));

  Future<Review?> submitReview({
    required String experienceId,
    required int rating,
    String? comment,
  }) async {
    final userId = ref.read(authProvider).user?.id;
    if (userId == null) throw Exception('Connecte-toi pour donner ton avis.');

    state = const AsyncValue.loading();
    try {
      final service = ref.read(reviewsServiceProvider);
      final review = await service.create(
        experienceId: experienceId,
        userId: userId,
        rating: rating,
        comment: comment,
      );
      // Invalide le cache des avis pour cette expérience
      ref.invalidate(reviewsProvider(experienceId));
      ref.invalidate(userReviewProvider(experienceId));
      state = const AsyncValue.data(null);
      return review;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return null;
    }
  }

  Future<void> deleteReview(String reviewId, String experienceId) async {
    state = const AsyncValue.loading();
    try {
      final service = ref.read(reviewsServiceProvider);
      await service.delete(reviewId);
      ref.invalidate(reviewsProvider(experienceId));
      ref.invalidate(userReviewProvider(experienceId));
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }
}

final reviewActionProvider = StateNotifierProvider<ReviewActionNotifier, AsyncValue<void>>((ref) {
  return ReviewActionNotifier(ref);
});
