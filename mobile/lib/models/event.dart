import 'package:equatable/equatable.dart';

class Event extends Equatable {
  final String id;
  final String title;
  final String? subtitle;
  final String? description;
  final String? explanation;
  final String? posterUrl;
  final DateTime? eventDate;
  final bool isActive;
  final DateTime createdAt;

  const Event({
    required this.id,
    required this.title,
    this.subtitle,
    this.description,
    this.explanation,
    this.posterUrl,
    this.eventDate,
    this.isActive = true,
    required this.createdAt,
  });

  factory Event.fromJson(Map<String, dynamic> json) {
    return Event(
      id: json['id'] as String,
      title: json['title'] as String? ?? '',
      subtitle: json['subtitle'] as String?,
      description: json['description'] as String?,
      explanation: json['explanation'] as String?,
      posterUrl: json['poster_url'] as String?,
      eventDate: json['event_date'] != null
          ? DateTime.tryParse(json['event_date'] as String)
          : null,
      isActive: json['is_active'] as bool? ?? true,
      createdAt: DateTime.parse(
          json['created_at'] as String? ?? DateTime.now().toIso8601String()),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'subtitle': subtitle,
        'description': description,
        'explanation': explanation,
        'poster_url': posterUrl,
        'event_date': eventDate?.toIso8601String(),
        'is_active': isActive,
        'created_at': createdAt.toIso8601String(),
      };

  Map<String, dynamic> toInsertJson() => {
        'title': title,
        'subtitle': subtitle,
        'description': description,
        'explanation': explanation,
        'poster_url': posterUrl,
        'event_date': eventDate?.toIso8601String(),
        'is_active': isActive,
      };

  Event copyWith({
    String? title,
    String? subtitle,
    String? description,
    String? explanation,
    String? posterUrl,
    DateTime? eventDate,
    bool? isActive,
  }) {
    return Event(
      id: id,
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
      description: description ?? this.description,
      explanation: explanation ?? this.explanation,
      posterUrl: posterUrl ?? this.posterUrl,
      eventDate: eventDate ?? this.eventDate,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt,
    );
  }

  @override
  List<Object?> get props => [id, title, isActive];
}
