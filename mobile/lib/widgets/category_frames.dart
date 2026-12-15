import 'package:flutter/material.dart';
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

  const HomeCategoryFrames({super.key, required this.onCategoryTap});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final width = MediaQuery.sizeOf(context).width;
    // ~2,3 cadres visibles : le dernier dépasse pour inviter au défilement.
    final frameWidth = ((width - 40 - 12) / 2.3).clamp(132.0, 200.0).toDouble();
    final frameHeight = frameWidth * 16 / 9;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Text(
            'Explorer par catégorie',
            style: TextStyle(
                fontSize: 19, fontWeight: FontWeight.w700, color: ink),
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: frameHeight,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: kExperienceCategories.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, i) {
              final category = kExperienceCategories[i];
              return Appear(
                index: i,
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
            aspectRatio: 9 / 16,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    category.assetPath,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => _fallback(category),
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
                  Positioned(
                    left: 14,
                    right: 14,
                    bottom: 14,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          category.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            height: 1.15,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          category.subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.88),
                            fontSize: 12.5,
                            height: 1.25,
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
