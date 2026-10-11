import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';
import '../core/constants/app_colors.dart';
import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import '../services/supabase_client_provider.dart';
import '../core/utils/adaptive_sheet.dart';
import '../widgets/auth_sheet.dart';
import 'edit_profile_screen.dart';
import 'favorites_screen.dart';
import 'experience_detail_screen.dart';
import 'publish_experience_screen.dart';
import 'travel_journal_screen.dart';
import 'admin_video_screen.dart';
import 'admin_events_screen.dart';
import 'artisan_calendar_screen.dart';
import 'artisan_experiences_screen.dart';
import 'artisan_application_screen.dart';
import 'artisan_balance_screen.dart';
import 'notifications_screen.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final inkSoft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final authState = ref.watch(authProvider);
    final themeMode = ref.watch(themeProvider);

    if (!authState.isAuthenticated) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              HugeIcon(
                  icon: HugeIcons.strokeRoundedUser, color: inkSoft, size: 40),
              const SizedBox(height: 14),
              Text('Connecte-toi pour accéder à ton profil',
                  style: TextStyle(
                      fontSize: 15, color: ink, fontWeight: FontWeight.w600)),
              const SizedBox(height: 18),
              ElevatedButton(
                  onPressed: () => showAdaptiveSheet(
                      context: context,
                      builder: (context) => const AuthSheet()),
                  child: const Text('Se connecter')),
            ],
          ),
        ),
      );
    }

    final profile = authState.profile;
    final displayName = profile?.displayName ??
        authState.user?.email?.split('@').first ??
        'Utilisateur';
    final email = authState.user?.email ?? '';

    final profileContent = ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 28,
                      backgroundColor: AppColors.accentBlue,
                      backgroundImage: profile?.avatarUrl != null &&
                              profile!.avatarUrl!.isNotEmpty
                          ? NetworkImage(profile.avatarUrl!)
                          : null,
                      child: profile?.avatarUrl == null ||
                              profile!.avatarUrl!.isEmpty
                          ? Text(
                              displayName.isNotEmpty
                                  ? displayName[0].toUpperCase()
                                  : 'U',
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w600),
                            )
                          : null,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(displayName,
                              style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: ink)),
                          Text(email,
                              style: TextStyle(fontSize: 12, color: inkSoft)),
                          if (profile?.isArtisan == true) ...[
                            const SizedBox(height: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.accentBlue
                                    .withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Text('Artisan / Guide',
                                  style: TextStyle(
                                      color: AppColors.accentBlue,
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold)),
                            ),
                          ],
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const HugeIcon(
                          icon: HugeIcons.strokeRoundedEdit02,
                          color: AppColors.accentBlue,
                          size: 20),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                            builder: (_) => const EditProfileScreen()),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 28),
                if (profile?.isArtisan != true)
                  _ArtisanApplicationTile(
                      onReturn: () =>
                          ref.read(authProvider.notifier).refreshProfile()),
                if (profile?.isArtisan != true) const SizedBox(height: 12),
                _SettingsTile(
                  icon: themeMode == ThemeMode.dark
                      ? HugeIcons.strokeRoundedSun01
                      : HugeIcons.strokeRoundedMoon02,
                  label: themeMode == ThemeMode.dark
                      ? 'Passer en mode clair'
                      : 'Passer en mode sombre',
                  ink: ink,
                  border: border,
                  onTap: () => ref.read(themeProvider.notifier).toggle(),
                ),
                _SettingsTile(
                  icon: HugeIcons.strokeRoundedFavourite,
                  label: 'Mes favoris',
                  ink: ink,
                  border: border,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => FavoritesScreen(
                        onExperienceTap: (exp) => Navigator.of(context).push(
                          MaterialPageRoute(
                              builder: (_) =>
                                  ExperienceDetailScreen(experience: exp)),
                        ),
                      ),
                    ),
                  ),
                ),
                _SettingsTile(
                  icon: HugeIcons.strokeRoundedCompass01,
                  label: 'Carnet de voyage',
                  ink: ink,
                  border: border,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                        builder: (_) => const TravelJournalScreen()),
                  ),
                ),
                if (profile?.isArtisan == true)
                  _SettingsTile(
                    icon: HugeIcons.strokeRoundedAddCircle,
                    label: 'Publier une expérience',
                    ink: AppColors.accentBlue,
                    border: border,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                          builder: (_) => const PublishExperienceScreen()),
                    ),
                  ),
                if (profile?.isArtisan == true)
                  _SettingsTile(
                    icon: HugeIcons.strokeRoundedLayers01,
                    label: 'Mes expériences',
                    ink: AppColors.accentBlue,
                    border: border,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                          builder: (_) => const ArtisanExperiencesScreen()),
                    ),
                  ),
                if (profile?.isArtisan == true)
                  _SettingsTile(
                    icon: HugeIcons.strokeRoundedCalendar03,
                    label: 'Mon agenda',
                    ink: AppColors.accentBlue,
                    border: border,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                          builder: (_) => const ArtisanCalendarScreen()),
                    ),
                  ),
                if (profile?.isAdmin == true)
                  _SettingsTile(
                    icon: HugeIcons.strokeRoundedPlay,
                    label: 'Vidéos immersives',
                    ink: ink,
                    border: border,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                          builder: (_) => const AdminVideoScreen()),
                    ),
                  ),
                if (profile?.isAdmin == true)
                  _SettingsTile(
                    icon: HugeIcons.strokeRoundedCalendar03,
                    label: 'Gérer les événements',
                    ink: AppColors.accentBlue,
                    border: border,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                          builder: (_) => const AdminEventsScreen()),
                    ),
                  ),
                _SettingsTile(
                  icon: HugeIcons.strokeRoundedNotification01,
                  label: 'Notifications',
                  ink: ink,
                  border: border,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                        builder: (_) => const NotificationsScreen()),
                  ),
                ),
                _SettingsTile(
                  icon: HugeIcons.strokeRoundedHelpCircle,
                  label: 'Aide & support',
                  ink: ink,
                  border: border,
                  onTap: () => _showHelpSupport(context),
                ),
                const SizedBox(height: 16),
                _SettingsTile(
                  icon: HugeIcons.strokeRoundedLogout01,
                  label: 'Déconnexion',
                  ink: AppColors.danger,
                  border: border,
                  onTap: () async {
                    final shouldSignOut = await showDialog<bool>(
                      context: context,
                      builder: (dialogContext) => AlertDialog(
                        title: const Text('Se déconnecter ?'),
                        content: const Text(
                            'Tu devras te reconnecter pour accéder à ton profil et à tes réservations.'),
                        actions: [
                          TextButton(
                            onPressed: () =>
                                Navigator.of(dialogContext).pop(false),
                            child: const Text('Annuler'),
                          ),
                          FilledButton(
                            onPressed: () =>
                                Navigator.of(dialogContext).pop(true),
                            style: FilledButton.styleFrom(
                                backgroundColor: AppColors.danger),
                            child: const Text('Me déconnecter'),
                          ),
                        ],
                      ),
                    );
                    if (shouldSignOut != true || !context.mounted) return;

                    final messenger = ScaffoldMessenger.of(context);
                    final signedOut =
                        await ref.read(authProvider.notifier).signOut();
                    if (context.mounted) {
                      messenger.showSnackBar(
                        SnackBar(
                          content: Text(signedOut
                              ? 'Tu es déconnecté de Yonwa.'
                              : 'Déconnexion impossible. Vérifie ta connexion et réessaie.'),
                        ),
                      );
                    }
                  },
                ),
              ],
            ),
          ),
        ),
      ],
    );
    if (profile?.isArtisan != true) return profileContent;
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          const TabBar(tabs: [Tab(text: 'Profil'), Tab(text: 'Solde')]),
          Expanded(
              child: TabBarView(
                  children: [profileContent, const ArtisanBalanceScreen()])),
        ],
      ),
    );
  }
}

