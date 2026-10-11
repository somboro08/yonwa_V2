import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:image_picker/image_picker.dart';
import '../core/constants/app_colors.dart';
import '../models/immersive_series.dart';
import '../providers/immersive_series_provider.dart';
import '../providers/auth_provider.dart';
import '../services/supabase_client_provider.dart';
import '../services/storage_service.dart';

({String extension, String contentType})? _supportedImageFormat(List<int> bytes) {
  bool hasSignature(List<int> signature) =>
      bytes.length >= signature.length &&
      List<int>.generate(signature.length, (index) => bytes[index])
              .toString() ==
          signature.toString();

  if (hasSignature([0xFF, 0xD8, 0xFF])) {
    return (extension: 'jpg', contentType: 'image/jpeg');
  }
  if (hasSignature([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])) {
    return (extension: 'png', contentType: 'image/png');
  }
  if (bytes.length >= 12 &&
      String.fromCharCodes(bytes.sublist(0, 4)) == 'RIFF' &&
      String.fromCharCodes(bytes.sublist(8, 12)) == 'WEBP') {
    return (extension: 'webp', contentType: 'image/webp');
  }
  if (bytes.length >= 6 &&
      (String.fromCharCodes(bytes.sublist(0, 6)) == 'GIF87a' ||
          String.fromCharCodes(bytes.sublist(0, 6)) == 'GIF89a')) {
    return (extension: 'gif', contentType: 'image/gif');
  }
  return null;
}

class ArtisanMediaManagerScreen extends ConsumerStatefulWidget {
  final String artisanId;
  final String artisanName;

  const ArtisanMediaManagerScreen({
    super.key,
    required this.artisanId,
    required this.artisanName,
  });

  @override
  ConsumerState<ArtisanMediaManagerScreen> createState() => _ArtisanMediaManagerScreenState();
}

