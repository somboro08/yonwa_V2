import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/icons/app_icons.dart';
import '../core/constants/app_colors.dart';

const double _kDesktopBreakpoint = 720;

/// Header avec effet de flou, aligné sur une seule ligne sur mobile et desktop.
class GlassHeader extends StatelessWidget implements PreferredSizeWidget {
  final bool isAuthenticated;
  final int notificationCount;
  final int messageCount;
  final String? userInitial;
  final VoidCallback onSearchTap;
  final VoidCallback onNotificationsTap;
  final VoidCallback onMessagesTap;
  final VoidCallback onAuthTap;
  final VoidCallback onCreateTap;
  final VoidCallback? onProfileTap;

  const GlassHeader({
    super.key,
    required this.isAuthenticated,
    this.userInitial,
    this.notificationCount = 0,
    this.messageCount = 0,
    required this.onSearchTap,
    required this.onNotificationsTap,
    required this.onMessagesTap,
    required this.onAuthTap,
    required this.onCreateTap,
    this.onProfileTap,
  });

  @override
  Size get preferredSize => const Size.fromHeight(72);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final bg =
        (isDark ? AppColors.darkBg : AppColors.lightBg).withValues(alpha: 0.78);
    final borderColor = (isDark ? AppColors.darkBorder : AppColors.lightBorder)
        .withValues(alpha: 0.55);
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
            child: isDesktop
                ? _buildDesktopLayout(ink, isDark)
                : _buildMobileLayout(context, ink, isDark),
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
                  color: isDark
                      ? AppColors.darkSurfaceRaised
                      : AppColors.lightSurface,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                      color: isDark
                          ? AppColors.darkBorder
                          : AppColors.lightBorder),
                ),
                child: Row(
                  children: [
                    AppIcon(
                        icon: AppIcons.search,
                        color: isDark
                            ? AppColors.darkInkFaint
                            : AppColors.lightInkFaint,
                        size: 18),
                    const SizedBox(width: 12),
                    Text('Rechercher des expériences...',
                        style: TextStyle(
                            color: isDark
                                ? AppColors.darkInkFaint
                                : AppColors.lightInkFaint,
                            fontSize: 13.5)),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 24),
          // Bouton Créer
          GestureDetector(
            onTap: onCreateTap,
            child: Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: AppColors.accentBlue,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: const [
                  AppIcon(
                      icon: AppIcons.add,
                      color: Colors.white,
                      size: 18),
                  SizedBox(width: 8),
                  Text('Créer',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ),
          const SizedBox(width: 16),
          _notificationButton(ink),
          const SizedBox(width: 12),
          _messagesButton(ink),
          const SizedBox(width: 20),
          if (isAuthenticated)
            GestureDetector(
              onTap: onProfileTap ?? onAuthTap,
              child: CircleAvatar(
                radius: 18,
                backgroundColor: AppColors.accentBlue,
                child: Text(
                  userInitial ?? 'U',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w600),
                ),
              ),
            )
          else
            GestureDetector(
              onTap: onAuthTap,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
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

  /// Layout mobile : bouton du drawer (profil + paramètres rapides) à gauche,
  /// marque, puis recherche / notifications / messages. Icônes à traits, sans
  /// cadre, avec une zone de toucher de 44 px.
  Widget _buildMobileLayout(BuildContext context, Color ink, bool isDark) {
    final compact = MediaQuery.sizeOf(context).width < 360;
    final buttonSize = compact ? 40.0 : 44.0;
    const iconSize = 22.0;
    return Padding(
      padding: EdgeInsets.fromLTRB(compact ? 10 : 14, 8, compact ? 6 : 10, 8),
      child: Row(
        children: [
          _drawerButton(isDark, ink, size: buttonSize),
          SizedBox(width: compact ? 8 : 12),
          Text(
            'Yonwa',
            style: GoogleFonts.sora(
              fontSize: compact ? 22 : 24,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.8,
              color: ink,
            ),
          ),
          const Spacer(),
          _HeaderIconButton(
              onTap: onSearchTap,
              icon: AppIcons.search,
              ink: ink,
              buttonSize: buttonSize,
              iconSize: iconSize,
              bordered: false,
              tooltip: 'Rechercher'),
          _notificationButton(ink,
              buttonSize: buttonSize, iconSize: iconSize, bordered: false),
          _messagesButton(ink,
              buttonSize: buttonSize, iconSize: iconSize, bordered: false),
        ],
      ),
    );
  }

  /// Avatar (connecté) ou icône utilisateur (invité) : ouvre le drawer.
  Widget _drawerButton(bool isDark, Color ink, {required double size}) {
    final onTap = onProfileTap ?? onAuthTap;
    if (isAuthenticated) {
      return Semantics(
        button: true,
        label: 'Ouvrir mon profil et les paramètres rapides',
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: SizedBox(
            width: size,
            height: size,
            child: Center(
              child: CircleAvatar(
                radius: size / 2 - 4,
                backgroundColor: AppColors.accentBlue,
                child: Text(userInitial ?? 'U',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w700)),
              ),
            ),
          ),
        ),
      );
    }
    return _HeaderIconButton(
      onTap: onTap,
      icon: AppIcons.user,
      ink: ink,
      buttonSize: size,
      iconSize: 22,
      bordered: false,
      tooltip: 'Mon compte',
    );
  }

  Widget _notificationButton(Color ink,
          {double buttonSize = 36,
          double iconSize = 18,
          bool bordered = true}) =>
      Stack(clipBehavior: Clip.none, children: [
        _HeaderIconButton(
            onTap: onNotificationsTap,
            icon: AppIcons.bell,
            ink: ink,
            buttonSize: buttonSize,
            iconSize: iconSize,
            bordered: bordered,
            tooltip: 'Notifications'),
        if (notificationCount > 0)
          Positioned(
              right: bordered ? 0 : 4,
              top: bordered ? 0 : 4,
              child: Container(
                constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                padding: const EdgeInsets.symmetric(horizontal: 4),
                decoration: const BoxDecoration(
                    color: Color(0xFFE5484D), shape: BoxShape.circle),
                alignment: Alignment.center,
                child: Text(notificationCount > 9 ? '9+' : '$notificationCount',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.w700)),
              )),
      ]);

  Widget _messagesButton(Color ink,
          {double buttonSize = 36,
          double iconSize = 18,
          bool bordered = true}) =>
      Stack(clipBehavior: Clip.none, children: [
        _HeaderIconButton(
            onTap: onMessagesTap,
            icon: AppIcons.message,
            ink: ink,
            buttonSize: buttonSize,
            iconSize: iconSize,
            bordered: bordered,
            tooltip: 'Messages'),
        if (messageCount > 0)
          Positioned(
            right: bordered ? -2 : 2,
            top: bordered ? -3 : 2,
            child: Container(
              constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
              padding: const EdgeInsets.symmetric(horizontal: 4),
              decoration: const BoxDecoration(
                  color: Color(0xFFE5484D), shape: BoxShape.circle),
              alignment: Alignment.center,
              child: Text(messageCount > 9 ? '9+' : '$messageCount',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 9,
                      fontWeight: FontWeight.w700)),
            ),
          ),
      ]);
}

class _HeaderIconButton extends StatelessWidget {
  final VoidCallback onTap;
  final dynamic icon;
  final Color ink;
  final double buttonSize;
  final double iconSize;
  final bool bordered;
  final String? tooltip;

  const _HeaderIconButton(
      {required this.onTap,
      required this.icon,
      required this.ink,
      this.buttonSize = 36,
      this.iconSize = 18,
      this.bordered = true,
      this.tooltip});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final button = GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        width: buttonSize,
        height: buttonSize,
        decoration: bordered
            ? BoxDecoration(
                border: Border.all(
                    color:
                        isDark ? AppColors.darkBorder : AppColors.lightBorder,
                    width: 0.8),
                borderRadius: BorderRadius.circular(10),
              )
            : null,
        child: Center(child: AppIcon(icon: icon, color: ink, size: iconSize)),
      ),
    );
    if (tooltip == null) return button;
    return Semantics(button: true, label: tooltip, child: button);
  }
}
