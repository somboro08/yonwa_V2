import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../core/constants/app_colors.dart';
import '../models/experience.dart';
import '../providers/auth_provider.dart';
import '../providers/experiences_provider.dart';
import '../services/storage_service.dart';
import '../services/experiences_service.dart';
import '../services/supabase_client_provider.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';

class PublishExperienceScreen extends ConsumerStatefulWidget {
  final Experience? editExperience;
  const PublishExperienceScreen({super.key, this.editExperience});

  @override
  ConsumerState<PublishExperienceScreen> createState() => _PublishExperienceScreenState();
}

class _PublishExperienceScreenState extends ConsumerState<PublishExperienceScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _taglineController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _durationController = TextEditingController(text: '2h');
  final _groupSizeController = TextEditingController(text: '2-6 personnes');
  final _priceController = TextEditingController();
  final _latitudeController = TextEditingController(text: '6.37');
  final _longitudeController = TextEditingController(text: '2.39');

  String _selectedCity = 'Cotonou';
  String _selectedCategory = 'Culture';
  bool _allowDownload = true;

  final List<String> _cities = ['Cotonou', 'Ouidah', 'Porto-Novo', 'Abomey', 'Ganvié', 'Parakou', 'Natitingou', 'Grand-Popo'];
  final List<String> _categories = [
    'Culture',
    'Artisanat',
    'Arts & Musique',
    'Gastronomie',
    'Nature & Aventure',
    'Tradition & Vodoun',
  ];

  final List<XFile> _pickedImages = [];
  final List<XFile> _pickedVideos = [];
  bool _isSubmitting = false;
  bool get _isEditing => widget.editExperience != null;

  void _setAsCover(int index) {
    if (index <= 0 || index >= _pickedImages.length) return;
    setState(() {
      final selected = _pickedImages.removeAt(index);
      _pickedImages.insert(0, selected);
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Image définie comme couverture avec succès !'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    if (widget.editExperience != null) {
      final exp = widget.editExperience!;
      _titleController.text = exp.title;
      _taglineController.text = exp.tagline;
      _descriptionController.text = exp.description;
      _durationController.text = exp.duration;
      _groupSizeController.text = exp.groupSize;
      _priceController.text = exp.priceFcfa.toString();
      _latitudeController.text = exp.latitude.toString();
      _longitudeController.text = exp.longitude.toString();
      _selectedCity = exp.city;
      final catMap = {'Culture': 'Culture', 'Artisanat': 'Artisanat', 'Arts & Musique': 'danse', 'Gastronomie': 'gastronomie'};
      _selectedCategory = catMap.entries.where((e) => e.value == exp.category).map((e) => e.key).firstOrNull ?? exp.category;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _taglineController.dispose();
    _descriptionController.dispose();
    _durationController.dispose();
    _groupSizeController.dispose();
    _priceController.dispose();
    _latitudeController.dispose();
    _longitudeController.dispose();
    super.dispose();
  }

  Future<void> _pickImages() async {
    final picker = ImagePicker();
    final images = await picker.pickMultiImage(imageQuality: 75);
    if (images.isNotEmpty) {
      setState(() {
        _pickedImages.addAll(images);
      });
    }
  }

  Future<void> _getCurrentLocation() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Le service de localisation est désactivé.')));
      return;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Permission de localisation refusée.')));
        return;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Permission de localisation refusée définitivement.')));
      return;
    }

    try {
      Position position = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
      setState(() {
        _latitudeController.text = position.latitude.toStringAsFixed(6);
        _longitudeController.text = position.longitude.toStringAsFixed(6);
      });
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erreur: $e')));
    }
  }

  Future<void> _pickLocationOnMap() async {
    LatLng currentCenter = LatLng(
      double.tryParse(_latitudeController.text) ?? 6.37,
      double.tryParse(_longitudeController.text) ?? 2.39,
    );
    LatLng? pickedLocation = currentCenter;

    final result = await showDialog<LatLng>(
      context: context,
      builder: (context) {
        return StatefulBuilder(builder: (context, setStateDialog) {
          return AlertDialog(
            title: const Text('Choisir sur la carte'),
            content: SizedBox(
              width: double.maxFinite,
              height: 400,
              child: FlutterMap(
                options: MapOptions(
                  initialCenter: currentCenter,
                  initialZoom: 13,
                  onTap: (tapPosition, point) {
                    setStateDialog(() {
                      pickedLocation = point;
                    });
                  },
                ),
                children: [
                  TileLayer(
                    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.example.yonwa',
                    retinaMode: RetinaMode.isHighDensity(context),
                  ),
                  if (pickedLocation != null)
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: pickedLocation!,
                          width: 40,
                          height: 40,
                          child: const Icon(Icons.location_pin, color: Colors.red, size: 40),
                        )
                      ],
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
              ElevatedButton(onPressed: () => Navigator.pop(context, pickedLocation), child: const Text('Valider')),
            ],
          );
        });
      },
    );

    if (result != null) {
      setState(() {
        _latitudeController.text = result.latitude.toStringAsFixed(6);
        _longitudeController.text = result.longitude.toStringAsFixed(6);
      });
    }
  }

  Future<void> _pickVideos() async {
    final picker = ImagePicker();
    final video = await picker.pickVideo(source: ImageSource.gallery);
    if (video != null) {
      setState(() {
        _pickedVideos.add(video);
      });
    }
  }

  void _removeVideo(int index) { setState(() { _pickedVideos.removeAt(index); }); }

  void _removeImage(int index) { setState(() { _pickedImages.removeAt(index); }); }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (!_isEditing && _pickedImages.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Veuillez ajouter au moins une image illustrative.')),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final client = ref.read(supabaseClientProvider);
      if (client == null) throw Exception("Supabase non configuré.");

      final session = await requireActiveSession(client);
      final userId = session.user.id;
      final profile = ref.read(authProvider).profile;

      final storageService = StorageService(client);
      final List<String> imageUrls = [];
      final List<String> videoUrls = [];

      if (_isEditing) {
        // Garder les images/vidéos existantes
        imageUrls.addAll(widget.editExperience!.images);
        videoUrls.addAll(widget.editExperience!.videos);
      }

      // Upload des nouvelles images
      for (int i = 0; i < _pickedImages.length; i++) {
        final img = _pickedImages[i];
        final bytes = await img.readAsBytes();
        final ext = img.name.split('.').last;
        final path = '$userId/${DateTime.now().millisecondsSinceEpoch}_$i.$ext';
        final url = await storageService.uploadFile(bucket: 'experience-images', path: path, bytes: bytes, contentType: 'image/$ext');
        if (url != null) imageUrls.add(url);
      }

      // Upload des nouvelles vidéos
      for (int i = 0; i < _pickedVideos.length; i++) {
        final vid = _pickedVideos[i];
        final bytes = await vid.readAsBytes();
        final ext = vid.name.split('.').last;
        final path = '$userId/video_${DateTime.now().millisecondsSinceEpoch}_$i.$ext';
        final url = await storageService.uploadFile(bucket: 'experience-images', path: path, bytes: bytes, upsert: true);
        if (url != null) videoUrls.add(url);
      }

      if (!_isEditing && imageUrls.isEmpty) throw Exception("Échec de l'upload des images.");

      final categoryMap = {'Culture': 'culture', 'Artisanat': 'artisanat', 'Arts & Musique': 'danse', 'Gastronomie': 'gastronomie'};
      final dbCategory = categoryMap[_selectedCategory] ?? _selectedCategory.toLowerCase();

      final experiencesService = ExperiencesService(client);

      if (_isEditing) {
        // Mode édition : update
        await experiencesService.update(widget.editExperience!.id, {
          'title': _titleController.text.trim(),
          'tagline': _taglineController.text.trim(),
          'description': _descriptionController.text.trim(),
          'city': _selectedCity,
          'category': dbCategory,
          'images': imageUrls,
          'videos': videoUrls,
          'duration': _durationController.text.trim(),
          'group_size': _groupSizeController.text.trim(),
          'price_fcfa': int.parse(_priceController.text.trim()),
          'latitude': double.tryParse(_latitudeController.text.trim()) ?? 6.37,
          'longitude': double.tryParse(_longitudeController.text.trim()) ?? 2.39,
        });
        ref.invalidate(experiencesProvider);
        ref.invalidate(artisanExperiencesProvider(userId));
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Expérience modifiée avec succès !')));
          Navigator.of(context).pop();
        }
      } else {
        // Mode création
        final experience = Experience(
          id: '',
          title: _titleController.text.trim(),
          tagline: _taglineController.text.trim(),
          description: _descriptionController.text.trim(),
          city: _selectedCity,
          category: dbCategory,
          guideName: profile?.displayName ?? session.user.email?.split('@').first ?? 'Artisan local',
          guideId: userId,
          images: imageUrls,
          videos: videoUrls,
          rating: 5.0,
          reviewCount: 0,
          duration: _durationController.text.trim(),
          groupSize: _groupSizeController.text.trim(),
          priceFcfa: int.parse(_priceController.text.trim()),
          latitude: double.tryParse(_latitudeController.text.trim()) ?? 6.37,
          longitude: double.tryParse(_longitudeController.text.trim()) ?? 2.39,
          isActive: true,
        );
        final created = await experiencesService.create(experience);
        if (!mounted) return;
        if (created != null) {
          ref.invalidate(experiencesProvider);
          ref.invalidate(artisanExperiencesProvider(userId));
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Votre expérience a été publiée avec succès !')));
          Navigator.of(context).pop();
        } else {
          throw Exception("Impossible d'enregistrer l'expérience.");
        }
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erreur : $e')));
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final inkSoft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Modifier l\'expérience' : 'Publier une Expérience'),
        actions: [
          IconButton(
            onPressed: _isSubmitting ? null : _submit,
            icon: _isSubmitting
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.blue))
                : const Icon(Icons.check),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isDesktop = constraints.maxWidth >= 1200;
          final isTablet = constraints.maxWidth >= 768;
          final isWide = isDesktop || isTablet;
          final horizontalPad = isDesktop ? (constraints.maxWidth - 800) / 2 : 24.0;

          return Form(
            key: _formKey,
            child: ListView(
              padding: EdgeInsets.fromLTRB(horizontalPad, 24, horizontalPad, 40),
              children: [
                Text(
                  'Créez une offre attractive pour faire découvrir la richesse de votre patrimoine béninois.',
                  style: TextStyle(fontSize: 13.5, color: inkSoft),
                ),
                const SizedBox(height: 24),

                // Ligne 1 : Images + Vidéos coté à côte sur desktop
                if (isWide)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: _buildImagesSection(ink, inkSoft, border)),
                      const SizedBox(width: 24),
                      Expanded(child: _buildVideosSection(ink, inkSoft, border, isDark)),
                    ],
                  )
                else ...[_buildImagesSection(ink, inkSoft, border), const SizedBox(height: 24), _buildVideosSection(ink, inkSoft, border, isDark)],

                const SizedBox(height: 24),

                // Titre + Accroche
                if (isWide)
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _titleController,
                          decoration: const InputDecoration(labelText: 'Titre de l\'expérience'),
                          validator: (v) => v == null || v.trim().isEmpty ? 'Requis' : null,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: TextFormField(
                          controller: _taglineController,
                          decoration: const InputDecoration(labelText: 'Phrase d\'accroche'),
                          validator: (v) => v == null || v.trim().isEmpty ? 'Requis' : null,
                        ),
                      ),
                    ],
                  )
                else ...[  
                  TextFormField(
                    controller: _titleController,
                    decoration: const InputDecoration(labelText: 'Titre de l\'expérience'),
                    validator: (v) => v == null || v.trim().isEmpty ? 'Requis' : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _taglineController,
                    decoration: const InputDecoration(labelText: 'Phrase d\'accroche (ex: Vibrez au rythme du Vodoun)'),
                    validator: (v) => v == null || v.trim().isEmpty ? 'Requis' : null,
                  ),
                ],

                const SizedBox(height: 16),
                TextFormField(
                  controller: _descriptionController,
                  maxLines: 4,
                  decoration: const InputDecoration(labelText: 'Description détaillée'),
                  validator: (v) => v == null || v.trim().isEmpty ? 'Requis' : null,
                ),
                const SizedBox(height: 16),

                // Ville + Catégorie (Sélection ou Saisie personnalisée)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Autocomplete<String>(
                            optionsBuilder: (TextEditingValue textEditingValue) {
                              if (textEditingValue.text.isEmpty) return _cities;
                              return _cities.where((option) => option.toLowerCase().contains(textEditingValue.text.toLowerCase()));
                            },
                            onSelected: (selection) => setState(() => _selectedCity = selection),
                            fieldViewBuilder: (context, controller, focusNode, onFieldSubmitted) {
                              if (controller.text.isEmpty && _selectedCity.isNotEmpty) controller.text = _selectedCity;
                              return TextFormField(
                                controller: controller,
                                focusNode: focusNode,
                                decoration: const InputDecoration(
                                  labelText: 'Ville',
                                  hintText: 'Choisir ou éditer une ville',
                                  suffixIcon: Icon(Icons.edit_location_alt_outlined, size: 18),
                                ),
                                onChanged: (val) => _selectedCity = val,
                                validator: (v) => v == null || v.trim().isEmpty ? 'Requis' : null,
                              );
                            },
                          ),
                          const SizedBox(height: 4),
                          Text('💡 Vous pouvez taper une nouvelle ville.', style: TextStyle(fontSize: 10.5, color: inkSoft)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Autocomplete<String>(
                            optionsBuilder: (TextEditingValue textEditingValue) {
                              if (textEditingValue.text.isEmpty) return _categories;
                              return _categories.where((option) => option.toLowerCase().contains(textEditingValue.text.toLowerCase()));
                            },
                            onSelected: (selection) => setState(() => _selectedCategory = selection),
                            fieldViewBuilder: (context, controller, focusNode, onFieldSubmitted) {
                              if (controller.text.isEmpty && _selectedCategory.isNotEmpty) controller.text = _selectedCategory;
                              return TextFormField(
                                controller: controller,
                                focusNode: focusNode,
                                decoration: const InputDecoration(
                                  labelText: 'Catégorie',
                                  hintText: 'Choisir ou éditer une catégorie',
                                  suffixIcon: Icon(Icons.category_outlined, size: 18),
                                ),
                                onChanged: (val) => _selectedCategory = val,
                                validator: (v) => v == null || v.trim().isEmpty ? 'Requis' : null,
                              );
                            },
                          ),
                          const SizedBox(height: 4),
                          Text('💡 Vous pouvez taper une nouvelle catégorie.', style: TextStyle(fontSize: 10.5, color: inkSoft)),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 20),

                // Switch Autoriser le téléchargement
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkSurfaceRaised : AppColors.lightSurfaceRaised,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: border),
                  ),
                  child: SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      'Autoriser le téléchargement des médias',
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: ink),
                    ),
                    subtitle: Text(
                      'Permet aux voyageurs de télécharger directement vos photos et vidéos dans leur galerie.',
                      style: TextStyle(fontSize: 11.5, color: inkSoft),
                    ),
                    value: _allowDownload,
                    activeColor: AppColors.accentBlue,
                    onChanged: (val) => setState(() => _allowDownload = val),
                  ),
                ),

                const SizedBox(height: 16),

                // Durée + Taille groupe + Prix sur une ligne
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _durationController,
                        decoration: const InputDecoration(labelText: 'Durée (ex: 2h)'),
                        validator: (v) => v == null || v.trim().isEmpty ? 'Requis' : null,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: TextFormField(
                        controller: _groupSizeController,
                        decoration: const InputDecoration(labelText: 'Taille du groupe'),
                        validator: (v) => v == null || v.trim().isEmpty ? 'Requis' : null,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: TextFormField(
                        controller: _priceController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Tarif / pers. (FCFA)'),
                        validator: (v) => v == null || int.tryParse(v) == null ? 'Requis' : null,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Localisation
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _latitudeController,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: const InputDecoration(labelText: 'Latitude'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextFormField(
                              controller: _longitudeController,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: const InputDecoration(labelText: 'Longitude'),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      icon: const Icon(Icons.my_location),
                      tooltip: 'Position actuelle',
                      onPressed: _getCurrentLocation,
                      style: IconButton.styleFrom(backgroundColor: isDark ? AppColors.darkSurfaceRaised : AppColors.lightSurfaceRaised),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      icon: const Icon(Icons.map),
                      tooltip: 'Choisir sur la carte',
                      onPressed: _pickLocationOnMap,
                      style: IconButton.styleFrom(backgroundColor: isDark ? AppColors.darkSurfaceRaised : AppColors.lightSurfaceRaised),
                    ),
                  ],
                ),
                const SizedBox(height: 40),
                ElevatedButton(
                  onPressed: _isSubmitting ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 52),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: _isSubmitting
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Text('Publier l\'expérience', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildImagesSection(Color ink, Color inkSoft, Color border) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Images illustratives', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: ink)),
            if (_pickedImages.isNotEmpty)
              Text(
                '${_pickedImages.length} photo(s)',
                style: TextStyle(fontSize: 12, color: inkSoft),
              ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          'La 1ère photo sera la Couverture de votre expérience.',
          style: TextStyle(fontSize: 11, color: inkSoft),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 135,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: _pickedImages.length + 1,
            itemBuilder: (context, index) {
              if (index == _pickedImages.length) {
                return GestureDetector(
                  onTap: _pickImages,
                  child: Container(
                    width: 120,
                    margin: const EdgeInsets.only(right: 12),
                    decoration: BoxDecoration(
                      border: Border.all(color: border, width: 1.5),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.add_a_photo_outlined, color: inkSoft, size: 28),
                        const SizedBox(height: 4),
                        Text('Ajouter photos', textAlign: TextAlign.center, style: TextStyle(fontSize: 10.5, color: inkSoft)),
                      ],
                    ),
                  ),
                );
              }
              final imgFile = _pickedImages[index];
              final isCover = index == 0;

              return Stack(
                children: [
                  Container(
                    width: 125,
                    margin: const EdgeInsets.only(right: 12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: isCover ? Border.all(color: AppColors.accentGold, width: 2.5) : null,
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Image.network(
                      imgFile.path,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(color: Colors.grey),
                    ),
                  ),

                  // Badge Couverture (1ère image)
                  if (isCover)
                    Positioned(
                      top: 6,
                      left: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppColors.accentGold,
                          borderRadius: BorderRadius.circular(8),
                          boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4)],
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.star_rounded, color: Colors.black, size: 12),
                            SizedBox(width: 2),
                            Text('COUVERTURE', style: TextStyle(color: Colors.black, fontSize: 8.5, fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ),
                    )
                  else
                    // Bouton "Définir comme couverture"
                    Positioned(
                      bottom: 6,
                      left: 6,
                      child: GestureDetector(
                        onTap: () => _setAsCover(index),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.75),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.star_outline_rounded, color: AppColors.accentGold, size: 11),
                              SizedBox(width: 2),
                              Text('En couverture', style: TextStyle(color: Colors.white, fontSize: 8.5)),
                            ],
                          ),
                        ),
                      ),
                    ),

                  // Bouton supprimer
                  Positioned(
                    top: 4,
                    right: 16,
                    child: GestureDetector(
                      onTap: () => _removeImage(index),
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
                        child: const Icon(Icons.close, color: Colors.white, size: 14),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildVideosSection(Color ink, Color inkSoft, Color border, bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Vidéo (optionnel)', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: ink)),
        const SizedBox(height: 10),
        SizedBox(
          height: 120,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: _pickedVideos.length + 1,
            itemBuilder: (context, index) {
              if (index == _pickedVideos.length) {
                return GestureDetector(
                  onTap: _pickVideos,
                  child: Container(
                    width: 120, margin: const EdgeInsets.only(right: 12),
                    decoration: BoxDecoration(border: Border.all(color: border, width: 1.5), borderRadius: BorderRadius.circular(16), color: isDark ? AppColors.darkSurfaceRaised : AppColors.lightSurfaceRaised),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.videocam, color: inkSoft, size: 28), const SizedBox(height: 4), Text('Ajouter une vidéo', textAlign: TextAlign.center, style: TextStyle(fontSize: 10, color: inkSoft))]),
                  ),
                );
              }
              final vidFile = _pickedVideos[index];
              return Stack(
                children: [
                  Container(
                    width: 120, margin: const EdgeInsets.only(right: 12),
                    decoration: BoxDecoration(color: isDark ? AppColors.darkSurfaceRaised : AppColors.lightSurfaceRaised, borderRadius: BorderRadius.circular(16), border: Border.all(color: border)),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [const Icon(Icons.videocam, color: AppColors.accentBlue, size: 28), const SizedBox(height: 4), Text(vidFile.name.length > 20 ? '${vidFile.name.substring(0, 17)}...' : vidFile.name, style: TextStyle(fontSize: 9, color: inkSoft))]),
                  ),
                  Positioned(
                    top: 4, right: 16,
                    child: GestureDetector(
                      onTap: () => _removeVideo(index),
                      child: Container(padding: const EdgeInsets.all(4), decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle), child: const Icon(Icons.close, color: Colors.white, size: 14)),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}
