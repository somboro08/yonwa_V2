import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:hugeicons/hugeicons.dart';
import '../core/navigation/yonwa_page_transition.dart';
import '../models/chat_message.dart';
import '../models/experience.dart';
import '../providers/auth_provider.dart';
import '../providers/chat_provider.dart';
import '../providers/experiences_provider.dart';
import 'experience_detail_screen.dart';

class GriotChatScreen extends ConsumerStatefulWidget {
  final Experience? experienceContext;
  final void Function(Experience)? onExperienceTap;

  const GriotChatScreen({
    super.key,
    this.experienceContext,
    this.onExperienceTap,
  });

  /// Navigation fluide plein écran
  static Future<void> open(
    BuildContext context, {
    Experience? experienceContext,
    void Function(Experience)? onExperienceTap,
  }) {
    return Navigator.of(context).push(
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) =>
            GriotChatScreen(
          experienceContext: experienceContext,
          onExperienceTap: onExperienceTap,
        ),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return YonwaPageTransition.build(
            context: context,
            animation: animation,
            child: child,
          );
        },
        transitionDuration: YonwaPageTransition.duration,
        reverseTransitionDuration: YonwaPageTransition.reverseDuration,
      ),
    );
  }

  @override
  ConsumerState<GriotChatScreen> createState() => _GriotChatScreenState();
}

