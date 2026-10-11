import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:hugeicons/hugeicons.dart';
import '../core/constants/app_colors.dart';
import '../providers/auth_provider.dart';
import '../core/utils/adaptive_sheet.dart';
import '../widgets/auth_sheet.dart';
import '../services/storage_service.dart';
import '../services/supabase_client_provider.dart';

/// Écran admin pour uploader des vidéos dans le bucket video_immersive.
/// Accessible depuis le profil si l'utilisateur est admin.
class AdminVideoScreen extends ConsumerStatefulWidget {
  const AdminVideoScreen({super.key});

  @override
  ConsumerState<AdminVideoScreen> createState() => _AdminVideoScreenState();
}

class _AdminVideoScreenState extends ConsumerState<AdminVideoScreen> {
  final picker = ImagePicker();
  final List<XFile> _videos = [];
  bool _isUploading = false;
  List<String> _uploadedUrls = [];

  @override
  void initState() {
    super.initState();
    _loadUploaded();
  }

  Future<void> _loadUploaded() async {
    final client = ref.read(supabaseClientProvider);
    if (client == null) return;
    try {
      final result = await client.storage.from('video_immersive').list();
      if (!mounted) return;
      setState(() {
        _uploadedUrls = result
            .where((f) => f.name.endsWith('.mp4') || f.name.endsWith('.webm') || f.name.endsWith('.mov'))
            .map((f) => client.storage.from('video_immersive').getPublicUrl(f.name))
            .toList();
      });
    } catch (_) {}
  }

  Future<void> _pickVideoFile() async {
    final video = await picker.pickVideo(source: ImageSource.gallery);
    if (video != null) setState(() => _videos.add(video));
  }

  Future<void> _uploadAll() async {
    final client = ref.read(supabaseClientProvider);
    if (client == null || _videos.isEmpty) return;
    setState(() => _isUploading = true);

    final storage = StorageService(client);
    int success = 0;
    for (final vid in _videos) {
      try {
        final bytes = await vid.readAsBytes();
        final ext = vid.name.split('.').last;
        final path = 'immersive_${DateTime.now().millisecondsSinceEpoch}_$success.$ext';
        final url = await storage.uploadFile(
          bucket: 'video_immersive',
          path: path,
          bytes: bytes,
          upsert: true,
        );
        if (url != null) success++;
      } catch (_) {}
    }

    if (!mounted) return;
    setState(() {
      _isUploading = false;
      _videos.clear();
    });
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$success vidéo(s) uploadée(s) avec succès !')));
    _loadUploaded();
  }

  void _removePending(int index) => setState(() => _videos.removeAt(index));

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final inkSoft = isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final authState = ref.watch(authProvider);

    if (!authState.isAuthenticated) {
      return Scaffold(
        appBar: AppBar(title: const Text('Admin Vidéos')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              HugeIcon(icon: HugeIcons.strokeRoundedUser, color: inkSoft, size: 40),
              const SizedBox(height: 14),
              Text('Connecte-toi pour gérer les vidéos', style: TextStyle(fontSize: 15, color: ink, fontWeight: FontWeight.w600)),
              const SizedBox(height: 18),
              ElevatedButton(onPressed: () => showAdaptiveSheet(context: context, builder: (context) => const AuthSheet()), child: const Text('Se connecter')),
            ]),
          ),
        ),
      );
    }

    if (!authState.isAdmin) {
      return Scaffold(
        appBar: AppBar(title: const Text('Vidéos immersives')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              HugeIcon(icon: HugeIcons.strokeRoundedUser, color: inkSoft, size: 40),
              const SizedBox(height: 14),
              Text('Accès réservé aux administrateurs', style: TextStyle(fontSize: 15, color: ink, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Text('Seuls les administrateurs peuvent gérer les vidéos immersives.', style: TextStyle(fontSize: 13, color: inkSoft)),
            ]),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Vidéos immersives')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          // Upload section
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(border: Border.all(color: border), borderRadius: BorderRadius.circular(18)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Uploader une vidéo', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: ink)),
                const SizedBox(height: 4),
                Text('Les vidéos apparaîtront dans l\'écran immersif au démarrage de l\'app.', style: TextStyle(fontSize: 12, color: inkSoft)),
                const SizedBox(height: 16),
                if (_videos.isNotEmpty) ...[
                  SizedBox(
                    height: 80,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _videos.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (context, i) => Stack(
                        children: [
                          Container(
                            width: 120,
                            decoration: BoxDecoration(color: isDark ? AppColors.darkSurfaceRaised : AppColors.lightSurfaceRaised, borderRadius: BorderRadius.circular(12), border: Border.all(color: border)),
                            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                              const Icon(Icons.videocam, color: AppColors.accentBlue, size: 24),
                              Text(_videos[i].name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 10, color: inkSoft)),
                            ]),
                          ),
                          Positioned(top: 2, right: 2, child: GestureDetector(onTap: () => _removePending(i), child: Container(padding: const EdgeInsets.all(3), decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle), child: const Icon(Icons.close, color: Colors.white, size: 10)))),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                Row(
                  children: [
                    OutlinedButton.icon(
                      onPressed: _pickVideoFile,
                      icon: const Icon(Icons.videocam, size: 18),
                      label: const Text('Choisir une vidéo'),
                    ),
                    const SizedBox(width: 12),
                    if (_videos.isNotEmpty)
                      ElevatedButton(
                        onPressed: _isUploading ? null : _uploadAll,
                        child: _isUploading ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : Text('Uploader (${_videos.length})'),
                      ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Preview section
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Vidéos publiées', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: ink)),
              Text('${_uploadedUrls.length} fichier(s)', style: TextStyle(fontSize: 12, color: inkSoft)),
            ],
          ),
          const SizedBox(height: 12),
          if (_uploadedUrls.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(border: Border.all(color: border, style: BorderStyle.solid), borderRadius: BorderRadius.circular(16)),
              child: Center(child: Text('Aucune vidéo uploadée pour le moment.', style: TextStyle(fontSize: 13, color: inkSoft))),
            )
          else
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 12, mainAxisSpacing: 12, childAspectRatio: 1.2),
              itemCount: _uploadedUrls.length,
              itemBuilder: (context, i) {
                return Container(
                  decoration: BoxDecoration(border: Border.all(color: border), borderRadius: BorderRadius.circular(14)),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        const Icon(Icons.videocam, color: AppColors.accentBlue, size: 32),
                        const SizedBox(height: 6),
                        Text('Vidéo ${i + 1}', style: TextStyle(fontSize: 11, color: inkSoft)),
                      ]),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}
