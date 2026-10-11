import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:hugeicons/hugeicons.dart';
import '../core/constants/app_colors.dart';
import '../models/experience.dart';
import '../widgets/skeleton_loader.dart';

class OnboardingOption {
  final String label;
  final String value;
  final String? subtitle;
  final IconData? icon;
  final List<String> images;
  const OnboardingOption({required this.label, required this.value, this.subtitle, this.icon, this.images = const []});
}

class OnboardingQuestion {
  final String id;
  final String question;
  final String? subtitle;
  final bool multiSelect;
  final List<OnboardingOption> options;
  const OnboardingQuestion({required this.id, required this.question, this.subtitle, required this.options, this.multiSelect = false});
}

List<OnboardingQuestion> _buildQuestions(List<Experience> experiences) {
  if (experiences.isEmpty) return [];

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
      id: 'travel_style',
      question: "Tu voyages comment ?",
      subtitle: "Pour adapter les expériences à ton groupe",
      options: [
        const OnboardingOption(label: 'En solo', value: 'solo', icon: Icons.person, subtitle: 'Aventures en solitaire'),
        const OnboardingOption(label: 'En couple', value: 'couple', icon: Icons.favorite, subtitle: 'Moments à deux'),
        const OnboardingOption(label: 'En famille', value: 'family', icon: Icons.family_restroom, subtitle: 'Avec les enfants'),
        const OnboardingOption(label: 'Entre amis', value: 'friends', icon: Icons.people, subtitle: 'Groupe de voyageurs'),
      ],
    ),
    OnboardingQuestion(
      id: 'duration',
      question: "Combien de temps ?",
      subtitle: "Je construis ton itinéraire idéal",
      options: [
        const OnboardingOption(label: '1 jour', value: '1day', icon: Icons.wb_sunny, subtitle: 'Escapade rapide'),
        const OnboardingOption(label: 'Week-end', value: 'weekend', icon: Icons.nights_stay, subtitle: '2-3 jours'),
        const OnboardingOption(label: 'Une semaine', value: 'week', icon: Icons.date_range, subtitle: '7 jours'),
        const OnboardingOption(label: 'Plus long', value: 'long', icon: Icons.flight, subtitle: '10+ jours'),
      ],
    ),
    OnboardingQuestion(
      id: 'rhythm',
      question: "Quel rythme ?",
      subtitle: "Pour trouver le bon équilibre",
      options: [
        const OnboardingOption(label: 'Intensif', value: 'intense', icon: Icons.bolt, subtitle: 'Voir un max'),
        const OnboardingOption(label: 'Équilibré', value: 'balanced', icon: Icons.balance, subtitle: 'Temps pour chaque activité'),
        const OnboardingOption(label: 'Relax', value: 'relax', icon: Icons.beach_access, subtitle: 'Prendre son temps'),
      ],
    ),
    OnboardingQuestion(
      id: 'interests',
      question: "Quel type d'expérience t'intéresse ?",
      subtitle: 'Tu peux en choisir plusieurs',
      multiSelect: true,
      options: categories.map((cat) {
        final label = cat[0].toUpperCase() + cat.substring(1);
        return OnboardingOption(label: label, value: cat, images: catImages[cat]!.take(2).toList());
      }).toList(),
    ),
    OnboardingQuestion(
      id: 'city',
      question: "Quelle région t'attire le plus ?",
      subtitle: 'Un seul choix — juste pour te guider',
      options: [
        ...cities.map((city) => OnboardingOption(label: city, value: city, images: cityImages[city]!.take(1).toList())),
        const OnboardingOption(label: 'Toutes les régions', value: 'all', images: []),
      ],
    ),
  ];
}

class OnboardingSheet extends StatefulWidget {
  final List<Experience> experiences;
  final void Function(List<String> interests, String? city) onComplete;

  const OnboardingSheet({super.key, required this.experiences, required this.onComplete});

  @override
  State<OnboardingSheet> createState() => _OnboardingSheetState();
}

