import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/constants/app_colors.dart';
import '../core/icons/app_icons.dart';
import '../core/navigation/yonwa_page_transition.dart';
import '../core/utils/adaptive_sheet.dart';
import '../models/experience.dart';
import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import '../screens/admin_events_screen.dart';
import '../screens/admin_video_screen.dart';
import '../screens/artisan_application_screen.dart';
import '../screens/artisan_balance_screen.dart';
import '../screens/artisan_calendar_screen.dart';
import '../screens/artisan_experiences_screen.dart';
import '../screens/edit_profile_screen.dart';
import '../screens/favorites_screen.dart';
import '../screens/notifications_screen.dart';
import '../screens/profile_screen.dart' show confirmSignOut, showHelpSupport;
import '../screens/publish_experience_screen.dart';
import '../screens/travel_journal_screen.dart';
import '../services/supabase_client_provider.dart';
import 'auth_sheet.dart';
import 'sub_page.dart';

/// Drawer du header (mobile) : informations personnelles, accès rapides à
/// l'espace de l'utilisateur et paramètres rapides. Remplace l'onglet Profil.
class ProfileDrawer extends ConsumerWidget {
  final void Function(Experience) onExperienceTap;

  const ProfileDrawer({super.key, required this.onExperienceTap});

  /// Ferme le drawer puis pousse la page.
  void _go(BuildContext context, Widget page) {
    final nav = Navigator.of(context);
    nav.pop();
    nav.push(MaterialPageRoute<void>(builder: (_) => page));
  }

