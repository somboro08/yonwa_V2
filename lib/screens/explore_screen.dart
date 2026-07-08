import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:hugeicons/hugeicons.dart';
import '../core/constants/app_colors.dart';
import '../providers/experiences_provider.dart';
import '../widgets/experience_card.dart';
import '../widgets/skeleton_loader.dart';
import '../models/experience.dart';

const _cities = ['Cotonou', 'Ouidah', 'Porto-Novo', 'Abomey', 'Ganvié'];
const _categories = [
  {'value': 'culture', 'label': 'Culture'},
  {'value': 'artisanat', 'label': 'Artisanat'},
  {'value': 'danse', 'label': 'Arts & Musique'},
  {'value': 'gastronomie', 'label': 'Gastronomie'},
];

class ExploreScreen extends ConsumerStatefulWidget {
  final void Function(Experience) onExperienceTap;
  final bool expandedCards;

  const ExploreScreen({
    super.key,
    required this.onExperienceTap,
    this.expandedCards = false,
  });

  @override
  ConsumerState<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends ConsumerState<ExploreScreen> {
  bool _isMapView = false;
  MapController? _mapController;
  Experience? _selectedExperience;

  @override
  void initState() {
    super.initState();
    _mapController = MapController();
  }

  @override
  void dispose() {
    _mapController?.dispose();
    super.dispose();
  }

  void _centerOnCoords(double lat, double lng, Experience exp) {
    setState(() {
      _selectedExperience = exp;
    });
    _mapController?.move(LatLng(lat, lng), 13.5);
  }

  @override
  Widget build(BuildContext context) {
    final filtered = ref.watch(filteredExperiencesProvider);
    final filters = ref.watch(filtersProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final inkSoft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final bg = isDark ? AppColors.darkBg : AppColors.lightBg;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Explorer',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: ink),
              ),
              // Bouton toggle Liste / Carte très épuré
              GestureDetector(
                onTap: () {
                  setState(() {
                    _isMapView = !_isMapView;
                    _selectedExperience = null;
                  });
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    border: Border.all(color: border),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      HugeIcon(
                        icon: _isMapView ? HugeIcons.strokeRoundedMenu01 : HugeIcons.strokeRoundedLocation01,
                        color: ink,
                        size: 14,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _isMapView ? 'Liste' : 'Carte',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: ink),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        // Filtres par villes
        SizedBox(
          height: 36,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            children: [
              _FilterChip(
                label: 'Toutes les villes',
                selected: filters.city == null,
                onTap: () => ref.read(filtersProvider.notifier).setCity(null),
              ),
              ..._cities.map((c) => Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: _FilterChip(
                      label: c,
                      selected: filters.city == c,
                      onTap: () => ref.read(filtersProvider.notifier).setCity(filters.city == c ? null : c),
                    ),
                  )),
            ],
          ),
        ),
        const SizedBox(height: 10),
        // Filtres par catégories
        SizedBox(
          height: 36,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            children: [
              _FilterChip(
                label: 'Toutes les catégories',
                selected: filters.category == null,
                accentColor: AppColors.accentBlue,
                onTap: () => ref.read(filtersProvider.notifier).setCategory(null),
              ),
              ..._categories.map((c) => Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: _FilterChip(
                      label: c['label']!,
                      selected: filters.category == c['value'],
                      accentColor: AppColors.categoryColor(c['value']!),
                      onTap: () => ref.read(filtersProvider.notifier).setCategory(filters.category == c['value'] ? null : c['value']),
                    ),
                  )),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Expanded(
          child: _isMapView
              ? filtered.when(
                  loading: () => const Center(child: CircularProgressIndicator()),
                  error: (err, st) => Center(child: Text('Impossible de charger la carte.', style: TextStyle(color: inkSoft))),
                  data: (experiences) {
                    final validExps = experiences.where((e) => e.latitude != 0.0 && e.longitude != 0.0).toList();
                    if (validExps.isEmpty) {
                      return Center(child: Text('Aucune localisation disponible pour ces filtres.', style: TextStyle(color: inkSoft)));
                    }

                    // Centre initialisé sur le premier élément ou Cotonou par défaut
                    final initialCenter = LatLng(
                      _selectedExperience?.latitude ?? validExps.first.latitude,
                      _selectedExperience?.longitude ?? validExps.first.longitude,
                    );

                    return Stack(
                      children: [
                        FlutterMap(
                          mapController: _mapController,
                          options: MapOptions(
                            initialCenter: initialCenter,
                            initialZoom: 12.0,
                          ),
                          children: [
                            TileLayer(
                              urlTemplate: isDark
                                  ? 'https://{s}.basemaps.cartocdn.com/dark_all/{z}/{x}/{y}{r}.png'
                                  : 'https://{s}.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}{r}.png',
                              subdomains: const ['a', 'b', 'c', 'd'],
                            ),
                            MarkerLayer(
                              markers: validExps.map((exp) {
                                final isSelected = _selectedExperience?.id == exp.id;
                                return Marker(
                                  point: LatLng(exp.latitude, exp.longitude),
                                  width: 48,
                                  height: 48,
                                  child: GestureDetector(
                                    onTap: () => _centerOnCoords(exp.latitude, exp.longitude, exp),
                                    child: AnimatedScale(
                                      scale: isSelected ? 1.3 : 1.0,
                                      duration: const Duration(milliseconds: 200),
                                      child: Icon(
                                        Icons.location_pin,
                                        color: isSelected
                                            ? AppColors.accentBlue
                                            : AppColors.categoryColor(exp.category),
                                        size: 34,
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ],
                        ),
                        // Carte flottante au bas de l'écran pour l'expérience sélectionnée
                        if (_selectedExperience != null)
                          Positioned(
                            bottom: 16,
                            left: 16,
                            right: 16,
                            child: SafeArea(
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: border),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.1),
                                      blurRadius: 10,
                                      offset: const Offset(0, 4),
                                    )
                                  ],
                                ),
                                child: Row(
                                  children: [
                                    if (_selectedExperience!.images.isNotEmpty)
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(12),
                                        child: Image.network(
                                          _selectedExperience!.images.first,
                                          width: 70,
                                          height: 70,
                                          fit: BoxFit.cover,
                                        ),
                                      ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            _selectedExperience!.title,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 14.5,
                                              fontWeight: FontWeight.w600,
                                              color: ink,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            _selectedExperience!.tagline,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(fontSize: 12, color: inkSoft),
                                          ),
                                          const SizedBox(height: 4),
                                          Row(
                                            children: [
                                              Text(
                                                '${_selectedExperience!.priceFcfa} FCFA',
                                                style: TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.bold,
                                                  color: ink,
                                                ),
                                              ),
                                              const Spacer(),
                                              GestureDetector(
                                                onTap: () => widget.onExperienceTap(_selectedExperience!),
                                                child: Text(
                                                  'Détails',
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.bold,
                                                    color: AppColors.accentBlue,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                )
              : RefreshIndicator(
                  onRefresh: () async => ref.invalidate(experiencesProvider),
                  child: filtered.when(
                    loading: () => GridView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: widget.expandedCards ? 3 : 1,
                        mainAxisSpacing: 14,
                        crossAxisSpacing: 14,
                        childAspectRatio: widget.expandedCards ? 0.95 : 1.7,
                      ),
                      itemCount: 4,
                      itemBuilder: (context, i) => const ExperienceCardSkeleton(),
                    ),
                    error: (err, st) => Center(child: Text('Impossible de charger les expériences.', style: TextStyle(color: inkSoft))),
                    data: (experiences) {
                      if (experiences.isEmpty) {
                        return Center(
                          child: Text(
                            'Aucune expérience ne correspond à ces filtres pour le moment.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: inkSoft),
                          ),
                        );
                      }
                      return GridView.builder(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: widget.expandedCards ? 3 : 1,
                          mainAxisSpacing: 14,
                          crossAxisSpacing: 14,
                          childAspectRatio: widget.expandedCards ? 0.95 : 1.7,
                        ),
                        itemCount: experiences.length,
                        itemBuilder: (context, i) => ExperienceCard(
                          experience: experiences[i],
                          expanded: widget.expandedCards,
                          onTap: () => widget.onExperienceTap(experiences[i]),
                        ),
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color accentColor;

  const _FilterChip({required this.label, required this.selected, required this.onTap, this.accentColor = AppColors.accentBlue});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: selected ? accentColor : Colors.transparent, border: Border.all(color: selected ? accentColor : border), borderRadius: BorderRadius.circular(20)),
        child: Text(label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: selected ? Colors.white : ink)),
      ),
    );
  }
}
