import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Notifications Android locales affichées lorsque Yonwa est au premier plan.
class NativeNotificationService {
  NativeNotificationService._();

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _initialized = false;

  static Future<void> initialize() async {
    if (_initialized) return;
    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );
    await _plugin.initialize(settings);
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await android?.createNotificationChannel(
      const AndroidNotificationChannel(
        'yonwa_messages',
        'Messages et réservations',
        description: 'Notifications de messages et de réservations.',
        importance: Importance.max,
      ),
    );
    _initialized = true;
  }

  /// Demande l'autorisation Android 13+ sans bloquer l'enregistrement du PDF.
  static Future<bool> requestPermission() async {
    await initialize();
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    return await android?.requestNotificationsPermission() ?? true;
  }

  static Future<void> showRemoteNotification(String title, String body) async {
    await initialize();
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'yonwa_messages',
        'Messages et réservations',
        channelDescription: 'Notifications de messages et de réservations.',
        importance: Importance.max,
        priority: Priority.high,
        icon: '@mipmap/ic_launcher',
      ),
    );
    await _plugin.show(
      DateTime.now().millisecondsSinceEpoch.remainder(1 << 31),
      title,
      body,
      details,
    );
  }

  static Future<void> showDownloadCompleted(String fileName) async {
    await initialize();
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'yonwa_downloads',
        'Téléchargements Yonwa',
        channelDescription: 'Confirmation des billets PDF enregistrés.',
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
        icon: '@mipmap/ic_launcher',
      ),
    );
    await _plugin.show(
      DateTime.now().millisecondsSinceEpoch.remainder(1 << 31),
      'Téléchargement terminé',
      '$fileName a été enregistré dans Téléchargements/Yonwa.',
      details,
    );
  }
}
