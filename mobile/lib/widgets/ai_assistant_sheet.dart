import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../core/constants/app_colors.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'dart:convert';
import '../models/chat_message.dart';
import '../models/experience.dart';
import '../providers/chat_provider.dart';
import '../providers/experiences_provider.dart';
import '../screens/experience_detail_screen.dart';

class AiAssistantSheet extends ConsumerStatefulWidget {
  final Experience? experienceContext;
  /// Callback optionnel pour ouvrir le détail. Si null, Navigator.push est utilisé.
  final void Function(Experience)? onExperienceTap;

  const AiAssistantSheet({super.key, this.experienceContext, this.onExperienceTap});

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
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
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
        Future.delayed(const Duration(milliseconds: 3500), () {
          if (mounted && _isListening) {
            setState(() {
              _isListening = false;
              _waveformController.stop();
            });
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

  /// Ouvrir le détail d'une expérience — utilise le callback ou Navigator selon le contexte
  void _openExperience(Experience exp) {
    Navigator.of(context).pop(); // Ferme la sheet / dialog
    if (widget.onExperienceTap != null) {
      widget.onExperienceTap!(exp);
    } else {
      Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute(builder: (_) => ExperienceDetailScreen(experience: exp)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkInk : AppColors.lightInk;
    final surface = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final chatState = ref.watch(chatProvider);
    final isDesktop = MediaQuery.of(context).size.width >= 1200;
    final isTablet = MediaQuery.of(context).size.width >= 768;

    ref.listen<ChatState>(chatProvider, (prev, next) {
      if (next.messages.length != (prev?.messages.length ?? 0) ||
          next.errorMessage != prev?.errorMessage) {
        _scrollToBottom();
      }
    });

    // Sur Desktop/Tablette, on affiche un panel plus large dans un Dialog
    // Sur Mobile, DraggableScrollableSheet standard
    if (isDesktop || isTablet) {
      return _buildDesktopPanel(context, isDark, ink, surface, chatState);
    }

    return _buildMobileSheet(context, isDark, ink, surface, chatState);
  }

  Widget _buildDesktopPanel(BuildContext context, bool isDark, Color ink, Color surface, ChatState chatState) {
    return Container(
      width: double.infinity,
      height: double.infinity,
      decoration: BoxDecoration(
        color: surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: _buildContent(isDark, ink, chatState),
    );
  }

  Widget _buildMobileSheet(BuildContext context, bool isDark, Color ink, Color surface, ChatState chatState) {
    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, scrollSheetController) {
        return Container(
          decoration: BoxDecoration(color: surface, borderRadius: const BorderRadius.vertical(top: Radius.circular(28))),
          child: _buildContent(isDark, ink, chatState),
        );
      },
    );
  }

  Widget _buildContent(bool isDark, Color ink, ChatState chatState) {
    return Column(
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
                    Text('Grio', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: ink)),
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
                    return _ChatBubble(
                      message: chatState.messages[i],
                      onExperienceTap: _openExperience,
                    );
                  },
                ),
        ),

        if (chatState.errorMessage != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.dangerBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                chatState.errorMessage!,
                style: const TextStyle(color: AppColors.danger, fontSize: 12.5),
              ),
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
                  style: TextStyle(color: isDark ? AppColors.darkInk : AppColors.lightInk, fontSize: 13, fontWeight: FontWeight.w500),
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
                    color: _isListening ? Colors.white : (isDark ? AppColors.darkInk : AppColors.lightInk),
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
      final normalizedX = x / width;
      final wave1 = math.sin(normalizedX * 4 * math.pi + animationValue * 4 * math.pi);
      final wave2 = math.cos(normalizedX * 8 * math.pi - animationValue * 2 * math.pi);
      final envelope = math.sin(normalizedX * math.pi);
      final y = midY + (wave1 * 0.7 + wave2 * 0.3) * (height / 2.5) * envelope;
      path.lineTo(x, y);
    }

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _WaveformPainter oldDelegate) => true;
}

class _ChatBubble extends ConsumerWidget {
  final ChatMessage message;
  final void Function(Experience) onExperienceTap;

  const _ChatBubble({required this.message, required this.onExperienceTap});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isUser = message.role == ChatRole.user;
    final bubbleColor = isUser ? AppColors.accentBlue : (isDark ? AppColors.darkSurfaceRaised : AppColors.lightSurfaceRaised);
    final textColor = isUser ? Colors.white : (isDark ? AppColors.darkInk : AppColors.lightInk);

    // Parsing robuste : on tente d'extraire le message et les IDs depuis la réponse de l'IA
    String displayMessage = message.content;
    List<String> experienceIds = [];

