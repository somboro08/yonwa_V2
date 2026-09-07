import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:intl/intl.dart';
import '../core/constants/app_colors.dart';
import '../core/utils/adaptive_sheet.dart';
import '../models/event.dart';
import '../models/event_media.dart';
import '../providers/events_provider.dart';
import '../providers/auth_provider.dart';
import '../services/storage_service.dart';
import '../services/supabase_client_provider.dart';

class AdminEventsScreen extends ConsumerStatefulWidget {
  const AdminEventsScreen({super.key});

  @override
  ConsumerState<AdminEventsScreen> createState() => _AdminEventsScreenState();
}

class _AdminEventsScreenState extends ConsumerState<AdminEventsScreen> {
  final _picker = ImagePicker();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final inkSoft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;
    final authState = ref.watch(authProvider);
    final eventsAsync = ref.watch(eventsProvider);

    if (!authState.isAuthenticated) {
      return Scaffold(
        appBar: AppBar(title: const Text('Admin Événements')),
        body: Center(child: Text('Connecte-toi pour gérer les événements', style: TextStyle(color: inkSoft))),
      );
    }

    if (!authState.isAdmin) {
      return Scaffold(
        appBar: AppBar(title: const Text('Admin Événements')),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              HugeIcon(icon: HugeIcons.strokeRoundedUser, color: inkSoft, size: 40),
              const SizedBox(height: 14),
              Text('Accès réservé aux administrateurs', style: TextStyle(fontSize: 15, color: ink, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Gérer les événements'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add, color: AppColors.accentBlue),
            onPressed: () => _showEventForm(context, null),
          ),
        ],
      ),
      body: eventsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => Center(child: Text('Erreur de chargement', style: TextStyle(color: inkSoft))),
        data: (events) {
          if (events.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  HugeIcon(icon: HugeIcons.strokeRoundedCalendar03, color: inkSoft, size: 48),
                  const SizedBox(height: 16),
                  Text('Aucun événement', style: TextStyle(fontSize: 15, color: inkSoft)),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    onPressed: () => _showEventForm(context, null),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Créer un événement'),
                  ),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: events.length,
            itemBuilder: (context, index) {
              final event = events[index];
              return _EventListTile(
                event: event,
                onEdit: () => _showEventForm(context, event),
                onDelete: () => _deleteEvent(event),
                onManageMedia: () => _showMediaManager(context, event),
                isDark: isDark,
                ink: ink,
                inkSoft: inkSoft,
              );
            },
          );
        },
      ),
    );
  }

  void _showEventForm(BuildContext context, Event? event) {
    showAdaptiveSheet(
      context: context,
      builder: (context) => _EventFormSheet(
        event: event,
        onSave: (saved) {
          ref.invalidate(eventsProvider);
          Navigator.of(context).pop();
        },
      ),
    );
  }

  void _showMediaManager(BuildContext context, Event event) {
    showAdaptiveSheet(
      context: context,
      builder: (context) => _MediaManagerSheet(event: event),
    );
  }

  Future<void> _deleteEvent(Event event) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer l\'événement ?'),
        content: Text('Êtes-vous sûr de vouloir supprimer "${event.title}" ?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Annuler')),
          TextButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Supprimer', style: TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (confirmed == true) {
      final service = ref.read(eventsServiceProvider);
      await service.delete(event.id);
      ref.invalidate(eventsProvider);
    }
  }
}

class _EventListTile extends StatelessWidget {
  final Event event;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onManageMedia;
  final bool isDark;
  final Color ink;
  final Color inkSoft;

  const _EventListTile({
    required this.event,
    required this.onEdit,
    required this.onDelete,
    required this.onManageMedia,
    required this.isDark,
    required this.ink,
    required this.inkSoft,
  });

