import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'core/theme/app_theme.dart';
import 'providers/theme_provider.dart';
import 'services/supabase_client_provider.dart';
import 'screens/splash_screen.dart';
import 'screens/app_shell.dart';
import 'widgets/immersive_video_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Charge .env — ne bloque jamais le démarrage si le fichier est absent
  // ou incomplet (mode démo avec données mockées à la place).
  try {
    await dotenv.load(fileName: '.env');
  } catch (_) {
    // pas de .env : l'app tourne en mode démo (mock_data.dart)
  }

  await initializeDateFormatting('fr_FR', null);

  final supabaseUrl = dotenv.env['SUPABASE_URL'] ?? '';
  final supabaseAnonKey = dotenv.env['SUPABASE_ANON_KEY'] ?? '';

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

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 1600), () async {
      if (!mounted) return;
      final show = await ImmersiveVideoScreen.shouldShow();
      if (mounted) {
        setState(() {
          _showSplash = false;
          _showImmersive = show;
        });
      }
    });
  }

  void _onImmersiveComplete() {
    if (mounted) setState(() => _showImmersive = false);
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeProvider);

    Widget home;
    if (_showSplash) {
      home = const SplashScreen();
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
      home: home,
    );
  }
}
