import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/constants/app_colors.dart';
import '../services/supabase_client_provider.dart';

const _kSeenKey = 'immersive_seen_v1';

final immersiveVideoUrlsProvider = FutureProvider<List<String>>((ref) async {
  final client = ref.watch(supabaseClientProvider);
  if (client == null) return [];

  try {
    final result = await client.storage.from('video_immersive').list().timeout(
      const Duration(seconds: 5),
    );
    if (result.isEmpty) return [];
    final urls = result
        .where((f) => f.name.endsWith('.mp4') || f.name.endsWith('.webm') || f.name.endsWith('.mov'))
        .map((f) {
      final url = client.storage.from('video_immersive').getPublicUrl(f.name);
      return url;
    }).toList();
    return urls;
  } catch (_) {
    return [];
  }
});

/// Écran immersif plein écran : vidéos swipables du bucket video_immersive.
/// S'affiche au premier lancement. Refermable.
class ImmersiveVideoScreen extends ConsumerStatefulWidget {
  final VoidCallback onComplete;

  const ImmersiveVideoScreen({super.key, required this.onComplete});

  static Future<bool> shouldShow() async {
    try {
      final prefs = await SharedPreferences.getInstance().timeout(
        const Duration(seconds: 2),
      );
      return !(prefs.getBool(_kSeenKey) ?? false);
    } catch (_) {
      return false;
    }
  }

  @override
  ConsumerState<ImmersiveVideoScreen> createState() => _ImmersiveVideoScreenState();
}

class _ImmersiveVideoScreenState extends ConsumerState<ImmersiveVideoScreen> {
  final _pageController = PageController();
  List<VideoPlayerController?> _controllers = [];
  List<String> _videoUrls = [];
  int _currentIndex = 0;
  bool _areInitialized = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initVideos());
  }

  Future<void> _initVideos() async {
    final urls = await ref.read(immersiveVideoUrlsProvider.future);
    if (!mounted || urls.isEmpty) {
      widget.onComplete();
      return;
    }
    _videoUrls = urls;
    final controllers = <VideoPlayerController?>[];
    for (final url in urls) {
      VideoPlayerController? controller;
      try {
        controller = VideoPlayerController.networkUrl(Uri.parse(url));
        await controller.initialize().timeout(const Duration(seconds: 8));
        controller.setVolume(0);
        controller.setLooping(true);
        controllers.add(controller);
      } catch (_) {
        controller?.dispose();
        controllers.add(null);
      }
    }
    if (!mounted) {
      for (final c in controllers) { c?.dispose(); }
      return;
    }
    if (controllers.every((controller) => controller == null)) {
      widget.onComplete();
      return;
    }
    setState(() {
      _controllers = controllers;
      _areInitialized = true;
    });
    _controllers[0]?.play();
  }

  void _onPageChanged(int index) {
    _controllers[_currentIndex]?.pause();
    setState(() => _currentIndex = index);
    _controllers[index]?.play();
  }

  Future<void> _skip() async {
    for (final c in _controllers) { c?.dispose(); }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kSeenKey, true);
    if (mounted) widget.onComplete();
  }

  @override
  void dispose() {
    for (final c in _controllers) { c?.dispose(); }
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (_areInitialized && _controllers.isNotEmpty)
            PageView.builder(
              controller: _pageController,
              scrollDirection: Axis.vertical,
              onPageChanged: _onPageChanged,
              itemCount: _controllers.length,
              itemBuilder: (context, i) {
                final controller = _controllers[i];
                if (controller == null || !controller.value.isInitialized) {
                  return const Center(child: CircularProgressIndicator(color: Colors.white));
                }
                return VideoPlayer(controller);
              },
            )
          else
            const Center(child: CircularProgressIndicator(color: Colors.white)),

          // Gradient overlay
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.black.withValues(alpha: 0.6), Colors.transparent, Colors.transparent, Colors.black.withValues(alpha: 0.7)],
                stops: const [0.0, 0.25, 0.75, 1.0],
              ),
            ),
          ),

          // Top bar : logo + skip
          Positioned(
            top: MediaQuery.of(context).padding.top + 12,
            left: 0, right: 0,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  const Text('yonwa', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -0.4)),
                  const Spacer(),
                  GestureDetector(
                    onTap: _skip,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('Passer', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w500)),
                          SizedBox(width: 6),
                          HugeIcon(icon: HugeIcons.strokeRoundedArrowRight01, color: Colors.white, size: 14),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Bottom content
          Positioned(
            left: 0, right: 0,
            bottom: MediaQuery.of(context).padding.bottom + 40,
            child: Column(
              children: [
                // Progress indicators
                if (_videoUrls.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 40),
                    child: Row(
                      children: List.generate(_videoUrls.length, (i) {
                        final isActive = i == _currentIndex;
                        final isPast = i < _currentIndex;
                        return Expanded(
                          child: Container(
                            height: 3,
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            decoration: BoxDecoration(
                              color: isActive ? Colors.white : (isPast ? Colors.white.withValues(alpha: 0.4) : Colors.white.withValues(alpha: 0.2)),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        );
                      }),
                    ),
                  ),
                const SizedBox(height: 28),

                // Tagline
                const Text(
                  'Vis le Bénin autrement',
                  style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w700, height: 1.2),
                ),
                const SizedBox(height: 8),
                Text(
                  'Des expériences authentiques\navec les artisans béninois',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 14, height: 1.4),
                ),

                const SizedBox(height: 32),

                // Swipe hint
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    HugeIcon(icon: HugeIcons.strokeRoundedSwipeUp01, color: Colors.white.withValues(alpha: 0.5), size: 16),
                    const SizedBox(width: 8),
                    Text('Balayer pour découvrir', style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 12)),
                  ],
                ),

                const SizedBox(height: 20),

                // Découvrir button
                GestureDetector(
                  onTap: _skip,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 14),
                    decoration: BoxDecoration(
                      color: AppColors.accentBlue,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: const Text(
                      'Découvrir Yonwa',
                      style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
