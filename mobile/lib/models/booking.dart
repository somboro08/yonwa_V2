import 'package:equatable/equatable.dart';
import 'payment_method.dart';

class Booking extends Equatable {
  final String id;
  final String experienceId;
  final String experienceTitle;
  final String? experienceImageUrl;
  final String userId;
  final String fullName;
  final String phone;
  final int participants;
  final DateTime date;
  final int totalFcfa;
  final String status;
  final PaymentMethod? paymentMethod;
  final PaymentStatus? paymentStatus;
  final String? note;
  final String? timeSlotId;
  final String? slotStartTime;
  final String? slotEndTime;
  final String? kkiapayTransactionId;
  final DateTime createdAt;

  const Booking({
    required this.id,
    required this.experienceId,
    required this.experienceTitle,
    this.experienceImageUrl,
    required this.userId,
    required this.fullName,
    required this.phone,
    required this.participants,
    required this.date,
    required this.totalFcfa,
    required this.status,
    this.paymentMethod,
    this.paymentStatus,
    this.note,
    this.timeSlotId,
    this.slotStartTime,
    this.slotEndTime,
    this.kkiapayTransactionId,
    required this.createdAt,
  });

  factory Booking.fromJson(Map<String, dynamic> json) {
    return Booking(
      id: json['id'] as String,
      experienceId: json['experience_id'] as String,
      experienceTitle: json['experience_title'] as String? ?? '',
      experienceImageUrl: json['experience_image_url'] as String?,
      userId: json['user_id'] as String,
      fullName: json['full_name'] as String,
      phone: json['phone'] as String,
      participants: json['participants'] as int? ?? 1,
      date: DateTime.parse(json['date'] as String),
      totalFcfa: json['total_fcfa'] as int,
      status: json['status'] as String? ?? 'en attente',
      paymentMethod: json['payment_method'] != null ? PaymentMethod.values.firstWhere((e) => e.name == json['payment_method'], orElse: () => PaymentMethod.cash) : null,
      paymentStatus: json['payment_status'] != null ? PaymentStatus.values.firstWhere((e) => e.name == (json['payment_status'] == 'success' ? 'completed' : json['payment_status']), orElse: () => PaymentStatus.pending) : null,
      note: json['note'] as String?,
      timeSlotId: json['time_slot_id'] as String?,
      slotStartTime: json['slot_start_time'] as String?,
      slotEndTime: json['slot_end_time'] as String?,
      kkiapayTransactionId: json['kkiapay_transaction_id'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'experience_id': experienceId,
        'experience_title': experienceTitle,
        'experience_image_url': experienceImageUrl,
        'user_id': userId,
        'full_name': fullName,
        'phone': phone,
        'participants': participants,
        'date': date.toIso8601String(),
        'total_fcfa': totalFcfa,
        'status': status,
        'payment_method': paymentMethod?.name,
        'payment_status': paymentStatus?.name,
        'note': note,
        'time_slot_id': timeSlotId,
        'slot_start_time': slotStartTime,
        'slot_end_time': slotEndTime,
        'kkiapay_transaction_id': kkiapayTransactionId,
        'created_at': createdAt.toIso8601String(),
      };

  Booking copyWith({
    String? id,
    String? experienceId,
    String? experienceTitle,
    String? experienceImageUrl,
    String? userId,
    String? fullName,
    String? phone,
    int? participants,
    DateTime? date,
    int? totalFcfa,
    String? status,
    PaymentMethod? paymentMethod,
    PaymentStatus? paymentStatus,
    String? note,
    String? timeSlotId,
    String? slotStartTime,
    String? slotEndTime,
    String? kkiapayTransactionId,
    DateTime? createdAt,
  }) {
    return Booking(
      id: id ?? this.id,
      experienceId: experienceId ?? this.experienceId,
      experienceTitle: experienceTitle ?? this.experienceTitle,
      experienceImageUrl: experienceImageUrl ?? this.experienceImageUrl,
      userId: userId ?? this.userId,
      fullName: fullName ?? this.fullName,
      phone: phone ?? this.phone,
      participants: participants ?? this.participants,
      date: date ?? this.date,
      totalFcfa: totalFcfa ?? this.totalFcfa,
      status: status ?? this.status,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      note: note ?? this.note,
      timeSlotId: timeSlotId ?? this.timeSlotId,
      slotStartTime: slotStartTime ?? this.slotStartTime,
      slotEndTime: slotEndTime ?? this.slotEndTime,
      kkiapayTransactionId: kkiapayTransactionId ?? this.kkiapayTransactionId,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  bool get isPaid => status == 'paid';
  bool get isCancelled => status == 'annulée';
  bool get isCash => paymentMethod == PaymentMethod.cash;

  String get statusLabel => switch (status) {
        'paid' => 'Payée',
        'pending' => 'En attente',
        _ => status,
      };

  @override
  List<Object?> get props => [id, status, totalFcfa, date, paymentMethod, paymentStatus];
}
