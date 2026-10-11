import 'package:equatable/equatable.dart';

class Conversation extends Equatable {
  final String id;
  final String? bookingId;
  final String experienceId;
  final String experienceTitle;
  final String participantOneId;
  final String participantTwoId;
  final String? participantOneName;
  final String? participantOneAvatar;
  final String? participantTwoName;
  final String? participantTwoAvatar;
  final String? lastMessage;
  final DateTime? lastMessageAt;
  final DateTime createdAt;

  const Conversation({
    required this.id,
    required this.bookingId,
    required this.experienceId,
    required this.experienceTitle,
    required this.participantOneId,
    required this.participantTwoId,
    this.participantOneName,
    this.participantOneAvatar,
    this.participantTwoName,
    this.participantTwoAvatar,
    this.lastMessage,
    this.lastMessageAt,
    required this.createdAt,
  });

  factory Conversation.fromJson(Map<String, dynamic> json) {
    return Conversation(
      id: json['id'] as String,
      bookingId: json['booking_id'] as String?,
      experienceId: json['experience_id'] as String,
      experienceTitle: json['experience_title'] as String? ?? '',
      participantOneId: json['participant_one'] as String,
      participantTwoId: json['participant_two'] as String,
      participantOneName: json['participant_one_name'] as String?,
      participantOneAvatar: json['participant_one_avatar'] as String?,
      participantTwoName: json['participant_two_name'] as String?,
      participantTwoAvatar: json['participant_two_avatar'] as String?,
      lastMessage: json['last_message'] as String?,
      lastMessageAt: json['last_message_at'] != null
          ? DateTime.parse(json['last_message_at'] as String)
          : null,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'booking_id': bookingId,
        'experience_id': experienceId,
        'experience_title': experienceTitle,
        'participant_one': participantOneId,
        'participant_two': participantTwoId,
        'participant_one_name': participantOneName,
        'participant_one_avatar': participantOneAvatar,
        'participant_two_name': participantTwoName,
        'participant_two_avatar': participantTwoAvatar,
        'last_message': lastMessage,
        'last_message_at': lastMessageAt?.toIso8601String(),
        'created_at': createdAt.toIso8601String(),
      };

  @override
  List<Object?> get props => [id, bookingId, lastMessage, lastMessageAt];
}
