import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/booking.dart';

/// Service des réservations via Supabase.
class BookingsService {
  final SupabaseClient? _client;

  BookingsService(this._client);

  bool get _ready => _client != null;

  /// Historique des réservations de l'utilisateur
  Future<List<Booking>> fetchByUser(String userId) async {
    if (!_ready) return [];
    final response = await _client!
        .from('bookings')
        .select()
        .eq('user_id', userId)
        .order('created_at', ascending: false);
    return (response as List<dynamic>)
        .map((e) => Booking.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Réservations sur les expériences d'un artisan
  Future<List<Booking>> fetchByArtisan(String artisanId) async {
    if (!_ready) return [];
    // On passe par les expériences de l'artisan
    final expResponse = await _client!
        .from('experiences')
        .select('id')
        .eq('guide_id', artisanId);
    final expIds = (expResponse as List<dynamic>).map((e) => e['id'] as String).toList();
    if (expIds.isEmpty) return [];

    final response = await _client
        .from('bookings')
        .select()
        .inFilter('experience_id', expIds)
        .order('created_at', ascending: false);
    return (response as List<dynamic>)
        .map((e) => Booking.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Créer une réservation (via RPC security definer)
  Future<Booking> create(Booking booking) async {
    if (!_ready) throw Exception("Supabase non disponible. Vérifie ta connexion.");
    final response = await _client!.rpc('create_booking', params: {
      'p_experience_id': booking.experienceId,
      'p_experience_title': booking.experienceTitle,
      'p_experience_image_url': booking.experienceImageUrl,
      'p_user_id': booking.userId,
      'p_full_name': booking.fullName,
      'p_phone': booking.phone,
      'p_participants': booking.participants,
      'p_date': booking.date.toIso8601String(),
      'p_total_fcfa': booking.totalFcfa,
      'p_status': booking.status,
      'p_payment_method': booking.paymentMethod?.name,
      'p_payment_status': booking.paymentStatus?.name,
      'p_note': booking.note,
      'p_time_slot_id': booking.timeSlotId,
    });
    return Booking.fromJson(response);
  }

  /// Annuler une réservation (status → 'annulée')
  Future<Booking> cancel(String bookingId) async {
    if (!_ready) throw Exception("Supabase non disponible.");
    final response = await _client!
        .from('bookings')
        .update({'status': 'annulée'})
        .eq('id', bookingId)
        .select()
        .single();
    return Booking.fromJson(response);
  }

  /// Détails d'une réservation
  Future<Booking?> fetchById(String bookingId) async {
    if (!_ready) return null;
    final response = await _client!
        .from('bookings')
        .select()
        .eq('id', bookingId)
        .maybeSingle();
    if (response == null) return null;
    return Booking.fromJson(response);
  }
}
