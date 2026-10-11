import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/time_slot.dart';
import '../services/time_slots_service.dart';
import '../services/supabase_client_provider.dart';
import 'auth_provider.dart';

final timeSlotsServiceProvider = Provider((ref) {
  final client = ref.watch(supabaseClientProvider);
  return TimeSlotsService(client);
});

/// Tous les créneaux de l'artisan connecté
final myTimeSlotsProvider = FutureProvider<List<TimeSlot>>((ref) async {
  final userId = ref.watch(authProvider).user?.id;
  if (userId == null) return [];
  final service = ref.watch(timeSlotsServiceProvider);
  return service.fetchByArtisan(userId);
});

/// Créneaux disponibles pour un artisan donné à une date donnée
final availableSlotsProvider = FutureProvider.family<List<TimeSlot>, AvailableSlotsQuery>((ref, query) async {
  if (query.artisanId.isEmpty) return [];
  final service = ref.watch(timeSlotsServiceProvider);
  return service.fetchAvailable(
    artisanId: query.artisanId,
    date: query.date,
    experienceId: query.experienceId,
  );
});

/// Toutes les occurrences disponibles à venir pour une expérience.
final upcomingAvailableSlotsProvider =
    FutureProvider.family<List<TimeSlot>, UpcomingSlotsQuery>((ref, query) async {
  if (query.artisanId.isEmpty) return [];
  final service = ref.watch(timeSlotsServiceProvider);
  return service.fetchUpcomingAvailable(
    artisanId: query.artisanId,
    experienceId: query.experienceId,
    days: query.days,
  );
});

class UpcomingSlotsQuery {
  final String artisanId;
  final String? experienceId;
  final int days;

  const UpcomingSlotsQuery({
    required this.artisanId,
    this.experienceId,
    this.days = 90,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UpcomingSlotsQuery &&
          artisanId == other.artisanId &&
          experienceId == other.experienceId &&
          days == other.days;

  @override
  int get hashCode => Object.hash(artisanId, experienceId, days);
}

class AvailableSlotsQuery {
  final String artisanId;
  final DateTime date;
  final String? experienceId;

  const AvailableSlotsQuery({
    required this.artisanId,
    required this.date,
    this.experienceId,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AvailableSlotsQuery &&
          runtimeType == other.runtimeType &&
          artisanId == other.artisanId &&
          date.year == other.date.year &&
          date.month == other.date.month &&
          date.day == other.date.day &&
          experienceId == other.experienceId;

  @override
  int get hashCode => Object.hash(artisanId, date.year, date.month, date.day, experienceId);
}

/// Notifier pour gérer les opérations CRUD sur les créneaux
class TimeSlotsNotifier extends StateNotifier<AsyncValue<List<TimeSlot>>> {
  final Ref ref;
  TimeSlotsNotifier(this.ref) : super(const AsyncValue.loading()) {
    fetchSlots();
  }

  TimeSlotsService get _service => ref.read(timeSlotsServiceProvider);

  Future<void> fetchSlots() async {
    final userId = ref.read(authProvider).user?.id;
    if (userId == null) {
      state = const AsyncValue.data([]);
      return;
    }
    state = const AsyncValue.loading();
    try {
      final slots = await _service.fetchByArtisan(userId);
      state = AsyncValue.data(slots);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<TimeSlot> createSlot({
    required String artisanId,
    String? experienceId,
    String? title,
    required String startTime,
    required String endTime,
    DateTime? slotDate,
    RecurrenceType recurrence = RecurrenceType.once,
    DateTime? validFrom,
    DateTime? validUntil,
    int? dayOfWeek,
  }) async {
    final slot = TimeSlot(
      id: '',
      artisanId: artisanId,
      experienceId: experienceId,
      title: title,
      startTime: startTime,
      endTime: endTime,
      slotDate: slotDate,
      recurrence: recurrence,
      validFrom: validFrom,
      validUntil: validUntil,
      dayOfWeek: dayOfWeek,
      createdAt: DateTime.now(),
    );
    final created = await _service.create(slot);
    state = AsyncValue.data([created, ...(state.value ?? [])]);
    return created;
  }

  Future<void> deleteSlot(String id) async {
    await _service.delete(id);
    final current = state.value ?? [];
    state = AsyncValue.data(current.where((s) => s.id != id).toList());
  }

  Future<void> toggleSlot(String id, bool current) async {
    await _service.toggleActive(id, !current);
    await fetchSlots();
  }

  Future<void> updateSlot(String id, Map<String, dynamic> updates) async {
    await _service.update(id, updates);
    await fetchSlots();
  }
}

final timeSlotsNotifierProvider = StateNotifierProvider<TimeSlotsNotifier, AsyncValue<List<TimeSlot>>>((ref) {
  return TimeSlotsNotifier(ref);
});
