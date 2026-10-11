import 'package:flutter/material.dart';

const double _kDesktopBreakpoint = 720;

/// Affiche un sheet de façon adaptée à la taille d'écran :
/// - Mobile (< 720px) : bottom sheet classique qui monte du bas
/// - Desktop (≥ 720px) : dialog centré avec backdrop, largeur max 480px
Future<T?> showAdaptiveSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isDismissible = true,
  bool enableDrag = true,
}) {
  final width = MediaQuery.of(context).size.width;
  final isDesktop = width >= _kDesktopBreakpoint;

  if (isDesktop) {
    return showDialog<T>(
      context: context,
      barrierDismissible: isDismissible,
      barrierColor: Colors.black.withOpacity(0.45),
      builder: (ctx) => Center(
        child: Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 32, vertical: 48),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: builder(ctx),
            ),
          ),
        ),
      ),
    );
  }

  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    isDismissible: isDismissible,
    enableDrag: enableDrag,
    builder: builder,
  );
}
