import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/foundation.dart';
import '../core/config/app_config.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/user_profile.dart';
import '../services/supabase_client_provider.dart';
import '../services/firebase_push_service.dart';
import '../services/profile_service.dart';

enum AuthStatus { unknown, authenticated, unauthenticated }

class AuthState {
  final AuthStatus status;
  final User? user;
  final UserProfile? profile;
  final String? errorMessage;
  final bool isLoading;

  const AuthState({
    this.status = AuthStatus.unknown,
    this.user,
    this.profile,
    this.errorMessage,
    this.isLoading = false,
  });

  AuthState copyWith({
    AuthStatus? status,
    User? user,
    UserProfile? profile,
    String? errorMessage,
    bool? isLoading,
    bool clearProfile = false,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: user ?? this.user,
      profile: clearProfile ? null : (profile ?? this.profile),
      errorMessage: errorMessage,
      isLoading: isLoading ?? this.isLoading,
    );
  }

  bool get isAuthenticated => status == AuthStatus.authenticated;
  bool get isArtisan => profile?.isArtisan ?? false;
  bool get isAdmin => profile?.isAdmin ?? false;
}

/// Toute action qui exige une identité (réserver, publier un avis,
/// sauvegarder un favori) doit lire ce provider et déclencher AuthSheet
/// si non connecté — jamais bloquer l'accès au contenu en lecture seule.
class AuthNotifier extends StateNotifier<AuthState> {
  final Ref ref;

  AuthNotifier(this.ref) : super(const AuthState()) {
    _init();
  }

