import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';
import '../core/icons/app_icons.dart';

/// Page secondaire (poussée au-dessus de l'accueil) : barre simple avec un
/// retour à gauche et un titre, pour les écrans qui n'ont pas leur propre
/// `Scaffold` (Explorer, Réservations, Solde…).
class SubPage extends StatelessWidget {
  final String title;
  final Widget child;

  const SubPage({super.key, required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final bg = isDark ? AppColors.darkBg : AppColors.lightBg;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        centerTitle: false,
        titleSpacing: 0,
        toolbarHeight: 64,
        leading: IconButton(
          tooltip: 'Retour',
          icon: AppIcon(icon: AppIcons.back, color: ink, size: 24),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Text(
          title,
          style: TextStyle(
              fontSize: 21, fontWeight: FontWeight.w700, color: ink),
        ),
      ),
      body: SafeArea(top: false, child: child),
    );
  }
}