class _OnboardingSheetState extends State<OnboardingSheet> {
  int _step = 0;
  bool _showItinerary = false;
  String? _travelStyle;
  String? _duration;
  String? _rhythm;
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
        final id = _questions[_step].id;
        if (id == 'travel_style') _travelStyle = option.value;
        else if (id == 'duration') _duration = option.value;
        else if (id == 'rhythm') _rhythm = option.value;
        else _selectedCity = option.value;
      }
    });
  }

  void _next() {
    if (_step < _questions.length - 1) {
      setState(() => _step++);
    } else {
      // Show itinerary summary before completing
      setState(() => _showItinerary = true);
    }
  }

  void _finish() {
    widget.onComplete(_selectedInterests.toList(), _selectedCity);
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
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Les expÃ©riences arrivent bientÃ´t. Tu peux dÃ©couvrir Yonwa en attendant.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => widget.onComplete(const [], null),
                child: const Text('Continuer'),
              ),
            ],
          ),
        ),
      );
    }

    if (_showItinerary) return _buildItinerary();

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final inkSoft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;
    final surface = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final question = _questions[_step];
    final hasAnswer = question.multiSelect
        ? _selectedInterests.isNotEmpty
        : _getFieldForStep(_step) != null;

    return Container(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      decoration: BoxDecoration(color: surface, borderRadius: const BorderRadius.vertical(top: Radius.circular(28))),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(child: Container(width: 36, height: 4, decoration: BoxDecoration(color: isDark ? AppColors.darkBorder : AppColors.lightBorder, borderRadius: BorderRadius.circular(4)))),
            const SizedBox(height: 20),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _finish,
                child: const Text('Passer l’onboarding'),
              ),
            ),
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
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(question.question, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: ink)),
                      if (question.subtitle != null) ...[
                        const SizedBox(height: 4),
                        Text(question.subtitle!, style: TextStyle(fontSize: 12.5, color: inkSoft)),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Expanded(
              child: question.options.length <= 4
                  ? ListView.separated(
                      itemCount: question.options.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, i) {
                        final option = question.options[i];
                        final selected = question.multiSelect ? _selectedInterests.contains(option.value) : _getFieldForStep(_step) == option.value;
                        return _buildNarrativeCard(option: option, selected: selected, multiSelect: question.multiSelect, onTap: () => _handleOptionTap(option, question.multiSelect));
                      },
                    )
                  : GridView.builder(
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 0.95),
                      itemCount: question.options.length,
                      itemBuilder: (context, i) {
                        final option = question.options[i];
                        final selected = question.multiSelect ? _selectedInterests.contains(option.value) : _selectedCity == option.value;
                        return _OnboardingOptionCard(option: option, selected: selected, onTap: () => _handleOptionTap(option, question.multiSelect));
                      },
                    ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _next,
                style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                child: Text(_step == _questions.length - 1
                    ? (hasAnswer ? 'Générer mon itinéraire' : 'Terminer sans répondre')
                    : (hasAnswer ? 'Continuer' : 'Passer cette question')),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String? _getFieldForStep(int step) {
    final id = _questions[step].id;
    if (id == 'travel_style') return _travelStyle;
    if (id == 'duration') return _duration;
    if (id == 'rhythm') return _rhythm;
    if (id == 'city') return _selectedCity;
    return null;
  }

  Widget _buildNarrativeCard({required OnboardingOption option, required bool selected, required bool multiSelect, required VoidCallback onTap}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final surface = isDark ? AppColors.darkSurface : AppColors.lightSurface;

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: selected ? AppColors.accentBlue.withValues(alpha: 0.08) : surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: selected ? AppColors.accentBlue : (isDark ? AppColors.darkBorder : AppColors.lightBorder), width: selected ? 2 : 1),
        ),
        child: Row(
          children: [
            Container(
              width: 44, height: 44,
              decoration: BoxDecoration(
                color: selected ? AppColors.accentBlue : (isDark ? AppColors.darkSurfaceRaised : AppColors.lightSurfaceRaised),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(option.icon ?? Icons.help_outline, color: selected ? Colors.white : ink, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(option.label, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: selected ? AppColors.accentBlue : ink)),
                  if (option.subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(option.subtitle!, style: TextStyle(fontSize: 12, color: isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft)),
                  ],
                ],
              ),
            ),
            if (selected)
              Container(
                width: 22, height: 22,
                decoration: const BoxDecoration(color: AppColors.accentBlue, shape: BoxShape.circle),
                child: const HugeIcon(icon: HugeIcons.strokeRoundedTick01, color: Colors.white, size: 12),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildItinerary() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final inkSoft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;

    // Build suggested itinerary based on choices
    final itineraryDays = _generateItinerary();

    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(child: Container(width: 36, height: 4, decoration: BoxDecoration(color: isDark ? AppColors.darkBorder : AppColors.lightBorder, borderRadius: BorderRadius.circular(4)))),
            const SizedBox(height: 20),
            Row(
              children: [
                Container(
                  width: 40, height: 40,
                  decoration: const BoxDecoration(color: AppColors.accentBlue, shape: BoxShape.circle),
                  child: const HugeIcon(icon: HugeIcons.strokeRoundedCompass01, color: Colors.white, size: 20),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Ton itinéraire', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: ink)),
                    Text('Basé sur tes préférences', style: TextStyle(fontSize: 12, color: inkSoft)),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 20),
            Expanded(
              child: ListView.builder(
                itemCount: itineraryDays.length,
                itemBuilder: (context, i) {
                  final day = itineraryDays[i];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Column(
                          children: [
                            Container(
                              width: 28, height: 28,
                              decoration: BoxDecoration(
                                color: i == 0 ? AppColors.accentBlue : AppColors.categoryColor('artisanat'),
                                shape: BoxShape.circle,
                              ),
                              child: Center(child: Text('${i + 1}', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700))),
                            ),
                            if (i < itineraryDays.length - 1)
                              Container(width: 2, height: 40, color: AppColors.accentBlue.withValues(alpha: 0.2)),
                          ],
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: isDark ? AppColors.darkSurfaceRaised : AppColors.lightSurfaceRaised,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(day['title']!, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: ink)),
                                const SizedBox(height: 4),
                                Text(day['description']!, style: TextStyle(fontSize: 11.5, color: inkSoft)),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _finish,
                style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                child: const Text('Commencer l\'aventure'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Map<String, String>> _generateItinerary() {
    final experiences = widget.experiences;
    final selectedExperiences = experiences.where((e) {
      if (_selectedInterests.isNotEmpty && !_selectedInterests.contains(e.category)) return false;
      if (_selectedCity != null && _selectedCity != 'all' && e.city != _selectedCity) return false;
      return true;
    }).toList();

    if (selectedExperiences.isEmpty) {
      return [{'title': 'Découverte libre', 'description': 'Explore le Bénin à ton rythme avec nos expériences disponibles.'}];
    }

    final dayCount = _duration == '1day' ? 1 : (_duration == 'weekend' ? 2 : (_duration == 'week' ? 4 : 3));
    final days = <Map<String, String>>[];

    for (int i = 0; i < dayCount && i < selectedExperiences.length; i++) {
      final exp = selectedExperiences[i];
      final cityLabel = exp.city.isNotEmpty ? ' — ${exp.city}' : '';
      final timeOfDay = i == 0 ? 'Matin' : (i == 1 ? 'Après-midi' : 'Soirée');
      days.add({
        'title': '$timeOfDay : ${exp.title}$cityLabel',
        'description': exp.tagline.isNotEmpty ? exp.tagline : 'Visite de ${exp.duration} dans ${exp.city}',
      });
    }

    if (days.isEmpty) {
      days.add({'title': 'Journée découverte', 'description': 'Parcours personnalisé selon tes envies.'});
    }

    return days;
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
            Container(decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Colors.black45], stops: [0.5, 1.0]))),
            if (widget.option.images.length > 1)
              Positioned(
                top: 8, right: 8,
                child: Row(
                  children: List.generate(widget.option.images.length, (i) => Container(margin: const EdgeInsets.only(left: 3), width: 5, height: 5, decoration: BoxDecoration(shape: BoxShape.circle, color: i == _imageIndex ? Colors.white : Colors.white.withOpacity(0.4)))),
                ),
              ),
            if (widget.selected)
              Positioned(
                top: 8, left: 8,
                child: Container(padding: const EdgeInsets.all(4), decoration: const BoxDecoration(color: AppColors.accentBlue, shape: BoxShape.circle), child: const HugeIcon(icon: HugeIcons.strokeRoundedTick01, color: Colors.white, size: 12)),
              ),
            Positioned(left: 10, right: 10, bottom: 10, child: Text(widget.option.label, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600))),
          ],
        ),
      ),
    );
  }
}
