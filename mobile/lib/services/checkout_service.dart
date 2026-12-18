import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/ticket.dart';
import 'supabase_client_provider.dart';

/// Une occurrence de créneau dans l'agenda de l'artisan.
class AgendaSlot {
  final String id;
  final DateTime date;
  final String start; // HH:mm
  final String end; // HH:mm
  final String? title;
  final bool booked;

  const AgendaSlot({
    required this.id,
    required this.date,
    required this.start,
    required this.end,
    this.title,
    this.booked = false,
  });

  DateTime get startsAt => DateTime(date.year, date.month, date.day,
      int.parse(start.substring(0, 2)), int.parse(start.substring(3, 5)));

  factory AgendaSlot.fromJson(Map<String, dynamic> json) => AgendaSlot(
        id: json['id'] as String,
        date: DateTime.parse(json['slot_date'] as String),
        start: (json['start_time'] as String).substring(0, 5),
        end: (json['end_time'] as String).substring(0, 5),
        title: json['title'] as String?,
        booked: json['is_booked'] as bool? ?? false,
      );
}

class CheckoutOrder {
  final String experienceId;
  final int quantity;
  final DateTime date;
  final String? timeSlotId;
  final String fullName;
  final String phone;
  final String email;
  final String paymentMethod; // mobile_money | cash
  final String? couponCode;

  /// Identifie la tentative : un renvoi ne crée pas une seconde réservation.
  final String requestId;

  const CheckoutOrder({
    required this.experienceId,
    required this.quantity,
    required this.date,
    this.timeSlotId,
    required this.fullName,
    required this.phone,
    required this.email,
    required this.paymentMethod,
    this.couponCode,
    required this.requestId,
  });

  Map<String, dynamic> toJson() => {
        'experience_id': experienceId,
        'quantity': quantity,
        'date': date.toIso8601String().split('T').first,
        'time_slot_id': timeSlotId,
        'full_name': fullName,
        'phone': phone,
        'email': email,
        'payment_method': paymentMethod,
        'coupon_code': couponCode,
        'request_id': requestId,
      };
}

class CheckoutResult {
  final String bookingId;
  final int amount;
  final List<Ticket> tickets;
  final String email;
  final bool emailSent;

  const CheckoutResult({
    required this.bookingId,
    required this.amount,
    required this.tickets,
    required this.email,
    required this.emailSent,
  });
}

class CheckoutException implements Exception {
  final String message;
  const CheckoutException(this.message);
  @override
  String toString() => message;
}

abstract class CheckoutApi {
  /// L'artisan a-t-il au moins un créneau à venir pour cette expérience ?
  Future<bool> hasAgenda(String artisanId, String experienceId);
  Future<List<AgendaSlot>> week(String artisanId, String experienceId, DateTime monday);
  Future<int> quote(CheckoutOrder order);
  Future<CheckoutResult> checkout(CheckoutOrder order);
  Future<CheckoutResult> payBooking(String bookingId);
}

class SupabaseCheckoutApi implements CheckoutApi {
  final SupabaseClient? _client;
  SupabaseCheckoutApi(this._client);

  SupabaseClient get _db =>
      _client ?? (throw const CheckoutException('Service non disponible.'));

  static String _day(DateTime date) => date.toIso8601String().split('T').first;

  @override
  Future<bool> hasAgenda(String artisanId, String experienceId) async {
    if (artisanId.isEmpty) return false;
    final rows = await _db
        .from('time_slots')
        .select('experience_id, recurrence, slot_date, valid_until')
        .eq('artisan_id', artisanId)
        .eq('is_active', true);
    final today = _day(DateTime.now());
    return rows.any((row) {
      final experience = row['experience_id'] as String?;
      final until = row['valid_until'] as String?;
      final once = (row['recurrence'] ?? 'once') == 'once';
      return (experience == null || experience == experienceId) &&
          (!once || (row['slot_date'] as String? ?? '').compareTo(today) >= 0) &&
          (until == null || until.compareTo(today) >= 0);
    });
  }

  @override
  Future<List<AgendaSlot>> week(String artisanId, String experienceId, DateTime monday) async {
    final rows = await _db.rpc('get_slot_agenda', params: {
      'p_artisan_id': artisanId,
      'p_start_date': _day(monday),
      'p_days': 7,
      'p_experience_id': experienceId,
    });
    return (rows as List<dynamic>)
        .map((row) => AgendaSlot.fromJson(row as Map<String, dynamic>))
        .toList();
  }

  Future<Map<String, dynamic>> _invoke(Map<String, dynamic> body) async {
    try {
      final response = await _db.functions.invoke('checkout_ticket', body: body);
      final data = Map<String, dynamic>.from(response.data as Map);
      final bookingId = data['booking_id'];
      if (body['quote_only'] != true &&
          body['booking_id'] == null &&
          bookingId is String &&
          bookingId.isNotEmpty) {
        for (final eventType in const ['booking', 'booking_confirmation']) {
          try {
            await _db.functions.invoke(
              'dispatch-push',
              body: {'event_type': eventType, 'booking_id': bookingId},
            );
          } catch (_) {
            // La réservation reste acquise même si une notification échoue.
          }
        }
      }
      return data;
    } on FunctionException catch (error) {
      final details = error.details;
      if (details is Map && details['error'] != null) {
        throw CheckoutException(details['error'].toString());
      }
      throw CheckoutException(error.status == 404
          ? 'Le service de paiement n’est pas encore déployé.'
          : 'Le serveur n’a pas répondu correctement (${error.status}).');
    }
  }

  @override
  Future<int> quote(CheckoutOrder order) async {
    final data = await _invoke({...order.toJson(), 'quote_only': true});
    return (data['amount'] as num).toInt();
  }

  CheckoutResult _result(Map<String, dynamic> data) => CheckoutResult(
        bookingId: data['booking_id'] as String,
        amount: (data['amount'] as num).toInt(),
        tickets: (data['tickets'] as List<dynamic>)
            .map((row) => Ticket.fromJson(Map<String, dynamic>.from(row as Map)))
            .toList(),
        email: data['email'] as String? ?? '',
        emailSent: data['email_sent'] as bool? ?? false,
      );

  /// Ajoute le titre et la date aux tickets renvoyés par la fonction.
  Future<CheckoutResult> _withDetails(CheckoutResult result) async {
    if (result.tickets.isEmpty) return result;
    try {
      final rows = await _db
          .from('tickets')
          .select('*, bookings(experience_title, date, time_slot_id), experiences(title, city)')
          .eq('booking_id', result.bookingId)
          .order('ticket_code');
      return CheckoutResult(
        bookingId: result.bookingId,
        amount: result.amount,
        tickets: rows.map(Ticket.fromJson).toList(),
        email: result.email,
        emailSent: result.emailSent,
      );
    } catch (_) {
      return result; // Le paiement est acquis : on affiche au moins les codes.
    }
  }

  @override
  Future<CheckoutResult> checkout(CheckoutOrder order) async =>
      _withDetails(_result(await _invoke(order.toJson())));

  @override
  Future<CheckoutResult> payBooking(String bookingId) async =>
      _withDetails(_result(await _invoke({'booking_id': bookingId})));
}

final checkoutApiProvider = Provider<CheckoutApi>(
    (ref) => SupabaseCheckoutApi(ref.watch(supabaseClientProvider)));
