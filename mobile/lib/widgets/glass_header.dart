import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/icons/app_icons.dart';
import '../core/constants/app_colors.dart';

const double _kDesktopBreakpoint = 720;

/// Header avec effet de flou, aligné sur une seule ligne sur mobile et desktop.
class GlassHeader extends StatelessWidget implements PreferredSizeWidget {
  final bool isAuthenticated;
  final String? userInitial;
  final VoidCallback onSearchTap;
  final VoidCallback onMessagesTap;
  final VoidCallback onAuthTap;
  final VoidCallback onAssistantTap;
  final VoidCallback? onProfileTap;

  const GlassHeader({
    super.key,
    required this.isAuthenticated,
    this.userInitial,
    required this.onSearchTap,
    required this.onMessagesTap,
    required this.onAuthTap,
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

  Widget _actionPill(Color ink, bool isDark, {double height = 44}) {
    final surface = isDark ? AppColors.darkSurfaceRaised : AppColors.lightSurface;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    return Container(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _PillAction(icon: AppIcons.chat, label: 'Chat', onTap: onMessagesTap, ink: ink),
          Container(width: 1, height: 20, color: border),
          _PillAction(icon: AppIcons.assistant, label: 'Griot', onTap: onAssistantTap, ink: ink),
          Container(width: 1, height: 20, color: border),
          _PillAction(icon: AppIcons.search, label: '', onTap: onSearchTap, ink: ink, iconSize: 18),
        ],
      ),
    );
  }

  /// Le champ ouvre une recherche superposée ; seul le bouton Griot
  /// déclenche l'assistant, sans détourner le tap sur le champ.
  Widget _buildSearchField(Color ink, bool isDark, {double height = 44}) {
    final surface = isDark ? AppColors.darkSurfaceRaised : AppColors.lightSurfaceRaised;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final soft = isDark ? AppColors.darkInkFaint : AppColors.lightInkFaint;
    return Material(
      color: surface,
      borderRadius: BorderRadius.circular(24),
      child: Container(
        height: height,
        padding: const EdgeInsets.only(left: 12, right: 5),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: border),
        ),
        child: Row(children: [
          AppIcon(icon: AppIcons.search, color: soft, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: InkWell(
              onTap: onSearchTap,
              borderRadius: BorderRadius.circular(18),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Rechercher...',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: soft, fontSize: 12.5),
                ),
              ),
            ),
          ),
          const SizedBox(width: 5),
          _GriotButton(onTap: onAssistantTap, ink: Colors.white, compact: height < 44),
        ]),
      ),
    );
  }

  Widget _buildDesktopLayout(Color ink, bool isDark) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 12, 32, 12),
      child: Row(children: [
        Expanded(child: _buildSearchField(ink, isDark, height: 46)),
        const SizedBox(width: 10),
        _PillAction(icon: AppIcons.chat, label: 'Chat', onTap: onMessagesTap, ink: ink),
        const SizedBox(width: 16),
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
      ]),
    );
  }

  Widget _buildMobileLayout(BuildContext context, Color ink, bool isDark) {
    final compact = MediaQuery.sizeOf(context).width < 360;
    final buttonSize = compact ? 38.0 : 42.0;
    return Padding(
      padding: EdgeInsets.fromLTRB(compact ? 9 : 13, 8, compact ? 7 : 10, 8),
      child: Row(children: [
        _drawerButton(isDark, ink, size: buttonSize),
        SizedBox(width: compact ? 5 : 8),
        _PillAction(
          icon: AppIcons.chat,
          label: 'Chat',
          onTap: onMessagesTap,
          ink: ink,
          compact: true,
        ),
        SizedBox(width: compact ? 5 : 8),
        Expanded(child: _buildSearchField(ink, isDark, height: buttonSize)),
      ]),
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
    this.compact = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color ink;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: compact ? 7 : 10, vertical: 8),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            AppIcon(icon: icon, color: ink, size: 16),
            const SizedBox(width: 4),
            Text(label, style: TextStyle(color: ink, fontSize: compact ? 11 : 12, fontWeight: FontWeight.w600)),
          ]),
        ),
      ),
    );
  }
}

class _GriotButton extends StatelessWidget {
  const _GriotButton({required this.onTap, required this.ink, required this.compact});
  final VoidCallback onTap;
  final Color ink;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.accentBlue,
      borderRadius: BorderRadius.circular(19),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(19),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: compact ? 9 : 12, vertical: compact ? 7 : 8),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const AppIcon(icon: AppIcons.assistant, color: Colors.white, size: 15),
            const SizedBox(width: 4),
            Text('Griot', style: TextStyle(color: ink, fontSize: 11.5, fontWeight: FontWeight.w700)),
          ]),
        ),
      ),
    );
  }
}
