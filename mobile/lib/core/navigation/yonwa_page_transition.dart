import 'package:flutter/material.dart';

/// Shared motion for route pushes, tab changes and custom full-screen pages.
class YonwaPageTransition {
  YonwaPageTransition._();

  static const duration = Duration(milliseconds: 340);
  static const reverseDuration = Duration(milliseconds: 280);

  /// Transition des changements d'écran sur place (onglets, splash → accueil) :
  /// fondu + très léger glissement.
  static Widget build({
    required BuildContext context,
    required Animation<double> animation,
    required Widget child,
  }) {
    if (MediaQuery.maybeOf(context)?.disableAnimations ?? false) return child;

    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    final slide = Tween<Offset>(
      begin: const Offset(0.025, 0.012),
      end: Offset.zero,
    ).animate(curved);
    final scale = Tween<double>(begin: 0.99, end: 1).animate(curved);

    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: slide,
        child: ScaleTransition(scale: scale, child: child),
      ),
    );
  }

  /// Transition des pages poussées (Navigator.push) : la nouvelle page glisse
  /// depuis la droite avec un fondu pendant que la précédente recule
  /// légèrement (parallaxe) — le même ressenti que dans l'app Garde.
  static Widget buildRoute({
    required BuildContext context,
    required Animation<double> animation,
    required Animation<double> secondaryAnimation,
    required Widget child,
  }) {
    if (MediaQuery.maybeOf(context)?.disableAnimations ?? false) return child;

    final inCurve = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    final outCurve = CurvedAnimation(
      parent: secondaryAnimation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    return SlideTransition(
      position: Tween<Offset>(begin: Offset.zero, end: const Offset(-0.18, 0))
          .animate(outCurve),
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(1, 0), end: Offset.zero)
            .animate(inCurve),
        child: FadeTransition(opacity: inCurve, child: child),
      ),
    );
  }
}

/// Apparition douce (fondu + léger glissement vers le haut), échelonnée selon
/// [index] pour les premiers éléments d'une liste.
class Appear extends StatelessWidget {
  const Appear({super.key, required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (index > 8 || MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 260 + index * 40),
      curve: Curves.easeOutCubic,
      builder: (context, v, child) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, (1 - v) * 14), child: child),
      ),
      child: child,
    );
  }
}
