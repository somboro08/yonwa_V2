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
  final VoidCallback onAssistantTap;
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
    required this.onAssistantTap,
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

  /// Barre de recherche unifiée : les accès Chat et Griot sont intégrés
  /// dans le même champ visuel que la recherche.
  Widget _actionPill(Color ink, bool isDark, {double height = 44}) {
    final surface = isDark ? AppColors.darkSurfaceRaised : AppColors.lightSurface;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    return Container(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 7),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _PillAction(
            icon: AppIcons.chat,
            label: 'Chat',
            onTap: onMessagesTap,
            ink: ink,
          ),
          Container(width: 1, height: 22, color: border),
          _PillAction(
            icon: AppIcons.assistant,
            label: 'Griot',
            onTap: onAssistantTap,
            ink: ink,
          ),
          Container(width: 1, height: 22, color: border),
          _PillAction(
            icon: AppIcons.search,
            label: '',
            onTap: onSearchTap,
            ink: ink,
            iconSize: 19,
          ),
        ],
      ),
    );
  }

  /// Layout desktop : recherche et accès Chat/Griot regroupés dans le champ.
  Widget _buildDesktopLayout(Color ink, bool isDark) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 12, 32, 12),
      child: Row(
        children: [
          Expanded(
            child: Container(
              height: 46,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkSurfaceRaised : AppColors.lightSurface,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: onSearchTap,
                      child: Row(
                        children: [
                          AppIcon(icon: AppIcons.search, color: ink, size: 18),
                          const SizedBox(width: 10),
                          Text(
                            'Rechercher une expérience...',
                            style: TextStyle(
                              color: isDark ? AppColors.darkInkFaint : AppColors.lightInkFaint,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  _PillAction(icon: AppIcons.chat, label: 'Chat', onTap: onMessagesTap, ink: ink),
                  const SizedBox(width: 8),
                  _PillAction(icon: AppIcons.assistant, label: 'Griot', onTap: onAssistantTap, ink: ink),
                ],
              ),
            ),
          ),
          const SizedBox(width: 20),
          if (isAuthenticated)
            GestureDetector(
              onTap: onProfileTap ?? onAuthTap,
              child: CircleAvatar(
                radius: 19,
                backgroundColor: AppColors.accentBlue,
                child: Text(userInitial ?? 'U', style: const TextStyle(
                  color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600,
                )),
              ),
            )
          else
            GestureDetector(
              onTap: onAuthTap,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                decoration: BoxDecoration(color: ink, borderRadius: BorderRadius.circular(20)),
                child: Text('Se connecter', style: TextStyle(
                  color: isDark ? AppColors.darkBg : AppColors.lightBg,
                  fontSize: 13, fontWeight: FontWeight.w600,
                )),
              ),
            ),
        ],
      ),
    );
  }

  /// Sur mobile, le profil reste à gauche et Chat/Griot/recherche tiennent
  /// dans un seul champ compact à droite.
  Widget _buildMobileLayout(BuildContext context, Color ink, bool isDark) {
    final compact = MediaQuery.sizeOf(context).width < 360;
    final buttonSize = compact ? 38.0 : 42.0;
    return Padding(
      padding: EdgeInsets.fromLTRB(compact ? 9 : 13, 8, compact ? 7 : 10, 8),
      child: Row(
        children: [
          _drawerButton(isDark, ink, size: buttonSize),
          const SizedBox(width: 7),
          Text(
            'Yonwa',
            style: GoogleFonts.sora(
              fontSize: compact ? 19 : 21,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.8,
              color: ink,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(child: _actionPill(ink, isDark, height: buttonSize)),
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

class _PillAction extends StatelessWidget {
  const _PillAction({
    required this.icon,
    required this.label,
    required this.onTap,
    required this.ink,
    this.iconSize = 16,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color ink;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: label.isEmpty ? 9 : 7, vertical: 7),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppIcon(icon: icon, color: ink, size: iconSize),
            if (label.isNotEmpty) ...[
              const SizedBox(width: 4),
              Text(label, style: TextStyle(color: ink, fontSize: 11.5, fontWeight: FontWeight.w600)),
            ],
          ],
        ),
      ),
    );
  }
}
