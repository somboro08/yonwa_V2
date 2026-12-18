import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:google_fonts/google_fonts.dart';
import 'core/theme/app_theme.dart';
import 'core/constants/app_colors.dart';
import 'core/config/app_config.dart';
import 'core/navigation/yonwa_page_transition.dart';
import 'providers/auth_provider.dart';
import 'providers/theme_provider.dart';
import 'services/supabase_client_provider.dart';
import 'screens/splash_screen.dart';
import 'screens/app_shell.dart';
import 'widgets/immersive_video_screen.dart';
import 'services/native_notification_service.dart';
import 'services/firebase_push_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Keep the interface usable when the device is offline. GoogleFonts otherwise
  // tries to fetch Jost/Sora at runtime and can throw while building widgets.
  GoogleFonts.config.allowRuntimeFetching = false;

  await initializeDateFormatting('fr_FR', null);
  await NativeNotificationService.initialize();

  // flutter run ne transmet pas les variables du .env en dart-defines.
  // On charge un fichier mobile ne contenant que les identifiants publics.
  final mobileConfig = <String, String>{};
  try {
    final configText = await rootBundle.loadString('.env.mobile');
    for (final line in configText.split(RegExp(r'\r?\n'))) {
      final trimmed = line.replaceFirst('\uFEFF', '').trim();
      if (trimmed.isEmpty || trimmed.startsWith('#')) continue;
      final separator = trimmed.indexOf('=');
      if (separator <= 0) continue;
      final name = trimmed.substring(0, separator).trim();
      final value = trimmed
          .substring(separator + 1)
          .trim()
          .replaceAll(RegExp(r'''^["']|["']$'''), '');
      mobileConfig[name] = value;
    }
  } catch (_) {
    // Les dart-defines restent disponibles pour les builds CI et release.
  }
  AppConfig.initialize(mobileConfig);

  const suppliedUrl = String.fromEnvironment('SUPABASE_URL');
  const suppliedAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
  final supabaseUrl = suppliedUrl.isNotEmpty
      ? suppliedUrl
      : (mobileConfig['SUPABASE_URL'] ?? '');
  final supabaseAnonKey = suppliedAnonKey.isNotEmpty
      ? suppliedAnonKey
      : (mobileConfig['SUPABASE_ANON_KEY'] ?? '');

  if (supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty) {
    try {
      await Supabase.initialize(
        url: supabaseUrl,
        anonKey: supabaseAnonKey,
        authOptions: const FlutterAuthClientOptions(
          authFlowType: AuthFlowType.pkce,
        ),
      );
      isSupabaseReady = true;
    } catch (_) {
      isSupabaseReady = false;
      debugPrint(
          'Supabase n’a pas pu être initialisé. Vérifie les paramètres du projet.');
    }
  } else {
    debugPrint(
        'Supabase n’est pas configuré. Vérifie le fichier mobile/.env.mobile.');
  }

  if (isSupabaseReady) {
    try {
      await FirebasePushService.initialize();
    } catch (error) {
      debugPrint('Notifications push indisponibles : $error');
    }
  }

  runApp(const ProviderScope(child: ExperiencesApp()));
}

class ExperiencesApp extends ConsumerStatefulWidget {
  const ExperiencesApp({super.key});

  @override
  ConsumerState<ExperiencesApp> createState() => _ExperiencesAppState();
}

class _ExperiencesAppState extends ConsumerState<ExperiencesApp> {
  bool _showSplash = true;
  bool _showImmersive = false;

  void _onSplashComplete() async {
    if (!mounted) return;
    // L'écran principal ne doit pas rester bloqué si la préférence locale
    // d'introduction ne peut pas être lue.
    final show = await ImmersiveVideoScreen.shouldShow()
        .timeout(
          const Duration(seconds: 2),
          onTimeout: () => false,
        )
        .catchError((_) => false);
    if (mounted) {
      setState(() {
        _showSplash = false;
        _showImmersive = show;
      });
    }
  }

  void _onImmersiveComplete() {
    if (mounted) setState(() => _showImmersive = false);
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeProvider);
    final isAuthLoading = ref.watch(authProvider).isLoading;

    Widget home;
    if (_showSplash) {
      home = SplashScreen(onComplete: _onSplashComplete);
    } else if (_showImmersive) {
      home = ImmersiveVideoScreen(onComplete: _onImmersiveComplete);
    } else {
      home = const AppShell();
    }

    return MaterialApp(
      title: 'yonwa',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      home: _RootPageTransition(child: home),
      builder: (context, child) => MediaQuery(
        // Police un peu plus grande sur mobile (< 768 px), en respectant
        // le réglage de taille de texte du système.
        data: _mobileTextScale(MediaQuery.of(context)),
        child: Stack(
        fit: StackFit.expand,
        children: [
          if (child != null) child,
          if (isAuthLoading)
            const Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: LinearProgressIndicator(
                  minHeight: 3,
                  color: AppColors.accentBlue,
                  backgroundColor: Colors.transparent,
                ),
              ),
            ),
        ],
      ),
      ),
    );
  }
}

/// Facteur d'agrandissement de la police sur mobile.
const double _kMobileTextScale = 1.12;

MediaQueryData _mobileTextScale(MediaQueryData mq) {
  if (mq.size.width >= 768) return mq;
  final system = mq.textScaler.scale(14) / 14;
  return mq.copyWith(
    textScaler: TextScaler.linear((system * _kMobileTextScale).clamp(1.0, 1.4).toDouble()),
  );
}

/// Also animates the splash → intro → main-app changes on the root route.
class _RootPageTransition extends StatelessWidget {
  final Widget child;

  const _RootPageTransition({required this.child});

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : YonwaPageTransition.duration,
        transitionBuilder: (page, animation) => YonwaPageTransition.build(
          context: context,
          animation: animation,
          child: page,
        ),
        child: KeyedSubtree(
          key: ValueKey<Type>(child.runtimeType),
          child: child,
        ),
      );
}
