import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:hugeicons/hugeicons.dart';
import '../core/constants/app_colors.dart';
import '../models/experience.dart';
import 'skeleton_loader.dart';

/// Card d'expérience au style détaillé Masonry :
/// 1. Grande image immersive en haut avec coins supérieurs arrondis
/// 2. Badge orange de lieu (ex: Ouidah, Porto-Novo, Abomey, Ganvié) sur l'image
/// 3. Zone d'information blanche
/// 4. Titre en noir, bold et très lisible
/// 5. Courte description en gris
/// 6. Trois badges de confiance : « Certifié », « Sécurisé », « Authentique »
/// 7. Bouton orange pleine largeur avec texte « Réserver »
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

    return GestureDetector(
      onTap: onTap,
      child: Container(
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
            // 1. Grande image immersive en haut
            SizedBox(
              height: 126,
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
                        child: const Icon(Icons.image_not_supported_outlined,
                            color: Colors.grey),
                      ),
                    )
                  else
                    Container(color: Colors.grey.shade300),

                  // 2. Badge orange de lieu
                  Positioned(
                    top: 10,
                    left: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.accentBlue, // Orange vif YONWA
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.accentBlue.withOpacity(0.4),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const HugeIcon(
                            icon: HugeIcons.strokeRoundedLocation01,
                            color: Colors.white,
                            size: 10.5,
                          ),
                          const SizedBox(width: 3.5),
                          Text(
                            experience.city,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // 3. Zone d'information blanche
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 4. Titre en noir, bold et très lisible
                  Text(
                    experience.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: titleColor,
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: 3),

                  // 5. Courte description en gris
                  Text(
                    experience.tagline.isNotEmpty
                        ? experience.tagline
                        : experience.description,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: descColor,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 7),

                  // 6. Trois badges de confiance visibles
                  Row(
                    children: const [
                      Expanded(
                          child: _TrustBadge(
                              label: 'Certifié',
                              bg: Color(0xFFFFEDD5),
                              text: Color(0xFFC2410C))),
                      SizedBox(width: 4),
                      Expanded(
                          child: _TrustBadge(
                              label: 'Sécurisé',
                              bg: Color(0xFFDCFCE7),
                              text: Color(0xFF15803D))),
                      SizedBox(width: 4),
                      Expanded(
                          child: _TrustBadge(
                              label: 'Authentique',
                              bg: Color(0xFFFEF9C3),
                              text: Color(0xFFA16207))),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // 7. Bouton orange pleine largeur « Réserver »
                  SizedBox(
                    width: double.infinity,
                    height: 34,
                    child: ElevatedButton(
                      onPressed: onTap,
                      style: ElevatedButton.styleFrom(
                        backgroundColor:
                            AppColors.accentBlue, // Orange vif YONWA
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        padding: EdgeInsets.zero,
                      ),
                      child: const Text(
                        'Réserver',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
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