  void _openAuth(BuildContext context) {
    final nav = Navigator.of(context);
    nav.pop();
    showAdaptiveSheet(context: nav.context, builder: (_) => const AuthSheet());
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkBg : AppColors.lightBg;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final inkSoft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;
    final authState = ref.watch(authProvider);
    final profile = authState.profile;
    final width = MediaQuery.sizeOf(context).width;

    return Drawer(
      width: (width * 0.86).clamp(280.0, 360.0).toDouble(),
      backgroundColor: bg,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(right: Radius.circular(28)),
      ),
      child: SafeArea(
        child: Column(
          children: [
            Appear(
              index: 0,
              offset: Offset.zero,
              scale: 0.86,
              child: authState.isAuthenticated
                  ? _AccountHeader(onEdit: () => _go(context, const EditProfileScreen()))
                  : _GuestHeader(onLogin: () => _openAuth(context)),
            ),
            Divider(height: 1, color: border),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 8),
                children: [
                  if (authState.isAuthenticated) ...[
                    const _SectionLabel('Mon espace'),
                    _DrawerTile(
                      icon: AppIcons.heart,
                      label: 'Mes favoris',
                      animationIndex: 1,
                      onTap: () => _go(context,
                          FavoritesScreen(onExperienceTap: onExperienceTap)),
                    ),
                    _DrawerTile(
                      icon: AppIcons.location,
                      label: 'Carnet de voyage',
                      animationIndex: 2,
                      onTap: () => _go(context, const TravelJournalScreen()),
                    ),
                    if (profile?.isArtisan != true)
                      _ArtisanApplicationTile(
                        animationIndex: 3,
                        onTap: () async {
                          final nav = Navigator.of(context);
                          nav.pop();
                          await nav.push(MaterialPageRoute<void>(
                              builder: (_) =>
                                  const ArtisanApplicationScreen()));
                          ref.read(authProvider.notifier).refreshProfile();
                        },
                      ),
                    if (profile?.isArtisan == true) ...[
                      _DrawerTile(
                        icon: AppIcons.addCircle,
                        label: 'Publier une expérience',
                      animationIndex: 4,
                        accent: true,
                        onTap: () =>
                            _go(context, const PublishExperienceScreen()),
                      ),
                      _DrawerTile(
                        icon: AppIcons.layers,
                        label: 'Mes expériences',
                      animationIndex: 5,
                        accent: true,
                        onTap: () =>
                            _go(context, const ArtisanExperiencesScreen()),
                      ),
                      _DrawerTile(
                        icon: AppIcons.calendar,
                        label: 'Mon agenda',
                      animationIndex: 6,
                        accent: true,
                        onTap: () =>
                            _go(context, const ArtisanCalendarScreen()),
                      ),
                      _DrawerTile(
                        icon: AppIcons.wallet,
                        label: 'Mon solde',
                      animationIndex: 7,
                        accent: true,
                        onTap: () => _go(
                            context,
                            const SubPage(
                                title: 'Mon solde',
                                child: ArtisanBalanceScreen())),
                      ),
                    ],
                    if (profile?.isAdmin == true) ...[
                      _DrawerTile(
                        icon: AppIcons.play,
                        label: 'Vidéos immersives',
                      animationIndex: 8,
                        onTap: () => _go(context, const AdminVideoScreen()),
                      ),
                      _DrawerTile(
                        icon: AppIcons.calendar,
                        label: 'Gérer les événements',
                      animationIndex: 9,
                        accent: true,
                        onTap: () => _go(context, const AdminEventsScreen()),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Divider(height: 1, color: border),
                  ],
                  const _SectionLabel('Paramètres rapides'),
                  _DrawerTile(
                    icon: isDark ? AppIcons.sun : AppIcons.moon,
                    label: 'Mode sombre',
                      animationIndex: 10,
                    trailing: Switch(
                      value: isDark,
                      onChanged: (_) {
                        HapticFeedback.selectionClick();
                        ref.read(themeProvider.notifier).toggle();
                      },
                      thumbColor: WidgetStateProperty.all(Colors.white),
                      trackColor: WidgetStateProperty.resolveWith(
                        (states) => states.contains(WidgetState.selected)
                            ? AppColors.accentBlue
                            : null,
                      ),
                    ),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      ref.read(themeProvider.notifier).toggle();
                    },
                  ),
                  _DrawerTile(
                    icon: AppIcons.bell,
                    label: 'Notifications',
                      animationIndex: 11,
                    onTap: () => _go(context, const NotificationsScreen()),
                  ),
                  _DrawerTile(
                    icon: AppIcons.help,
                    label: 'Aide & support',
                      animationIndex: 12,
                    onTap: () {
                      final nav = Navigator.of(context);
                      nav.pop();
                      showHelpSupport(nav.context);
                    },
                  ),
                ],
              ),
            ),
            if (authState.isAuthenticated) ...[
              Divider(height: 1, color: border),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: _DrawerTile(
                  icon: AppIcons.logout,
                  label: 'Déconnexion',
                      animationIndex: 13,
                  danger: true,
                  onTap: () async {
                    final confirmed = await confirmSignOut(context, ref);
                    if (confirmed && context.mounted) {
                      Navigator.of(context).pop();
                    }
                  },
                ),
              ),
            ],
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                'Yonwa',
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.4,
                    color: inkSoft.withValues(alpha: 0.7)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AccountHeader extends ConsumerWidget {
  final VoidCallback onEdit;

  const _AccountHeader({required this.onEdit});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final inkSoft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;
    final authState = ref.watch(authProvider);
    final profile = authState.profile;
    final email = authState.user?.email ?? '';
    final profileName = profile?.displayName.trim() ?? '';
    final displayName = profileName.isNotEmpty
        ? profileName
        : (email.isNotEmpty ? email.split('@').first : 'Utilisateur');
    final avatarUrl = profile?.avatarUrl;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 8, 18),
      child: Row(
        children: [
          CircleAvatar(
            radius: 32,
            backgroundColor: AppColors.accentBlue,
            backgroundImage: (avatarUrl != null && avatarUrl.isNotEmpty)
                ? NetworkImage(avatarUrl)
                : null,
            child: (avatarUrl != null && avatarUrl.isNotEmpty)
                ? null
                : Text(
                    displayName.isNotEmpty ? displayName[0].toUpperCase() : 'U',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.w700),
                  ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 20, fontWeight: FontWeight.w700, color: ink),
                ),
                if (email.isNotEmpty)
                  Text(
                    email,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 14, color: inkSoft),
                  ),
                if (profile?.isArtisan == true) ...[
                  const SizedBox(height: 6),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppColors.accentBlue.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'Artisan / Guide',
                      style: TextStyle(
                          color: AppColors.accentBlue,
                          fontSize: 12,
                          fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            tooltip: 'Modifier le profil',
            onPressed: onEdit,
            icon: const AppIcon(
                icon: AppIcons.edit, color: AppColors.accentBlue, size: 22),
          ),
        ],
      ),
    );
  }
}