void _showHelpSupport(BuildContext context) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Aide & support',
                style: Theme.of(sheetContext).textTheme.titleLarge),
            const SizedBox(height: 8),
            const Text('Réponses rapides aux questions les plus fréquentes.'),
            const SizedBox(height: 12),
            const ExpansionTile(
              title: Text('Comment réserver une expérience ?'),
              children: [
                Padding(
                    padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Text(
                        'Ouvre une expérience, choisis un créneau disponible, indique le nombre de participants puis confirme le mode de paiement.'))
              ],
            ),
            const ExpansionTile(
              title: Text('Comment devenir artisan ?'),
              children: [
                Padding(
                    padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Text(
                        'Depuis ton profil, ouvre la candidature artisan et complète les étapes. Tu pourras reprendre un dossier enregistré.'))
              ],
            ),
            const ExpansionTile(
              title: Text('Je rencontre un problème technique'),
              children: [
                Padding(
                    padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Text(
                        'Vérifie ta connexion et réessaie. Si le problème persiste, copie les informations de diagnostic ci-dessous pour les transmettre au support Yonwa.'))
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                icon: const Icon(Icons.copy_outlined),
                label: const Text('Copier les infos de diagnostic'),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(
                    text:
                        'Yonwa mobile · ${Theme.of(sheetContext).platform.name} · ${DateTime.now().toIso8601String()}',
                  ));
                  if (sheetContext.mounted) {
                    ScaffoldMessenger.of(sheetContext).showSnackBar(
                      const SnackBar(content: Text('Informations copiées.')),
                    );
                  }
                },
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _ArtisanApplicationTile extends ConsumerWidget {
  final VoidCallback onReturn;
  const _ArtisanApplicationTile({required this.onReturn});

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
        return _SettingsTile(
          icon: HugeIcons.strokeRoundedUser,
          label: label,
          ink: AppColors.accentBlue,
          border: Theme.of(context).brightness == Brightness.dark
              ? AppColors.darkBorder
              : AppColors.lightBorder,
          onTap: () async {
            await Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const ArtisanApplicationScreen()));
            onReturn();
          },
        );
      },
    );
  }
}

class _SettingsTile extends StatelessWidget {
  final dynamic icon;
  final String label;
  final Color ink;
  final Color border;
  final VoidCallback onTap;

  const _SettingsTile(
      {required this.icon,
      required this.label,
      required this.ink,
      required this.border,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
            border: Border.all(color: border),
            borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          HugeIcon(icon: icon, color: ink, size: 18),
          const SizedBox(width: 12),
          Text(label,
              style: TextStyle(
                  fontSize: 14, color: ink, fontWeight: FontWeight.w500))
        ]),
      ),
    );
  }
}