  String _formatDate(DateTime? date) {
    if (date == null) return 'Date à confirmer';
    return DateFormat('dd/MM/yyyy').format(date);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurfaceRaised : AppColors.lightSurfaceRaised,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
      ),
      child: Row(
        children: [
          // Poster thumbnail
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(10)),
            child: event.posterUrl != null && event.posterUrl!.isNotEmpty
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.network(event.posterUrl!, fit: BoxFit.cover, errorBuilder: (c, u, e) => Container(color: AppColors.accentBlue.withValues(alpha: 0.1), child: const Icon(Icons.event, color: AppColors.accentBlue))),
                  )
                : Container(
                    decoration: BoxDecoration(color: AppColors.accentBlue.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
                    child: const Icon(Icons.event, color: AppColors.accentBlue),
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(event.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: ink)),
                const SizedBox(height: 4),
                Text(_formatDate(event.eventDate), style: TextStyle(fontSize: 12, color: inkSoft)),
                if (event.subtitle != null && event.subtitle!.isNotEmpty)
                  Text(event.subtitle!, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: inkSoft)),
              ],
            ),
          ),
          PopupMenuButton(
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'media', child: Row(children: [Icon(Icons.photo_library, size: 18), SizedBox(width: 8), Text('Médias')])),
              const PopupMenuItem(value: 'edit', child: Row(children: [Icon(Icons.edit, size: 18), SizedBox(width: 8), Text('Modifier')])),
              const PopupMenuItem(value: 'delete', child: Row(children: [Icon(Icons.delete, color: Colors.red, size: 18), SizedBox(width: 8), Text('Supprimer', style: TextStyle(color: Colors.red))])),
            ],
            onSelected: (value) {
              if (value == 'edit') onEdit();
              if (value == 'delete') onDelete();
              if (value == 'media') onManageMedia();
            },
          ),
        ],
      ),
    );
  }
}

class _EventFormSheet extends ConsumerStatefulWidget {
  final Event? event;
  final void Function(Event) onSave;

  const _EventFormSheet({this.event, required this.onSave});

  @override
  ConsumerState<_EventFormSheet> createState() => _EventFormSheetState();
}

