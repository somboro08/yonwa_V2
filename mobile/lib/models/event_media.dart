import 'package:equatable/equatable.dart';

class EventMedia extends Equatable {
  final String id;
  final String eventId;
  final String mediaUrl;
  final String mediaType; // 'image' or 'video'
  final String? title;
  final int? year;
  final int orderIndex;
  final DateTime createdAt;

  const EventMedia({
    required this.id,
    required this.eventId,
    required this.mediaUrl,
    this.mediaType = 'image',
    this.title,
    this.year,
    this.orderIndex = 0,
    required this.createdAt,
  });

  bool get isImage => mediaType == 'image';
  bool get isVideo => mediaType == 'video';

  factory EventMedia.fromJson(Map<String, dynamic> json) {
    return EventMedia(
      id: json['id'] as String,
      eventId: json['event_id'] as String,
      mediaUrl: json['media_url'] as String,
      mediaType: json['media_type'] as String? ?? 'image',
      title: json['title'] as String?,
      year: json['year'] as int?,
      orderIndex: json['order_index'] as int? ?? 0,
      createdAt: DateTime.parse(json['created_at'] as String? ?? DateTime.now().toIso8601String()),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'event_id': eventId,
    'media_url': mediaUrl,
    'media_type': mediaType,
    'title': title,
    'year': year,
    'order_index': orderIndex,
  };

  Map<String, dynamic> toInsertJson() => {
    'event_id': eventId,
    'media_url': mediaUrl,
    'media_type': mediaType,
    'title': title,
    'year': year,
    'order_index': orderIndex,
  };

  EventMedia copyWith({
    String? mediaUrl,
    String? mediaType,
    String? title,
    int? year,
    int? orderIndex,
  }) {
    return EventMedia(
      id: id,
      eventId: eventId,
      mediaUrl: mediaUrl ?? this.mediaUrl,
      mediaType: mediaType ?? this.mediaType,
      title: title ?? this.title,
      year: year ?? this.year,
      orderIndex: orderIndex ?? this.orderIndex,
      createdAt: createdAt,
    );
  }

  @override
  List<Object?> get props => [id, eventId, mediaType, year];
}
