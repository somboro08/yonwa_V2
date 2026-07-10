import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:hugeicons/hugeicons.dart';
import '../core/constants/app_colors.dart';
import '../models/experience.dart';
import '../widgets/skeleton_loader.dart';

class OnboardingOption {
  final String label;
  final String value;
  final List<String> images;
  const OnboardingOption({required this.label, required this.value, required this.images});
}

class OnboardingQuestion {
  final String id;
  final String question;
  final bool multiSelect;
  final List<OnboardingOption> options;
  const OnboardingQuestion({required this.id, required this.question, required this.options, this.multiSelect = false});
}

/// Construit les questions à partir des expériences réelles.
List<OnboardingQuestion> _buildQuestions(List<Experience> experiences) {
  if (experiences.isEmpty) return [];

  // Catégories uniques
  final categories = <String>{};
  final catImages = <String, List<String>>{};
  for (final exp in experiences) {
    if (categories.add(exp.category)) {
      catImages[exp.category] = [];
    }
    if (exp.images.isNotEmpty && catImages[exp.category]!.length < 2) {
      catImages[exp.category]!.add(exp.images.first);
    }
  }

  // Villes uniques
  final cities = <String>{};
  final cityImages = <String, List<String>>{};
  for (final exp in experiences) {
    if (cities.add(exp.city)) {
      cityImages[exp.city] = [];
    }
    if (exp.images.isNotEmpty && cityImages[exp.city]!.isEmpty) {
      cityImages[exp.city]!.add(exp.images.first);
    }
  }

  return [
    OnboardingQuestion(
      id: 'interests',
      question: "Quel type d'expérience t'intéresse ?",
      multiSelect: true,
      options: categories.map((cat) {
        final label = cat[0].toUpperCase() + cat.substring(1);
        return OnboardingOption(
          label: label,
          value: cat,
          images: catImages[cat]!.take(2).toList(),
        );
      }).toList(),
    ),
    OnboardingQuestion(
      id: 'city',
      question: "Quelle région t'attire le plus ?",
      multiSelect: false,
      options: [
        ...cities.map((city) => OnboardingOption(
          label: city,
          value: city,
          images: cityImages[city]!.take(1).toList(),
        )),
        const OnboardingOption(label: 'Toutes les régions', value: 'all', images: []),
      ],
    ),
  ];
}

/// Bottom sheet auto-ouvert à la première visite.
/// Utilise les vraies expériences de la base pour proposer les choix.
class OnboardingSheet extends StatefulWidget {
  final List<Experience> experiences;
  final void Function(List<String> interests, String? city) onComplete;

  const OnboardingSheet({super.key, required this.experiences, required this.onComplete});

  @override
  State<OnboardingSheet> createState() => _OnboardingSheetState();
}

class _OnboardingSheetState extends State<OnboardingSheet> {
  int _step = 0;
  final Set<String> _selectedInterests = {};
  String? _selectedCity;
  late List<OnboardingQuestion> _questions;

  @override
  void initState() {
    super.initState();
    _questions = _buildQuestions(widget.experiences);
  }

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
    if (_step < _questions.length - 1) {
      setState(() => _step++);
    } else {
      widget.onComplete(_selectedInterests.toList(), _selectedCity);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_questions.isEmpty) {
      return Container(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        decoration: BoxDecoration(
          color: Theme.of(context).brightness == Brightness.dark ? AppColors.darkSurface : AppColors.lightSurface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: const Padding(
          padding: EdgeInsets.all(40),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final inkSoft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;
    final surface = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final question = _questions[_step];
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
              children: List.generate(_questions.length, (i) {
                final active = i <= _step;
                return Expanded(
                  child: Container(
                    height: 3,
                    margin: EdgeInsets.only(right: i == _questions.length - 1 ? 0 : 6),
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
                child: Text(_step == _questions.length - 1 ? 'Voir mes suggestions' : 'Continuer'),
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
    final hasImages = widget.option.images.isNotEmpty;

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
            if (hasImages)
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
              )
            else
              Container(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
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
