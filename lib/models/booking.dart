import 'package:equatable/equatable.dart';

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
  final String status; // confirmée | en attente | annulée
  final String? note;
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
    this.note,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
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
    'note': note,
  };

  factory Booking.fromJson(Map<String, dynamic> json) {
    return Booking(
      id: json['id'] as String,
      experienceId: json['experience_id'] as String,
      experienceTitle: json['experience_title'] as String? ?? '',
      experienceImageUrl: json['experience_image_url'] as String?,
      userId: json['user_id'] as String,
      fullName: json['full_name'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      participants: (json['participants'] as num?)?.toInt() ?? 1,
      date: DateTime.parse(json['date'] as String),
      totalFcfa: (json['total_fcfa'] as num?)?.toInt() ?? 0,
      status: json['status'] as String? ?? 'en attente',
      note: json['note'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  Booking copyWith({String? status, String? note}) {
    return Booking(
      id: id,
      experienceId: experienceId,
      experienceTitle: experienceTitle,
      experienceImageUrl: experienceImageUrl,
      userId: userId,
      fullName: fullName,
      phone: phone,
      participants: participants,
      date: date,
      totalFcfa: totalFcfa,
      status: status ?? this.status,
      note: note ?? this.note,
      createdAt: createdAt,
    );
  }

  @override
  List<Object?> get props => [id, experienceId, status];
}
