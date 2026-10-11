import 'package:flutter/material.dart';

const double _kDesktopBreakpoint = 720;

/// Système de toast adaptatif :
/// - Desktop : notification en haut à droite (slide depuis la droite)
/// - Mobile : SnackBar classique en bas
class AppToast {
  static OverlayEntry? _current;

  static void show(
    BuildContext context,
    String message, {
    bool isError = false,
    Duration duration = const Duration(seconds: 3),
  }) {
    final width = MediaQuery.of(context).size.width;
    final isDesktop = width >= _kDesktopBreakpoint;

    if (!isDesktop) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? const Color(0xFFEF4444) : const Color(0xFF1D1D1D),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        ),
      );
      return;
    }

    // Desktop: overlay en haut à droite
    _current?.remove();

    final overlayState = Overlay.of(context);
    late OverlayEntry entry;

    entry = OverlayEntry(
      builder: (_) => _DesktopToast(
        message: message,
        isError: isError,
        onDismiss: () {
          entry.remove();
          _current = null;
        },
      ),
    );

    _current = entry;
    overlayState.insert(entry);

    Future.delayed(duration, () {
      if (entry.mounted) {
        entry.remove();
        _current = null;
      }
    });
  }
}

class _DesktopToast extends StatefulWidget {
  final String message;
  final bool isError;
  final VoidCallback onDismiss;

  const _DesktopToast({
    required this.message,
    required this.isError,
    required this.onDismiss,
  });

  @override
  State<_DesktopToast> createState() => _DesktopToastState();
}

class _DesktopToastState extends State<_DesktopToast>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<Offset> _slide;
  late Animation<double> _fade;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 280));
    _slide = Tween<Offset>(begin: const Offset(1, 0), end: Offset.zero)
        .animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOut));
    _fade = CurvedAnimation(parent: _ctrl, curve: Curves.easeOut);
    _ctrl.forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = widget.isError ? const Color(0xFFEF4444) : (isDark ? const Color(0xFF1D1D1D) : Colors.white);
    final fg = widget.isError ? Colors.white : (isDark ? Colors.white : const Color(0xFF111111));
    final shadow = isDark ? Colors.black38 : Colors.black12;

    return Positioned(
      top: 80,
      right: 24,
      child: SlideTransition(
        position: _slide,
        child: FadeTransition(
          opacity: _fade,
          child: Material(
            color: Colors.transparent,
            child: GestureDetector(
              onTap: widget.onDismiss,
              child: Container(
                constraints: const BoxConstraints(maxWidth: 300, minWidth: 200),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: widget.isError
                        ? Colors.transparent
                        : (isDark ? const Color(0xFF333333) : const Color(0xFFE5E5E5)),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: shadow,
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      widget.isError ? Icons.error_outline_rounded : Icons.check_circle_outline_rounded,
                      color: widget.isError ? Colors.white : const Color(0xFF22C55E),
                      size: 16,
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        widget.message,
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: fg),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
