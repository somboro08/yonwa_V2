import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:hugeicons/hugeicons.dart';
import '../core/constants/app_colors.dart';
import '../services/onboarding_data.dart';
import '../widgets/skeleton_loader.dart';

/// Bottom sheet auto-ouvert à la première visite. Chaque option est
/// illustrée par un mini-carrousel d'images à feuilleter avant de choisir.
/// Le résultat adapte l'ordre des suggestions — jamais un filtre bloquant.
class OnboardingSheet extends StatefulWidget {
  final void Function(List<String> interests, String? city) onComplete;
  const OnboardingSheet({super.key, required this.onComplete});

  @override
  State<OnboardingSheet> createState() => _OnboardingSheetState();
}

class _OnboardingSheetState extends State<OnboardingSheet> {
  int _step = 0;
  final Set<String> _selectedInterests = {};
  String? _selectedCity;

  void _handleOptionTap(OnboardingOption option, bool multiSelect) {
    setState(() {
      if (multiSelect) {
        if (_selectedInterests.contains(option.value)) {
          _selectedInterests.remove(option.value);
        } else {
          _selectedInterests.add(option.value);
        }
      } else {
        _selectedCity = option.value;
      }
    });
  }

  void _next() {
    if (_step < onboardingQuestions.length - 1) {
      setState(() => _step++);
    } else {
      widget.onComplete(_selectedInterests.toList(), _selectedCity);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final inkSoft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;
    final surface = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final question = onboardingQuestions[_step];
    final canProceed = question.multiSelect ? _selectedInterests.isNotEmpty : _selectedCity != null;

    return Container(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      decoration: BoxDecoration(color: surface, borderRadius: const BorderRadius.vertical(top: Radius.circular(28))),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(width: 36, height: 4, decoration: BoxDecoration(color: isDark ? AppColors.darkBorder : AppColors.lightBorder, borderRadius: BorderRadius.circular(4))),
            ),
            const SizedBox(height: 20),
            Row(
              children: List.generate(onboardingQuestions.length, (i) {
                final active = i <= _step;
                return Expanded(
                  child: Container(
                    height: 3,
                    margin: EdgeInsets.only(right: i == onboardingQuestions.length - 1 ? 0 : 6),
                    decoration: BoxDecoration(color: active ? AppColors.accentBlue : (isDark ? AppColors.darkBorder : AppColors.lightBorder), borderRadius: BorderRadius.circular(2)),
                  ),
                );
              }),
            ),
            const SizedBox(height: 18),
            Text(question.question, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: ink)),
            const SizedBox(height: 4),
            Text(question.multiSelect ? 'Tu peux en choisir plusieurs' : 'Un seul choix — juste pour te guider', style: TextStyle(fontSize: 12.5, color: inkSoft)),
            const SizedBox(height: 18),
            SizedBox(
              height: 190,
              child: GridView.builder(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 0.95),
                itemCount: question.options.length,
                itemBuilder: (context, i) {
                  final option = question.options[i];
                  final selected = question.multiSelect ? _selectedInterests.contains(option.value) : _selectedCity == option.value;
                  return _OnboardingOptionCard(option: option, selected: selected, onTap: () => _handleOptionTap(option, question.multiSelect));
                },
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: canProceed ? _next : null,
                child: Text(_step == onboardingQuestions.length - 1 ? 'Voir mes suggestions' : 'Continuer'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OnboardingOptionCard extends StatefulWidget {
  final OnboardingOption option;
  final bool selected;
  final VoidCallback onTap;

  const _OnboardingOptionCard({required this.option, required this.selected, required this.onTap});

  @override
  State<_OnboardingOptionCard> createState() => _OnboardingOptionCardState();
}

class _OnboardingOptionCardState extends State<_OnboardingOptionCard> {
  int _imageIndex = 0;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return GestureDetector(
      onTap: widget.onTap,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: widget.selected ? AppColors.accentBlue : (isDark ? AppColors.darkBorder : AppColors.lightBorder), width: widget.selected ? 2 : 1),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            GestureDetector(
              onHorizontalDragEnd: (details) {
                if (widget.option.images.length < 2) return;
                setState(() {
                  if ((details.primaryVelocity ?? 0) < 0) {
                    _imageIndex = (_imageIndex + 1) % widget.option.images.length;
                  } else if ((details.primaryVelocity ?? 0) > 0) {
                    _imageIndex = (_imageIndex - 1 + widget.option.images.length) % widget.option.images.length;
                  }
                });
              },
              child: CachedNetworkImage(imageUrl: widget.option.images[_imageIndex], fit: BoxFit.cover, placeholder: (context, url) => const SkeletonBox(height: double.infinity, borderRadius: BorderRadius.zero)),
            ),
            Container(
              decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Colors.black45], stops: [0.5, 1.0])),
            ),
            if (widget.option.images.length > 1)
              Positioned(
                top: 8,
                right: 8,
                child: Row(
                  children: List.generate(widget.option.images.length, (i) => Container(margin: const EdgeInsets.only(left: 3), width: 5, height: 5, decoration: BoxDecoration(shape: BoxShape.circle, color: i == _imageIndex ? Colors.white : Colors.white.withOpacity(0.4)))),
                ),
              ),
            if (widget.selected)
              Positioned(
                top: 8,
                left: 8,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: const BoxDecoration(color: AppColors.accentBlue, shape: BoxShape.circle),
                  child: const HugeIcon(icon: HugeIcons.strokeRoundedTick01, color: Colors.white, size: 12),
                ),
              ),
            Positioned(left: 10, right: 10, bottom: 10, child: Text(widget.option.label, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600))),
          ],
        ),
      ),
    );
  }
}
