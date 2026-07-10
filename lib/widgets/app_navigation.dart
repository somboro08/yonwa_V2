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
  NavDestination('Réservations', HugeIcons.strokeRoundedCalendar03),
  NavDestination('Assistant', HugeIcons.strokeRoundedAiChat01),
  NavDestination('Profil', HugeIcons.strokeRoundedUser),
];

/// Bottom nav mobile — le bouton assistant (index 3) est un FAB flottant
/// légèrement surélevé plutôt qu'un onglet plat.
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
        height: 68,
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
            final isFab = i == 3;

            if (isFab) {
              return GestureDetector(
                onTap: () => onTap(i),
                child: Transform.translate(
                  offset: const Offset(0, -14),
                  child: Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      color: AppColors.accentBlue,
                      shape: BoxShape.circle,
                      boxShadow: [BoxShadow(color: AppColors.accentBlue.withOpacity(0.4), blurRadius: 16, offset: const Offset(0, 6))],
                    ),
                    child: HugeIcon(icon: dest.icon, color: Colors.white, size: 22),
                  ),
                ),
              );
            }

            return GestureDetector(
              onTap: () => onTap(i),
              behavior: HitTestBehavior.opaque,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  HugeIcon(icon: dest.icon, color: active ? ink : inkFaint, size: 21),
                  const SizedBox(height: 3),
                  Text(dest.label, style: TextStyle(fontSize: 9.5, color: active ? ink : inkFaint, fontWeight: active ? FontWeight.w600 : FontWeight.w400)),
                ],
              ),
            );
          }),
        ),
      ),
    );
  }
}

/// Sidebar flottante web — large avec icônes + labels sur desktop.
class AppSidebar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const AppSidebar({super.key, required this.currentIndex, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurfaceRaised : AppColors.lightSurface;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final inkFaint = isDark ? AppColors.darkInkFaint : AppColors.lightInkFaint;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 12),
      child: Container(
        width: 200,
        padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 12),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: border),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(isDark ? 0.35 : 0.06), blurRadius: 30, offset: const Offset(0, 12))],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 20),
              child: Text(
                'yonwa',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: ink, letterSpacing: -0.5),
              ),
            ),
            ...List.generate(kNavDestinations.length, (i) {
              final dest = kNavDestinations[i];
              final active = i == currentIndex;
              final isFab = i == 3;

              return Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: GestureDetector(
                  onTap: () => onTap(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: isFab
                          ? AppColors.accentBlue
                          : (active ? AppColors.accentBlue.withOpacity(0.10) : Colors.transparent),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        HugeIcon(
                          icon: dest.icon,
                          color: isFab ? Colors.white : (active ? AppColors.accentBlue : inkFaint),
                          size: 20,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            dest.label,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                              color: isFab ? Colors.white : (active ? AppColors.accentBlue : inkFaint),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}
