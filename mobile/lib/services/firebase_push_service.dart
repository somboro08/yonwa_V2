import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'native_notification_service.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  if (Firebase.apps.isEmpty) {
    await Firebase.initializeApp();
  }
}

/// Enregistrement sécurisé du terminal et réception des notifications FCM.
/// La configuration Firebase native Android est lue depuis google-services.json.
class FirebasePushService {
  FirebasePushService._();

  static bool _initialized = false;
  static String? _activeUserId;
  static StreamSubscription<String>? _tokenSubscription;
  static StreamSubscription<AuthState>? _authSubscription;

  static Future<void> initialize() async {
    if (_initialized || defaultTargetPlatform != TargetPlatform.android) return;

    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }

    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
    await NativeNotificationService.initialize();

    FirebaseMessaging.onMessage.listen((message) async {
      final title = message.notification?.title ?? 'Yonwa';
      final body = message.notification?.body ?? 'Vous avez une nouvelle notification.';
      await NativeNotificationService.showRemoteNotification(title, body);
    });

    final messaging = FirebaseMessaging.instance;
    _tokenSubscription = messaging.onTokenRefresh.listen((token) {
      final userId = _activeUserId;
      if (userId != null) {
        unawaited(_saveToken(token, userId));
      }
    });

    final client = Supabase.instance.client;
    _authSubscription = client.auth.onAuthStateChange.listen((state) {
      final userId = state.session?.user.id;
      _activeUserId = userId;
      if (userId != null) {
        unawaited(registerDevice(userId));
      }
    });

    _initialized = true;
    final userId = client.auth.currentUser?.id;
    if (userId != null) {
      await registerDevice(userId);
    }
  }

  static Future<void> registerDevice(String userId) async {
    if (!_initialized || defaultTargetPlatform != TargetPlatform.android) return;
    _activeUserId = userId;
    final settings = await FirebaseMessaging.instance.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    if (settings.authorizationStatus == AuthorizationStatus.denied) return;

    final token = await FirebaseMessaging.instance.getToken();
    if (token != null && token.isNotEmpty) {
      await _saveToken(token, userId);
    }
  }

  static Future<void> _saveToken(String token, String userId) async {
    try {
      await Supabase.instance.client.functions.invoke(
        'dispatch-push',
        body: {
          'event_type': 'register',
          'token': token,
          'platform': 'android',
        },
      );
    } catch (error) {
      debugPrint('Enregistrement du token FCM impossible : $error');
    }
  }

  /// À appeler avant la déconnexion pour ne plus recevoir les messages du compte.
  static Future<void> unregisterDevice() async {
    if (!_initialized || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && token.isNotEmpty) {
        await Supabase.instance.client.functions.invoke(
          'dispatch-push',
          body: {'event_type': 'unregister', 'token': token},
        );
      }
    } catch (error) {
      debugPrint('Désinscription FCM impossible : $error');
    } finally {
      _activeUserId = null;
    }
  }
}
