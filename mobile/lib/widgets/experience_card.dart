import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../core/icons/app_icons.dart';
import '../core/constants/app_colors.dart';
import '../models/experience.dart';
import 'skeleton_loader.dart';

/// Carte d'expérience : image de fond, accroche, nom du guide.
/// Ombre intérieure légère pour la profondeur, sans casser le rendu plat.
class _ExperienceInnerShadowPainter extends CustomPainter {
  const _ExperienceInnerShadowPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size; final paint = Paint();
    canvas.drawRect(rect, paint..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x30000000), Colors.transparent, Color(0x44000000)], stops: [0, 0.2, 1]).createShader(rect));
    canvas.drawRect(rect, paint..shader = const LinearGradient(begin: Alignment.centerLeft, end: Alignment.centerRight, colors: [Color(0x20000000), Colors.transparent, Color(0x20000000)], stops: [0, 0.18, 1]).createShader(rect));
  }
  @override
  bool shouldRepaint(covariant _ExperienceInnerShadowPainter oldDelegate) => false;
}

class ExperienceCard extends StatelessWidget {
  final Experience experience;
  final VoidCallback onTap;
  final bool expanded;

  final double? height;

  const ExperienceCard({super.key, required this.experience, required this.onTap, this.expanded = false, this.height});

  @override
  Widget build(BuildContext context) {
    final categoryColor = AppColors.categoryColor(experience.category);
    final cardHeight = height ?? (expanded ? 260.0 : 220.0);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: cardHeight,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), color: AppColors.lightSurfaceRaised),
        child: Stack(
          fit: StackFit.expand,
          children: [
            CachedNetworkImage(
              imageUrl: experience.images.first,
              fit: BoxFit.cover,
              placeholder: (context, url) => const SkeletonBox(height: double.infinity, borderRadius: BorderRadius.zero),
              errorWidget: (context, url, error) => Container(color: AppColors.lightSurfaceRaised),
            ),
            Container(decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Colors.black54], stops: [0.4, 1.0]))),
            const Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _ExperienceInnerShadowPainter()))),
            Container(
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), border: Border.all(color: Colors.white.withOpacity(0.08), width: 1)),
            ),
            Positioned(
              top: 14,
              left: 14,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(color: categoryColor, borderRadius: BorderRadius.circular(20)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const AppIcon(icon: AppIcons.location, color: Colors.white, size: 12),
                    const SizedBox(width: 4),
                    Text(experience.city, style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 16,
              right: 16,
              bottom: 14,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(experience.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 3),
                  Text(experience.tagline, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white.withOpacity(0.9), fontSize: 13)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 10,
                        backgroundColor: categoryColor,
                        child: Text(experience.guideName.isNotEmpty ? experience.guideName[0] : '?', style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w600)),
                      ),
                      const SizedBox(width: 6),
                      Text(experience.guideName, style: TextStyle(color: Colors.white.withOpacity(0.85), fontSize: 12)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
