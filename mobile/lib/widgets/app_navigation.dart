import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import '../core/constants/app_colors.dart';

class NavDestination {
  final String label;
  final dynamic icon;
  const NavDestination(this.label, this.icon);
}

const List<NavDestination> kNavDestinations = [
  NavDestination('Accueil', HugeIcons.strokeRoundedHome01),
  NavDestination('Explorer', HugeIcons.strokeRoundedCompass01),
  NavDestination('Assistant', HugeIcons.strokeRoundedAiChat01),
  NavDestination('Réservations', HugeIcons.strokeRoundedCalendar03),
  NavDestination('Profil', HugeIcons.strokeRoundedUser),
];

/// Bottom nav mobile — le bouton assistant (index 2) est un FAB flottant
/// légèrement surélevé au milieu des 4 autres onglets (2 à gauche, 2 à droite).
class AppBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const AppBottomNav({super.key, required this.currentIndex, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurfaceRaised : AppColors.lightSurface;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final inkFaint = isDark ? AppColors.darkInkFaint : AppColors.lightInkFaint;

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
      child: Container(
        height: 76,
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: border),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(isDark ? 0.3 : 0.06), blurRadius: 24, offset: const Offset(0, 10))],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: List.generate(kNavDestinations.length, (i) {
            final dest = kNavDestinations[i];
            final active = i == currentIndex;
            final isFab = i == 2;

            if (isFab) {
              return Expanded(
                child: GestureDetector(
                  onTap: () => onTap(i),
                  behavior: HitTestBehavior.opaque,
                  child: SizedBox(
                    width: double.infinity,
                    height: 76,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Transform.translate(
                          offset: const Offset(0, -11),
                          child: Container(
                            width: 54,
                            height: 54,
                            decoration: BoxDecoration(
                              color: AppColors.accentBlue,
                              shape: BoxShape.circle,
                              boxShadow: [BoxShadow(color: AppColors.accentBlue.withOpacity(0.4), blurRadius: 16, offset: const Offset(0, 6))],
                            ),
                            child: HugeIcon(icon: dest.icon, color: Colors.white, size: 25),
                          ),
                        ),
                        Transform.translate(
                          offset: const Offset(0, -7),
                          child: const Text(
                            'IA',
                            style: TextStyle(color: AppColors.accentBlue, fontSize: 11, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }

            return Expanded(
              child: GestureDetector(
                onTap: () => onTap(i),
                behavior: HitTestBehavior.opaque,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    HugeIcon(icon: dest.icon, color: active ? ink : inkFaint, size: 24),
                    const SizedBox(height: 4),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(dest.label, style: TextStyle(fontSize: 11, color: active ? ink : inkFaint, fontWeight: active ? FontWeight.w600 : FontWeight.w400)),
                    ),
                  ],
                ),
              ),
            );
          }),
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
                  HugeIcon(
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
