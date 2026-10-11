import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/constants/app_colors.dart';
import '../services/artisan_application_service.dart';

class ArtisanApplicationScreen extends StatefulWidget {
  const ArtisanApplicationScreen({super.key});
  @override
  State<ArtisanApplicationScreen> createState() =>
      _ArtisanApplicationScreenState();
}

class _ArtisanApplicationScreenState extends State<ArtisanApplicationScreen> {
  final _service = ArtisanApplicationService(Supabase.instance.client);
  final _picker = ImagePicker();
  static const _steps = [
    (
      'Ton activité',
      [
        'activity_name',
        'activity_type',
        'activity_description',
        'activity_years'
      ]
    ),
    (
      'Responsable',
      ['manager_full_name', 'manager_role', 'manager_phone', 'manager_email']
    ),
    (
      'Adresse et lieu',
      [
        'business_address',
        'city',
        'district',
        'activity_location',
        'latitude',
        'longitude'
      ]
    ),
    (
      'Offre et tarifs',
      ['unit_price_fcfa', 'unit_label', 'duration', 'group_size', 'audience']
    ),
    ('Photos et identité', <String>[]),
  ];
  static const _fieldKeys = [
    'activity_name',
    'activity_type',
    'activity_description',
    'activity_years',
    'manager_full_name',
    'manager_role',
    'manager_phone',
    'manager_email',
    'business_address',
    'city',
    'district',
    'activity_location',
    'latitude',
    'longitude',
    'unit_price_fcfa',
    'unit_label',
    'duration',
    'group_size',
    'audience',
  ];
  static const _labels = <String, String>{
    'activity_name': 'Nom de l’activité',
    'activity_type': 'Type d’activité',
    'activity_description':
        'Décris l’expérience proposée (40 caractères minimum)',
    'activity_years': 'Années d’expérience',
    'manager_full_name': 'Nom complet du responsable',
    'manager_role': 'Fonction dans l’activité',
    'manager_phone': 'Téléphone de contact',
    'manager_email': 'Email de contact',
    'business_address': 'Adresse professionnelle',
    'city': 'Ville',
    'district': 'Quartier / commune',
    'activity_location': 'Lieu exact où se déroule l’expérience',
    'latitude': 'Latitude (optionnel)',
    'longitude': 'Longitude (optionnel)',
    'unit_price_fcfa': 'Prix en FCFA par unité',
    'unit_label': 'Unité facturée (personne, produit, groupe…)',
    'duration': 'Durée',
    'group_size': 'Capacité / taille du groupe',
    'audience': 'Public visé et conditions particulières',
  };
  final _controllers = {
    for (final key in _fieldKeys) key: TextEditingController()
  };
  Map<String, dynamic>? _application;
  List<String> _mediaPaths = [];
  String? _identityPath;
  int _step = 0;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      var app = await _service.loadMine();
      app ??= await _service.createDraft();
      for (final key in _fieldKeys) {
        _controllers[key]!.text = app[key]?.toString() ?? '';
      }
      if (!mounted) return;
      setState(() {
        _application = app;
        _mediaPaths = List<String>.from(app!['media_paths'] ?? const []);
        _identityPath = app['identity_document_path'] as String?;
        _step = (((app['current_step'] as num?)?.toInt() ?? 1) - 1).clamp(0, 4);
        _loading = false;
      });
    } catch (e) {
      if (mounted)
        setState(() {
          _error = _friendlyError(e);
          _loading = false;
        });
    }
  }

  Map<String, dynamic> _values() => {
        for (final key in _fieldKeys)
          key: ['activity_years', 'unit_price_fcfa'].contains(key)
              ? int.tryParse(_controllers[key]!.text.trim())
              : ['latitude', 'longitude'].contains(key)
                  ? double.tryParse(_controllers[key]!.text.trim())
                  : _controllers[key]!.text.trim(),
        'current_step': _step + 1,
        'media_paths': _mediaPaths,
        'identity_document_path': _identityPath,
      };

  Future<void> _save({int? nextStep}) async {
    if (_application == null) return;
    if (nextStep != null && nextStep > _step) {
      final validationError = _validateStep(_step);
      if (validationError != null) {
        setState(() => _error = validationError);
        return;
      }
    }
    final previousStep = _step;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (nextStep != null) _step = nextStep;
      final saved = await _service.saveDraft(_values());
      if (mounted) setState(() => _application = saved);
    } catch (e) {
      if (mounted) {
        setState(() {
          _step = previousStep;
          _error = _friendlyError(e);
        });
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pickMedia({required bool video}) async {
    try {
      final appId = _application?['id'] as String?;
      if (appId == null) return;
      if (video) {
        final file = await _picker.pickVideo(
            source: ImageSource.gallery,
            maxDuration: const Duration(minutes: 2));
        if (file != null)
          _mediaPaths = [
            ..._mediaPaths,
            await _service.upload(file, appId, 'video')
          ];
      } else {
        final files = await _picker.pickMultiImage(imageQuality: 82);
        for (final file in files.take(5 - _mediaPaths.length)) {
          _mediaPaths = [
            ..._mediaPaths,
            await _service.upload(file, appId, 'photo')
          ];
        }
      }
      await _save();
    } catch (e) {
      if (mounted) setState(() => _error = _friendlyError(e));
    }
  }

  Future<void> _pickIdentity() async {
    try {
      final file = await _picker.pickImage(
          source: ImageSource.gallery, imageQuality: 85);
      if (file == null) return;
      _identityPath = await _service.upload(
          file, _application!['id'] as String, 'identity');
      await _save();
    } catch (e) {
      if (mounted) setState(() => _error = _friendlyError(e));
    }
  }

  Future<void> _submit() async {
    for (var step = 0; step < 4; step++) {
      final validationError = _validateStep(step);
      if (validationError != null) {
        setState(() {
          _step = step;
          _error = validationError;
        });
        return;
      }
    }
    if (_mediaPaths.isEmpty || _identityPath == null) {
      setState(() => _error =
          'Ajoute au moins une photo ou vidéo et une photo lisible de ta pièce d’identité.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final submitted = await _service.saveDraft({
        ..._values(),
        'status': 'pending_review',
        'current_step': 6,
        'submitted_at': DateTime.now().toUtc().toIso8601String()
      });
      if (mounted) setState(() => _application = submitted);
    } catch (e) {
      if (mounted) setState(() => _error = _friendlyError(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String? _validateStep(int step) {
    String value(String key) => _controllers[key]!.text.trim();
    switch (step) {
      case 0:
        if (value('activity_name').length < 2 ||
            value('activity_type').length < 2) {
          return 'Indique le nom et le type de ton activite.';
        }
        if (value('activity_description').length < 40) {
          return 'La description de l activite doit contenir au moins 40 caracteres.';
        }
        if (value('activity_years').isNotEmpty &&
            int.tryParse(value('activity_years')) == null) {
          return 'Indique un nombre valide d annees d experience.';
        }
        break;
      case 1:
        if (value('manager_full_name').length < 3 ||
            value('manager_phone').length < 6) {
          return 'Indique le nom complet et un numero de telephone valide.';
        }
        final email = value('manager_email');
        if (email.length < 5 || !email.contains('@') || !email.contains('.')) {
          return 'Indique une adresse email valide pour te contacter.';
        }
        break;
      case 2:
        if (value('business_address').length < 4 ||
            value('city').length < 2 ||
            value('activity_location').length < 4) {
          return 'Complete l adresse, la ville et le lieu de l activite.';
        }
        for (final key in ['latitude', 'longitude']) {
          if (value(key).isNotEmpty && double.tryParse(value(key)) == null) {
            return 'Les coordonnees GPS doivent etre des nombres valides.';
          }
        }
        break;
      case 3:
        final price = int.tryParse(value('unit_price_fcfa'));
        if (price == null || price <= 0 || value('unit_label').length < 2) {
          return 'Indique un prix positif et son unite (personne, produit, groupe).';
        }
        break;
    }
    return null;
  }

  String _friendlyError(Object error) {
    if (error is PostgrestException) {
      return 'Impossible d enregistrer le dossier. Verifie les informations et les pieces jointes.';
    }
    final details = error.toString();
    if (details.contains('415') ||
        details.toLowerCase().contains('mime type')) {
      return 'Ce format de fichier n est pas accepte par le stockage. Choisis une image JPG, PNG, WebP ou HEIC, ou une video MP4/MOV.';
    }
    return details.replaceFirst('Exception: ', '');
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final status = _application?['status'] as String?;
    return Scaffold(
        appBar: AppBar(title: const Text('Candidature artisan')),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : status != 'draft'
                ? _trackingView(status ?? 'pending_review')
                : _wizardView());
  }

  Widget _wizardView() {
    final (title, keys) = _steps[_step];
    return ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: [
          Row(
            children: List.generate(
              5,
              (i) => Expanded(
                child: Container(
                  height: 4,
                  margin: const EdgeInsets.only(right: 5),
                  decoration: BoxDecoration(
                    color: i <= _step ? AppColors.accentBlue : Colors.black12,
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 22),
          Text('Étape ${_step + 1} sur 5',
              style: const TextStyle(
                  color: AppColors.accentBlue, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Text(title,
              style:
                  const TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          const Text(
              'Ton brouillon est sauvegardé à chaque étape. Tu peux quitter et reprendre plus tard.',
              style: TextStyle(color: Colors.black54)),
          const SizedBox(height: 20),
          for (final key in keys) _field(key),
          if (_step == 4) ...[
            const Text('Images et vidéos de l’activité',
                style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              OutlinedButton.icon(
                  onPressed: _saving ? null : () => _pickMedia(video: false),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: Text('Ajouter des photos (${_mediaPaths.length}/5)')),
              OutlinedButton.icon(
                  onPressed: _saving ? null : () => _pickMedia(video: true),
                  icon: const Icon(Icons.video_library_outlined),
                  label: const Text('Ajouter une vidéo'))
            ]),
            Text(
                _mediaPaths.isEmpty
                    ? 'Au moins un média est requis.'
                    : '${_mediaPaths.length} média(s) ajouté(s)',
                style: const TextStyle(color: Colors.black54)),
            const SizedBox(height: 18),
            const Text('Pièce d’identité du responsable',
                style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            OutlinedButton.icon(
                onPressed: _saving ? null : _pickIdentity,
                icon: Icon(_identityPath == null
                    ? Icons.badge_outlined
                    : Icons.check_circle_outline),
                label: Text(_identityPath == null
                    ? 'Ajouter une photo de la pièce'
                    : 'Pièce d’identité ajoutée')),
            const Text(
                'Ce document reste privé et visible uniquement par toi et l’équipe chargée de la vérification.',
                style: TextStyle(color: Colors.black54, fontSize: 12)),
          ],
          if (_error != null) ...[
            const SizedBox(height: 14),
            Text(_error!, style: const TextStyle(color: Colors.red))
          ],
          const SizedBox(height: 24),
          Row(children: [
            if (_step > 0)
              Expanded(
                  child: OutlinedButton(
                      onPressed:
                          _saving ? null : () => _save(nextStep: _step - 1),
                      child: const Text('Retour'))),
            if (_step > 0) const SizedBox(width: 10),
            Expanded(
                child: FilledButton(
                    onPressed: _saving
                        ? null
                        : () =>
                            _step < 4 ? _save(nextStep: _step + 1) : _submit(),
                    child: _saving
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : Text(_step < 4
                            ? 'Enregistrer et continuer'
                            : 'Envoyer mon dossier')))
          ]),
        ]);
  }

  Widget _field(String key) {
    final multiline = [
      'activity_description',
      'business_address',
      'activity_location',
      'audience'
    ].contains(key);
    final numeric = [
      'activity_years',
      'latitude',
      'longitude',
      'unit_price_fcfa'
    ].contains(key);
    final keyboardType = key == 'manager_email'
        ? TextInputType.emailAddress
        : key == 'manager_phone'
            ? TextInputType.phone
            : numeric
                ? const TextInputType.numberWithOptions(
                    decimal: true, signed: true)
                : TextInputType.text;
    return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
            controller: _controllers[key],
            keyboardType: keyboardType,
            maxLines: multiline ? 4 : 1,
            decoration: InputDecoration(
                labelText: _labels[key],
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14)))));
  }

  Widget _trackingView(String status) {
    final title = switch (status) {
      'approved' => 'Candidature validée',
      'rejected' => 'Candidature refusée',
      'on_hold' => 'Dossier en attente',
      _ => 'Dossier envoyé'
    };
    final message = _application?['admin_message']?.toString() ?? '';
    final description = switch (status) {
      'pending_review' =>
        'Ton dossier est transmis à l’équipe Yonwa. Il sera analysé dans les prochaines heures et nous t’informerons dans l’application.',
      'on_hold' =>
        'L’équipe a mis ton dossier en attente. Consulte son message pour connaître la suite.',
      'approved' =>
        'Tu peux maintenant publier tes expériences et accéder à ton espace artisan.',
      'rejected' =>
        'Consulte le message de l’équipe Yonwa pour connaître la décision.',
      _ => ''
    };
    return ListView(padding: const EdgeInsets.all(24), children: [
      CircleAvatar(
          radius: 32,
          backgroundColor: status == 'approved'
              ? Colors.green.shade50
              : AppColors.accentBlue.withOpacity(.1),
          child: Icon(
              status == 'approved'
                  ? Icons.verified_outlined
                  : Icons.hourglass_top_rounded,
              color: status == 'approved' ? Colors.green : AppColors.accentBlue,
              size: 30)),
      const SizedBox(height: 16),
      Text(title,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      Text(description,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.black54)),
      if (message.isNotEmpty) ...[
        const SizedBox(height: 24),
        Card(
            child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Message de l’équipe Yonwa',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 8),
                      Text(message)
                    ])))
      ],
      const SizedBox(height: 20),
      const Text('Informations envoyées',
          style: TextStyle(fontWeight: FontWeight.w700)),
      for (final key in [
        'activity_name',
        'activity_type',
        'manager_full_name',
        'manager_phone',
        'city'
      ])
        if ((_application?[key]?.toString() ?? '').isNotEmpty)
          ListTile(
              dense: true,
              title: Text(_application![key].toString()),
              subtitle: Text(key.replaceAll('_', ' '))),
    ]);
  }
}
