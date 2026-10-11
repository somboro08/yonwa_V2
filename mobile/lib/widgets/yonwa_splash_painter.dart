import 'package:flutter/material.dart';

/// Quelques voiles diffus, limités aux derniers pixels du visuel du splash.
/// Les cercles sont dessinés avec un shader radial plutôt qu'un blur plein écran.
class YonwaSplashPainter extends CustomPainter {
  YonwaSplashPainter();

  static const _particles = <(double, double, double, double)>[
    (0.08, 0.82, 15, 0.12),
    (0.21, 0.54, 10, 0.10),
    (0.36, 0.91, 19, 0.13),
    (0.52, 0.67, 12, 0.09),
    (0.68, 0.88, 17, 0.12),
    (0.83, 0.58, 11, 0.09),
    (0.95, 0.82, 16, 0.11),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    for (final (x, y, radius, opacity) in _particles) {
      final center = Offset(size.width * x, size.height * y);
      final rect = Rect.fromCircle(center: center, radius: radius);
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.white.withValues(alpha: opacity),
            Colors.white.withValues(alpha: opacity * 0.42),
            Colors.white.withValues(alpha: 0),
          ],
          stops: const [0, 0.42, 1],
        ).createShader(rect);
      canvas.drawCircle(center, radius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant YonwaSplashPainter oldDelegate) => false;
}
