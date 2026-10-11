import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';
import '../core/constants/app_colors.dart';

/// Skeleton affiché pendant le chargement de chaque carte/image —
/// même taille que le contenu final pour éviter tout saut de layout.
class SkeletonBox extends StatelessWidget {
  final double? width;
  final double height;
  final BorderRadius borderRadius;

  const SkeletonBox({super.key, this.width, required this.height, this.borderRadius = const BorderRadius.all(Radius.circular(12))});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final base = isDark ? AppColors.darkSurfaceRaised : AppColors.lightSurfaceRaised;
    final highlight = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return Shimmer.fromColors(
      baseColor: base,
      highlightColor: highlight,
      period: const Duration(milliseconds: 1400),
      child: Container(width: width, height: height, decoration: BoxDecoration(color: base, borderRadius: borderRadius)),
    );
  }
}

class ExperienceCardSkeleton extends StatelessWidget {
  const ExperienceCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return SkeletonBox(height: 220, borderRadius: BorderRadius.circular(24));
  }
}
