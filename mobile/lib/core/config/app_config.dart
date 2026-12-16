/// Public client-side configuration loaded from .env.mobile and CI dart-defines.
abstract final class AppConfig {
  static String googleWebClientId = const String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');
  static String googleIosClientId = const String.fromEnvironment('GOOGLE_IOS_CLIENT_ID');
  static void initialize(Map<String, String> values) {
    final webId = values['GOOGLE_WEB_CLIENT_ID']?.trim() ?? '';
    final iosId = values['GOOGLE_IOS_CLIENT_ID']?.trim() ?? '';
    if (webId.isNotEmpty) googleWebClientId = webId;
    if (iosId.isNotEmpty) googleIosClientId = iosId;
  }
}
