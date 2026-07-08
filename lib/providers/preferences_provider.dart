import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import '../models/user_preferences.dart';

const _kPrefsKey = 'user_preferences_v1';
const _kOnboardingSeenKey = 'onboarding_seen_v1';

class PreferencesNotifier extends StateNotifier<UserPreferences> {
  PreferencesNotifier() : super(const UserPreferences()) {
    _restore();
  }

  Future<void> _restore() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kPrefsKey);
    if (raw != null) state = UserPreferences.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  Future<bool> hasSeenOnboarding() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_kOnboardingSeenKey) ?? false;
  }

  Future<void> completeOnboarding({required List<String> interests, required String? preferredCity}) async {
    state = state.copyWith(interests: interests, preferredCity: preferredCity, onboardingCompleted: true);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kOnboardingSeenKey, true);
    await prefs.setString(_kPrefsKey, jsonEncode(state.toJson()));
  }
}

final preferencesProvider = StateNotifierProvider<PreferencesNotifier, UserPreferences>((ref) {
  return PreferencesNotifier();
});
