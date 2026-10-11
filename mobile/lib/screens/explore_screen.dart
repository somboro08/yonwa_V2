import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:geolocator/geolocator.dart';
import '../core/constants/app_colors.dart';
import '../providers/experiences_provider.dart';
import '../widgets/experience_masonry_card.dart';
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
  LatLng? _userLocation;
  bool _sortByDistance = false;
  bool _isLocating = false;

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

  Future<void> _getUserLocation() async {
    setState(() => _isLocating = true);
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text(
                  'Active la localisation pour utiliser cette fonctionnalité.')));
        return;
      }
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) return;
      }
      if (permission == LocationPermission.deniedForever) {
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('Autorise la localisation dans les paramètres.')));
        return;
      }
      final position = await Geolocator.getCurrentPosition();
      if (mounted) {
        setState(() {
          _userLocation = LatLng(position.latitude, position.longitude);
          _sortByDistance = true;
        });
      }
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Impossible d\'obtenir ta position.')));
    } finally {
      if (mounted) setState(() => _isLocating = false);
    }
  }

  double _distanceFromUser(double lat, double lng) {
    if (_userLocation == null) return 0;
    final expPoint = LatLng(lat, lng);
    return const Distance().distance(_userLocation!, expPoint) / 1000;
  }

  List<Experience> _sortExperiences(List<Experience> list) {
    if (!_sortByDistance || _userLocation == null) return list;
    final sorted = List<Experience>.from(list);
    sorted.sort((a, b) {
      final distA = a.latitude != 0
          ? _distanceFromUser(a.latitude, a.longitude)
          : double.infinity;
      final distB = b.latitude != 0
          ? _distanceFromUser(b.latitude, b.longitude)
          : double.infinity;
      return distA.compareTo(distB);
    });
    return sorted;
  }

  String _formatDistance(double km) {
    if (km < 1) return '${(km * 1000).round()} m';
    return '${km.toStringAsFixed(1)} km';
  }

  @override
  Widget build(BuildContext context) {
    final filtered = ref.watch(filteredExperiencesProvider);
    final filters = ref.watch(filtersProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final inkSoft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Explorer',
                  style: TextStyle(
                      fontSize: 22, fontWeight: FontWeight.w700, color: ink)),
              Row(
                children: [
                  GestureDetector(
                    onTap: _getUserLocation,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        border: Border.all(
                            color: _sortByDistance
                                ? AppColors.accentBlue
                                : border),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: _isLocating
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2))
                          : Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                HugeIcon(
                                  icon: HugeIcons.strokeRoundedNavigation01,
                                  color: _sortByDistance
                                      ? AppColors.accentBlue
                                      : ink,
                                  size: 14,
                                ),
                                const SizedBox(width: 4),
                                Text('Proche',
                                    style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: _sortByDistance
                                            ? AppColors.accentBlue
                                            : ink)),
                              ],
                            ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () {
                      setState(() {
                        _isMapView = !_isMapView;
                        _selectedExperience = null;
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                          border: Border.all(color: border),
                          borderRadius: BorderRadius.circular(20)),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          HugeIcon(
                              icon: _isMapView
                                  ? HugeIcons.strokeRoundedMenu01
                                  : HugeIcons.strokeRoundedLocation01,
                              color: ink,
                              size: 14),
                          const SizedBox(width: 6),
                          Text(_isMapView ? 'Liste' : 'Carte',
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: ink)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 36,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              _FilterChip(
                  label: 'Toutes les villes',
                  selected: filters.city == null,
                  onTap: () =>
                      ref.read(filtersProvider.notifier).setCity(null)),
              ..._cities.map((c) => Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: _FilterChip(
                      label: c,
                      selected: filters.city == c,
                      onTap: () => ref
                          .read(filtersProvider.notifier)
                          .setCity(filters.city == c ? null : c)))),
            ],
          ),
        ),
        const SizedBox(height: 10),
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
                  onTap: () =>
                      ref.read(filtersProvider.notifier).setCategory(null)),
              ..._categories.map((c) => Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: _FilterChip(
                      label: c['label']!,
                      selected: filters.category == c['value'],
                      accentColor: AppColors.categoryColor(c['value']!),
                      onTap: () => ref
                          .read(filtersProvider.notifier)
                          .setCategory(filters.category == c['value']
                              ? null
                              : c['value'])))),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Expanded(
          child: _isMapView
              ? filtered.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (err, st) => Center(
                      child: Text('Impossible de charger la carte.',
                          style: TextStyle(color: inkSoft))),
                  data: (experiences) {
                    final validExps = experiences
                        .where((e) => e.latitude != 0.0 && e.longitude != 0.0)
                        .toList();
                    if (validExps.isEmpty) {
                      return Center(
                          child: Text(
                              'Aucune localisation disponible pour ces filtres.',
                              style: TextStyle(color: inkSoft)));
                    }
                    final initialCenter = LatLng(
                        _selectedExperience?.latitude ??
                            validExps.first.latitude,
                        _selectedExperience?.longitude ??
                            validExps.first.longitude);
                    return Stack(
                      children: [
                        FlutterMap(
                          mapController: _mapController,
                          options: MapOptions(
                              initialCenter: initialCenter, initialZoom: 12.0),
                          children: [
                            TileLayer(
                              urlTemplate: isDark
                                  ? 'https://{s}.basemaps.cartocdn.com/dark_all/{z}/{x}/{y}{r}.png'
                                  : 'https://{s}.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}{r}.png',
                              subdomains: const ['a', 'b', 'c', 'd'],
                              retinaMode: true,
                            ),
                            // Marqueur de la position de l'utilisateur
                            if (_userLocation != null)
                              MarkerLayer(
                                markers: [
                                  Marker(
                                    point: _userLocation!,
                                    width: 30,
                                    height: 30,
                                    child: Icon(Icons.my_location,
                                        color: AppColors.accentBlue, size: 24),
                                  ),
                                ],
                              ),
                            MarkerLayer(
                              markers: validExps.map((exp) {
                                final isSelected =
                                    _selectedExperience?.id == exp.id;
                                return Marker(
                                  point: LatLng(exp.latitude, exp.longitude),
                                  width: 48,
                                  height: 48,
                                  child: GestureDetector(
                                    onTap: () => _centerOnCoords(
                                        exp.latitude, exp.longitude, exp),
                                    child: AnimatedScale(
                                      scale: isSelected ? 1.3 : 1.0,
                                      duration:
                                          const Duration(milliseconds: 200),
                                      child: Icon(Icons.location_pin,
                                          color: isSelected
                                              ? AppColors.accentBlue
                                              : AppColors.categoryColor(
                                                  exp.category),
                                          size: 34),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ],
                        ),
                        if (_selectedExperience != null)
                          Positioned(
                            bottom: 16,
                            left: 16,
                            right: 16,
                            child: SafeArea(
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                    color: isDark
                                        ? AppColors.darkSurface
                                        : AppColors.lightSurface,
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(color: border),
                                    boxShadow: [
                                      BoxShadow(
                                          color: Colors.black.withOpacity(0.1),
                                          blurRadius: 10,
                                          offset: const Offset(0, 4))
                                    ]),
                                child: Row(
                                  children: [
                                    if (_selectedExperience!.images.isNotEmpty)
                                      ClipRRect(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          child: Image.network(
                                              _selectedExperience!.images.first,
                                              width: 70,
                                              height: 70,
                                              fit: BoxFit.cover)),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(_selectedExperience!.title,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                  fontSize: 14.5,
                                                  fontWeight: FontWeight.w600,
                                                  color: ink)),
                                          const SizedBox(height: 2),
                                          Text(_selectedExperience!.tagline,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                  fontSize: 12,
                                                  color: inkSoft)),
                                          const SizedBox(height: 4),
                                          Row(
                                            children: [
                                              Text(
                                                  '${_selectedExperience!.priceFcfa} FCFA',
                                                  style: TextStyle(
                                                      fontSize: 13,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      color: ink)),
                                              if (_userLocation != null &&
                                                  _selectedExperience!
                                                          .latitude !=
                                                      0) ...[
                                                const SizedBox(width: 8),
                                                Text(
                                                    _formatDistance(
                                                        _distanceFromUser(
                                                            _selectedExperience!
                                                                .latitude,
                                                            _selectedExperience!
                                                                .longitude)),
                                                    style: TextStyle(
                                                        fontSize: 11,
                                                        color: inkSoft)),
                                              ],
                                              const Spacer(),
                                              GestureDetector(
                                                onTap: () =>
                                                    widget.onExperienceTap(
                                                        _selectedExperience!),
                                                child: Text('Détails',
                                                    style: TextStyle(
                                                        fontSize: 12,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                        color: AppColors
                                                            .accentBlue)),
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
                        crossAxisCount: widget.expandedCards ? 3 : 2,
                        mainAxisSpacing: 10,
                        crossAxisSpacing: 8,
                        childAspectRatio: widget.expandedCards ? 0.92 : 0.58,
                      ),
                      itemCount: 4,
                      itemBuilder: (context, i) =>
                          const ExperienceCardSkeleton(),
                    ),
                    error: (err, st) => Center(
                        child: Text('Impossible de charger les expériences.',
                            style: TextStyle(color: inkSoft))),
                    data: (experiences) {
                      final sorted = _sortExperiences(experiences);
                      if (sorted.isEmpty) {
                        return Center(
                            child: Text(
                                'Aucune expérience ne correspond à ces filtres pour le moment.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: inkSoft)));
                      }
                      final columnCount = widget.expandedCards ? 3 : 2;
                      const spacing = 8.0;
                      return SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final cardWidth = (constraints.maxWidth -
                                    spacing * (columnCount - 1)) /
                                columnCount;
                            return Wrap(
                              spacing: spacing,
                              runSpacing: 10,
                              children: [
                                for (final experience in sorted)
                                  SizedBox(
                                    width: cardWidth,
                                    child: ExperienceMasonryCard(
                                      experience: experience,
                                      onTap: () =>
                                          widget.onExperienceTap(experience),
                                    ),
                                  ),
                              ],
                            );
                          },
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

  const _FilterChip(
      {required this.label,
      required this.selected,
      required this.onTap,
      this.accentColor = AppColors.accentBlue});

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
        decoration: BoxDecoration(
            color: selected ? accentColor : Colors.transparent,
            border: Border.all(color: selected ? accentColor : border),
            borderRadius: BorderRadius.circular(20)),
        child: Text(label,
            style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: selected ? Colors.white : ink)),
      ),
    );
  }
}
