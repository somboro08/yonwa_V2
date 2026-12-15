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
import '../widgets/profile_drawer.dart';
import '../widgets/sub_page.dart';
import '../widgets/voice_chat_sheet.dart';
import '../widgets/event_detail_sheet.dart';
import 'home_screen.dart';
import 'explore_screen.dart';
import 'bookings_screen.dart';
import 'profile_screen.dart';
import 'conversations_screen.dart';
import 'experience_detail_screen.dart';
import 'favorites_screen.dart';
import 'menu_screen.dart';
import 'travel_journal_screen.dart';
import '../models/experience.dart';
import '../models/event.dart';
import 'notifications_screen.dart';
import '../providers/notifications_provider.dart';
import 'griot_chat_screen.dart';
import 'artisan_application_screen.dart';
import 'publish_experience_screen.dart';

const double _kTabletBreakpoint = 768;
const double _kDesktopBreakpoint = 1200;

/// Index interne de l'onglet « Menu » (mobile). Les index 0–4 restent ceux de
/// la sidebar desktop/tablette.
const int _kMenuIndex = 5;

/// Coquille responsive.
///
/// Mobile : header avec drawer (profil + paramètres rapides) et barre du bas à
/// deux onglets — Accueil et Menu (le hub vers toutes les autres sections).
/// Desktop/tablette : sidebar fixe (90px), inchangée.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  int _index = 0;
  bool _menuVisited = false;
  bool _hasSidebar = false;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  void _push(Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  void _openExperience(Experience experience) =>
      _push(ExperienceDetailScreen(experience: experience));

  void _openEvent(Event event) {
    showAdaptiveSheet(
      context: context,
      builder: (context) => EventDetailSheet(event: event),
    );
  }

  /// Explorer : onglet de la sidebar (desktop) ou page poussée (mobile).
  /// Si [category] est fourni, Explorer s'ouvre déjà filtré dessus.
  void _openExplore({String? category}) {
    if (category != null) {
      ref.read(filtersProvider.notifier).setCategory(category);
    }
    if (_hasSidebar) {
      setState(() => _index = 1);
      return;
    }
    _push(SubPage(
      title: 'Explorer',
      child: ExploreScreen(onExperienceTap: _openExperience),
    ));
  }

  void _openBookings() =>
      _push(const SubPage(title: 'Réservations', child: BookingsScreen()));

  void _openAssistant() =>
      GriotChatScreen.open(context, onExperienceTap: _openExperience);

  void _openVoice() => showAdaptiveSheet(
        context: context,
        builder: (_) => const VoiceChatSheet(),
      );

  void _openAuth() => showAdaptiveSheet(
        context: context,
        builder: (context) => const AuthSheet(),
      );

  /// Exécute [action] si l'utilisateur est connecté, sinon ouvre la connexion.
  void _requireAuth(VoidCallback action) {
    if (!ref.read(authProvider).isAuthenticated) {
      _openAuth();
      return;
    }
    action();
  }

  void _openDrawer() => _scaffoldKey.currentState?.openDrawer();

  // Sidebar (desktop/tablette)
  void _handleNavTap(int i) {
    // Bouton central : Assistant Griot plein écran
    if (i == 2) {
      _openAssistant();
      return;
    }
    setState(() => _index = i);
  }

  // Barre du bas (mobile) : 0 = Accueil, 1 = Menu
  void _handleMobileNavTap(int i) {
    final target = i == 0 ? 0 : _kMenuIndex;
    if (target == _index) return;
    setState(() {
      _index = target;
      if (target == _kMenuIndex) _menuVisited = true;
    });
  }

  Widget _buildHome() => HomeScreen(
        onExperienceTap: _openExperience,
        onSeeMoreTap: _openExplore,
        onCategoryTap: (category) => _openExplore(category: category),
        onEventTap: _openEvent,
      );

  Widget _buildPage(bool isDesktop) {
    switch (_index) {
      case 1:
        return ExploreScreen(
            onExperienceTap: _openExperience, expandedCards: isDesktop);
      case 3:
        return const BookingsScreen();
      case 4:
        return const ProfileScreen();
      default:
        return _buildHome();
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

  Widget _buildMenu({required int unreadNotifications, required int unreadMessages}) =>
      MenuScreen(
        unreadNotifications: unreadNotifications,
        unreadMessages: unreadMessages,
        onExplore: _openExplore,
        onBookings: _openBookings,
        onAssistant: _openAssistant,
        onVoice: _openVoice,
        onFavorites: () => _requireAuth(
            () => _push(FavoritesScreen(onExperienceTap: _openExperience))),
        onJournal: () =>
            _requireAuth(() => _push(const TravelJournalScreen())),
        onMessages: () => _push(const ConversationsScreen()),
        onNotifications: () => _push(const NotificationsScreen()),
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
        _hasSidebar = hasSidebar;

        final userInitial = authState.user?.email?.isNotEmpty == true
            ? authState.user!.email![0].toUpperCase()
            : null;

        GlassHeader buildHeader({required VoidCallback onProfileTap}) =>
            GlassHeader(
              isAuthenticated: authState.isAuthenticated,
              notificationCount: unreadNotifications,
              messageCount: unreadMessages,
              userInitial: userInitial,
              onSearchTap: _openExplore,
              onNotificationsTap: () => _push(const NotificationsScreen()),
              onMessagesTap: () => _push(const ConversationsScreen()),
              onAuthTap: _openAuth,
              onCreateTap: () => _openCreate(authState),
              onAssistantTap: _openAssistant,
              onProfileTap: onProfileTap,
            );

        return PopScope(
          // Mobile : « Retour » depuis l'onglet Menu ramène d'abord à l'accueil
          // (et ferme le drawer s'il est ouvert) avant de quitter l'app.
          canPop: hasSidebar || _index == 0,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop || hasSidebar) return;
            final scaffold = _scaffoldKey.currentState;
            if (scaffold?.isDrawerOpen ?? false) {
              scaffold!.closeDrawer();
              return;
            }
            setState(() => _index = 0);
          },
          child: Scaffold(
            key: _scaffoldKey,
            backgroundColor: bg,
            drawer: hasSidebar
                ? null
                : ProfileDrawer(onExperienceTap: _openExperience),
            // Sur desktop/tablet, le header est dans la partie droite (pas global au scaffold)
            appBar: hasSidebar
                ? null
                : buildHeader(onProfileTap: _openDrawer),
            body: hasSidebar
                ? Row(
                    children: [
                      DesktopSidebar(
                          currentIndex: _index, onTap: _handleNavTap),
                      Expanded(
                        child: Column(
                          children: [
                            buildHeader(
                                onProfileTap: () =>
                                    setState(() => _index = 4)),
                            Expanded(
                              child: SafeArea(
                                  top: false,
                                  child:
                                      _pageForTransition(context, isDesktop)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  )
                : SafeArea(
                    child: _MobileTabs(
                      index: _index == 0 ? 0 : 1,
                      home: _buildHome(),
                      menu: (_menuVisited || _index != 0)
                          ? _buildMenu(
                              unreadNotifications: unreadNotifications,
                              unreadMessages: unreadMessages)
                          : const SizedBox.shrink(),
                    ),
                  ),
            bottomNavigationBar: hasSidebar
                ? null
                : AppBottomNav(
                    currentIndex: _index == 0 ? 0 : 1,
                    onTap: _handleMobileNavTap,
                    menuBadge: unreadNotifications + unreadMessages,
                  ),
          ),
        );
      },
    );
  }

  void _openCreate(AuthState authState) {
    if (!authState.isAuthenticated) {
      _openAuth();
      return;
    }
    final destination = authState.isArtisan
        ? const PublishExperienceScreen()
        : const ArtisanApplicationScreen();
    _push(destination);
  }
}

/// Les deux onglets mobiles restent vivants (position de défilement conservée)
/// et se croisent avec un léger glissement + fondu, comme dans l'app Garde.
class _MobileTabs extends StatelessWidget {
  const _MobileTabs({
    required this.index,
    required this.home,
    required this.menu,
  });

  final int index;
  final Widget home;
  final Widget menu;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        _TabLayer(active: index == 0, side: -1, child: home),
        _TabLayer(active: index == 1, side: 1, child: menu),
      ],
    );
  }
}

class _TabLayer extends StatelessWidget {
  const _TabLayer({
    required this.active,
    required this.side,
    required this.child,
  });

  final bool active;
  final int side;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final animate = !MediaQuery.disableAnimationsOf(context);
    return ExcludeSemantics(
      excluding: !active,
      child: IgnorePointer(
        ignoring: !active,
        // Pas de TickerMode : il gèlerait le fondu de l'onglet quitté.
        child: AnimatedSlide(
          offset: active ? Offset.zero : Offset(0.06 * side, 0),
          duration: animate ? const Duration(milliseconds: 280) : Duration.zero,
          curve: Curves.easeOutCubic,
          child: AnimatedOpacity(
            opacity: active ? 1 : 0,
            duration:
                animate ? const Duration(milliseconds: 220) : Duration.zero,
            curve: Curves.easeOut,
            child: child,
          ),
        ),
      ),
    );
  }
}
