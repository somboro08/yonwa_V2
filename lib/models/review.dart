import 'package:equatable/equatable.dart';

class Review extends Equatable {
  final String id;
  final String experienceId;
  final String userId;
  final String userName;
  final String? userAvatarUrl;
  final int rating;
  final String? comment;
  final DateTime createdAt;

  const Review({
    required this.id,
    required this.experienceId,
    required this.userId,
    required this.userName,
    this.userAvatarUrl,
    required this.rating,
    this.comment,
    required this.createdAt,
  });

  /// Depuis un join Supabase : reviews + profiles
  factory Review.fromJson(Map<String, dynamic> json) {
    final profile = json['profiles'] as Map<String, dynamic>?;
    return Review(
      id: json['id'] as String,
      experienceId: json['experience_id'] as String,
      userId: json['user_id'] as String,
      userName: profile?['display_name'] as String? ?? 'Anonyme',
      userAvatarUrl: profile?['avatar_url'] as String?,
      rating: (json['rating'] as num).toInt(),
      comment: json['comment'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  /// Pour l'insertion — pas de join, juste les champs de la table reviews
  Map<String, dynamic> toInsertJson() => {
    'experience_id': experienceId,
    'user_id': userId,
    'rating': rating,
    'comment': comment,
  };

  @override
  List<Object?> get props => [id, experienceId, userId, rating];
}
