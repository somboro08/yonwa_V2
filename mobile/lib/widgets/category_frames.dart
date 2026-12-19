import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import '../core/constants/app_colors.dart';
import '../core/constants/experience_categories.dart';
import '../core/icons/app_icons.dart';
import '../core/navigation/yonwa_page_transition.dart';

/// Accueil mobile : une rangée de cadres 9:16, un par catégorie d'expériences,
/// chacun illustré (assets/images/categories/<catégorie>.png). Remplace le
/// carrousel. Un tap ouvre Explorer filtré sur la catégorie.
class HomeCategoryFrames extends StatelessWidget {
  final ValueChanged<String> onCategoryTap;
  final VoidCallback? onSeeMoreTap;

  const HomeCategoryFrames({
    super.key,
    required this.onCategoryTap,
    this.onSeeMoreTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final width = MediaQuery.sizeOf(context).width;
    // Les cinq catégories restent visibles simultanément sur un écran mobile.
    final frameWidth = ((width - 40 - 32) / 5).clamp(48.0, 76.0).toDouble();
    final frameHeight = frameWidth * 1.48;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Appear(index: 0, offset: Offset.zero, scale: 0.86, child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: [
              Text(
                'Catégories',
                style: TextStyle(
                    fontSize: 19, fontWeight: FontWeight.w700, color: ink),
              ),
              const Spacer(),
              TextButton(
                onPressed: onSeeMoreTap,
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 42),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Voir plus', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                    SizedBox(width: 3),
                    Icon(Icons.arrow_forward_rounded, size: 17),
                  ],
                ),
              ),
            ],
          ),
        )),
        const SizedBox(height: 14),
        SizedBox(
          height: frameHeight,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: kExperienceCategories.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, i) {
              final category = kExperienceCategories[i];
              return Appear(
                index: i + 1,
                offset: const Offset(-0.16, 0),
                scale: 0.92,
                child: SizedBox(
                  width: frameWidth,
                  child: _CategoryFrame(
                    category: category,
                    onTap: () => onCategoryTap(category.value),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _CategoryFrame extends StatefulWidget {
  final ExperienceCategory category;
  final VoidCallback onTap;

  const _CategoryFrame({required this.category, required this.onTap});

  @override
  State<_CategoryFrame> createState() => _CategoryFrameState();
}

class _CategoryInnerShadowPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size; final paint = Paint();
    canvas.drawRect(rect, paint..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x26000000), Colors.transparent, Color(0x42000000)], stops: [0, 0.22, 1]).createShader(rect));
    canvas.drawRect(rect, paint..shader = const LinearGradient(begin: Alignment.centerLeft, end: Alignment.centerRight, colors: [Color(0x18000000), Colors.transparent, Color(0x18000000)], stops: [0, 0.18, 1]).createShader(rect));
  }
  @override
  bool shouldRepaint(covariant _CategoryInnerShadowPainter oldDelegate) => false;
}

class _CategoryFrameState extends State<_CategoryFrame> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final category = widget.category;

    return Semantics(
      button: true,
      label: '${category.label}. ${category.subtitle}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _setPressed(true),
        onTapUp: (_) => _setPressed(false),
        onTapCancel: () => _setPressed(false),
        onTap: () {
          HapticFeedback.selectionClick();
          widget.onTap();
        },
        child: AnimatedScale(
          scale: _pressed ? 0.97 : 1,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          child: AspectRatio(
            aspectRatio: 0.67,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CachedNetworkImage(
                    imageUrl: category.imageUrl,
                    fit: BoxFit.cover,
                    memCacheWidth: 420,
                    maxWidthDiskCache: 960,
                    placeholder: (_, __) => _fallback(category),
                    errorWidget: (_, __, ___) => _fallback(category),
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, Color(0xB3000000)],
                        stops: [0.52, 1.0],
                      ),
                    ),
                  ),
                  Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _CategoryInnerShadowPainter()))),
                  Positioned(
                    left: 5,
                    right: 5,
                    bottom: 9,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          category.label,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            height: 1.15,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Affiché tant qu'aucune illustration n'est fournie pour la catégorie.
  Widget _fallback(ExperienceCategory category) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            category.color.withValues(alpha: 0.55),
            category.color,
          ],
        ),
      ),
      child: const Center(
        child: AppIcon(icon: AppIcons.discover, color: Colors.white, size: 44),
      ),
    );
  }
}
