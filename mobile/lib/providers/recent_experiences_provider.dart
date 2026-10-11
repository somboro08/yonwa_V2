import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/experience.dart';

const _recentExperiencesKey = 'recently_viewed_experiences_v1';

final recentExperiencesProvider =
    StateNotifierProvider<RecentExperiencesNotifier, List<Experience>>(
  (ref) => RecentExperiencesNotifier(),
);

class RecentExperiencesNotifier extends StateNotifier<List<Experience>> {
  RecentExperiencesNotifier() : super(const []) {
    _restoreFuture = _restore();
  }

  late final Future<void> _restoreFuture;

  Future<void> _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_recentExperiencesKey);
      if (saved == null) return;
      final rows = jsonDecode(saved) as List<dynamic>;
      state = rows
          .whereType<Map<String, dynamic>>()
          .map(Experience.fromJson)
          .take(10)
          .toList();
    } catch (_) {
      state = const [];
    }
  }

  Future<void> record(Experience experience) async {
    await _restoreFuture;
    final updated = [
      experience,
      ...state.where((item) => item.id != experience.id),
    ].take(10).toList();
    state = updated;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _recentExperiencesKey,
        jsonEncode(updated.map((item) => item.toJson()).toList()),
      );
    } catch (_) {
      // La consultation reste visible pendant la session si le stockage échoue.
    }
  }
}
