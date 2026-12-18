import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'native_notification_service.dart';

/// Enregistre le PDF dans le dossier public Téléchargements via Android
/// MediaStore. Android 10+ ne demande pas l'accès global au stockage pour
/// créer un fichier dans Downloads.
class TicketDownloadService {
  TicketDownloadService._();

  static const MethodChannel _channel =
      MethodChannel('com.yonwa.app/downloads');

  static Future<String> saveToDownloads({
    required Uint8List bytes,
    required String fileName,
  }) async {
    final notificationAllowed =
        await NativeNotificationService.requestPermission();
    final safeName = fileName.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final uri = await _channel.invokeMethod<String>('savePdf', {
      'bytes': bytes,
      'fileName': safeName.endsWith('.pdf') ? safeName : '$safeName.pdf',
    });
    if (uri == null || uri.isEmpty) {
      throw PlatformException(
        code: 'DOWNLOAD_FAILED',
        message: 'Android n’a pas confirmé l’enregistrement du fichier.',
      );
    }
    if (notificationAllowed) {
      await NativeNotificationService.showDownloadCompleted(
        safeName.endsWith('.pdf') ? safeName : '$safeName.pdf',
      );
    }
    return uri;
  }
}
