import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/constants/app_colors.dart';
import '../core/icons/app_icons.dart';
import '../core/navigation/yonwa_page_transition.dart';

/// Deuxième onglet de la barre du bas (mobile) : le hub qui donne accès à
/// toutes les autres sections (Explorer, Réservations, Assistant, Favoris…).
class MenuScreen extends StatelessWidget {
  final int unreadNotifications;
  final int unreadMessages;
  final VoidCallback onExplore;
  final VoidCallback onBookings;
  final VoidCallback onAssistant;
  final VoidCallback onVoice;
  final VoidCallback onFavorites;
  final VoidCallback onJournal;
  final VoidCallback onMessages;
  final VoidCallback onNotifications;

  const MenuScreen({
    super.key,
    this.unreadNotifications = 0,
    this.unreadMessages = 0,
    required this.onExplore,
    required this.onBookings,
    required this.onAssistant,
    required this.onVoice,
    required this.onFavorites,
    required this.onJournal,
    required this.onMessages,
    required this.onNotifications,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;

    final items = <_MenuItem>[
      _MenuItem(AppIcons.discover, 'Explorer', 'Toutes les expériences',
          onExplore),
      _MenuItem(AppIcons.calendar, 'Réservations', 'Billets et créneaux',
          onBookings),
      _MenuItem(AppIcons.heart, 'Favoris', 'Tes coups de cœur', onFavorites),
      _MenuItem(AppIcons.location, 'Carnet de voyage', 'Tes souvenirs',
          onJournal),
      _MenuItem(AppIcons.message, 'Messages', 'Échange avec les guides',
          onMessages,
          badge: unreadMessages),
      _MenuItem(AppIcons.bell, 'Notifications', 'Ce qui est nouveau',
          onNotifications,
          badge: unreadNotifications),
      _MenuItem(AppIcons.mic, 'Assistant vocal', 'Parle, on t\'écoute',
          onVoice),
    ];

    final rows = <Widget>[];
    for (var i = 0; i < items.length; i += 2) {
      final left = items[i];
      final right = i + 1 < items.length ? items[i + 1] : null;
      rows.add(Appear(
        index: i ~/ 2 + 1,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _MenuTile(item: left)),
                const SizedBox(width: 12),
                Expanded(
                  child: right == null
                      ? const SizedBox.shrink()
                      : _MenuTile(item: right),
                ),
              ],
            ),
          ),
        ),
      ));
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: [
        Text(
          'Menu',
          style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
              color: ink),
        ),
        const SizedBox(height: 18),
        Appear(index: 0, child: _AssistantCard(onTap: onAssistant)),
        const SizedBox(height: 14),
        ...rows,
      ],
    );
  }
}

class _MenuItem {
  final IconData icon;
  final String label;
  final String subtitle;
  final VoidCallback onTap;
  final int badge;

  const _MenuItem(this.icon, this.label, this.subtitle, this.onTap,
      {this.badge = 0});
}

class _AssistantCard extends StatelessWidget {
  final VoidCallback onTap;

  const _AssistantCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.accentBlue,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.22),
                  shape: BoxShape.circle,
                ),
                child: const Center(
                  child: AppIcon(
                      icon: AppIcons.assistant, color: Colors.white, size: 28),
                ),
              ),
              const SizedBox(width: 16),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Assistant Griot',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 19,
                          fontWeight: FontWeight.w700),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Pose tes questions, laisse-toi guider.',
                      style: TextStyle(
                          color: Colors.white, fontSize: 14, height: 1.25),
                    ),
                  ],
                ),
              ),
              const AppIcon(
                  icon: AppIcons.chevronRight, color: Colors.white, size: 22),
            ],
          ),
        ),
      ),
    );
  }
}

class _MenuTile extends StatelessWidget {
  final _MenuItem item;

  const _MenuTile({required this.item});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface =
        isDark ? AppColors.darkSurfaceRaised : AppColors.lightSurface;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final inkSoft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;

    return Material(
      color: surface,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () {
          HapticFeedback.selectionClick();
          item.onTap();
        },
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: border),
          ),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      color: AppColors.accentBlue.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: AppIcon(
                          icon: item.icon,
                          color: AppColors.accentBlue,
                          size: 26),
                    ),
                  ),
                  if (item.badge > 0)
                    Positioned(
                      right: -4,
                      top: -4,
                      child: Container(
                        constraints:
                            const BoxConstraints(minWidth: 20, minHeight: 20),
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        decoration: const BoxDecoration(
                          color: Color(0xFFE5484D),
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          item.badge > 9 ? '9+' : '${item.badge}',
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: ink),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style:
                        TextStyle(fontSize: 13, color: inkSoft, height: 1.25),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