class _EventFormSheetState extends ConsumerState<_EventFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _titleCtrl;
  late TextEditingController _subtitleCtrl;
  late TextEditingController _descCtrl;
  late TextEditingController _explanationCtrl;
  DateTime? _eventDate;
  bool _isSaving = false;
  XFile? _posterFile;
  final _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: widget.event?.title ?? '');
    _subtitleCtrl = TextEditingController(text: widget.event?.subtitle ?? '');
    _descCtrl = TextEditingController(text: widget.event?.description ?? '');
    _explanationCtrl = TextEditingController(text: widget.event?.explanation ?? '');
    _eventDate = widget.event?.eventDate;
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _subtitleCtrl.dispose();
    _descCtrl.dispose();
    _explanationCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _eventDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );
    if (picked != null) setState(() => _eventDate = picked);
  }

  Future<void> _pickPoster() async {
    final file = await _picker.pickImage(source: ImageSource.gallery);
    if (file != null) setState(() => _posterFile = file);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);

    try {
      final service = ref.read(eventsServiceProvider);
      String? posterUrl = widget.event?.posterUrl;

      // Upload poster if new one selected
      if (_posterFile != null) {
        final client = ref.read(supabaseClientProvider);
        if (client != null) {
          final storage = StorageService(client);
          final bytes = await _posterFile!.readAsBytes();
          final path = 'poster_${DateTime.now().millisecondsSinceEpoch}.jpg';
          posterUrl = await storage.uploadFile(bucket: 'event-media', path: path, bytes: bytes, upsert: true);
        }
      }

      final event = Event(
        id: widget.event?.id ?? '',
        title: _titleCtrl.text.trim(),
        subtitle: _subtitleCtrl.text.trim().isEmpty ? null : _subtitleCtrl.text.trim(),
        description: _descCtrl.text.trim().isEmpty ? null : _descCtrl.text.trim(),
        explanation: _explanationCtrl.text.trim().isEmpty ? null : _explanationCtrl.text.trim(),
        posterUrl: posterUrl,
        eventDate: _eventDate,
        isActive: true,
        createdAt: widget.event?.createdAt ?? DateTime.now(),
      );

      if (widget.event != null) {
        final updated = await service.update(widget.event!.id, event.toInsertJson());
        if (updated != null) widget.onSave(updated);
      } else {
        final created = await service.create(event);
        if (created != null) widget.onSave(created);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Erreur lors de la sauvegarde')));
      }
    }

    if (mounted) setState(() => _isSaving = false);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;

    return DraggableScrollableSheet(
      initialChildSize: 0.9,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 12),
              Container(width: 36, height: 4, decoration: BoxDecoration(color: isDark ? AppColors.darkBorder : AppColors.lightBorder, borderRadius: BorderRadius.circular(4))),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(widget.event != null ? 'Modifier l\'événement' : 'Nouvel événement', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: ink)),
                    IconButton(onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.close)),
                  ],
                ),
              ),
              Expanded(
                child: Form(
                  key: _formKey,
                  child: ListView(
                    controller: scrollController,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    children: [
                      // Poster
                      GestureDetector(
                        onTap: _pickPoster,
                        child: Container(
                          height: 150,
                          decoration: BoxDecoration(
                            color: isDark ? AppColors.darkSurfaceRaised : AppColors.lightSurfaceRaised,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                          ),
                          child: _posterFile != null
                              ? ClipRRect(borderRadius: BorderRadius.circular(14), child: Image.asset(_posterFile!.path, fit: BoxFit.cover))
                              : widget.event?.posterUrl != null
                                  ? ClipRRect(borderRadius: BorderRadius.circular(14), child: Image.network(widget.event!.posterUrl!, fit: BoxFit.cover))
                                  : const Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.add_photo_alternate, size: 32, color: AppColors.accentBlue), SizedBox(height: 8), Text('Ajouter une image', style: TextStyle(color: AppColors.accentBlue))]),
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _titleCtrl,
                        decoration: const InputDecoration(labelText: 'Titre *', border: OutlineInputBorder()),
                        validator: (v) => v == null || v.trim().isEmpty ? 'Titre requis' : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _subtitleCtrl,
                        decoration: const InputDecoration(labelText: 'Sous-titre', border: OutlineInputBorder()),
                      ),
                      const SizedBox(height: 12),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(_eventDate != null ? DateFormat('dd/MM/yyyy').format(_eventDate!) : 'Date de l\'événement', style: TextStyle(color: ink)),
                        trailing: const Icon(Icons.calendar_today, color: AppColors.accentBlue),
                        onTap: _pickDate,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _descCtrl,
                        decoration: const InputDecoration(labelText: 'Description', border: OutlineInputBorder(), alignLabelWithHint: true),
                        maxLines: 3,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _explanationCtrl,
                        decoration: const InputDecoration(labelText: 'Explication détaillée (qu\'est-ce que c\'est, pourquoi, apport)', border: OutlineInputBorder(), alignLabelWithHint: true),
                        maxLines: 5,
                      ),
                      const SizedBox(height: 20),
                      ElevatedButton(
                        onPressed: _isSaving ? null : _save,
                        child: _isSaving
                            ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                            : Text(widget.event != null ? 'Enregistrer' : 'Créer l\'événement'),
                      ),
                      const SizedBox(height: 32),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _MediaManagerSheet extends ConsumerStatefulWidget {
  final Event event;

  const _MediaManagerSheet({required this.event});

  @override
  ConsumerState<_MediaManagerSheet> createState() => _MediaManagerSheetState();
}

class _MediaManagerSheetState extends ConsumerState<_MediaManagerSheet> {
  final _picker = ImagePicker();
  bool _isUploading = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final inkSoft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;
    final mediaAsync = ref.watch(eventMediaProvider(widget.event.id));

    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 12),
              Container(width: 36, height: 4, decoration: BoxDecoration(color: isDark ? AppColors.darkBorder : AppColors.lightBorder, borderRadius: BorderRadius.circular(4))),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(child: Text('Médias - ${widget.event.title}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: ink))),
                    IconButton(onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.close)),
                  ],
                ),
              ),
              // Upload buttons
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _isUploading ? null : () => _uploadMedia('image'),
                        icon: const Icon(Icons.image, size: 18),
                        label: const Text('Image'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _isUploading ? null : () => _uploadMedia('video'),
                        icon: const Icon(Icons.videocam, size: 18),
                        label: const Text('Vidéo'),
                      ),
                    ),
                  ],
                ),
              ),
              if (_isUploading)
                const Padding(
                  padding: EdgeInsets.all(12),
                  child: LinearProgressIndicator(),
                ),
              const SizedBox(height: 8),
              Expanded(
                child: mediaAsync.when(
                  loading: () => const Center(child: CircularProgressIndicator()),
                  error: (_, __) => Center(child: Text('Erreur', style: TextStyle(color: inkSoft))),
                  data: (media) {
                    if (media.isEmpty) {
                      return Center(child: Text('Aucun média', style: TextStyle(color: inkSoft)));
                    }
                    return ListView.builder(
                      controller: scrollController,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: media.length,
                      itemBuilder: (context, index) {
                        final item = media[index];
                        return _MediaListTile(
                          media: item,
                          onDelete: () => _deleteMedia(item),
                          onUpdate: (updates) => _updateMedia(item, updates),
                          isDark: isDark,
                          ink: ink,
                          inkSoft: inkSoft,
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _uploadMedia(String type) async {
    final file = type == 'image'
        ? await _picker.pickImage(source: ImageSource.gallery)
        : await _picker.pickVideo(source: ImageSource.gallery);
    if (file == null) return;

    setState(() => _isUploading = true);
    try {
      final client = ref.read(supabaseClientProvider);
      if (client == null) return;
      final storage = StorageService(client);
      final bytes = await file.readAsBytes();
      final ext = file.name.split('.').last;
      final path = 'event_${widget.event.id}_${DateTime.now().millisecondsSinceEpoch}.$ext';
      final url = await storage.uploadFile(bucket: 'event-media', path: path, bytes: bytes, upsert: true);
      if (url != null) {
        final service = ref.read(eventsServiceProvider);
        final maxOrder = 0; // Will be computed by service
        await service.addMedia(EventMedia(
          id: '',
          eventId: widget.event.id,
          mediaUrl: url,
          mediaType: type,
          year: widget.event.eventDate?.year,
          orderIndex: maxOrder,
          createdAt: DateTime.now(),
        ));
        ref.invalidate(eventMediaProvider(widget.event.id));
      }
    } catch (_) {}
    if (mounted) setState(() => _isUploading = false);
  }

  Future<void> _deleteMedia(EventMedia media) async {
    final service = ref.read(eventsServiceProvider);
    await service.deleteMedia(media.id);
    ref.invalidate(eventMediaProvider(widget.event.id));
  }

  Future<void> _updateMedia(EventMedia media, Map<String, dynamic> updates) async {
    final service = ref.read(eventsServiceProvider);
    await service.updateMedia(media.id, updates);
    ref.invalidate(eventMediaProvider(widget.event.id));
  }
}

class _MediaListTile extends StatelessWidget {
  final EventMedia media;
  final VoidCallback onDelete;
  final void Function(Map<String, dynamic>) onUpdate;
  final bool isDark;
  final Color ink;
  final Color inkSoft;

  const _MediaListTile({
    required this.media,
    required this.onDelete,
    required this.onUpdate,
    required this.isDark,
    required this.ink,
    required this.inkSoft,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurfaceRaised : AppColors.lightSurfaceRaised,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(8)),
            child: media.isImage
                ? ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.network(media.mediaUrl, fit: BoxFit.cover, errorBuilder: (c, u, e) => Container(color: Colors.grey.shade300, child: const Icon(Icons.image))))
                : Container(decoration: BoxDecoration(color: Colors.black, borderRadius: BorderRadius.circular(8)), child: const Icon(Icons.videocam, color: Colors.white)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(media.title ?? 'Sans titre', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: ink)),
                const SizedBox(height: 4),
                Text(media.year != null ? 'Année: ${media.year}' : 'Année non définie', style: TextStyle(fontSize: 11, color: inkSoft)),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.edit, size: 18, color: AppColors.accentBlue),
            onPressed: () => _showEditDialog(context),
          ),
          IconButton(
            icon: const Icon(Icons.delete, size: 18, color: Colors.red),
            onPressed: onDelete,
          ),
        ],
      ),
    );
  }

  void _showEditDialog(BuildContext context) {
    final titleCtrl = TextEditingController(text: media.title ?? '');
    final yearCtrl = TextEditingController(text: media.year?.toString() ?? '');
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Modifier le média'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Titre')),
            const SizedBox(height: 8),
            TextField(controller: yearCtrl, decoration: const InputDecoration(labelText: 'Année'), keyboardType: TextInputType.number),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Annuler')),
          TextButton(
            onPressed: () {
              onUpdate({
                'title': titleCtrl.text.trim().isEmpty ? null : titleCtrl.text.trim(),
                'year': int.tryParse(yearCtrl.text),
              });
              Navigator.of(context).pop();
            },
            child: const Text('Enregistrer'),
          ),
        ],
      ),
    );
  }
}
