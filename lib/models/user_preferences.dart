import 'package:equatable/equatable.dart';

/// Préférences collectées lors de l'onboarding (bottom sheet).
/// Jamais un filtre bloquant — juste une suggestion de départ.
class UserPreferences extends Equatable {
  final List<String> interests;
  final String? preferredCity;
  final bool onboardingCompleted;

  const UserPreferences({this.interests = const [], this.preferredCity, this.onboardingCompleted = false});

  UserPreferences copyWith({List<String>? interests, String? preferredCity, bool? onboardingCompleted}) {
    return UserPreferences(
      interests: interests ?? this.interests,
      preferredCity: preferredCity ?? this.preferredCity,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
    );
  }

  Map<String, dynamic> toJson() => {
        'interests': interests,
        'preferred_city': preferredCity,
        'onboarding_completed': onboardingCompleted,
      };

  factory UserPreferences.fromJson(Map<String, dynamic> json) {
    return UserPreferences(
      interests: (json['interests'] as List<dynamic>? ?? []).map((e) => e as String).toList(),
      preferredCity: json['preferred_city'] as String?,
      onboardingCompleted: json['onboarding_completed'] as bool? ?? false,
    );
  }

  @override
  List<Object?> get props => [interests, preferredCity, onboardingCompleted];
}