class _GriotChatScreenState extends ConsumerState<GriotChatScreen> {
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  bool _isListening = false;
  final Set<String> _likedMessages = {};
  final Set<String> _dislikedMessages = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
  }

  @override
  void dispose() {
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        final bottom = _scrollController.position.maxScrollExtent;
        _scrollController.animateTo(
          bottom,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  void _sendMessage([String? preset]) {
    final text = (preset ?? _textController.text).trim();
    if (text.isEmpty) return;

    ref.read(chatProvider.notifier).sendMessage(
          text,
          experienceContext: widget.experienceContext,
        );
    _textController.clear();
    _scrollToBottom();
  }

  void _onMicrophone() {
    setState(() => _isListening = !_isListening);
    if (_isListening) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Écoute en cours... Parlez maintenant.'),
          duration: Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
        ),
      );
      Future.delayed(const Duration(milliseconds: 2500), () {
        if (mounted && _isListening) {
          setState(() => _isListening = false);
          _sendMessage(
              "Quelles sont les meilleures expériences culturelles au Bénin ?");
        }
      });
    }
  }

  void _handleCopy(String text) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Message copié dans le presse-papier'),
        duration: Duration(seconds: 1),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _openExp(Experience exp) {
    if (widget.onExperienceTap != null) {
      widget.onExperienceTap!(exp);
    } else {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ExperienceDetailScreen(experience: exp),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final chatState = ref.watch(chatProvider);
    final experiencesAsync = ref.watch(experiencesProvider);
    final authState = ref.watch(authProvider);

    final userInitial = authState.user?.email?.isNotEmpty == true
        ? authState.user!.email!.substring(0, 1).toUpperCase()
        : 'CC';

    final allExperiences = experiencesAsync.asData?.value ?? [];

    ref.listen<ChatState>(chatProvider, (previous, next) {
      if (previous?.messages.length != next.messages.length ||
          previous?.isResponding != next.isResponding ||
          previous?.errorMessage != next.errorMessage) {
        _scrollToBottom();
      }
    });

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            // ─────────────────────────────────────────────────────────────
            // 1. EN-TÊTE SUPÉRIEUR FIXE (72 - 90px)
            // ─────────────────────────────────────────────────────────────
            Container(
              padding: const EdgeInsets.fromLTRB(20, 14, 16, 14),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(
                  bottom: BorderSide(color: Color(0xFFF1F5F9), width: 1),
                ),
              ),
              child: Row(
                children: [
                  // Icône Griot orange
                  Container(
                    width: 44,
                    height: 44,
                    decoration: const BoxDecoration(
                      color: Color(0xFFEF8E0E),
                      shape: BoxShape.circle,
                    ),
                    child: const Center(
                      child: HugeIcon(
                        icon: HugeIcons.strokeRoundedAiChat01,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  // Titres
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        Text(
                          'Griot',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0F172A),
                            letterSpacing: -0.5,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Votre assistant YONWA',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Bouton de fermeture X
                  IconButton(
                    tooltip: 'Fermer l’assistant',
                    icon: const Icon(
                      Icons.close,
                      color: Color(0xFF1E293B),
                      size: 24,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),

            // ─────────────────────────────────────────────────────────────
            // 2. ZONE DE CONVERSATION SCROLLABLE
            // ─────────────────────────────────────────────────────────────
            Expanded(
              child: ListView(
                controller: _scrollController,
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
                children: [
                  // Suggestions d'accueil si vide
                  if (chatState.messages.isEmpty)
                    _buildWelcomeSuggestions()
                  else ...[
                    for (final msg in chatState.messages)
                      if (msg.role == ChatRole.user)
                        _buildUserMessage(msg, userInitial)
                      else
                        _buildGriotMessage(msg, allExperiences),
                  ],

                  // Indicateur de chargement Griot
                  if (chatState.isResponding)
                    Padding(
                      padding: const EdgeInsets.only(top: 8, bottom: 12),
                      child: Row(
                        children: [
                          Container(
                            width: 32,
                            height: 32,
                            decoration: const BoxDecoration(
                              color: Color(0xFFEF8E0E),
                              shape: BoxShape.circle,
                            ),
                            child: const Center(
                              child: HugeIcon(
                                icon: HugeIcons.strokeRoundedAiChat01,
                                color: Colors.white,
                                size: 16,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Color(0xFFEF8E0E),
                            ),
                          ),
                          const SizedBox(width: 10),
                          const Text(
                            'Griot réfléchit...',
                            style: TextStyle(
                                fontSize: 13, color: Color(0xFF64748B)),
                          ),
                        ],
                      ),
                    ),

                  if (chatState.errorMessage != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8, bottom: 12),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF5F0),
                          border: Border.all(color: const Color(0xFFF4C7B5)),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.error_outline_rounded,
                                color: Color(0xFFB54724), size: 20),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                chatState.errorMessage!,
                                style: const TextStyle(
                                    color: Color(0xFF79351F),
                                    fontSize: 13,
                                    height: 1.35),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // ─────────────────────────────────────────────────────────────
            // 3. BARRE DE SAISIE FIXE EN BAS (COMPOSITEUR)
            // ─────────────────────────────────────────────────────────────
            Container(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                top: 8,
                // Scaffold redimensionne déjà le body au-dessus du clavier.
                // Réajouter viewInsets ici décollait le champ du clavier.
                bottom: 12,
              ),
              color: Colors.white,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8F9FB),
                  borderRadius: BorderRadius.circular(32),
                  border:
                      Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
                ),
                child: Row(
                  children: [
                    // Microphone
                    IconButton(
                      tooltip: 'Utiliser le microphone',
                      icon: Icon(
                        _isListening ? Icons.mic : Icons.mic_none_outlined,
                        color: _isListening
                            ? const Color(0xFFEF8E0E)
                            : const Color(0xFF64748B),
                        size: 22,
                      ),
                      onPressed: _onMicrophone,
                    ),
                    // Champ de saisie
                    Expanded(
                      child: TextField(
                        controller: _textController,
                        maxLines: 4,
                        minLines: 1,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _sendMessage(),
                        style: const TextStyle(
                          fontSize: 15,
                          color: Color(0xFF0F172A),
                        ),
                        decoration: const InputDecoration(
                          hintText: 'Posez votre question...',
                          hintStyle: TextStyle(
                            fontSize: 14.5,
                            color: Color(0xFF94A3B8),
                          ),
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding:
                              EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                        ),
                      ),
                    ),
                    // Bouton d'envoi circulaire orange
                    Material(
                      color: const Color(0xFFEF8E0E),
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => _sendMessage(),
                        child: const Padding(
                          padding: EdgeInsets.all(10),
                          child: Icon(
                            Icons.send_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // WIDGET : Message Utilisateur (aligné à droite)
  // ─────────────────────────────────────────────────────────────
  Widget _buildUserMessage(ChatMessage msg, String userInitial) {
    final timeStr =
        "${msg.timestamp.hour.toString().padLeft(2, '0')}:${msg.timestamp.minute.toString().padLeft(2, '0')}";

    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Container(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.of(context).size.width * 0.78,
                  ),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                  decoration: const BoxDecoration(
                    color: Color(0xFFFFF0DD), // Orange très pâle
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(22),
                      bottomLeft: Radius.circular(22),
                      bottomRight: Radius.circular(22),
                      topRight: Radius.circular(8),
                    ),
                  ),
                  child: Text(
                    msg.content,
                    style: const TextStyle(
                      fontSize: 15,
                      color: Color(0xFF171717),
                      height: 1.35,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                // Heure et statut
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      timeStr,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF94A3B8),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.done_all_rounded,
                      size: 15,
                      color: Color(0xFFEF8E0E),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          // Avatar utilisateur
          CircleAvatar(
            radius: 17,
            backgroundColor: const Color(0xFFEF8E0E),
            child: Text(
              userInitial,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // WIDGET : Réponse Griot (alignée à gauche avec structure éditoriale)
  // ─────────────────────────────────────────────────────────────
  Widget _buildGriotMessage(ChatMessage msg, List<Experience> experiences) {
    var displayMessage = msg.content;
    var experienceIds = <String>[];
    try {
      final decoded = jsonDecode(msg.content);
      if (decoded is Map<String, dynamic>) {
        if (decoded['message'] is String) {
          displayMessage = decoded['message'] as String;
        }
        if (decoded['experienceIds'] is List) {
          experienceIds = (decoded['experienceIds'] as List)
              .map((id) => id.toString())
              .toList();
        }
      }
    } catch (_) {
      // Les anciens messages texte restent affichés tels quels.
    }
    final recommended = experiences
        .where((experience) => experienceIds.contains(experience.id))
        .toList();
    final timeStr =
        "${msg.timestamp.hour.toString().padLeft(2, '0')}:${msg.timestamp.minute.toString().padLeft(2, '0')}";
    final isLiked = _likedMessages.contains(msg.id);
    final isDisliked = _dislikedMessages.contains(msg.id);

    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // En-tête Griot + Heure
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: const BoxDecoration(
                  color: Color(0xFFEF8E0E),
                  shape: BoxShape.circle,
                ),
                child: const Center(
                  child: HugeIcon(
                    icon: HugeIcons.strokeRoundedAiChat01,
                    color: Colors.white,
                    size: 18,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              const Text(
                'Griot',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                timeStr,
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFF94A3B8),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Contenu textuel éditorial
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: _buildFormattedContent(displayMessage),
          ),

          // Cartes visuelles d'expériences recommandées
          if (recommended.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 14, bottom: 10),
              child: SizedBox(
                height: 320,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  itemCount: recommended.take(3).length,
                  separatorBuilder: (_, __) => const SizedBox(width: 14),
                  itemBuilder: (context, i) {
                    final exp = recommended[i];
                    return _buildGriotExperienceCard(exp);
                  },
                ),
              ),
            ),

          const SizedBox(height: 8),

          // Ligne d'actions sous la réponse : [Copier] [J'aime] [Je n'aime pas] [Plus]
          Row(
            children: [
              IconButton(
                tooltip: 'Copier',
                icon: const Icon(Icons.copy_outlined,
                    size: 18, color: Color(0xFF64748B)),
                onPressed: () => _handleCopy(displayMessage),
              ),
              IconButton(
                tooltip: 'J’aime',
                icon: Icon(
                  isLiked ? Icons.thumb_up : Icons.thumb_up_outlined,
                  size: 18,
                  color: isLiked
                      ? const Color(0xFFEF8E0E)
                      : const Color(0xFF64748B),
                ),
                onPressed: () {
                  setState(() {
                    if (isLiked) {
                      _likedMessages.remove(msg.id);
                    } else {
                      _likedMessages.add(msg.id);
                      _dislikedMessages.remove(msg.id);
                    }
                  });
                },
              ),
              IconButton(
                tooltip: 'Je n’aime pas',
                icon: Icon(
                  isDisliked ? Icons.thumb_down : Icons.thumb_down_outlined,
                  size: 18,
                  color: isDisliked
                      ? const Color(0xFFEF8E0E)
                      : const Color(0xFF64748B),
                ),
                onPressed: () {
                  setState(() {
                    if (isDisliked) {
                      _dislikedMessages.remove(msg.id);
                    } else {
                      _dislikedMessages.add(msg.id);
                      _likedMessages.remove(msg.id);
                    }
                  });
                },
              ),
              IconButton(
                tooltip: 'Plus',
                icon: const Icon(Icons.more_horiz,
                    size: 20, color: Color(0xFF64748B)),
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Options de réponse'),
                      duration: Duration(seconds: 1),
                    ),
                  );
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // Formatage du texte éditorial (paragraphes, gras et puces)
  // ─────────────────────────────────────────────────────────────
  Widget _buildFormattedContent(String text) {
    final lines = text.split('\n');
    final widgets = <Widget>[];

    for (final rawLine in lines) {
      final line = rawLine.trim();
      if (line.isEmpty) {
        widgets.add(const SizedBox(height: 8));
        continue;
      }

      if (line.startsWith('•') || line.startsWith('-')) {
        final content = line.substring(1).trim();
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 6, right: 8),
                  child: Icon(Icons.circle, size: 6, color: Color(0xFFEF8E0E)),
                ),
                Expanded(
                  child: Text(
                    content,
                    style: const TextStyle(
                      fontSize: 14.5,
                      color: Color(0xFF0F172A),
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      } else {
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              line,
              style: const TextStyle(
                fontSize: 15,
                color: Color(0xFF0F172A),
                height: 1.4,
              ),
            ),
          ),
        );
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: widgets,
    );
  }

  // ─────────────────────────────────────────────────────────────
  // Carte d'expérience dans la réponse de Griot
  // ─────────────────────────────────────────────────────────────
  Widget _buildGriotExperienceCard(Experience exp) {
    return Container(
      width: 240,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFEAECEF)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D000000),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Image
          SizedBox(
            height: 130,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (exp.images.isNotEmpty)
                  CachedNetworkImage(
                    imageUrl: exp.images.first,
                    fit: BoxFit.cover,
                  )
                else
                  Container(color: Colors.grey.shade300),
                // Badge de lieu orange
                Positioned(
                  top: 10,
                  left: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 3.5),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEF8E0E),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      exp.city,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  exp.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F172A),
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  exp.tagline.isNotEmpty ? exp.tagline : exp.description,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF64748B),
                  ),
                ),
                const SizedBox(height: 8),

                // 3 badges
                Wrap(
                  spacing: 4,
                  children: const [
                    _MiniBadge(
                        label: 'Certifié',
                        bg: Color(0xFFFFEDD5),
                        color: Color(0xFFC2410C)),
                    _MiniBadge(
                        label: 'Sécurisé',
                        bg: Color(0xFFDCFCE7),
                        color: Color(0xFF15803D)),
                    _MiniBadge(
                        label: 'Authentique',
                        bg: Color(0xFFFEF9C3),
                        color: Color(0xFFA16207)),
                  ],
                ),
                const SizedBox(height: 10),

                // Bouton orange Réserver
                SizedBox(
                  width: double.infinity,
                  height: 32,
                  child: ElevatedButton(
                    onPressed: () => _openExp(exp),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFEF8E0E),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      padding: EdgeInsets.zero,
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text('Réserver cet atelier',
                            style: TextStyle(
                                fontSize: 11.5, fontWeight: FontWeight.w700)),
                        SizedBox(width: 4),
                        Icon(Icons.arrow_forward_rounded, size: 14),
                      ],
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

  // ─────────────────────────────────────────────────────────────
  // Suggestions d'accueil
  // ─────────────────────────────────────────────────────────────
  Widget _buildWelcomeSuggestions() {
    final suggestions = [
      "Quelles sont les meilleures poteries d'Abomey ?",
      "Organise-moi une journée à Ganvié et Porto-Novo",
      "Existe-t-il des soirées de contes à Ouidah ?",
      "Atelier de cuisine traditionnelle béninoise",
    ];

    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Bonjour ! Je suis Griot,',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0F172A),
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Votre guide culturel IA sur Yonwa. Posez-moi vos questions sur le Bénin, les ateliers d’artisans et les itinéraires authentiques.',
            style: TextStyle(
              fontSize: 14,
              color: Color(0xFF64748B),
              height: 1.45,
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'Suggestions :',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: suggestions
                .map(
                  (s) => InkWell(
                    onTap: () => _sendMessage(s),
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        s,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF334155),
                        ),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
        ],
      ),
    );
  }
}

class _MiniBadge extends StatelessWidget {
  final String label;
  final Color bg;
  final Color color;

  const _MiniBadge(
      {required this.label, required this.bg, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration:
          BoxDecoration(color: bg, borderRadius: BorderRadius.circular(4)),
      child: Text(label,
          style: TextStyle(
              color: color, fontSize: 8.5, fontWeight: FontWeight.w700)),
    );
  }
}
