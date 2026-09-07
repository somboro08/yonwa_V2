import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';
import '../core/constants/app_colors.dart';
import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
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
              HugeIcon(icon: HugeIcons.strokeRoundedUser, color: inkSoft, size: 40),
              const SizedBox(height: 14),
              Text('Connecte-toi pour accéder à ton profil', style: TextStyle(fontSize: 15, color: ink, fontWeight: FontWeight.w600)),
              const SizedBox(height: 18),
              ElevatedButton(onPressed: () => showAdaptiveSheet(context: context, builder: (context) => const AuthSheet()), child: const Text('Se connecter')),
            ],
          ),
        ),
      );
    }

    final profile = authState.profile;
    final displayName = profile?.displayName ?? authState.user?.email?.split('@').first ?? 'Utilisateur';
    final email = authState.user?.email ?? '';

    return ListView(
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
                      backgroundImage: profile?.avatarUrl != null && profile!.avatarUrl!.isNotEmpty
                          ? NetworkImage(profile.avatarUrl!)
                          : null,
                      child: profile?.avatarUrl == null || profile!.avatarUrl!.isEmpty
                          ? Text(
                              displayName.isNotEmpty ? displayName[0].toUpperCase() : 'U',
                              style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w600),
                            )
                          : null,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(displayName, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: ink)),
                          Text(email, style: TextStyle(fontSize: 12, color: inkSoft)),
                          if (profile?.isArtisan == true) ...[
                            const SizedBox(height: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.accentBlue.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Text('Artisan / Guide', style: TextStyle(color: AppColors.accentBlue, fontSize: 10, fontWeight: FontWeight.bold)),
                            ),
                          ],
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const HugeIcon(icon: HugeIcons.strokeRoundedEdit02, color: AppColors.accentBlue, size: 20),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const EditProfileScreen()),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 28),
                _SettingsTile(
                  icon: themeMode == ThemeMode.dark ? HugeIcons.strokeRoundedSun01 : HugeIcons.strokeRoundedMoon02,
                  label: themeMode == ThemeMode.dark ? 'Passer en mode clair' : 'Passer en mode sombre',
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
                          MaterialPageRoute(builder: (_) => ExperienceDetailScreen(experience: exp)),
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
                    MaterialPageRoute(builder: (_) => const TravelJournalScreen()),
                  ),
                ),
                if (profile?.isArtisan == true)
                  _SettingsTile(
                    icon: HugeIcons.strokeRoundedAddCircle,
                    label: 'Publier une expérience',
                    ink: AppColors.accentBlue,
                    border: border,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const PublishExperienceScreen()),
                    ),
                  ),
                if (profile?.isArtisan == true)
                  _SettingsTile(
                    icon: HugeIcons.strokeRoundedLayers01,
                    label: 'Mes expériences',
                    ink: AppColors.accentBlue,
                    border: border,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const ArtisanExperiencesScreen()),
                    ),
                  ),
                if (profile?.isArtisan == true)
                  _SettingsTile(
                    icon: HugeIcons.strokeRoundedCalendar03,
                    label: 'Mon agenda',
                    ink: AppColors.accentBlue,
                    border: border,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const ArtisanCalendarScreen()),
                    ),
                  ),
                if (profile?.isAdmin == true)
                  _SettingsTile(
                    icon: HugeIcons.strokeRoundedPlay,
                    label: 'Vidéos immersives',
                    ink: ink,
                    border: border,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const AdminVideoScreen()),
                    ),
                  ),
                if (profile?.isAdmin == true)
                  _SettingsTile(
                    icon: HugeIcons.strokeRoundedCalendar03,
                    label: 'Gérer les événements',
                    ink: AppColors.accentBlue,
                    border: border,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const AdminEventsScreen()),
                    ),
                  ),
                _SettingsTile(icon: HugeIcons.strokeRoundedNotification01, label: 'Notifications', ink: ink, border: border, onTap: () {}),
                _SettingsTile(icon: HugeIcons.strokeRoundedHelpCircle, label: 'Aide & support', ink: ink, border: border, onTap: () {}),
                const SizedBox(height: 16),
                _SettingsTile(
                  icon: HugeIcons.strokeRoundedLogout01,
                  label: 'Déconnexion',
                  ink: AppColors.danger,
                  border: border,
                  onTap: () => ref.read(authProvider.notifier).signOut(),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _SettingsTile extends StatelessWidget {
  final dynamic icon;
  final String label;
  final Color ink;
  final Color border;
  final VoidCallback onTap;

  const _SettingsTile({required this.icon, required this.label, required this.ink, required this.border, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(border: Border.all(color: border), borderRadius: BorderRadius.circular(14)),
        child: Row(children: [HugeIcon(icon: icon, color: ink, size: 18), const SizedBox(width: 12), Text(label, style: TextStyle(fontSize: 14, color: ink, fontWeight: FontWeight.w500))]),
      ),
    );
  }
}
