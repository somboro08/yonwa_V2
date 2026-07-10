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

class PublishExperienceScreen extends ConsumerStatefulWidget {
  const PublishExperienceScreen({super.key});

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
  String _selectedCategory = 'culture';

  final List<String> _cities = ['Cotonou', 'Ouidah', 'Porto-Novo', 'Abomey', 'Ganvié'];
  final List<Map<String, String>> _categories = [
    {'value': 'culture', 'label': 'Culture'},
    {'value': 'artisanat', 'label': 'Artisanat'},
    {'value': 'danse', 'label': 'Arts & Musique'},
    {'value': 'gastronomie', 'label': 'Gastronomie'},
  ];

  final List<XFile> _pickedImages = [];
  final List<XFile> _pickedVideos = [];
  bool _isSubmitting = false;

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
    if (_pickedImages.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Veuillez ajouter au moins une image illustrative.')),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final client = ref.read(supabaseClientProvider);
      if (client == null) throw Exception("Supabase non configuré.");

      // ✅ CORRECTIF RLS : session validée + rafraîchie si nécessaire
      // requireActiveSession() garantit que auth.uid() != NULL côté Postgres
      final session = await requireActiveSession(client);
      final userId = session.user.id;
      final profile = ref.read(authProvider).profile;

      debugPrint('[PublishExp] ✅ session.user.id: $userId');
      debugPrint('[PublishExp] ✅ token expires in: ${(session.expiresAt ?? 0) - DateTime.now().millisecondsSinceEpoch ~/ 1000}s');

      final storageService = StorageService(client);
      final List<String> imageUrls = [];

      // 1. Upload des images vers Supabase Storage
      for (int i = 0; i < _pickedImages.length; i++) {
        final img = _pickedImages[i];
        final bytes = await img.readAsBytes();
        final ext = img.name.split('.').last;
        final path = '$userId/${DateTime.now().millisecondsSinceEpoch}_$i.$ext';

        final url = await storageService.uploadFile(
          bucket: 'experience-images',
          path: path,
          bytes: bytes,
          contentType: 'image/$ext',
        );
        if (url != null) {
          imageUrls.add(url);
        }
      }

      // 1b. Upload des vidéos si présentes
      final List<String> videoUrls = [];
      for (int i = 0; i < _pickedVideos.length; i++) {
        final vid = _pickedVideos[i];
        final bytes = await vid.readAsBytes();
        final ext = vid.name.split('.').last;
        final path = '$userId/video_${DateTime.now().millisecondsSinceEpoch}_$i.$ext';

        final url = await storageService.uploadFile(
          bucket: 'experience-images',
          path: path,
          bytes: bytes,
          upsert: true,
        );
        if (url != null) {
          videoUrls.add(url);
        }
      }

      if (imageUrls.isEmpty) throw Exception("Échec de l'upload des images.");

      // 2. Création de l'objet expérience
      final experience = Experience(
        id: '',
        title: _titleController.text.trim(),
        tagline: _taglineController.text.trim(),
        description: _descriptionController.text.trim(),
        city: _selectedCity,
        category: _selectedCategory,
        guideName: profile?.displayName ?? session.user.email?.split('@').first ?? 'Artisan local',
        guideId: userId,  // ← UUID identique à auth.uid() côté Postgres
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

      // ✅ Debug : log de la payload avant INSERT
      debugPrint('[PublishExp] toInsertJson: ${experience.toInsertJson()}');

      final experiencesService = ExperiencesService(client);
      final created = await experiencesService.create(experience);

      if (!mounted) return;

      if (created != null) {
        ref.invalidate(experiencesProvider);
        ref.invalidate(artisanExperiencesProvider(userId));

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Votre expérience a été publiée avec succès !')),
        );
        Navigator.of(context).pop();
      } else {
        throw Exception("Impossible d'enregistrer l'expérience.");
      }

    } catch (e) {
      debugPrint('[PublishExp] ERREUR: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur : $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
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
        title: const Text('Publier une Expérience'),
        actions: [
          IconButton(
            onPressed: _isSubmitting ? null : _submit,
            icon: _isSubmitting
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.blue))
                : const Icon(Icons.check),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(
              'Créez une offre attractive pour faire découvrir la richesse de votre patrimoine béninois.',
              style: TextStyle(fontSize: 13.5, color: inkSoft),
            ),
            const SizedBox(height: 24),
            
            // Sélecteur d'images horizontales
            Text('Images illustratives', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: ink)),
            const SizedBox(height: 10),
            SizedBox(
              height: 120,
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
                        child: Icon(Icons.add_a_photo_outlined, color: inkSoft, size: 28),
                      ),
                    );
                  }
                  
                  final imgFile = _pickedImages[index];
                  return Stack(
                    children: [
                      Container(
                        width: 120,
                        margin: const EdgeInsets.only(right: 12),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Image.network(
                          imgFile.path,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(color: Colors.grey),
                        ),
                      ),
                      Positioned(
                        top: 4,
                        right: 16,
                        child: GestureDetector(
                          onTap: () => _removeImage(index),
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: const BoxDecoration(
                              color: Colors.red,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.close, color: Colors.white, size: 14),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),

            const SizedBox(height: 24),
            Text('Vidéo message de l\'artisan (optionnel)', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: ink)),
            const SizedBox(height: 10),
            SizedBox(
              height: 100,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: _pickedVideos.length + 1,
                itemBuilder: (context, index) {
                  if (index == _pickedVideos.length) {
                    return GestureDetector(
                      onTap: _pickVideos,
                      child: Container(
                        width: 100, margin: const EdgeInsets.only(right: 12),
                        decoration: BoxDecoration(border: Border.all(color: border, width: 1.5), borderRadius: BorderRadius.circular(16), color: isDark ? AppColors.darkSurfaceRaised : AppColors.lightSurfaceRaised),
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.videocam, color: inkSoft, size: 24), const SizedBox(height: 4), Text('Ajouter\nune vidéo', textAlign: TextAlign.center, style: TextStyle(fontSize: 10, color: inkSoft))]),
                      ),
                    );
                  }
                  final vidFile = _pickedVideos[index];
                  return Stack(
                    children: [
                      Container(
                        width: 100, margin: const EdgeInsets.only(right: 12),
                        decoration: BoxDecoration(color: isDark ? AppColors.darkSurfaceRaised : AppColors.lightSurfaceRaised, borderRadius: BorderRadius.circular(16), border: Border.all(color: border)),
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.videocam, color: AppColors.accentBlue, size: 28), const SizedBox(height: 4), Text(vidFile.name.length > 20 ? '${vidFile.name.substring(0, 17)}...' : vidFile.name, style: TextStyle(fontSize: 9, color: inkSoft))]),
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

            const SizedBox(height: 24),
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
            const SizedBox(height: 16),
            TextFormField(
              controller: _descriptionController,
              maxLines: 4,
              decoration: const InputDecoration(labelText: 'Description détaillée'),
              validator: (v) => v == null || v.trim().isEmpty ? 'Requis' : null,
            ),
            const SizedBox(height: 16),
            
            DropdownButtonFormField<String>(
              initialValue: _selectedCity,
              decoration: const InputDecoration(labelText: 'Ville'),
              items: _cities.map((city) => DropdownMenuItem<String>(value: city, child: Text(city))).toList(),
              onChanged: (val) => setState(() => _selectedCity = val ?? 'Cotonou'),
            ),
            const SizedBox(height: 16),
            
            DropdownButtonFormField<String>(
              initialValue: _selectedCategory,
              decoration: const InputDecoration(labelText: 'Catégorie'),
              items: _categories.map((cat) => DropdownMenuItem<String>(value: cat['value']!, child: Text(cat['label']!))).toList(),
              onChanged: (val) => setState(() => _selectedCategory = val ?? 'culture'),
            ),
            const SizedBox(height: 16),
            
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _durationController,
                    decoration: const InputDecoration(labelText: 'Durée (ex: 2h, 1 jour)'),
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
              ],
            ),
            const SizedBox(height: 16),
            
            TextFormField(
              controller: _priceController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Tarif par personne (FCFA)'),
              validator: (v) => v == null || int.tryParse(v) == null ? 'Tarif numérique requis' : null,
            ),
            const SizedBox(height: 16),

            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _latitudeController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Latitude (optionnel)'),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: TextFormField(
                    controller: _longitudeController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Longitude (optionnel)'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 32),
            ElevatedButton(
              onPressed: _isSubmitting ? null : _submit,
              child: _isSubmitting
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Text('Publier l\'expérience'),
            ),
          ],
        ),
      ),
    );
  }
}