class _ArtisanMediaManagerScreenState extends ConsumerState<ArtisanMediaManagerScreen> {
  void _openCreateOrEditDialog([ImmersiveSeriesItem? editItem]) {
    final titleCtrl = TextEditingController(text: editItem?.title ?? '');
    final descCtrl = TextEditingController(text: editItem?.description ?? '');
    final durationCtrl = TextEditingController(text: editItem?.duration ?? '0:45');
    String mediaType = editItem?.mediaType ?? 'video';
    String mediaUrl = editItem?.mediaUrl ??
        'https://assets.mixkit.co/videos/preview/mixkit-potter-shaping-clay-on-a-wheel-41551-large.mp4';
    String city = editItem?.city ?? 'Cotonou';
    String category = editItem?.category ?? 'Artisanat';
    bool allowDownload = editItem?.allowDownload ?? true;
    XFile? pickedFile;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final isDark = Theme.of(context).brightness == Brightness.dark;
            final bg = isDark ? AppColors.darkSurface : AppColors.lightSurface;
            final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
            final inkSoft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;
            final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;

            return Container(
              height: MediaQuery.of(context).size.height * 0.85,
              padding: EdgeInsets.fromLTRB(20, 16, 20, MediaQuery.of(context).viewInsets.bottom + 20),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: ListView(
                children: [
                  Center(
                    child: Container(
                      width: 40, height: 4,
                      decoration: BoxDecoration(color: inkSoft.withOpacity(0.3), borderRadius: BorderRadius.circular(2)),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        editItem == null ? 'Publier un contenu média' : 'Modifier le contenu',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: ink),
                      ),
                      IconButton(onPressed: () => Navigator.pop(context), icon: Icon(Icons.close, color: inkSoft)),
                    ],
                  ),
                  const Divider(),
                  const SizedBox(height: 12),

                  // Pick Media Type (Photo / Vidéo)
                  Row(
                    children: [
                      Expanded(
                        child: ChoiceChip(
                          label: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.videocam, size: 16), SizedBox(width: 6), Text('Vidéo')]),
                          selected: mediaType == 'video',
                          onSelected: (val) {
                            if (val) setModalState(() => mediaType = 'video');
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ChoiceChip(
                          label: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.image, size: 16), SizedBox(width: 6), Text('Photo')]),
                          selected: mediaType == 'image',
                          onSelected: (val) {
                            if (val) setModalState(() => mediaType = 'image');
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Media Upload Trigger
                  GestureDetector(
                    onTap: () async {
                      final picker = ImagePicker();
                      if (mediaType == 'video') {
                        final v = await picker.pickVideo(source: ImageSource.gallery);
                        if (v != null) {
                          setModalState(() {
                            pickedFile = v;
                            mediaUrl = v.path;
                          });
                        }
                      } else {
                        final img = await picker.pickImage(
                          source: ImageSource.gallery,
                          imageQuality: 90,
                          maxWidth: 1920,
                          maxHeight: 1920,
                        );
                        if (img != null) {
                          setModalState(() {
                            pickedFile = img;
                            mediaUrl = img.path;
                          });
                        }
                      }
                    },
                    child: Container(
                      height: 130,
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.darkSurfaceRaised : AppColors.lightSurfaceRaised,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: border, style: BorderStyle.solid),
                      ),
                      child: pickedFile != null
                          ? Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(Icons.check_circle, color: Colors.green, size: 36),
                                  const SizedBox(height: 6),
                                  Text('Fichier sélectionné: ${pickedFile!.name}', style: TextStyle(fontSize: 12, color: inkSoft)),
                                ],
                              ),
                            )
                          : Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(mediaType == 'video' ? Icons.video_call_rounded : Icons.add_photo_alternate_rounded, color: AppColors.accentBlue, size: 36),
                                const SizedBox(height: 8),
                                Text(
                                  'Appuyez pour choisir une ${mediaType == "video" ? "vidéo" : "photo"}',
                                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: ink),
                                ),
                              ],
                            ),
                    ),
                  ),

                  const SizedBox(height: 16),
                  TextField(
                    controller: titleCtrl,
                    style: TextStyle(color: ink),
                    decoration: const InputDecoration(labelText: 'Titre du contenu', hintText: 'ex: Fabrication de gourde traditionnelle'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: descCtrl,
                    maxLines: 3,
                    style: TextStyle(color: ink),
                    decoration: const InputDecoration(labelText: 'Description', hintText: 'Expliquez les détails ou traditions...'),
                  ),
                  const SizedBox(height: 12),

                  if (mediaType == 'video')
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: TextField(
                        controller: durationCtrl,
                        style: TextStyle(color: ink),
                        decoration: const InputDecoration(labelText: 'Durée de la vidéo (ex: 0:45)'),
                      ),
                    ),

                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          onChanged: (v) => city = v,
                          controller: TextEditingController(text: city),
                          style: TextStyle(color: ink),
                          decoration: const InputDecoration(labelText: 'Ville'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          onChanged: (v) => category = v,
                          controller: TextEditingController(text: category),
                          style: TextStyle(color: ink),
                          decoration: const InputDecoration(labelText: 'Catégorie'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Download Permission Switch
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('Autoriser le téléchargement direct', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: ink)),
                    subtitle: Text('Les voyageurs pourront enregistrer ce média', style: TextStyle(fontSize: 11.5, color: inkSoft)),
                    value: allowDownload,
                    activeColor: AppColors.accentBlue,
                    onChanged: (val) => setModalState(() => allowDownload = val),
                  ),

                  const SizedBox(height: 24),
                  ElevatedButton(
                    onPressed: () async {
                      if (titleCtrl.text.trim().isEmpty) return;

                      String finalMediaUrl = mediaUrl;
                      if (pickedFile != null) {
                        final client = ref.read(supabaseClientProvider);
                        if (client != null) {
                          try {
                            final bytes = await pickedFile!.readAsBytes();
                            final sourceExt = pickedFile!.name.split('.').last.toLowerCase();
                            final imageFormat = mediaType == 'image'
                                ? _supportedImageFormat(bytes)
                                : null;
                            if (mediaType == 'image' && imageFormat == null) {
                              throw const FormatException(
                                'Format de photo non pris en charge. Choisis une image JPEG, PNG, WebP ou GIF.',
                              );
                            }
                            final ext = imageFormat?.extension ?? sourceExt;
                            final path = '${widget.artisanId}/${DateTime.now().millisecondsSinceEpoch}.$ext';
                            final mime = imageFormat?.contentType ?? switch (ext) {
                              'png' => 'image/png',
                              'webp' => 'image/webp',
                              'webm' => 'video/webm',
                              'mov' => 'video/quicktime',
                              'mp4' => 'video/mp4',
                              'jpg' || 'jpeg' => 'image/jpeg',
                              _ => throw FormatException('Format de fichier non pris en charge : .$ext'),
                            };
                            final uploaded = await StorageService(client).uploadFile(
                              bucket: 'immersive-media',
                              path: path,
                              bytes: bytes,
                              contentType: mime,
                            );
                            if (uploaded == null) throw Exception('Le stockage Supabase n’est pas configuré.');
                            finalMediaUrl = uploaded;
                          } catch (error) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Échec du téléversement : $error')));
                            }
                            return;
                          }
                        } else {
                          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Supabase n’est pas disponible pour téléverser ce fichier.')));
                          return;
                        }
                      }

                      final authProfile = ref.read(authProvider).profile;
                      final artisanDisplayName = authProfile?.displayName ?? widget.artisanName;

                      if (editItem == null) {
                        // Create
                        final newItem = ImmersiveSeriesItem(
                          id: 'ser_${DateTime.now().millisecondsSinceEpoch}',
                          title: titleCtrl.text.trim(),
                          description: descCtrl.text.trim(),
                          artisanName: artisanDisplayName,
                          artisanId: widget.artisanId,
                          mediaUrl: finalMediaUrl,
                          mediaType: mediaType,
                          duration: mediaType == 'video' ? durationCtrl.text.trim() : null,
                          viewsCount: 1,
                          city: city,
                          category: category,
                          allowDownload: allowDownload,
                          createdAt: DateTime.now(),
                        );
                        try {
                          await ref.read(immersiveSeriesProvider.notifier).createMedia(newItem);
                        } catch (error) {
                          if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('La publication a échoué : $error')));
                          return;
                        }
                      } else {
                        // Update
                        final updatedItem = editItem.copyWith(
                          title: titleCtrl.text.trim(),
                          description: descCtrl.text.trim(),
                          mediaUrl: finalMediaUrl,
                          mediaType: mediaType,
                          duration: mediaType == 'video' ? durationCtrl.text.trim() : null,
                          allowDownload: allowDownload,
                        );
                        await ref.read(immersiveSeriesProvider.notifier).updateMedia(editItem.id, updatedItem);
                      }

                      ref.invalidate(artisanMediaProvider(widget.artisanId));

                      if (context.mounted) {
                        Navigator.pop(context);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(editItem == null ? 'Contenu publié avec succès !' : 'Contenu mis à jour !'),
                          ),
                        );
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(double.infinity, 50),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    child: Text(editItem == null ? 'Publier maintenant' : 'Enregistrer les modifications'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _confirmDelete(ImmersiveSeriesItem item) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Supprimer ce contenu ?'),
        content: Text('Voulez-vous vraiment supprimer "${item.title}" ? Cette action est irréversible.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              await ref.read(immersiveSeriesProvider.notifier).deleteMedia(item.id);
              ref.invalidate(artisanMediaProvider(widget.artisanId));
              if (context.mounted) {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Contenu supprimé avec succès.')),
                );
              }
            },
            child: const Text('Supprimer', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mediaAsync = ref.watch(artisanMediaProvider(widget.artisanId));
    final mediaList = mediaAsync.valueOrNull ?? [];
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final inkSoft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Gestion de mes Contenus Médias'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openCreateOrEditDialog(),
        backgroundColor: AppColors.accentBlue,
        icon: const Icon(Icons.add_rounded, color: Colors.white),
        label: const Text('Nouveau Contenu', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ),
      body: mediaAsync.isLoading
          ? const Center(child: CircularProgressIndicator())
          : mediaList.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      HugeIcon(icon: HugeIcons.strokeRoundedVideoReplay, color: inkSoft, size: 56),
                      const SizedBox(height: 16),
                      Text('Aucun contenu publié pour le moment.', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: ink)),
                  const SizedBox(height: 8),
                  Text('Partagez vos vidéos et photos pour éblouir les voyageurs !', style: TextStyle(fontSize: 13, color: inkSoft)),
                  const SizedBox(height: 24),
                  ElevatedButton.icon(
                    onPressed: () => _openCreateOrEditDialog(),
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Publier mon premier contenu'),
                  ),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
              itemCount: mediaList.length,
              itemBuilder: (context, index) {
                final item = mediaList[index];
                return Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Row(
                    children: [
                      // Thumbnail 9:16 mini preview
                      SizedBox(
                        width: 90,
                        height: 130,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            CachedNetworkImage(
                              imageUrl: item.mediaUrl,
                              fit: BoxFit.cover,
                              errorWidget: (_, __, ___) => Container(color: Colors.grey),
                            ),
                            Container(color: Colors.black26),
                            Positioned(
                              top: 6,
                              left: 6,
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(color: Colors.black.withOpacity(0.6), shape: BoxShape.circle),
                                child: Icon(item.isVideo ? Icons.play_arrow_rounded : Icons.image_rounded, color: Colors.white, size: 14),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 14),

                      // Content details & statistics
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.title,
                                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold, color: ink),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                item.description,
                                style: TextStyle(fontSize: 12, color: inkSoft),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 8),

                              // Stats row (Views, Likes, Comments)
                              Row(
                                children: [
                                  Icon(Icons.remove_red_eye_outlined, size: 13, color: inkSoft),
                                  const SizedBox(width: 3),
                                  Text('${item.viewsCount}', style: TextStyle(fontSize: 11, color: inkSoft)),
                                  const SizedBox(width: 12),
                                  const Icon(Icons.favorite_border_rounded, size: 13, color: Colors.redAccent),
                                  const SizedBox(width: 3),
                                  Text('${item.likesCount}', style: TextStyle(fontSize: 11, color: inkSoft)),
                                  const SizedBox(width: 12),
                                  Icon(Icons.chat_bubble_outline_rounded, size: 13, color: inkSoft),
                                  const SizedBox(width: 3),
                                  Text('${item.commentsCount}', style: TextStyle(fontSize: 11, color: inkSoft)),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),

                      // Actions (Edit & Delete)
                      Column(
                        children: [
                          IconButton(
                            icon: const Icon(Icons.edit_outlined, color: AppColors.accentBlue, size: 20),
                            onPressed: () => _openCreateOrEditDialog(item),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 20),
                            onPressed: () => _confirmDelete(item),
                          ),
                        ],
                      ),
                      const SizedBox(width: 8),
                    ],
                  ),
                );
              },
            ),
    );
  }
}
