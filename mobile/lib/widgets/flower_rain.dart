import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';

/// Pluie de fleurs jouée une fois pour célébrer un paiement.
class FlowerRain extends StatefulWidget {
  const FlowerRain({super.key});

  @override
  State<FlowerRain> createState() => _FlowerRainState();
}

class _FlowerRainState extends State<FlowerRain> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4200),
  )..forward();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: CustomPaint(painter: _FlowerPainter(_controller), size: Size.infinite),
      );
}

class _FlowerPainter extends CustomPainter {
  final Animation<double> progress;
  _FlowerPainter(this.progress) : super(repaint: progress);

  static const _colors = [
    AppColors.accentBlue,
    AppColors.accentRose,
    AppColors.accentGold,
    AppColors.success,
    Color(0xFF8E6CD1),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.value;
    if (t >= 1) return;
    final random = math.Random(7);
    final paint = Paint();
    for (var i = 0; i < 46; i++) {
      final delay = random.nextDouble() * .35;
      final speed = 1.1 + random.nextDouble() * .7;
      final startX = random.nextDouble() * size.width;
      final sway = 10 + random.nextDouble() * 28;
      final radius = 4 + random.nextDouble() * 5;
      final spin = random.nextDouble() * math.pi * 2;
      final color = _colors[random.nextInt(_colors.length)];
      final local = (t - delay) * speed;
      if (local <= 0) continue;
      final center = Offset(
        startX + math.sin(local * 7 + spin) * sway,
        -20 + local * (size.height + 40),
      );
      final opacity = t > .8 ? (1 - t) / .2 : 1.0;
      paint.color = color.withValues(alpha: opacity);
      for (var petal = 0; petal < 5; petal++) {
        final angle = spin + local * 4 + petal * math.pi * 2 / 5;
        canvas.drawCircle(
          center + Offset(math.cos(angle), math.sin(angle)) * radius,
          radius * .72,
          paint,
        );
      }
      paint.color = Colors.white.withValues(alpha: opacity);
      canvas.drawCircle(center, radius * .5, paint);
    }
  }

  @override
  bool shouldRepaint(_FlowerPainter old) => false;
}
