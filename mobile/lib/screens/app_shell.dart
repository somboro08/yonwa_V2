import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/constants/app_colors.dart';
import '../core/navigation/yonwa_page_transition.dart';
import '../providers/auth_provider.dart';
import '../providers/messaging_provider.dart';
import '../providers/experiences_provider.dart';
import '../providers/events_provider.dart';
import '../providers/bookings_provider.dart';
import '../providers/artisan_directory_provider.dart';
import '../providers/carousel_provider.dart';
import '../providers/immersive_series_provider.dart';
import '../core/utils/adaptive_sheet.dart';
import '../widgets/app_navigation.dart';
import '../widgets/glass_header.dart';
import '../widgets/auth_sheet.dart';
import '../widgets/voice_chat_sheet.dart';
import '../widgets/event_detail_sheet.dart';
import 'home_screen.dart';
import 'explore_screen.dart';
import 'bookings_screen.dart';
import 'profile_screen.dart';
import 'conversations_screen.dart';
import 'experience_detail_screen.dart';
import '../models/experience.dart';
import '../models/event.dart';
import 'notifications_screen.dart';
import '../providers/notifications_provider.dart';
import 'griot_chat_screen.dart';
import 'artisan_application_screen.dart';
import 'publish_experience_screen.dart';

const double _kTabletBreakpoint = 768;
const double _kDesktopBreakpoint = 1200;

/// Coquille responsive : bottom nav flottant en mobile, sidebar fixe (90px)
/// en desktop/tablette.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  int _index = 0;

  void _openExperience(Experience experience) {
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => ExperienceDetailScreen(experience: experience)));
  }

  void _openEvent(Event event) {
    showAdaptiveSheet(
      context: context,
      builder: (context) => EventDetailSheet(event: event),
    );
  }

  void _handleNavTap(int i) {
    // Bouton central : Assistant Griot plein écran
    if (i == 2) {
      GriotChatScreen.open(context, onExperienceTap: _openExperience);
      return;
    }
    setState(() => _index = i);
  }

  Widget _buildPage(bool isDesktop) {
    switch (_index) {
      case 0:
        return HomeScreen(
            onExperienceTap: _openExperience,
            onSeeMoreTap: () => setState(() => _index = 1),
            onEventTap: _openEvent);
      case 1:
        return ExploreScreen(
            onExperienceTap: _openExperience, expandedCards: isDesktop);
      case 3:
        return const BookingsScreen();
      case 4:
        return const ProfileScreen();
      default:
        return HomeScreen(
            onExperienceTap: _openExperience,
            onSeeMoreTap: () => setState(() => _index = 1),
            onEventTap: _openEvent);
    }
  }

  Widget _pageForTransition(BuildContext context, bool isDesktop) =>
      AnimatedSwitcher(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : YonwaPageTransition.duration,
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) => YonwaPageTransition.build(
          context: context,
          animation: animation,
          child: child,
        ),
        child: KeyedSubtree(
            key: ValueKey<int>(_index), child: _buildPage(isDesktop)),
      );

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    // Keep the Supabase subscriptions alive while the shell is mounted.
    ref.watch(experiencesRealtimeProvider);
    ref.watch(eventsRealtimeProvider);
    ref.watch(bookingsRealtimeProvider);
    ref.watch(artisanDirectoryRealtimeProvider);
    ref.watch(carouselRealtimeProvider);
    ref.watch(immersiveSeriesRealtimeProvider);
    final unreadNotifications = ref.watch(unreadNotificationCountProvider);
    final userId = authState.user?.id;
    final unreadMessages = userId == null
        ? 0
        : ref.watch(unreadConversationCountsProvider(userId)).maybeWhen(
              data: (counts) =>
                  counts.values.fold<int>(0, (total, count) => total + count),
              orElse: () => 0,
            );
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkBg : AppColors.lightBg;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= _kDesktopBreakpoint;
        final isTablet = constraints.maxWidth >= _kTabletBreakpoint &&
            constraints.maxWidth < _kDesktopBreakpoint;
        final hasSidebar = isDesktop || isTablet;

        return Scaffold(
          backgroundColor: bg,
          // Sur desktop/tablet, le header est dans la partie droite (pas global au scaffold)
          appBar: hasSidebar
              ? null
              : GlassHeader(
                  isAuthenticated: authState.isAuthenticated,
                  notificationCount: unreadNotifications,
                  messageCount: unreadMessages,
                  userInitial: authState.user?.email?.isNotEmpty == true
                      ? authState.user!.email![0].toUpperCase()
                      : null,
                  onSearchTap: () => setState(() => _index = 1),
                  onNotificationsTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                          builder: (_) => const NotificationsScreen())),
                  onMessagesTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                          builder: (_) => const ConversationsScreen())),
                  onAuthTap: () => showAdaptiveSheet(
                      context: context,
                      builder: (context) => const AuthSheet()),
                  onCreateTap: () => _openCreate(authState),
                  onProfileTap: () => setState(() => _index = 4),
                ),
          body: hasSidebar
              ? Row(
                  children: [
                    DesktopSidebar(currentIndex: _index, onTap: _handleNavTap),
                    Expanded(
                      child: Column(
                        children: [
                          GlassHeader(
                            isAuthenticated: authState.isAuthenticated,
                            notificationCount: unreadNotifications,
                            messageCount: unreadMessages,
                            userInitial:
                                authState.user?.email?.isNotEmpty == true
                                    ? authState.user!.email![0].toUpperCase()
                                    : null,
                            onSearchTap: () => setState(() => _index = 1),
                            onNotificationsTap: () => Navigator.of(context)
                                .push(MaterialPageRoute(
                                    builder: (_) =>
                                        const NotificationsScreen())),
                            onMessagesTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                    builder: (_) =>
                                        const ConversationsScreen())),
                            onAuthTap: () => showAdaptiveSheet(
                                context: context,
                                builder: (context) => const AuthSheet()),
                            onCreateTap: () => _openCreate(authState),
                            onProfileTap: () => setState(() => _index = 4),
                          ),
                          Expanded(
                            child: SafeArea(
                                top: false,
                                child: _pageForTransition(context, isDesktop)),
                          ),
                        ],
                      ),
                    ),
                  ],
                )
              : SafeArea(child: _pageForTransition(context, false)),
          bottomNavigationBar: hasSidebar
              ? null
              : AppBottomNav(currentIndex: _index, onTap: _handleNavTap),
          floatingActionButton: hasSidebar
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

  void _openCreate(AuthState authState) {
    if (!authState.isAuthenticated) {
      showAdaptiveSheet(context: context, builder: (_) => const AuthSheet());
      return;
    }
    final destination = authState.isArtisan
        ? const PublishExperienceScreen()
        : const ArtisanApplicationScreen();
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => destination));
  }
}
