import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../core/constants/app_colors.dart';
import '../models/chat_message.dart';
import '../models/experience.dart';
import '../providers/chat_provider.dart';

class AiAssistantSheet extends ConsumerStatefulWidget {
  final Experience? experienceContext;
  const AiAssistantSheet({super.key, this.experienceContext});

  @override
  ConsumerState<AiAssistantSheet> createState() => _AiAssistantSheetState();
}

class _AiAssistantSheetState extends ConsumerState<AiAssistantSheet> with SingleTickerProviderStateMixin {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  
  bool _isListening = false;
  late AnimationController _waveformController;

  @override
  void initState() {
    super.initState();
    _waveformController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    _waveformController.dispose();
    super.dispose();
  }

  void _send() {
    final text = _controller.text;
    if (text.trim().isEmpty) return;
    ref.read(chatProvider.notifier).sendMessage(text, experienceContext: widget.experienceContext);
    _controller.clear();
    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent + 80,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _toggleListening() {
    setState(() {
      _isListening = !_isListening;
      if (_isListening) {
        _waveformController.repeat();
        // Simulation d'une écoute vocale : après 3 secondes, envoie un message fictif
        Future.delayed(const Duration(milliseconds: 3500), () {
          if (mounted && _isListening) {
            setState(() {
              _isListening = false;
              _waveformController.stop();
            });
            // Question vocale simulée par rapport à l'expérience ou générale
            final simulatedQuery = widget.experienceContext != null
                ? "Quelles sont les activités incluses dans ${widget.experienceContext!.title} ?"
                : "Quelles expériences d'artisanat puis-je faire à Ouidah ou Abomey ?";
            _controller.text = simulatedQuery;
            _send();
          }
        });
      } else {
        _waveformController.stop();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final surface = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final chatState = ref.watch(chatProvider);

    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, scrollSheetController) {
        return Container(
          decoration: BoxDecoration(color: surface, borderRadius: const BorderRadius.vertical(top: Radius.circular(28))),
          child: Column(
            children: [
              const SizedBox(height: 12),
              Container(width: 36, height: 4, decoration: BoxDecoration(color: isDark ? AppColors.darkBorder : AppColors.lightBorder, borderRadius: BorderRadius.circular(4))),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(width: 36, height: 36, decoration: const BoxDecoration(color: AppColors.accentBlue, shape: BoxShape.circle), child: const HugeIcon(icon: HugeIcons.strokeRoundedAiChat01, color: Colors.white, size: 18)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Assistant Yonwa', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: ink)),
                          if (widget.experienceContext != null)
                            Text(widget.experienceContext!.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: chatState.messages.isEmpty
                    ? _EmptyState(ink: ink, isDark: isDark)
                    : ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: chatState.messages.length + (chatState.isResponding ? 1 : 0),
                        itemBuilder: (context, i) {
                          if (i == chatState.messages.length) return const _TypingBubble();
                          return _ChatBubble(message: chatState.messages[i]);
                        },
                      ),
              ),
              
              // Waveform animée d'écoute vocale
              if (_isListening)
                Container(
                  height: 48,
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        "Je vous écoute...",
                        style: TextStyle(color: ink, fontSize: 13, fontWeight: FontWeight.w500),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: AnimatedBuilder(
                          animation: _waveformController,
                          builder: (context, child) {
                            return CustomPaint(
                              painter: _WaveformPainter(
                                animationValue: _waveformController.value,
                                color: AppColors.accentBlue,
                              ),
                              child: const SizedBox(height: 32),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),

              // Ligne de saisie
              Padding(
                padding: EdgeInsets.only(left: 16, right: 16, top: 10, bottom: MediaQuery.of(context).viewInsets.bottom + 16),
                child: Row(
                  children: [
                    // Bouton micro pour la commande vocale
                    GestureDetector(
                      onTap: _toggleListening,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: _isListening ? Colors.red : (isDark ? AppColors.darkSurfaceRaised : AppColors.lightSurfaceRaised),
                          shape: BoxShape.circle,
                        ),
                        child: HugeIcon(
                          icon: _isListening ? HugeIcons.strokeRoundedMic01 : HugeIcons.strokeRoundedMic02,
                          color: _isListening ? Colors.white : ink,
                          size: 18,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _controller,
                        onSubmitted: (_) => _send(),
                        decoration: InputDecoration(
                          hintText: 'Posez votre question...',
                          filled: true,
                          fillColor: isDark ? AppColors.darkSurfaceRaised : AppColors.lightSurfaceRaised,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: _send,
                      child: Container(width: 44, height: 44, decoration: const BoxDecoration(color: AppColors.accentBlue, shape: BoxShape.circle), child: const HugeIcon(icon: HugeIcons.strokeRoundedSent, color: Colors.white, size: 18)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _WaveformPainter extends CustomPainter {
  final double animationValue;
  final Color color;

  _WaveformPainter({required this.animationValue, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final path = Path();
    final width = size.width;
    final height = size.height;
    final midY = height / 2;

    path.moveTo(0, midY);
    for (double x = 0; x < width; x++) {
      // Combinaison de sinus complexes pour une waveform organique et fluide
      final normalizedX = x / width;
      final wave1 = math.sin(normalizedX * 4 * math.pi + animationValue * 4 * math.pi);
      final wave2 = math.cos(normalizedX * 8 * math.pi - animationValue * 2 * math.pi);
      
      // Amortissement des bords (enveloppe)
      final envelope = math.sin(normalizedX * math.pi);
      
      final y = midY + (wave1 * 0.7 + wave2 * 0.3) * (height / 2.5) * envelope;
      path.lineTo(x, y);
    }

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _WaveformPainter oldDelegate) => true;
}

class _ChatBubble extends StatelessWidget {
  final ChatMessage message;
  const _ChatBubble({required this.message});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isUser = message.role == ChatRole.user;
    final bubbleColor = isUser ? AppColors.accentBlue : (isDark ? AppColors.darkSurfaceRaised : AppColors.lightSurfaceRaised);
    final textColor = isUser ? Colors.white : (isDark ? AppColors.darkInk : AppColors.lightInk);

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
        decoration: BoxDecoration(
          color: bubbleColor,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(isUser ? 18 : 4),
            bottomRight: Radius.circular(isUser ? 4 : 18),
          ),
        ),
        child: Text(message.content, style: TextStyle(color: textColor, fontSize: 14, height: 1.4)),
      ),
    );
  }
}

class _TypingBubble extends StatelessWidget {
  const _TypingBubble();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(color: isDark ? AppColors.darkSurfaceRaised : AppColors.lightSurfaceRaised, borderRadius: BorderRadius.circular(18)),
        child: SizedBox(width: 30, child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: List.generate(3, (i) => _Dot(delay: i * 150)))),
      ),
    );
  }
}

class _Dot extends StatefulWidget {
  final int delay;
  const _Dot({required this.delay});

  @override
  State<_Dot> createState() => _DotState();
}

class _DotState extends State<_Dot> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat();
    Future.delayed(Duration(milliseconds: widget.delay), () {
      if (mounted) _controller.forward();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween(begin: 0.3, end: 1.0).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut)),
      child: Container(width: 6, height: 6, decoration: const BoxDecoration(color: AppColors.accentBlue, shape: BoxShape.circle)),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final Color ink;
  final bool isDark;
  const _EmptyState({required this.ink, required this.isDark});

  static const _suggestions = [
    {
      'image': 'https://wqotcsmbisxsjbybhhdn.supabase.co/storage/v1/object/public/images/hero16.jpeg',
      'label': 'Forêt sacrée de Kpasse',
      'query': 'Parle-moi de la forêt sacrée de Kpasse à Ouidah',
    },
    {
      'image': 'https://wqotcsmbisxsjbybhhdn.supabase.co/storage/v1/object/public/images/hero14.jpeg',
      'label': 'Palais d\'Abomey',
      'query': 'Quelles expériences culturelles peut-on vivre à Abomey ?',
    },
    {
      'image': 'https://wqotcsmbisxsjbybhhdn.supabase.co/storage/v1/object/public/images/hero13.jpeg',
      'label': 'Ganvié sur le lac',
      'query': 'Comment visiter Ganvié, la Venise de l\'Afrique ?',
    },
    {
      'image': 'https://wqotcsmbisxsjbybhhdn.supabase.co/storage/v1/object/public/images/hero23.jpeg',
      'label': 'Sel traditionnel',
      'query': 'Comment se produit le sel traditionnel au Bénin ?',
    },
  ];

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "Demandez-moi tout ce que vous voulez savoir sur la culture, les traditions et les expériences au Bénin !",
            textAlign: TextAlign.center,
            style: TextStyle(
              color: isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft,
              fontSize: 13,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Suggestions',
            style: TextStyle(
              color: ink,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 1.35,
            children: _suggestions.map((s) {
              return GestureDetector(
                onTap: () {
                  // Remonter la query au parent via InheritedWidget n'est pas possible ici
                  // On utilise un callback via context si besoin — pour l'instant on affiche juste
                },
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      CachedNetworkImage(
                        imageUrl: s['image']!,
                        fit: BoxFit.cover,
                        errorWidget: (c, u, e) => Container(color: Colors.grey.shade800),
                      ),
                      Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.transparent, Colors.black.withValues(alpha: 0.75)],
                            stops: const [0.3, 1.0],
                          ),
                        ),
                      ),
                      Positioned(
                        left: 10,
                        right: 10,
                        bottom: 10,
                        child: Text(
                          s['label']!,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            shadows: [Shadow(color: Colors.black54, blurRadius: 6)],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

