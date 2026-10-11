import 'package:flutter/material.dart';

/// Shared motion for route pushes, tab changes and custom full-screen pages.
class YonwaPageTransition {
  YonwaPageTransition._();

  static const duration = Duration(milliseconds: 300);
  static const reverseDuration = Duration(milliseconds: 240);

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
}
