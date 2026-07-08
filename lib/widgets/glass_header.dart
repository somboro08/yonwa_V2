import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import '../core/constants/app_colors.dart';

/// Header avec effet de flou (glassmorphism) — compact et épuré.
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
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 16, 4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Ligne 1 : logo + icône recherche
                  Row(
                    children: [
                      Text(
                        'Béninexpé',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.3,
                          color: ink,
                        ),
                      ),
                      const Spacer(),
                      _HeaderIconButton(onTap: onSearchTap, icon: HugeIcons.strokeRoundedSearch01, ink: ink),
                    ],
                  ),
                  const SizedBox(height: 6),
                  // Ligne 2 : avatar/login + notifications + messages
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
            ),
          ),
        ),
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
