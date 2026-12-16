import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import '../core/constants/app_colors.dart';
import '../providers/experiences_provider.dart';
import '../widgets/experience_masonry_card.dart';
import '../widgets/skeleton_loader.dart';
import '../models/experience.dart';
import '../core/constants/experience_categories.dart';

const _cities = ['Cotonou', 'Ouidah', 'Porto-Novo', 'Abomey', 'Ganvié'];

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

  void _toggleMapView() { setState(() { _isMapView = !_isMapView; _selectedExperience = null; }); }
  List<Widget> _headerActions(ExperienceFilters filters) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final hasFilters = filters.city != null || filters.category != null;
    return [
      IconButton(tooltip: _sortByDistance ? 'Tri par proximité activé' : 'Proche', onPressed: _getUserLocation,
        icon: _isLocating ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : Icon(Icons.near_me_outlined, color: _sortByDistance ? AppColors.accentBlue : ink, size: 21)),
      IconButton(tooltip: _isMapView ? 'Afficher la liste' : 'Afficher la carte', onPressed: _toggleMapView,
        icon: Icon(_isMapView ? Icons.view_list_rounded : Icons.map_outlined, color: _isMapView ? AppColors.accentBlue : ink, size: 21)),
      IconButton(tooltip: hasFilters ? 'Filtres actifs' : 'Filtres', onPressed: () => _showFilters(filters),
        icon: Stack(clipBehavior: Clip.none, children: [
          Icon(Icons.tune_rounded, color: hasFilters ? AppColors.accentBlue : ink, size: 21),
          if (hasFilters) Positioned(right: -3, top: -3, child: Container(width: 7, height: 7, decoration: const BoxDecoration(color: AppColors.accentBlue, shape: BoxShape.circle))),
        ])),
      const SizedBox(width: 4),
    ];
  }
  Widget _desktopToolbar(ExperienceFilters filters, Color ink) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 8, 12, 0),
    child: Row(children: [Text('Explorer', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: ink)), const Spacer(), ..._headerActions(filters)]),
  );
  Future<void> _showFilters(ExperienceFilters current) async {
    String? city = current.city; String? category = current.category;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurfaceRaised : AppColors.lightSurface;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final inkSoft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    await showModalBottomSheet<void>(context: context, isScrollControlled: true, backgroundColor: Colors.transparent,
      builder: (sheetContext) => StatefulBuilder(builder: (sheetContext, setSheetState) => SafeArea(top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
          decoration: BoxDecoration(color: surface, borderRadius: const BorderRadius.vertical(top: Radius.circular(24)), border: Border.all(color: border)),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Center(child: Container(width: 38, height: 4, decoration: BoxDecoration(color: inkSoft.withValues(alpha: 0.35), borderRadius: BorderRadius.circular(4)))),
            const SizedBox(height: 18),
            Row(children: [Expanded(child: Text('Filtrer les expériences', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: ink))), TextButton(onPressed: () => setSheetState(() { city = null; category = null; }), child: const Text('Réinitialiser'))]),
            const SizedBox(height: 16),
            Text('Ville', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: ink)),
            const SizedBox(height: 9),
            Wrap(spacing: 8, runSpacing: 8, children: [
              ChoiceChip(label: const Text('Toutes'), selected: city == null, onSelected: (_) => setSheetState(() => city = null)),
              ..._cities.map((value) => ChoiceChip(label: Text(value), selected: city == value, onSelected: (_) => setSheetState(() => city = city == value ? null : value))),
            ]),
            const SizedBox(height: 18),
            Text('Catégorie', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: ink)),
            const SizedBox(height: 9),
            Wrap(spacing: 8, runSpacing: 8, children: [
              ChoiceChip(label: const Text('Toutes'), selected: category == null, onSelected: (_) => setSheetState(() => category = null)),
              ...kExperienceCategories.map((item) => ChoiceChip(label: Text(item.label), selected: category == item.value, selectedColor: AppColors.categoryColor(item.value).withValues(alpha: 0.18), onSelected: (_) => setSheetState(() => category = category == item.value ? null : item.value))),
            ]),
            const SizedBox(height: 22),
            SizedBox(width: double.infinity, child: ElevatedButton(
              onPressed: () { ref.read(filtersProvider.notifier).setCity(city); ref.read(filtersProvider.notifier).setCategory(category); Navigator.of(sheetContext).pop(); },
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.accentBlue, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
              child: const Text('Afficher les résultats'),
            )),
          ]),
        ),
      )),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = ref.watch(filteredExperiencesProvider);
    final filters = ref.watch(filtersProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final inkSoft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final content = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (widget.expandedCards) _desktopToolbar(filters, ink),
        if (widget.expandedCards) const SizedBox(height: 14),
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
    if (widget.expandedCards) return content;
    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBg : AppColors.lightBg,
      appBar: AppBar(backgroundColor: isDark ? AppColors.darkBg : AppColors.lightBg, elevation: 0, titleSpacing: 4,
        title: Text('Explorer', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: ink)),
        actions: _headerActions(filters)),
      body: SafeArea(top: false, child: content),
    );
  }
}
 extends StatelessWidget {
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
