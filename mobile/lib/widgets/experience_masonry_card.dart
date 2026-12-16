import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../core/icons/app_icons.dart';
import '../core/constants/app_colors.dart';
import '../models/experience.dart';
import 'skeleton_loader.dart';

/// Card d'expérience au style détaillé Masonry :
/// 1. Grande image immersive en haut avec coins supérieurs arrondis
/// 2. Ville centrée dans un badge discret, sans aplat coloré
/// 3. Zone d'information blanche
/// 4. Titre en noir, bold et très lisible
/// 5. Titre, détails et bouton de réservation sans badges superflus.
class _MasonryInnerShadowPainter extends CustomPainter {
  const _MasonryInnerShadowPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size; final paint = Paint();
    canvas.drawRect(rect, paint..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x26000000), Colors.transparent, Color(0x42000000)], stops: [0, 0.22, 1]).createShader(rect));
    canvas.drawRect(rect, paint..shader = const LinearGradient(begin: Alignment.centerLeft, end: Alignment.centerRight, colors: [Color(0x18000000), Colors.transparent, Color(0x18000000)], stops: [0, 0.18, 1]).createShader(rect));
  }
  @override
  bool shouldRepaint(covariant _MasonryInnerShadowPainter oldDelegate) => false;
}

class ExperienceMasonryCard extends StatelessWidget {
  final Experience experience;
  final VoidCallback onTap;

  const ExperienceMasonryCard({
    super.key,
    required this.experience,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? AppColors.darkSurfaceRaised : Colors.white;
    final cardBorder = isDark ? AppColors.darkBorder : const Color(0xFFEAECEF);
    final titleColor = isDark ? AppColors.darkInk : const Color(0xFF0F172A);
    final descColor = isDark ? AppColors.darkInkSoft : const Color(0xFF64748B);

    return Container(
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: cardBorder, width: 1),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(isDark ? 0.25 : 0.04),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Image courte et entièrement arrondie.
            ClipRRect(
              borderRadius: BorderRadius.circular(17),
              child: SizedBox(
                height: 132,
                width: double.infinity,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (experience.images.isNotEmpty)
                      CachedNetworkImage(
                        imageUrl: experience.images.first,
                        fit: BoxFit.cover,
                        placeholder: (context, url) => const SkeletonBox(
                          height: double.infinity,
                          borderRadius: BorderRadius.zero,
                        ),
                        errorWidget: (context, url, err) => Container(
                          color: Colors.grey.shade300,
                          child: const Icon(Icons.image_not_supported_outlined, color: Colors.grey),
                        ),
                      )
                    else
                      Container(color: Colors.grey.shade300),
                    const Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _MasonryInnerShadowPainter()))),
                    Positioned(
                      top: 9,
                      left: 0,
                      right: 0,
                      child: Center(
                        child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(
                          color: cardBg.withValues(alpha: isDark ? 0.12 : 0.10),
                          border: Border.all(color: cardBorder.withValues(alpha: 0.9), width: 0.8),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          AppIcon(icon: AppIcons.location, color: titleColor, size: 10),
                          const SizedBox(width: 3),
                          Text(experience.city, style: TextStyle(
                            color: titleColor, fontSize: 10, fontWeight: FontWeight.w700,
                          )),
                        ]),
                      ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Le panneau de texte remonte légèrement sur l'image pour une
            // séparation douce et arrondie.
            Transform.translate(
              offset: const Offset(0, -7),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(10, 12, 10, 10),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(experience.title, maxLines: 2, overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: titleColor, height: 1.2)),
                    const SizedBox(height: 4),
                    Text(
                      experience.tagline.isNotEmpty ? experience.tagline : experience.description,
                      maxLines: 2, overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, color: descColor, height: 1.3),
                    ),
                    const SizedBox(height: 9),
                    SizedBox(
                      width: double.infinity,
                      height: 34,
                      child: ElevatedButton(
                        onPressed: onTap,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: cardBg.withValues(alpha: isDark ? 0.12 : 0.10),
                          foregroundColor: titleColor,
                          elevation: 0,
                          side: BorderSide(color: cardBorder.withValues(alpha: 0.9), width: 0.9),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          padding: EdgeInsets.zero,
                        ),
                        child: Text('Réserver', style: TextStyle(
                          fontSize: 12.5, fontWeight: FontWeight.w700, color: titleColor,
                        )),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
    );
  }
}

class _TrustBadge extends StatelessWidget {
  final String label;
  final Color bg;
  final Color text;

  const _TrustBadge({
    required this.label,
    required this.bg,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2.5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(5),
      ),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            style: TextStyle(
              color: text,
              fontSize: 9.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}