    if (!isUser) {
      try {
        String raw = message.content.trim();
        // Supprimer les éventuels blocs markdown ```json ... ```
        if (raw.startsWith('```json')) {
          raw = raw.substring(7);
          if (raw.endsWith('```')) raw = raw.substring(0, raw.length - 3);
        } else if (raw.startsWith('```')) {
          raw = raw.substring(3);
          if (raw.endsWith('```')) raw = raw.substring(0, raw.length - 3);
        }
        raw = raw.trim();

        // Tenter de trouver un bloc JSON dans le texte si ce n'est pas du JSON pur
        if (!raw.startsWith('{') && !raw.startsWith('[')) {
          final jsonStart = raw.indexOf('{');
          final jsonEnd = raw.lastIndexOf('}');
          if (jsonStart != -1 && jsonEnd != -1 && jsonEnd > jsonStart) {
            raw = raw.substring(jsonStart, jsonEnd + 1);
          }
        }

        final map = jsonDecode(raw);
        if (map is Map) {
          if (map['message'] != null) displayMessage = map['message'].toString();
          if (map['experienceIds'] is List) {
            experienceIds = (map['experienceIds'] as List).map((e) => e.toString()).toList();
          }
        }
      } catch (_) {
        // Si le parsing échoue, nettoyer le contenu pour afficher proprement
        String cleaned = message.content
            .replaceAll(RegExp(r'```json\s*', multiLine: true), '')
            .replaceAll(RegExp(r'```\s*', multiLine: true), '')
            .trim();

        // Tenter d'extraire le "message" même si le JSON est incomplet
        try {
          final msgMatch = RegExp(r'"message"\s*:\s*"([^"]+)"').firstMatch(cleaned);
          if (msgMatch != null) {
            displayMessage = msgMatch.group(1)!;
          } else {
            // Supprimer les lignes JSON évidentes (clé: valeur)
            final lines = cleaned.split('\n').where((l) {
              final trimmed = l.trim();
              return !trimmed.startsWith('{') &&
                  !trimmed.startsWith('}') &&
                  !trimmed.contains('"experienceIds"') &&
                  !trimmed.contains('"message"') &&
                  !trimmed.startsWith('[') &&
                  !trimmed.startsWith(']');
            }).join('\n').trim();
            displayMessage = lines.isNotEmpty ? lines : "J'ai eu un petit souci de formatage. Réessaie !";
          }
        } catch (_) {
          displayMessage = "J'ai eu un petit souci de formatage. Réessaie !";
        }
      }
    }

    List<Experience> recommended = [];
    if (experienceIds.isNotEmpty) {
      final experiencesAsync = ref.watch(experiencesProvider);
      if (experiencesAsync.value != null) {
        recommended = experiencesAsync.value!.where((e) => experienceIds.contains(e.id)).toList();
      }
    }

    final screenWidth = MediaQuery.of(context).size.width;
    final cardWidth = screenWidth * 0.48;
    final cardHeight = screenWidth < 400 ? 140.0 : 160.0;

    return Column(
      crossAxisAlignment: isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        Align(
          alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: 6),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
            constraints: BoxConstraints(maxWidth: screenWidth * 0.78),
            decoration: BoxDecoration(
              color: bubbleColor,
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(18),
                topRight: const Radius.circular(18),
                bottomLeft: Radius.circular(isUser ? 18 : 4),
                bottomRight: Radius.circular(isUser ? 4 : 18),
              ),
            ),
            child: MarkdownBody(
              data: displayMessage,
              styleSheet: MarkdownStyleSheet(
                p: TextStyle(color: textColor, fontSize: 14, height: 1.4),
                strong: TextStyle(color: textColor, fontSize: 14, height: 1.4, fontWeight: FontWeight.bold),
                em: TextStyle(color: textColor, fontSize: 14, height: 1.4, fontStyle: FontStyle.italic),
                listBullet: TextStyle(color: textColor, fontSize: 14, height: 1.4),
              ),
            ),
          ),
        ),
        if (recommended.isNotEmpty)
          Container(
            height: cardHeight,
            margin: const EdgeInsets.only(top: 8, bottom: 16),
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: recommended.length,
              itemBuilder: (context, index) {
                final exp = recommended[index];
                final hasImage = exp.images.isNotEmpty;
                return GestureDetector(
                  onTap: () => onExperienceTap(exp),
                  child: Container(
                    width: cardWidth,
                    margin: const EdgeInsets.only(right: 12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      color: isDark ? AppColors.darkSurfaceRaised : Colors.grey.shade200,
                      image: hasImage ? DecorationImage(
                        image: CachedNetworkImageProvider(exp.images.first),
                        fit: BoxFit.cover,
                      ) : null,
                    ),
                    child: hasImage
                        ? Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [Colors.transparent, Colors.black.withValues(alpha: 0.8)],
                                stops: const [0.4, 1.0],
                              ),
                            ),
                            padding: const EdgeInsets.all(12),
                            alignment: Alignment.bottomLeft,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  exp.title,
                                  style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    const Icon(Icons.touch_app, color: AppColors.accentBlue, size: 12),
                                    const SizedBox(width: 4),
                                    Text(
                                      '${exp.priceFcfa} FCFA • Voir',
                                      style: const TextStyle(color: AppColors.accentBlue, fontSize: 11, fontWeight: FontWeight.w600),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          )
                        : Align(
                            alignment: Alignment.bottomLeft,
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    exp.title,
                                    style: TextStyle(color: isDark ? AppColors.darkInk : AppColors.lightInk, fontSize: 12, fontWeight: FontWeight.bold),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${exp.priceFcfa} FCFA • Voir',
                                    style: const TextStyle(color: AppColors.accentBlue, fontSize: 11, fontWeight: FontWeight.w600),
                                  ),
                                ],
                              ),
                            ),
                          ),
                  ),
                );
              },
            ),
          ),
      ],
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

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            HugeIcon(icon: HugeIcons.strokeRoundedAiChat01, color: isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft, size: 40),
            const SizedBox(height: 14),
            Text(
              "Demandez-moi tout ce que vous voulez savoir sur la culture, les traditions et les expériences au Bénin !",
              textAlign: TextAlign.center,
              style: TextStyle(
                color: isDark ? AppColors.darkInkSoft : AppColors.lightInkSoft,
                fontSize: 13,
                height: 1.45,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
