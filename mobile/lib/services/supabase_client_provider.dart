import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// true quand Supabase.initialize() a réussi dans main.dart
bool isSupabaseReady = false;

/// Accès centralisé au client Supabase.
/// Toutes les couches de service passent par ce provider —
/// plus de Supabase.instance.client éparpillé dans le code.
final supabaseClientProvider = Provider<SupabaseClient?>((ref) {
  if (!isSupabaseReady) return null;
  try {
    return Supabase.instance.client;
  } catch (_) {
    return null;
  }
});

/// Provider qui expose la session active (nullable).
/// Utilisez ce provider pour toute opération qui nécessite un utilisateur connecté.
/// Il retourne null si la session est absente ou expirée sans pouvoir se rafraîchir.
final activeSessionProvider = FutureProvider<Session?>((ref) async {
  final client = ref.watch(supabaseClientProvider);
  if (client == null) return null;

  // Lire la session en cache d'abord
  final current = client.auth.currentSession;

  // Si pas de session du tout → non connecté
  if (current == null) return null;

  // Vérifier si le token est expiré (avec 60s de marge)
  final expiresAt = current.expiresAt;
  final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;

  if (expiresAt != null && expiresAt - now < 60) {
    // Token proche de l'expiration → rafraîchir
    try {
      final refreshed = await client.auth.refreshSession();
      return refreshed.session;
    } catch (e) {
      // Refresh échoué (ex: refresh token révoqué) → session invalide
      return null;
    }
  }

  return current;
});

/// Utilitaire : récupérer la session valide ou lancer une exception claire.
/// À appeler AVANT tout INSERT/UPDATE/DELETE nécessitant auth.uid().
Future<Session> requireActiveSession(SupabaseClient client) async {
  final current = client.auth.currentSession;
  if (current == null) {
    throw Exception('Session expirée. Veuillez vous reconnecter.');
  }

  // Vérifier expiration avec 60s de marge
  final expiresAt = current.expiresAt;
  final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;

  if (expiresAt != null && expiresAt - now < 60) {
    try {
      final refreshed = await client.auth.refreshSession();
      if (refreshed.session == null) {
        throw Exception('Impossible de rafraîchir la session. Reconnectez-vous.');
      }
      return refreshed.session!;
    } catch (e) {
      throw Exception('Session expirée. Veuillez vous reconnecter.');
    }
  }

  return current;
}
