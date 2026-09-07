class Ticket {
  final String id;
  final String bookingId;
  final String experienceId;
  final String purchaserUserId;
  final String ticketCode;
  final String qrToken;
  final String status;
  final String ticketType;

  Ticket({
    required this.id,
    required this.bookingId,
    required this.experienceId,
    required this.purchaserUserId,
    required this.ticketCode,
    required this.qrToken,
    required this.status,
    required this.ticketType,
  });

  factory Ticket.fromJson(Map<String, dynamic> json) {
    return Ticket(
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