  SupabaseClient? get _client {
    try {
      if (!isSupabaseReady) return null;
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  ProfileService get _profileService => ProfileService(_client);

  void _init() {
    final client = _client;
    if (client == null) {
      state = state.copyWith(status: AuthStatus.unauthenticated);
      return;
    }

    try {
      final session = client.auth.currentSession;
      if (session != null) {
        state = state.copyWith(
          status: AuthStatus.authenticated,
          user: session.user,
        );
        _loadProfile(session.user.id);
      } else {
        state = state.copyWith(status: AuthStatus.unauthenticated);
      }

      client.auth.onAuthStateChange.listen((data) {
        final session = data.session;
        if (session != null) {
          state = state.copyWith(
            status: AuthStatus.authenticated,
            user: session.user,
          );
          _loadProfile(session.user.id);
        } else {
          state = state.copyWith(
            status: AuthStatus.unauthenticated,
            clearProfile: true,
          );
        }
      });
    } catch (_) {
      state = state.copyWith(status: AuthStatus.unauthenticated);
    }
  }

  Future<void> _loadProfile(String userId) async {
    try {
      var profile = await _profileService.fetchProfile(userId);
      if (profile == null) {
        final user = state.user;
        profile = await _profileService.createProfile(
          userId,
          email: user?.email,
          displayName: user?.email?.split('@').first,
        );
      }
      if (profile != null && mounted) {
        state = state.copyWith(profile: profile);
      }
    } catch (_) {
      // Non bloquant — le profil sera chargé au prochain refresh
    }
  }

  Future<void> refreshProfile() async {
    final userId = state.user?.id;
    if (userId == null) return;
    await _loadProfile(userId);
  }

  Future<bool> signUpWithEmail(String email, String password, {String? displayName}) async {
    final client = _client;
    if (client == null) {
      state = state.copyWith(errorMessage: 'Service non disponible.');
      return false;
    }

    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final res = await client.auth.signUp(
        email: email,
        password: password,
        data: {
          'display_name': displayName ?? email.split('@').first,
        },
      );
      if (res.user != null && res.user!.emailConfirmedAt == null) {
        state = state.copyWith(isLoading: false, errorMessage: 'VERIFY_EMAIL');
        return false;
      }

      if (res.user == null) {
        state = state.copyWith(isLoading: false, errorMessage: 'Impossible de créer le compte. Réessaie.');
        return false;
      }

      state = state.copyWith(
        isLoading: false,
        user: res.user,
        status: AuthStatus.authenticated,
      );

      await _loadProfile(res.user!.id);
      return true;
    } on AuthException catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: _friendlyError(e.message));
      return false;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: 'Erreur : ${e.toString().length > 80 ? e.toString().substring(0, 80) : e.toString()}');
      return false;
    }
  }

  Future<bool> signInWithEmail(String email, String password) async {
    final client = _client;
    if (client == null) {
      state = state.copyWith(errorMessage: 'Service non disponible.');
      return false;
    }

    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final res = await client.auth.signInWithPassword(email: email, password: password);
      state = state.copyWith(isLoading: false, user: res.user, status: AuthStatus.authenticated);
      if (res.user != null) _loadProfile(res.user!.id);
      return true;
    } on AuthException catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: _friendlyError(e.message));
      return false;
    } catch (_) {
      state = state.copyWith(isLoading: false, errorMessage: 'Connexion impossible. Vérifie ta connexion internet.');
      return false;
    }
  }

  Future<bool> signInWithGoogle() async {
    final client = _client;
    if (client == null) {
      state = state.copyWith(errorMessage: 'Service non disponible.');
      return false;
    }

    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      if (kIsWeb) {
        await client.auth.signInWithOAuth(OAuthProvider.google);
      } else {
        final webClientId = AppConfig.googleWebClientId;
        if (webClientId.isEmpty) {
          throw const AuthException('GOOGLE_WEB_CLIENT_ID manquant.');
        }
        final googleSignIn = GoogleSignIn(
          scopes: const ['email', 'profile'],
          serverClientId: webClientId,
          clientId: defaultTargetPlatform == TargetPlatform.iOS && AppConfig.googleIosClientId.isNotEmpty
              ? AppConfig.googleIosClientId
              : null,
        );
        // Laisser Google ouvrir directement son sélecteur natif. Faire un
        // signOut avant chaque tentative purgeait la session et ralentissait
        // l'apparition du sélecteur sans être nécessaire pour afficher les comptes.
        final googleUser = await googleSignIn.signIn();
        if (googleUser == null) {
          state = state.copyWith(isLoading: false);
          return false;
        }
        final googleAuth = await googleUser.authentication;
        final idToken = googleAuth.idToken;
        final accessToken = googleAuth.accessToken;
        if (idToken == null || accessToken == null) {
          throw const AuthException('Jeton Google introuvable.');
        }
        await client.auth.signInWithIdToken(
          provider: OAuthProvider.google,
          idToken: idToken,
          accessToken: accessToken,
        );
      }
      state = state.copyWith(isLoading: false);
      return true;
    } on AuthException catch (error) {
      debugPrint('Google/Supabase auth error: ${error.message}');
      final message = error.message.contains('manquant')
          ? 'Configure GOOGLE_WEB_CLIENT_ID pour activer Google sur mobile.'
          : 'Supabase a refusé la connexion Google : ${error.message}';
      state = state.copyWith(isLoading: false, errorMessage: message);
      return false;
    } catch (error, stackTrace) {
      debugPrint('Google native sign-in error: $error');
      debugPrintStack(stackTrace: stackTrace);
      final details = error.toString();
      final isTokenError = details.toLowerCase().contains('token');
      state = state.copyWith(
        isLoading: false,
        errorMessage: isTokenError
            ? 'Google n’a pas fourni le jeton attendu. Vérifie les IDs OAuth et le SHA-1 Android.'
            : 'Erreur Google : ${details.length > 180 ? details.substring(0, 180) : details}',
      );
      return false;
    }
  }

  Future<bool> signOut() async {
    final client = _client;
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      if (client != null) {
        await FirebasePushService.unregisterDevice();
        await client.auth.signOut();
      }
      if (!kIsWeb) {
        try {
          final webClientId = AppConfig.googleWebClientId;
          await GoogleSignIn(
            scopes: const ['email', 'profile'],
            serverClientId: webClientId.isEmpty ? null : webClientId,
          ).signOut();
        } catch (_) {
          // Supabase est déjà déconnecté ; Google reste secondaire.
        }
      }
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Déconnexion impossible. Vérifie ta connexion et réessaie.',
      );
      return false;
    }
    state = const AuthState(status: AuthStatus.unauthenticated);
    return true;
  }

  /// Met à jour le profil (nom, bio, téléphone, artisan)
  Future<bool> updateProfile(UserProfile updated) async {
    try {
      final result = await _profileService.updateProfile(updated);
      if (result != null) {
        state = state.copyWith(profile: result);
        return true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  String _friendlyError(String raw) {
    final lower = raw.toLowerCase();
    if (lower.contains('already registered') || lower.contains('already exists')) return 'Cet email est déjà utilisé. Connecte-toi plutôt.';
    if (lower.contains('invalid login') || lower.contains('invalid credentials')) return 'Email ou mot de passe incorrect.';
    if (lower.contains('email not confirmed')) return 'Vérifie ton email avant de te connecter.';
    if (lower.contains('password')) return 'Le mot de passe doit contenir au moins 6 caractères.';
    return 'Une erreur est survenue. Réessaie dans un instant.';
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier(ref);
});
