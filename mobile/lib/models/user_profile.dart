import 'package:equatable/equatable.dart';

class UserProfile extends Equatable {
  final String id;
  final String displayName;
  final String? email;
  final String? avatarUrl;
  final String? phone;
  final String? bio;
  final bool isArtisan;
  final bool isAdmin;
  final DateTime createdAt;

  const UserProfile({
    required this.id,
    required this.displayName,
    this.email,
    this.avatarUrl,
    this.phone,
    this.bio,
    this.isArtisan = false,
    this.isAdmin = false,
    required this.createdAt,
  });

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: json['id'] as String,
      displayName: json['display_name'] as String? ?? '',
      email: json['email'] as String?,
      avatarUrl: json['avatar_url'] as String?,
      phone: json['phone'] as String?,
      bio: json['bio'] as String?,
      isArtisan: json['is_artisan'] as bool? ?? false,
      isAdmin: json['is_admin'] as bool? ?? false,
      createdAt: DateTime.parse(
          json['created_at'] as String? ?? DateTime.now().toIso8601String()),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'display_name': displayName,
        'email': email,
        'avatar_url': avatarUrl,
        'phone': phone,
        'bio': bio,
        'is_artisan': isArtisan,
        'is_admin': isAdmin,
        'created_at': createdAt.toIso8601String(),
      };

  /// Seulement les champs modifiables (pas l'id ni le created_at)
  Map<String, dynamic> toUpdateJson() => {
        'display_name': displayName,
        'avatar_url': avatarUrl,
        'phone': phone,
        'bio': bio,
      };

  UserProfile copyWith({
    String? displayName,
    String? email,
    String? avatarUrl,
    String? phone,
    String? bio,
    bool? isArtisan,
    bool? isAdmin,
  }) {
    return UserProfile(
      id: id,
      displayName: displayName ?? this.displayName,
      email: email ?? this.email,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      phone: phone ?? this.phone,
      bio: bio ?? this.bio,
      isArtisan: isArtisan ?? this.isArtisan,
      isAdmin: isAdmin ?? this.isAdmin,
      createdAt: createdAt,
    );
  }

  @override
  List<Object?> get props => [id, displayName, isArtisan, isAdmin];
}
