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

/// Apparition réutilisable : fondu, translation directionnelle et léger rebond.
/// [offset] est exprimé en fraction de la taille du widget (ex. -0.15 = depuis la gauche).
class Appear extends StatefulWidget {
  const Appear({
    super.key,
    required this.index,
    required this.child,
    this.offset = const Offset(0, 0.08),
    this.scale = 1,
    this.duration = const Duration(milliseconds: 460),
    this.stagger = const Duration(milliseconds: 42),
  });

  final int index;
  final Widget child;
  final Offset offset;
  final double scale;
  final Duration duration;
  final Duration stagger;

  @override
  State<Appear> createState() => _AppearState();
}

class _AppearState extends State<Appear> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  Duration get _delay => widget.stagger * widget.index.clamp(0, 8);

  Duration get _totalDuration => _delay + widget.duration;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: _totalDuration,
    )..forward();
  }

  @override
  void didUpdateWidget(covariant Appear oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index != widget.index ||
        oldWidget.duration != widget.duration ||
        oldWidget.stagger != widget.stagger) {
      _controller
        ..duration = _totalDuration
        ..reset()
        ..forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return widget.child;
    }
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        // Le délai de cascade est intégré à la timeline du ticker :
        // aucun Future.delayed/Timer ne reste en attente dans les tests.
        final elapsed = _controller.value * _totalDuration.inMicroseconds;
        final animationDuration = widget.duration.inMicroseconds;
        final progress = animationDuration == 0
            ? 1.0
            : ((elapsed - _delay.inMicroseconds) / animationDuration)
                .clamp(0.0, 1.0);
        final fade = Curves.easeOutCubic.transform(progress);
        final slide = Curves.easeOutCubic.transform(progress);
        final bounce = Curves.easeOutBack.transform(progress);
        final scale = widget.scale + (1 - widget.scale) * bounce;
        return Opacity(
          opacity: fade,
          child: FractionalTranslation(
            translation: widget.offset * (1 - slide),
            child: Transform.scale(scale: scale, child: child),
          ),
        );
      },
    );
  }
}
