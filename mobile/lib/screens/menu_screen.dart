import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/constants/app_colors.dart';
import '../core/icons/app_icons.dart';
import '../core/navigation/yonwa_page_transition.dart';

/// Hub mobile : chaque accès est présenté dans une carte illustrée.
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
      _MenuItem('Explorer', AppIcons.discover, 'assets/images/categories/culture.png', onExplore),
      _MenuItem('Réservations', AppIcons.calendar, 'assets/images/categories/gastronomie.png', onBookings),
      _MenuItem('Favoris', AppIcons.heart, 'assets/images/categories/artisanat.png', onFavorites),
      _MenuItem('Carnet de voyage', AppIcons.location, 'assets/images/categories/danse.png', onJournal),
      _MenuItem('Assistant vocal', AppIcons.mic, 'assets/images/yonwa_cultural_image_dusty.jpg', onVoice),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
      children: [
        Text('Menu', style: TextStyle(fontSize: 27, fontWeight: FontWeight.w800, letterSpacing: -0.5, color: ink)),
        const SizedBox(height: 16),
        _AccountSummary(onTap: onAssistant),
        const SizedBox(height: 20),
        Text('Tous les services', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: ink)),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: items.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.18,
          ),
          itemBuilder: (context, index) => Appear(
            index: index,
            child: _MenuImageTile(item: items[index]),
          ),
        ),
      ],
    );
  }
}

class _MenuItem {
  const _MenuItem(this.title, this.icon, this.image, this.onTap);
  final String title;
  final IconData icon;
  final String image;
  final VoidCallback onTap;
}

class _AccountSummary extends StatelessWidget {
  const _AccountSummary({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final surface = isDark ? AppColors.darkSurfaceRaised : AppColors.lightSurface;
    return Material(
      color: surface,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(children: [
            Container(
              width: 48, height: 48,
              decoration: BoxDecoration(color: AppColors.accentBlue.withValues(alpha: .13), shape: BoxShape.circle),
              child: const AppIcon(icon: AppIcons.assistant, color: AppColors.accentBlue, size: 24),
            ),
            const SizedBox(width: 13),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Assistant Griot', style: TextStyle(color: ink, fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(height: 3),
              Text('Découvre et prépare tes expériences', style: TextStyle(color: ink.withValues(alpha: .62), fontSize: 12.5)),
            ])),
            const AppIcon(icon: AppIcons.chevronRight, color: AppColors.accentBlue, size: 20),
          ]),
        ),
      ),
    );
  }
}

class _MenuImageTile extends StatelessWidget {
  const _MenuImageTile({required this.item});
  final _MenuItem item;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.darkSurfaceRaised,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          item.onTap();
        },
        child: Stack(fit: StackFit.expand, children: [
          Image.asset(item.image, fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Container(color: AppColors.accentBlue)),
          const DecoratedBox(decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
              colors: [Colors.transparent, Color(0xD9000000)], stops: [0.25, 1]),
          )),
          Positioned(
            left: 13, right: 10, bottom: 13,
            child: Row(children: [
              AppIcon(icon: item.icon, color: Colors.white, size: 18),
              const SizedBox(width: 7),
              Expanded(child: Text(item.title, maxLines: 2, overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700))),
            ]),
          ),
        ]),
      ),
    );
  }
}
