import 'package:supabase_flutter/supabase_flutter.dart';

class CarouselSlide {
  final String id;
  final String imageUrl;
  final String title;
  final String subtitle;
  final String tag;
  final int sortOrder;
  final bool isActive;

  const CarouselSlide({
    required this.id,
    required this.imageUrl,
    required this.title,
    required this.subtitle,
    required this.tag,
    required this.sortOrder,
    required this.isActive,
  });

  factory CarouselSlide.fromJson(Map<String, dynamic> json) {
    return CarouselSlide(
      id: json['id'] as String,
      imageUrl: json['image_url'] as String? ?? '',
      title: json['title'] as String? ?? '',
      subtitle: json['subtitle'] as String? ?? '',
      tag: json['tag'] as String? ?? '',
      sortOrder: (json['sort_order'] as num?)?.toInt() ?? 0,
      isActive: json['is_active'] as bool? ?? true,
    );
  }
}

class CarouselService {
  final SupabaseClient? _client;

  CarouselService(this._client);

  bool get _ready => _client != null;

  Future<List<CarouselSlide>> fetchActive() async {
    if (!_ready) return [];
    final response = await _client!
        .from('carousel_slides')
        .select()
        .eq('is_active', true)
        .order('sort_order', ascending: true);
    return (response as List<dynamic>)
        .map((e) => CarouselSlide.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}
