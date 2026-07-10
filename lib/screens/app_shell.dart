import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/constants/app_colors.dart';
import '../providers/auth_provider.dart';
import '../core/utils/adaptive_sheet.dart';
import '../widgets/app_navigation.dart';
import '../widgets/glass_header.dart';
import '../widgets/auth_sheet.dart';
import '../widgets/ai_assistant_sheet.dart';
import '../widgets/voice_chat_sheet.dart';
import 'home_screen.dart';
import 'explore_screen.dart';
import 'bookings_screen.dart';
import 'profile_screen.dart';
import 'conversations_screen.dart';
import 'experience_detail_screen.dart';
import '../models/experience.dart';

const double _kMobileBreakpoint = 720;

/// Coquille responsive : bottom nav flottant en mobile, sidebar flottante
/// collée à droite en web — même codebase, layout qui s'adapte à la largeur.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  int _index = 0;

  void _openExperience(Experience experience) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => ExperienceDetailScreen(experience: experience)));
  }

  void _handleNavTap(int i) {
    if (i == 3) {
      showAdaptiveSheet(context: context, builder: (context) => const AiAssistantSheet());
      return;
    }
    setState(() => _index = i);
  }

  Widget _buildPage(bool isWeb) {
    switch (_index) {
      case 0:
        return HomeScreen(onExperienceTap: _openExperience, onSeeMoreTap: () => setState(() => _index = 1));
      case 1:
        return ExploreScreen(onExperienceTap: _openExperience, expandedCards: isWeb);
      case 2:
        return const BookingsScreen();
      case 4:
        return const ProfileScreen();
      default:
        return HomeScreen(onExperienceTap: _openExperience, onSeeMoreTap: () => setState(() => _index = 1));
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkBg : AppColors.lightBg;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWeb = constraints.maxWidth >= _kMobileBreakpoint;

        return Scaffold(
          backgroundColor: bg,
          appBar: GlassHeader(
            isAuthenticated: authState.isAuthenticated,
            userInitial: authState.user?.email?.isNotEmpty == true ? authState.user!.email![0].toUpperCase() : null,
            onSearchTap: () => setState(() => _index = 1),
            onNotificationsTap: () {},
            onMessagesTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ConversationsScreen())),
            onAuthTap: () => showAdaptiveSheet(context: context, builder: (context) => const AuthSheet()),
          ),
          body: isWeb
              ? Row(children: [AppSidebar(currentIndex: _index, onTap: _handleNavTap), Expanded(child: SafeArea(child: _buildPage(true)))])
              : SafeArea(child: _buildPage(false)),
          bottomNavigationBar: isWeb ? null : AppBottomNav(currentIndex: _index, onTap: _handleNavTap),
          floatingActionButton: isWeb
              ? null
              : FloatingActionButton(
                  mini: true,
                  backgroundColor: const Color(0xFF2563EB),
                  onPressed: () => showAdaptiveSheet(
                    context: context,
                    builder: (_) => const VoiceChatSheet(),
                  ),
                  child: const Icon(Icons.mic, color: Colors.white),
                ),
          floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
        );
      },
    );
  }
}
