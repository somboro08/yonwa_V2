import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _carouselCacheKey = 'yonwa.carousel.v1';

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

  Map<String, dynamic> toJson() => {
        'id': id,
        'image_url': imageUrl,
        'title': title,
        'subtitle': subtitle,
        'tag': tag,
        'sort_order': sortOrder,
        'is_active': isActive,
      };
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
    final slides = (response as List<dynamic>)
        .map((e) => CarouselSlide.fromJson(e as Map<String, dynamic>))
        .toList();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
          _carouselCacheKey,
          jsonEncode({
            'version': 1,
            'saved_at': DateTime.now().toUtc().toIso8601String(),
            'items': slides.take(20).map((slide) => slide.toJson()).toList(),
          }));
    } catch (_) {}
    return slides;
  }

  Future<List<CarouselSlide>?> readCachedActive() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_carouselCacheKey);
      if (raw == null) return null;
      final envelope = jsonDecode(raw) as Map<String, dynamic>;
      if (envelope['version'] != 1) return null;
      final savedAt = DateTime.tryParse(envelope['saved_at'] as String? ?? '');
      if (savedAt == null ||
          DateTime.now().toUtc().difference(savedAt.toUtc()) >
              const Duration(days: 30)) {
        return null;
      }
      return (envelope['items'] as List<dynamic>)
          .map((row) => CarouselSlide.fromJson(row as Map<String, dynamic>))
          .toList(growable: false);
    } catch (_) {
      return null;
    }
  }
}
