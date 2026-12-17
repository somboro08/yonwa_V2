class Ticket {
  final String id;
  final String bookingId;
  final String experienceId;
  final String purchaserUserId;
  final String ticketCode;
  final String qrToken;
  final String status;
  final String ticketType;

  /// Détails joints (réservation et expérience), absents dans certaines requêtes.
  final String? experienceTitle;
  final String? experienceCity;
  final DateTime? experienceDate;
  final bool hasSlot;

  Ticket({
    required this.id,
    required this.bookingId,
    required this.experienceId,
    required this.purchaserUserId,
    required this.ticketCode,
    required this.qrToken,
    required this.status,
    required this.ticketType,
    this.experienceTitle,
    this.experienceCity,
    this.experienceDate,
    this.hasSlot = false,
  });

  factory Ticket.fromJson(Map<String, dynamic> json) {
    final booking = json['bookings'] as Map<String, dynamic>?;
    final experience = json['experiences'] as Map<String, dynamic>?;
    return Ticket(
      experienceTitle: experience?['title'] as String? ??
          booking?['experience_title'] as String?,
      experienceCity: experience?['city'] as String?,
      experienceDate: DateTime.tryParse(booking?['date'] as String? ?? ''),
      hasSlot: booking?['time_slot_id'] != null,
      id: json['id'] as String,
      bookingId: json['booking_id'] as String,
      experienceId: json['experience_id'] as String,
      purchaserUserId: json['purchaser_user_id'] as String,
      ticketCode: json['ticket_code'] as String,
      qrToken: json['qr_token'] as String,
      status: json['status'] as String,
      ticketType: json['ticket_type'] as String,
    );
  }
}
