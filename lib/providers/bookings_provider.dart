import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/booking.dart';
import '../models/experience.dart';
import '../models/payment_method.dart';
import '../services/bookings_service.dart';
import '../services/supabase_client_provider.dart';
import 'auth_provider.dart';

final bookingsServiceProvider = Provider((ref) {
  final client = ref.watch(supabaseClientProvider);
  return BookingsService(client);
});

class BookingsNotifier extends StateNotifier<AsyncValue<List<Booking>>> {
  final Ref ref;

  BookingsNotifier(this.ref) : super(const AsyncValue.loading()) {
    fetchBookings();
  }

  BookingsService get _service => ref.read(bookingsServiceProvider);

  Future<void> fetchBookings() async {
    final userId = ref.read(authProvider).user?.id;
    if (userId == null) {
      state = const AsyncValue.data([]);
      return;
    }
    state = const AsyncValue.loading();
    try {
      final list = await _service.fetchByUser(userId);
      state = AsyncValue.data(list);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  /// Créer une réservation — refresh automatique après
  Future<Booking> createBooking({
    required Experience experience,
    required String fullName,
    required String phone,
    required int participants,
    required DateTime date,
    PaymentMethod? paymentMethod,
    String? note,
    String? timeSlotId,
    String? slotStartTime,
    String? slotEndTime,
  }) async {
    final userId = ref.read(authProvider).user?.id;
    if (userId == null) throw Exception('Connecte-toi pour finaliser ta réservation.');

    final booking = Booking(
      id: '', // sera généré par Supabase
      experienceId: experience.id,
      experienceTitle: experience.title,
      experienceImageUrl: experience.images.isNotEmpty ? experience.images.first : null,
      userId: userId,
      fullName: fullName,
      phone: phone,
      participants: participants,
      date: date,
      totalFcfa: experience.priceFcfa * participants,
      status: 'en attente',
      paymentMethod: paymentMethod,
      paymentStatus: PaymentStatus.pending,
      note: note,
      timeSlotId: timeSlotId,
      slotStartTime: slotStartTime,
      slotEndTime: slotEndTime,
      createdAt: DateTime.now(),
    );

    try {
      final created = await _service.create(booking);
      // Refresh la liste
      state = AsyncValue.data([created, ...(state.value ?? [])]);
      return created;
    } catch (e, st) {
      print("Erreur réservation: $e\\n$st");
      throw Exception("La réservation n'a pas pu être enregistrée. Vérifie ta connexion et réessaie.");
    }
  }

  /// Annuler une réservation — refresh automatique
  Future<void> cancelBooking(String bookingId) async {
    try {
      final cancelled = await _service.cancel(bookingId);
      final current = state.value ?? [];
      state = AsyncValue.data(
        current.map((b) => b.id == bookingId ? cancelled : b).toList(),
      );
    } catch (e) {
      throw Exception("Impossible d'annuler cette réservation.");
    }
  }
}

final bookingsProvider = StateNotifierProvider<BookingsNotifier, AsyncValue<List<Booking>>>((ref) {
  return BookingsNotifier(ref);
});

/// Réservations reçues par un artisan sur ses expériences
final artisanBookingsProvider = FutureProvider<List<Booking>>((ref) async {
  final artisanId = ref.watch(authProvider).user?.id;
  if (artisanId == null) return [];
  final service = ref.watch(bookingsServiceProvider);
  return service.fetchByArtisan(artisanId);
});
