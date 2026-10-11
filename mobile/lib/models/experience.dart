import 'package:equatable/equatable.dart';

class Experience extends Equatable {
  final String id;
  final String title;
  final String tagline;
  final String description;
  final String city;
  final String category;
  final String guideName;
  final String guideId;
  final List<String> images;
  final List<String> videos;
  final double rating;
  final int reviewCount;
  final int bookingsCount;
  final String duration;
  final String groupSize;
  final int priceFcfa;
  final double latitude;
  final double longitude;
  final bool isActive;
  final DateTime? createdAt;

  const Experience({
    required this.id,
    required this.title,
    required this.tagline,
    required this.description,
    required this.city,
    required this.category,
    required this.guideName,
    required this.guideId,
    required this.images,
    this.videos = const [],
    required this.rating,
    this.reviewCount = 0,
    this.bookingsCount = 0,
    required this.duration,
    required this.groupSize,
    required this.priceFcfa,
    required this.latitude,
    required this.longitude,
    this.isActive = true,
    this.createdAt,
  });

  factory Experience.fromJson(Map<String, dynamic> json) {
    return Experience(
      id: json['id'] as String,
      title: json['title'] as String,
      tagline: json['tagline'] as String? ?? '',
      description: json['description'] as String? ?? '',
      city: json['city'] as String,
      category: json['category'] as String,
      guideName: json['guide_name'] as String? ?? '',
      guideId: json['guide_id'] as String? ?? '',
      images: (json['images'] as List<dynamic>? ?? [])
          .map((e) => e as String)
          .toList(),
      videos: (json['videos'] as List<dynamic>? ?? [])
          .map((e) => e as String)
          .toList(),
      rating: (json['rating'] as num?)?.toDouble() ?? 0.0,
      reviewCount: (json['review_count'] as num?)?.toInt() ?? 0,
      bookingsCount: (json['bookings_count'] as num?)?.toInt() ?? 0,
      duration: json['duration'] as String? ?? '',
      groupSize: json['group_size'] as String? ?? '',
      priceFcfa: (json['price_fcfa'] as num?)?.toInt() ?? 0,
      latitude: (json['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 0.0,
      isActive: json['is_active'] as bool? ?? true,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'tagline': tagline,
      'description': description,
      'city': city,
      'category': category,
      'guide_name': guideName,
      'guide_id': guideId,
      'images': images,
      'videos': videos,
      'duration': duration,
      'group_size': groupSize,
      'price_fcfa': priceFcfa,
      'latitude': latitude,
      'longitude': longitude,
      'is_active': isActive,
      'rating': rating,
      'review_count': reviewCount,
      'bookings_count': bookingsCount,
      if (createdAt != null) 'created_at': createdAt!.toIso8601String(),
    };
  }

  /// Pour insertion — sans l'id (généré par Supabase)
  /// On exclut rating et review_count (gérés par trigger DB)
  Map<String, dynamic> toInsertJson() {
    return {
      'title': title,
      'tagline': tagline,
      'description': description,
      'city': city,
      'category': category,
      'guide_name': guideName,
      'guide_id': guideId,
      'images': images,
      'videos': videos,
      'duration': duration,
      'group_size': groupSize,
      'price_fcfa': priceFcfa,
      'latitude': latitude,
      'longitude': longitude,
    };
  }

  Experience copyWith({
    String? title,
    String? tagline,
    String? description,
    String? city,
    String? category,
    String? guideName,
    List<String>? images,
    List<String>? videos,
    String? duration,
    String? groupSize,
    int? priceFcfa,
    double? latitude,
    double? longitude,
    bool? isActive,
  }) {
    return Experience(
      id: id,
      title: title ?? this.title,
      tagline: tagline ?? this.tagline,
      description: description ?? this.description,
      city: city ?? this.city,
      category: category ?? this.category,
      guideName: guideName ?? this.guideName,
      guideId: guideId,
      images: images ?? this.images,
      videos: videos ?? this.videos,
      rating: rating,
      reviewCount: reviewCount,
      bookingsCount: bookingsCount,
      duration: duration ?? this.duration,
      groupSize: groupSize ?? this.groupSize,
      priceFcfa: priceFcfa ?? this.priceFcfa,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt,
    );
  }

  @override
  List<Object?> get props => [id, title, city, category];
}
