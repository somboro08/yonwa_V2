import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/ticket.dart';
import '../models/scratch_card.dart';

/// Service pour les tickets individuels et les cartes à gratter.
class TicketsService {
  final SupabaseClient? _client;

  TicketsService(this._client);

  bool get _ready => _client != null;

  static const _withDetails =
      '*, bookings(experience_title, date, time_slot_id), experiences(title, city)';

  /// ── 1. Récupérer les tickets de l'utilisateur connecté ──────────────────
  Future<List<Ticket>> fetchMyTickets() async {
    final userId = _client?.auth.currentUser?.id;
    if (userId == null) return [];
    // Le filtre est nécessaire : un artisan peut aussi lire les tickets de ses
    // clients, qui ne doivent pas apparaître dans « Mes Tickets ».
    final response = await _client!
        .from('tickets')
        .select(_withDetails)
        .eq('purchaser_user_id', userId)
        .order('created_at', ascending: false);
    return (response as List<dynamic>)
        .map((e) => Ticket.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// ── 2. Récupérer les tickets d'un booking précis ────────────────────────
  Future<List<Ticket>> fetchTicketsForBooking(String bookingId) async {
    if (!_ready) return [];
    final response = await _client!
        .from('tickets')
        .select(_withDetails)
        .eq('booking_id', bookingId)
        .order('created_at', ascending: true);
    return (response as List<dynamic>)
        .map((e) => Ticket.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// ── 3. Initialiser un paiement côté serveur ─────────────────────────────
  /// Retourne {booking_id, amount} calculés par le serveur.
  Future<Map<String, dynamic>> initPayment({
    required String experienceId,
    required int quantity,
    required String date,
    required String fullName,
    required String phone,
    required String paymentMethod,
    bool quoteOnly = false,
    String? couponCode,
    String? timeSlotId,
    String? note,
  }) async {
    if (!_ready) throw Exception('Supabase non disponible.');
    final response = await _client!.functions.invoke('init_payment', body: {
      'experience_id': experienceId,
      'quantity': quantity,
      'date': date,
      'full_name': fullName,
      'phone': phone,
      'payment_method': paymentMethod,
      if (quoteOnly) 'quote_only': true,
      if (couponCode != null) 'coupon_code': couponCode,
      if (timeSlotId != null) 'time_slot_id': timeSlotId,
      if (note != null) 'note': note,
    });
    if (response.data == null) throw Exception('Erreur initialisation paiement');
    final data = response.data as Map<String, dynamic>;
    if (data.containsKey('error')) throw Exception(data['error']);
    return data;
  }

  /// ── 4. Vérifier & confirmer la transaction Kkiapay côté serveur ─────────
  Future<void> verifyPayment({
    required String transactionId,
    required String bookingId,
  }) async {
    if (!_ready) throw Exception('Supabase non disponible.');
    final response = await _client!.functions.invoke('verify_payment', body: {
      'transaction_id': transactionId,
      'booking_id': bookingId,
    });
    final data = response.data as Map<String, dynamic>?;
    if (data == null || data.containsKey('error')) {
      throw Exception(data?['error'] ?? 'Erreur de vérification du paiement');
    }
  }

  /// ── 5. Valider un ticket (artisan/admin) ────────────────────────────────
  Future<void> validateTicket({String? qrToken, String? ticketCode}) async {
    if (!_ready) throw Exception('Supabase non disponible.');
    final response = await _client!.functions.invoke('validate_ticket', body: {
      if (qrToken != null) 'qr_token': qrToken,
      if (ticketCode != null) 'ticket_code': ticketCode,
    });
    final data = response.data as Map<String, dynamic>?;
    if (data == null || data.containsKey('error')) {
      throw Exception(data?['error'] ?? 'Erreur de validation du ticket');
    }
  }

  /// ── 6. Cartes à gratter ──────────────────────────────────────────────────
  Future<List<ScratchCard>> fetchMyScratchCards() async {
    if (!_ready) return [];
    final response = await _client!
        .from('scratch_cards')
        .select()
        .order('created_at', ascending: false);
    return (response as List<dynamic>)
        .map((e) => ScratchCard.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<ScratchCard> revealScratchCard(String cardId) async {
    if (!_ready) throw Exception('Supabase non disponible.');
    final response = await _client!.functions.invoke('reveal_scratch_card', body: {
      'card_id': cardId,
    });
    final data = response.data as Map<String, dynamic>?;
    if (data == null || data.containsKey('error')) {
      throw Exception(data?['error'] ?? 'Erreur lors de la révélation');
    }
    return ScratchCard.fromJson(data['reward'] as Map<String, dynamic>);
  }
}
