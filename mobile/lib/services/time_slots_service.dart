import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/time_slot.dart';

class TimeSlotsService {
  final SupabaseClient? _client;
  TimeSlotsService(this._client);

  bool get _ready => _client != null;

  /// Tous les créneaux d'un artisan
  Future<List<TimeSlot>> fetchByArtisan(String artisanId) async {
    if (!_ready) return [];
    final response = await _client!
        .from('time_slots')
        .select()
        .eq('artisan_id', artisanId)
        .order('slot_date', ascending: true)
        .order('start_time', ascending: true);
    return (response as List<dynamic>)
        .map((e) => TimeSlot.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Créneaux disponibles pour un artisan à une date donnée (via RPC)
  Future<List<TimeSlot>> fetchAvailable({
    required String artisanId,
    required DateTime date,
    String? experienceId,
  }) async {
    if (!_ready) return [];
    final response = await _client!.rpc('get_available_slots', params: {
      'p_artisan_id': artisanId,
      'p_date': date.toIso8601String().split('T').first,
      'p_experience_id': experienceId,
    });
    return (response as List<dynamic>)
        .map((e) => TimeSlot.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Occurrences concrètes des créneaux actifs sur les 90 prochains jours.
  /// La RPC filtre aussi les créneaux déjà réservés.
  Future<List<TimeSlot>> fetchUpcomingAvailable({
    required String artisanId,
    String? experienceId,
    int days = 90,
  }) async {
    if (!_ready) return [];
    final today = DateTime.now();
    final startDate = DateTime(today.year, today.month, today.day);
    final response = await _client!.rpc('get_upcoming_available_slots', params: {
      'p_artisan_id': artisanId,
      'p_start_date': startDate.toIso8601String().split('T').first,
      'p_days': days,
      'p_experience_id': experienceId,
    });
    final now = DateTime.now();
    return (response as List<dynamic>)
        .map((row) => TimeSlot.fromJson(row as Map<String, dynamic>))
        .where((slot) {
          final date = slot.slotDate;
          if (date == null) return false;
          final parts = slot.startTime.split(':');
          final start = DateTime(
            date.year,
            date.month,
            date.day,
            int.tryParse(parts.first) ?? 0,
            parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0,
          );
          return start.isAfter(now);
        })
        .toList();
  }

  /// Créneaux d'un artisan pour un mois donné (pour le calendrier)
  Future<List<TimeSlot>> fetchMonth(String artisanId, int year, int month) async {
    if (!_ready) return [];
    final firstDay = DateTime(year, month, 1);
    final lastDay = DateTime(year, month + 1, 0);
    final response = await _client!
        .from('time_slots')
        .select()
        .eq('artisan_id', artisanId)
        .gte('created_at', firstDay.toIso8601String())
        .lte('created_at', lastDay.toIso8601String())
        .order('start_time', ascending: true);
    return (response as List<dynamic>)
        .map((e) => TimeSlot.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Créer un créneau
  Future<TimeSlot> create(TimeSlot slot) async {
    if (!_ready) throw Exception('Supabase non disponible');
    final data = slot.toJson()..remove('id');
    final response = await _client!
        .from('time_slots')
        .insert(data)
        .select()
        .single();
    return TimeSlot.fromJson(response);
  }

  /// Mettre à jour un créneau
  Future<TimeSlot> update(String id, Map<String, dynamic> updates) async {
    if (!_ready) throw Exception('Supabase non disponible');
    final response = await _client!
        .from('time_slots')
        .update(updates)
        .eq('id', id)
        .select()
        .single();
    return TimeSlot.fromJson(response);
  }

  /// Supprimer un créneau
  Future<void> delete(String id) async {
    if (!_ready) throw Exception('Supabase non disponible');
    await _client!.from('time_slots').delete().eq('id', id);
  }

  /// Activer / désactiver un créneau
  Future<void> toggleActive(String id, bool isActive) async {
    if (!_ready) return;
    await _client!.from('time_slots').update({'is_active': isActive}).eq('id', id);
  }
}
