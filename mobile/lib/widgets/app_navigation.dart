import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/icons/app_icons.dart';
import '../core/constants/app_colors.dart';

class NavDestination {
  final String label;
  final dynamic icon;
  const NavDestination(this.label, this.icon);
}

const List<NavDestination> kNavDestinations = [
  NavDestination('Accueil', AppIcons.home),
  NavDestination('Explorer', AppIcons.discover),
  NavDestination('Assistant', AppIcons.assistant),
  NavDestination('Réservations', AppIcons.calendar),
  NavDestination('Profil', AppIcons.user),
];

/// Bottom nav mobile : volontairement minimale — deux onglets seulement.
/// « Accueil » (les feeds) et « Menu » (le hub qui donne accès à Explorer,
/// Réservations, Assistant, Favoris…). Barre plate, grandes icônes à traits.
class AppBottomNav extends StatelessWidget {
  final int currentIndex; final ValueChanged<int> onTap; final int menuBadge;
  const AppBottomNav({super.key, required this.currentIndex, required this.onTap, this.menuBadge = 0});
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurfaceRaised : AppColors.lightSurface;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    return SafeArea(top: false, minimum: const EdgeInsets.fromLTRB(18, 0, 18, 8),
      child: Container(height: 62, padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(22), border: Border.all(color: border.withValues(alpha: 0.75)),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: isDark ? 0.24 : 0.09), blurRadius: 24, offset: const Offset(0, 8))]),
        child: Row(children: [
          Expanded(child: _NavItem(icon: AppIcons.home, label: 'Accueil', active: currentIndex == 0, onTap: () => onTap(0))),
          Expanded(child: _NavItem(icon: AppIcons.menu, label: 'Menu', active: currentIndex == 1, badge: menuBadge, onTap: () => onTap(1))),
          Expanded(child: _NavItem(icon: AppIcons.book, label: 'Carnet', active: currentIndex == 2, onTap: () => onTap(2))),
        ]),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon; final String label; final bool active; final int badge; final VoidCallback onTap;
  const _NavItem({required this.icon, required this.label, required this.active, required this.onTap, this.badge = 0});
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final inkSoft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;
    final selectedBg = isDark ? AppColors.darkSurface.withValues(alpha: 0.92) : AppColors.lightSurfaceRaised.withValues(alpha: 0.92);
    return Semantics(button: true, selected: active, label: label,
      child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () { HapticFeedback.selectionClick(); onTap(); },
        child: AnimatedContainer(duration: const Duration(milliseconds: 200), curve: Curves.easeOutCubic,
          margin: const EdgeInsets.symmetric(horizontal: 2), padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 8),
          decoration: BoxDecoration(color: active ? selectedBg : Colors.transparent, borderRadius: BorderRadius.circular(17)),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
            Stack(clipBehavior: Clip.none, children: [
              Icon(icon, size: 19, color: active ? AppColors.accentBlue : inkSoft),
              if (badge > 0) Positioned(right: -7, top: -6, child: Container(constraints: const BoxConstraints(minWidth: 15, minHeight: 15), padding: const EdgeInsets.symmetric(horizontal: 3),
                decoration: const BoxDecoration(color: Color(0xFFE5484D), shape: BoxShape.circle), alignment: Alignment.center,
                child: Text(badge > 9 ? '9+' : '$badge', style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w700)))),
            ]),
            const SizedBox(width: 6),
            Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, fontWeight: active ? FontWeight.w700 : FontWeight.w500, color: active ? ink : inkSoft))),
          ]),
        ),
      ),
    );
  }
}

/// Sidebar fixe web/desktop (>= 1200px) — 90px de large, icônes centrées.
class DesktopSidebar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const DesktopSidebar({super.key, required this.currentIndex, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurfaceRaised : AppColors.lightSurface;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final inkFaint = isDark ? AppColors.darkInkFaint : AppColors.lightInkFaint;

    return Container(
      width: 90,
      decoration: BoxDecoration(
        color: surface,
        border: Border(right: BorderSide(color: border)),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.03), blurRadius: 10, offset: const Offset(2, 0))],
      ),
      child: Column(
        children: [
          const SizedBox(height: 32),
          // Logo
          Text(
            'y.',
            style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: ink, letterSpacing: -1),
          ),
          const SizedBox(height: 40),
          // Menus
          Expanded(
            child: ListView.builder(
              padding: EdgeInsets.zero,
              itemCount: kNavDestinations.length,
              itemBuilder: (context, i) {
                final dest = kNavDestinations[i];
                final active = i == currentIndex;
                final isFab = i == 2;
                final isProfile = i == 4;

                if (isProfile) return const SizedBox.shrink(); // Handled at the bottom

                return _SidebarItem(
                  dest: dest,
                  active: active,
                  isPrimary: isFab,
                  ink: ink,
                  inkFaint: inkFaint,
                  onTap: () => onTap(i),
                );
              },
            ),
          ),
          // Profil en bas
          _SidebarItem(
            dest: kNavDestinations[4],
            active: currentIndex == 4,
            isPrimary: false,
            ink: ink,
            inkFaint: inkFaint,
            onTap: () => onTap(4),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  final NavDestination dest;
  final bool active;
  final bool isPrimary;
  final Color ink;
  final Color inkFaint;
  final VoidCallback onTap;

  const _SidebarItem({
    required this.dest,
    required this.active,
    required this.isPrimary,
    required this.ink,
    required this.inkFaint,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        height: 72,
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Barre verticale active
            AnimatedPositioned(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeInOut,
              left: 0,
              top: active ? 10 : 36,
              bottom: active ? 10 : 36,
              width: 3,
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.accentBlue,
                  borderRadius: const BorderRadius.only(topRight: Radius.circular(3), bottomRight: Radius.circular(3)),
                ),
              ),
            ),
            // Background et contenu
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.symmetric(horizontal: 10),
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                color: isPrimary
                    ? AppColors.accentBlue
                    : (active ? AppColors.accentBlue.withValues(alpha: 0.1) : Colors.transparent),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AppIcon(
                    icon: dest.icon,
                    color: isPrimary ? Colors.white : (active ? AppColors.accentBlue : inkFaint),
                    size: 22,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    dest.label,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                      color: isPrimary ? Colors.white : (active ? AppColors.accentBlue : inkFaint),
                    ),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