class _GuestHeader extends StatelessWidget {
  final VoidCallback onLogin;

  const _GuestHeader({required this.onLogin});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final inkSoft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: AppColors.accentBlue.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: const Center(
              child: AppIcon(
                  icon: AppIcons.user, color: AppColors.accentBlue, size: 30),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Bienvenue sur Yonwa',
            style: TextStyle(
                fontSize: 20, fontWeight: FontWeight.w700, color: ink),
          ),
          const SizedBox(height: 4),
          Text(
            'Connecte-toi pour réserver, enregistrer tes favoris et suivre tes voyages.',
            style: TextStyle(fontSize: 14, height: 1.3, color: inkSoft),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: onLogin,
              child: const Text('Se connecter'),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;

  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final inkSoft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
            color: inkSoft),
      ),
    );
  }
}

class _DrawerTile extends StatelessWidget {
  final int animationIndex;
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Widget? trailing;
  final bool accent;
  final bool danger;

  const _DrawerTile({
    this.animationIndex = 0,
    required this.icon,
    required this.label,
    required this.onTap,
    this.trailing,
    this.accent = false,
    this.danger = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final color = danger
        ? AppColors.danger
        : (accent ? AppColors.accentBlue : ink);

    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Row(
            children: [
              Appear(
                index: animationIndex,
                offset: const Offset(-0.18, 0),
                scale: 0.86,
                child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.045)
                      : Colors.black.withValues(alpha: 0.035),
                ),
                child: Center(child: AppIcon(icon: icon, color: color, size: 19)),
              )),
              const SizedBox(width: 14),
              Expanded(
                child: Appear(
                  index: animationIndex + 1,
                  offset: const Offset(-0.12, 0),
                  child: Text(
                  label,
                  style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w500,
                      color: color),
                )),
              ),
              if (trailing != null) Appear(index: animationIndex + 2, offset: Offset.zero, scale: 0.72, child: trailing!),
            ],
          ),
        ),
      ),
    );
  }
}

/// « Devenir artisan » / « Continuer ma candidature »… selon l'état du dossier.
class _ArtisanApplicationTile extends ConsumerWidget {
  final VoidCallback onTap;
  final int animationIndex;

  const _ArtisanApplicationTile({required this.onTap, this.animationIndex = 0});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final client = ref.watch(supabaseClientProvider);
    if (client == null) return const SizedBox.shrink();
    return FutureBuilder<Map<String, dynamic>?>(
      future: client
          .from('artisan_applications')
          .select('status')
          .eq('user_id', client.auth.currentUser!.id)
          .maybeSingle(),
      builder: (context, snapshot) {
        final status = snapshot.data?['status']?.toString();
        final label = switch (status) {
          'draft' => 'Continuer ma candidature artisan',
          'pending_review' => 'Suivre ma candidature artisan',
          'on_hold' => 'Voir ma candidature artisan',
          'rejected' => 'Voir ma candidature artisan',
          _ => 'Devenir artisan sur Yonwa',
        };
        return _DrawerTile(
          icon: AppIcons.user,
          label: label,
          accent: true,
          animationIndex: animationIndex,
          onTap: onTap,
        );
      },
    );
  }
}
