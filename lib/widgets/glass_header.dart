import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hugeicons/hugeicons.dart';
import '../core/constants/app_colors.dart';

const double _kDesktopBreakpoint = 720;

/// Header avec effet de flou (glassmorphism) — compact et épuré.
/// Sur desktop, tout est sur une seule ligne ; sur mobile, 2 lignes empilées.
class GlassHeader extends StatelessWidget implements PreferredSizeWidget {
  final bool isAuthenticated;
  final String? userInitial;
  final VoidCallback onSearchTap;
  final VoidCallback onNotificationsTap;
  final VoidCallback onMessagesTap;
  final VoidCallback onAuthTap;

  const GlassHeader({
    super.key,
    required this.isAuthenticated,
    this.userInitial,
    required this.onSearchTap,
    required this.onNotificationsTap,
    required this.onMessagesTap,
    required this.onAuthTap,
  });

  @override
  Size get preferredSize => const Size.fromHeight(88);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final bg = (isDark ? AppColors.darkBg : AppColors.lightBg).withValues(alpha: 0.78);
    final borderColor = (isDark ? AppColors.darkBorder : AppColors.lightBorder).withValues(alpha: 0.55);
    final isDesktop = MediaQuery.of(context).size.width >= _kDesktopBreakpoint;

    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          decoration: BoxDecoration(
            color: bg,
            border: Border(bottom: BorderSide(color: borderColor, width: 0.8)),
          ),
          child: SafeArea(
            bottom: false,
            child: isDesktop ? _buildDesktopLayout(ink, isDark) : _buildMobileLayout(ink, isDark),
          ),
        ),
      ),
    );
  }

  /// Layout desktop : barre de recherche, créer, actions. (Logo est dans la sidebar)
  Widget _buildDesktopLayout(Color ink, bool isDark) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 12, 32, 12),
      child: Row(
        children: [
          // Grande barre de recherche (fake input)
          Expanded(
            child: GestureDetector(
              onTap: onSearchTap,
              child: Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkSurfaceRaised : AppColors.lightSurface,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                ),
                child: Row(
                  children: [
                    HugeIcon(icon: HugeIcons.strokeRoundedSearch01, color: isDark ? AppColors.darkInkFaint : AppColors.lightInkFaint, size: 18),
                    const SizedBox(width: 12),
                    Text('Rechercher des expériences...', style: TextStyle(color: isDark ? AppColors.darkInkFaint : AppColors.lightInkFaint, fontSize: 13.5)),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 24),
          // Bouton Créer
          GestureDetector(
            onTap: () {}, // À implémenter plus tard
            child: Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: AppColors.accentBlue,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: const [
                  HugeIcon(icon: HugeIcons.strokeRoundedAdd01, color: Colors.white, size: 18),
                  SizedBox(width: 8),
                  Text('Créer', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ),
          const SizedBox(width: 16),
          _HeaderIconButton(onTap: onNotificationsTap, icon: HugeIcons.strokeRoundedNotification01, ink: ink),
          const SizedBox(width: 12),
          _HeaderIconButton(onTap: onMessagesTap, icon: HugeIcons.strokeRoundedMessage01, ink: ink),
          const SizedBox(width: 20),
          if (isAuthenticated)
            CircleAvatar(
              radius: 18,
              backgroundColor: AppColors.accentBlue,
              child: Text(
                userInitial ?? 'U',
                style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600),
              ),
            )
          else
            GestureDetector(
              onTap: onAuthTap,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: ink,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'Se connecter',
                  style: TextStyle(
                    color: isDark ? AppColors.darkBg : AppColors.lightBg,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Layout mobile : 2 lignes empilées (logo+ligne 1, actions+ligne 2).
  Widget _buildMobileLayout(Color ink, bool isDark) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 16, 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Text(
                'yonwa',
                style: GoogleFonts.sora(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.4,
                  color: ink,
                ),
              ),
              const Spacer(),
              _HeaderIconButton(onTap: onSearchTap, icon: HugeIcons.strokeRoundedSearch01, ink: ink),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              if (isAuthenticated)
                CircleAvatar(
                  radius: 13,
                  backgroundColor: AppColors.accentBlue,
                  child: Text(
                    userInitial ?? 'U',
                    style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                  ),
                )
              else
                GestureDetector(
                  onTap: onAuthTap,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                    decoration: BoxDecoration(
                      color: ink,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      'Se connecter',
                      style: TextStyle(
                        color: isDark ? AppColors.darkBg : AppColors.lightBg,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              const Spacer(),
              _HeaderIconButton(onTap: onNotificationsTap, icon: HugeIcons.strokeRoundedNotification01, ink: ink),
              const SizedBox(width: 6),
              _HeaderIconButton(onTap: onMessagesTap, icon: HugeIcons.strokeRoundedMessage01, ink: ink),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeaderIconButton extends StatelessWidget {
  final VoidCallback onTap;
  final dynamic icon;
  final Color ink;

  const _HeaderIconButton({required this.onTap, required this.icon, required this.ink});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder, width: 0.8),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Center(child: HugeIcon(icon: icon, color: ink, size: 15)),
      ),
    );
  }
}
